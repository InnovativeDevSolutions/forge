//! Shared transport helpers for oversized extension requests and responses.
//!
//! This module provides a routed invoke path that accepts JSON-encoded string
//! arguments, supports request staging for large payloads, and stores oversized
//! responses in memory for chunked retrieval by SQF.
//!
//! `invoke_async` / `invoke_stored_async` run the same routed command on the
//! runtime instead of the game thread. They return `OK` at once; when the
//! command finishes the extension calls back into SQF
//! (`forge_server_extension_fnc_onAsync`) with `[ticket, result]`, where
//! `result` is what `invoke` would have returned (a chunk envelope when the
//! response is large). Commands that talk to forge-webapi (phone, cold
//! org/actor/bank reads) otherwise hold the whole server for the length of
//! the HTTP request.

use arma_rs::{CallContext, Context, Group};
use serde::Serialize;
use std::collections::HashMap;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{LazyLock, Mutex as StdMutex};

mod routes;

use routes::route_command;

const CHUNK_PREFIX: &str = "FORGE_TRANSPORT_CHUNK:";
const RESPONSE_CHUNK_SIZE: usize = 12_000;

/// Callback name and SQF function async results are delivered to. The name
/// is not `icom`, so `forge_server_main`'s `ExtensionCallback` handler calls
/// the function with the parsed JSON array as its arguments.
const ASYNC_CALLBACK_NAME: &str = "forge_server";
const ASYNC_CALLBACK_FUNCTION: &str = "forge_server_extension_fnc_onAsync";

static REQUEST_STORE: LazyLock<StdMutex<HashMap<String, String>>> =
    LazyLock::new(|| StdMutex::new(HashMap::new()));
static RESPONSE_STORE: LazyLock<StdMutex<HashMap<String, Vec<String>>>> =
    LazyLock::new(|| StdMutex::new(HashMap::new()));
static TRANSFER_SEQUENCE: AtomicU64 = AtomicU64::new(1);

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct ChunkEnvelope {
    transfer_id: String,
    chunk_count: usize,
    total_size: usize,
}

pub fn group() -> Group {
    Group::new()
        .command("invoke", invoke)
        .command("invoke_stored", invoke_stored)
        .command("invoke_async", invoke_async)
        .command("invoke_stored_async", invoke_stored_async)
        .group(
            "request",
            Group::new()
                .command("append", append_request_chunk)
                .command("clear", clear_request_chunks),
        )
        .group(
            "response",
            Group::new()
                .command("get", get_response_chunk)
                .command("clear", clear_response_chunks),
        )
}

fn append_request_chunk(transfer_id: String, chunk: String) -> String {
    let mut store = REQUEST_STORE.lock().unwrap();
    store.entry(transfer_id).or_default().push_str(&chunk);
    "OK".to_string()
}

fn clear_request_chunks(transfer_id: String) -> String {
    REQUEST_STORE.lock().unwrap().remove(&transfer_id);
    "OK".to_string()
}

fn get_response_chunk(transfer_id: String, index: String) -> String {
    let chunk_index = match index.parse::<usize>() {
        Ok(value) => value,
        Err(error) => return format!("Error: Invalid response chunk index: {error}"),
    };

    let store = RESPONSE_STORE.lock().unwrap();
    let Some(chunks) = store.get(&transfer_id) else {
        return format!("Error: Response transfer '{transfer_id}' was not found");
    };

    chunks.get(chunk_index).cloned().unwrap_or_else(|| {
        format!(
            "Error: Response chunk {} was not found for '{}'",
            chunk_index, transfer_id
        )
    })
}

fn clear_response_chunks(transfer_id: String) -> String {
    RESPONSE_STORE.lock().unwrap().remove(&transfer_id);
    "OK".to_string()
}

fn invoke(call_context: CallContext, function_name: String, arguments_json: String) -> String {
    invoke_internal(call_context, function_name, arguments_json)
}

