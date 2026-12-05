//! Task hot-state operations for the Arma 3 server extension.
//!
//! The extension owns portable task metadata while SQF keeps Arma-only runtime
//! state such as entity references and participant tracking.
//!
//! This state is intentionally transient and is reset during server task-store
//! initialization so tasks start clean for each server or mission lifecycle.
//!
//! Task/CAD state is deliberately NOT bridged to forge-webapi. A live
//! contract is mostly Arma world state (spawned units, waypoints,
//! vehicles, objectives) that only exists on this server, so persisting
//! the catalog record alone would leave dead `active` contracts after a
//! restart. The API's CAD endpoints (`POST /cad/contracts` seed plus
//! assign/accept/decline/complete) are there for a future cross-server
//! contract board.
//!
//! What IS sent to the API is the history: `task:completion:log` posts one
//! record per finished task (succeeded, failed or aborted) to
//! `POST /tasks/completions` — outcome, participants, payout, org and
//! server id. The write runs on the persistence worker so SQF never waits on
//! the network.

use arma_rs::Group;
use forge_repositories::InMemoryTaskRepository;
use forge_services::TaskStateService;
use serde::Serialize;
use serde_json::Value as JsonValue;
use std::sync::LazyLock;

use crate::api::{ApiClient, require_success};

static TASK_SERVICE: LazyLock<TaskStateService<InMemoryTaskRepository>> =
    LazyLock::new(|| TaskStateService::new(InMemoryTaskRepository::new()));

pub fn group() -> Group {
    Group::new()
        .command("reset", reset)
        .group(
            "catalog",
            Group::new()
                .command("active", list_active_catalog)
                .command("get", get_catalog_entry)
                .command("upsert", upsert_catalog_entry)
                .command("delete", delete_catalog_entry),
        )
        .group(
            "ownership",
            Group::new()
                .command("bind", bind_ownership)
                .command("release", release_ownership)
                .command("accept", accept_task)
                .command("reward_context", reward_context),
        )
        .group(
            "status",
            Group::new()
                .command("set", set_status)
                .command("get", get_status)
                .command("clear", clear_status),
        )
        .group(
            "group",
            Group::new()
                .command("assign", assign_group)
                .command("accept", accept_group)
                .command("decline", decline_group),
        )
        .group(
            "defuse",
            Group::new()
                .command("increment", increment_defuse_count)
                .command("get", get_defuse_count),
        )
        .group("completion", Group::new().command("log", log_completion))
        .command("clear", clear_task)
}

/// API path for the task completion log.
const COMPLETION_PATH: &str = "/tasks/completions";

/// `task:completion:log` — queue one completion record for the API.
///
/// Takes the record as a JSON object (built by `TaskInstanceBaseClass`
/// cleanup). Only the shape is checked here; the API validates the fields.
/// Returns `true` once queued; the write itself happens in the background and
/// failures are logged by the persistence worker.
pub(crate) fn log_completion(payload: String) -> String {
    serialize_ok(queue_completion(&payload))
}

fn queue_completion(payload: &str) -> Result<(), String> {
    let record = parse_completion(payload)?;
    crate::enqueue_persistence_task("task", move || {
        let client = ApiClient::configured()?;
        let (status, body) = client.post(COMPLETION_PATH, Some(record))?;
        require_success("POST", COMPLETION_PATH, status, body).map(|_| ())
    });
    Ok(())
}

fn parse_completion(payload: &str) -> Result<JsonValue, String> {
    let record: JsonValue = serde_json::from_str(payload)
        .map_err(|error| format!("Invalid task completion JSON: {error}"))?;
    let object = record
        .as_object()
        .ok_or_else(|| "Task completion must be a JSON object".to_string())?;
    let task_id = object
        .get("taskId")
        .and_then(JsonValue::as_str)
        .unwrap_or_default();
    if task_id.trim().is_empty() {
        return Err("Task completion needs a taskId".to_string());
    }
    Ok(record)
}

pub(crate) fn list_active_catalog() -> String {
    serialize_json(TASK_SERVICE.list_active_catalog())
}

pub(crate) fn reset() -> String {
    serialize_json(TASK_SERVICE.reset())
}

pub(crate) fn get_catalog_entry(entry_id: String) -> String {
    serialize_json(TASK_SERVICE.get_catalog_entry(entry_id))
}

pub(crate) fn upsert_catalog_entry(entry_id: String, json_data: String) -> String {
    serialize_json(TASK_SERVICE.upsert_catalog_entry(entry_id, json_data))
}

pub(crate) fn delete_catalog_entry(entry_id: String) -> String {
    serialize_ok(TASK_SERVICE.delete_catalog_entry(entry_id))
}

pub(crate) fn bind_ownership(entry_id: String, json_data: String) -> String {
    serialize_json(TASK_SERVICE.bind_ownership(entry_id, json_data))
}

pub(crate) fn release_ownership(entry_id: String) -> String {
    serialize_json(TASK_SERVICE.release_ownership(entry_id))
}

pub(crate) fn accept_task(entry_id: String, json_data: String) -> String {
    serialize_json(TASK_SERVICE.accept_task(entry_id, json_data))
}

pub(crate) fn reward_context(entry_id: String) -> String {
    serialize_json(TASK_SERVICE.get_reward_context(entry_id))
}

pub(crate) fn set_status(entry_id: String, status: String) -> String {
    serialize_json(TASK_SERVICE.set_status(entry_id, status))
}

pub(crate) fn get_status(entry_id: String) -> String {
    serialize_json(TASK_SERVICE.get_status(entry_id))
}

pub(crate) fn clear_status(entry_id: String) -> String {
    serialize_json(TASK_SERVICE.clear_status(entry_id))
}

pub(crate) fn assign_group(entry_id: String, json_data: String) -> String {
    serialize_json(TASK_SERVICE.assign_group(entry_id, json_data))
}

pub(crate) fn accept_group(entry_id: String, json_data: String) -> String {
    serialize_json(TASK_SERVICE.accept_group(entry_id, json_data))
}

pub(crate) fn decline_group(entry_id: String, json_data: String) -> String {
    serialize_json(TASK_SERVICE.decline_group(entry_id, json_data))
}

pub(crate) fn increment_defuse_count(entry_id: String) -> String {
    serialize_json(TASK_SERVICE.increment_defuse_count(entry_id))
}

pub(crate) fn get_defuse_count(entry_id: String) -> String {
    serialize_json(TASK_SERVICE.get_defuse_count(entry_id))
}

pub(crate) fn clear_task(entry_id: String) -> String {
    serialize_json(TASK_SERVICE.clear_task(entry_id))
}

fn serialize_json<T: Serialize>(result: Result<T, String>) -> String {
    match result {
        Ok(value) => serde_json::to_string(&value)
            .unwrap_or_else(|error| format!("Error: Failed to serialize task state: {error}")),
        Err(error) => format!("Error: {error}"),
    }
}

fn serialize_ok(result: Result<(), String>) -> String {
    match result {
        Ok(()) => "true".to_string(),
        Err(error) => format!("Error: {error}"),
    }
}

#[cfg(test)]
mod completion_tests {
    use super::parse_completion;

    #[test]
    fn accepts_a_completion_object() {
        let record = parse_completion(r#"{"taskId":"attack_1","outcome":"failed"}"#).unwrap();
        assert_eq!(record["outcome"], "failed");
    }

    #[test]
    fn rejects_bad_payloads() {
        assert!(parse_completion("not json").is_err());
        assert!(parse_completion("[1,2]").is_err());
        assert!(parse_completion(r#"{"taskId":"  "}"#).is_err());
    }
}