fn invoke_stored(call_context: CallContext, function_name: String, transfer_id: String) -> String {
    let Some(arguments_json) = REQUEST_STORE.lock().unwrap().remove(&transfer_id) else {
        return format!("Error: Request transfer '{transfer_id}' was not found");
    };

    invoke_internal(call_context, function_name, arguments_json)
}

/// `transport:invoke_async [ticket, function, argumentsJson]`.
fn invoke_async(
    ctx: Context,
    call_context: CallContext,
    ticket: String,
    function_name: String,
    arguments_json: String,
) -> String {
    spawn_invoke(ctx, call_context, ticket, function_name, arguments_json)
}

/// `transport:invoke_stored_async [ticket, function, transferId]` — like
/// `invoke_async`, with arguments staged through `transport:request:append`.
fn invoke_stored_async(
    ctx: Context,
    call_context: CallContext,
    ticket: String,
    function_name: String,
    transfer_id: String,
) -> String {
    if ticket.trim().is_empty() {
        return "Error: async invoke needs a ticket".to_string();
    }
    let Some(arguments_json) = REQUEST_STORE.lock().unwrap().remove(&transfer_id) else {
        return format!("Error: Request transfer '{transfer_id}' was not found");
    };

    spawn_invoke(ctx, call_context, ticket, function_name, arguments_json)
}

/// Queue the routed command on the runtime and return `OK`, or `Error: ...`
/// when the call is invalid (no callback is sent then).
fn spawn_invoke(
    ctx: Context,
    call_context: CallContext,
    ticket: String,
    function_name: String,
    arguments_json: String,
) -> String {
    let ticket = ticket.trim().to_string();
    if ticket.is_empty() {
        return "Error: async invoke needs a ticket".to_string();
    }

    crate::RUNTIME.spawn_blocking(move || {
        let result = invoke_internal(call_context, function_name.clone(), arguments_json);
        let payload = serde_json::json!([ticket, result]);
        if let Err(error) = ctx.callback_data(
            ASYNC_CALLBACK_NAME,
            ASYNC_CALLBACK_FUNCTION,
            payload.to_string(),
        ) {
            crate::log::log(
                "transport",
                "ERROR",
                &format!(
                    "Could not deliver the {function_name} result for ticket {ticket}: {error}"
                ),
            );
        }
    });

    "OK".to_string()
}

fn invoke_internal(
    call_context: CallContext,
    function_name: String,
    arguments_json: String,
) -> String {
    let arguments: Vec<String> = match parse_transport_arguments(&arguments_json) {
        Ok(value) => value,
        Err(error) => return format!("Error: Invalid transport arguments JSON: {error}"),
    };

    let result = match route_command(call_context, &function_name, arguments) {
        Ok(value) => value,
        Err(error) => format!("Error: {error}"),
    };

    chunk_response_if_needed(result)
}

fn parse_transport_arguments(arguments_json: &str) -> Result<Vec<String>, String> {
    let value: serde_json::Value =
        serde_json::from_str(arguments_json).map_err(|error| error.to_string())?;
    parse_transport_argument_value(value)
}

fn parse_transport_argument_value(value: serde_json::Value) -> Result<Vec<String>, String> {
    match value {
        serde_json::Value::Array(values) => Ok(values
            .into_iter()
            .map(|entry| match entry {
                serde_json::Value::String(string_value) => string_value,
                other => other.to_string(),
            })
            .collect()),
        serde_json::Value::String(value) => {
            let trimmed = value.trim();
            if (trimmed.starts_with('[') || trimmed.starts_with('{') || trimmed.eq("null"))
                && let Ok(nested_value) = serde_json::from_str::<serde_json::Value>(trimmed)
            {
                return parse_transport_argument_value(nested_value);
            }

            Ok(vec![value])
        }
        serde_json::Value::Null => Ok(Vec::new()),
        other => Err(format!("expected string or array but received {}", other)),
    }
}

fn chunk_response_if_needed(result: String) -> String {
    if result.len() <= RESPONSE_CHUNK_SIZE {
        return result;
    }

    let transfer_id = next_transfer_id("rsp");
    let chunks = split_string_chunks(&result, RESPONSE_CHUNK_SIZE);
    let envelope = ChunkEnvelope {
        transfer_id: transfer_id.clone(),
        chunk_count: chunks.len(),
        total_size: result.len(),
    };

    RESPONSE_STORE.lock().unwrap().insert(transfer_id, chunks);

    format!(
        "{CHUNK_PREFIX}{}",
        serde_json::to_string(&envelope)
            .unwrap_or_else(|error| format!("{{\"error\":\"{error}\"}}"))
    )
}

fn next_transfer_id(prefix: &str) -> String {
    let sequence = TRANSFER_SEQUENCE.fetch_add(1, Ordering::Relaxed);
    format!("{prefix}_{sequence}")
}

fn split_string_chunks(input: &str, max_bytes: usize) -> Vec<String> {
    if input.is_empty() {
        return vec![String::new()];
    }

    let mut chunks = Vec::new();
    let mut chunk_start = 0usize;
    let mut chunk_len = 0usize;

    for (index, character) in input.char_indices() {
        let char_len = character.len_utf8();
        if chunk_len > 0 && chunk_len + char_len > max_bytes {
            chunks.push(input[chunk_start..index].to_string());
            chunk_start = index;
            chunk_len = 0;
        }

        chunk_len += char_len;
    }

    chunks.push(input[chunk_start..].to_string());
    chunks
}

#[cfg(test)]
mod tests {
    use super::*;
    use arma_rs::Extension;
    use std::time::Duration;

    fn extension() -> arma_rs::testing::Extension {
        Extension::build()
            .group("transport", group())
            .finish()
            .testing()
    }

    #[test]
    fn async_invoke_needs_a_ticket() {
        let (result, _) = extension().call(
            "transport:invoke_async",
            Some(vec![
                "\"\"".to_string(),
                "\"phone:init\"".to_string(),
                "\"[]\"".to_string(),
            ]),
        );
        assert!(result.starts_with("Error:"), "{result}");
    }

    #[test]
    fn async_invoke_returns_ok_then_calls_back_with_the_result() {
        let ext = extension();
        let (result, _) = ext.call(
            "transport:invoke_async",
            Some(vec![
                "\"t1\"".to_string(),
                "\"nope:missing\"".to_string(),
                "\"[]\"".to_string(),
            ]),
        );
        assert_eq!(result, "OK");

        let delivered = ext.callback_handler(
            |name, func, data| {
                assert_eq!(name, ASYNC_CALLBACK_NAME);
                assert_eq!(func, ASYNC_CALLBACK_FUNCTION);
                let Some(arma_rs::Value::String(data)) = data else {
                    return arma_rs::testing::Result::Err("no data".to_string());
                };
                arma_rs::testing::Result::Ok(data)
            },
            Duration::from_secs(5),
        );
        let arma_rs::testing::Result::Ok(data) = delivered else {
            panic!("no async callback arrived");
        };
        let payload: serde_json::Value = serde_json::from_str(&data).unwrap();
        assert_eq!(payload[0], "t1");
        assert!(
            payload[1]
                .as_str()
                .unwrap()
                .starts_with("Error: Unsupported transport route"),
            "{payload}"
        );
    }

    #[test]
    fn stored_async_invoke_reports_a_missing_transfer() {
        let (result, _) = extension().call(
            "transport:invoke_stored_async",
            Some(vec![
                "\"t2\"".to_string(),
                "\"phone:init\"".to_string(),
                "\"req_missing\"".to_string(),
            ]),
        );
        assert!(result.contains("was not found"), "{result}");
    }
}
