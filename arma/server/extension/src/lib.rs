//! Entry point and runtime bootstrap for the Forge Arma server extension.
//!
//! Initializes a global async runtime and registers all command groups.
//! All persistence goes through the forge-webapi (`api`).
//!
#![allow(future_incompatible)] // Future-incompatible lint is triggered by arma_rs

use arma_rs::{Context, Extension, Group, arma};
use std::collections::HashMap;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::{Arc, LazyLock, Mutex};
use std::time::{Duration, Instant};
use tokio::runtime::{Builder, Runtime};
use tokio::sync::RwLock as TokioRwLock;

pub mod actor;
pub mod api;
pub mod bank;
pub mod config;
pub mod dispatch;
pub mod garage;
pub mod helpers;
pub mod icom;
pub mod locker;
mod log;
pub mod org;
pub mod phone;
mod preload;
pub mod storage;
pub mod store;
pub mod task;
pub mod terrain;
pub mod transport;
pub mod v_garage;
pub mod v_locker;

/// Global Arma `Context` captured at initialization and made available to
/// commands that need engine interop. Stored inside an async `RwLock` to
/// allow mutation by the startup task and later reads.
static CONTEXT: LazyLock<TokioRwLock<Option<Context>>> = LazyLock::new(|| TokioRwLock::new(None));
/// Global multi-threaded Tokio runtime used to execute async operations from
/// command handlers and startup tasks.
pub(crate) static RUNTIME: LazyLock<Runtime> = LazyLock::new(|| {
    Builder::new_multi_thread()
        .enable_all()
        .build()
        .expect("Failed to create tokio runtime")
});

/// Number of queued or running persistence tasks, so a shutdown can wait for
/// them (see `persistence:flush`).
static PENDING_PERSISTENCE: AtomicUsize = AtomicUsize::new(0);

/// One lock per saved record (module and key), see `enqueue_save`.
static SAVE_LOCKS: LazyLock<Mutex<HashMap<(&'static str, String), Arc<Mutex<()>>>>> =
    LazyLock::new(|| Mutex::new(HashMap::new()));

/// Upper bound for `persistence:flush` so a stuck database never hangs the server.
const MAX_FLUSH_TIMEOUT_MS: u64 = 30_000;
const DEFAULT_FLUSH_TIMEOUT_MS: u64 = 10_000;

/// Decrements the pending counter when a persistence task ends, even if it panics.
struct PendingGuard;

impl Drop for PendingGuard {
    fn drop(&mut self) {
        PENDING_PERSISTENCE.fetch_sub(1, Ordering::SeqCst);
    }
}

pub(crate) fn enqueue_persistence_task<F>(module: &'static str, job: F)
where
    F: FnOnce() -> Result<(), String> + Send + 'static,
{
    PENDING_PERSISTENCE.fetch_add(1, Ordering::SeqCst);
    RUNTIME.spawn_blocking(move || {
        let _guard = PendingGuard;
        if let Err(error) = job() {
            crate::log::log(
                module,
                "ERROR",
                &format!("Async persistence failed: {}", error),
            );
        }
    });
}

/// Queues a save of one record. Saves of the same record run one at a time,
/// and each reads the record when its turn comes, so an older copy is never
/// written over a newer one.
pub(crate) fn enqueue_save<F>(module: &'static str, key: &str, job: F)
where
    F: FnOnce() -> Result<(), String> + Send + 'static,
{
    let lock = SAVE_LOCKS
        .lock()
        .unwrap_or_else(|poisoned| poisoned.into_inner())
        .entry((module, key.to_string()))
        .or_default()
        .clone();
    enqueue_persistence_task(module, move || {
        let _saving = lock.lock().unwrap_or_else(|poisoned| poisoned.into_inner());
        job()
    });
}

/// Number of persistence tasks that have not finished yet.
fn pending_persistence() -> String {
    PENDING_PERSISTENCE.load(Ordering::SeqCst).to_string()
}

/// Blocks until every queued persistence task has finished or the timeout
/// (milliseconds, default 10 s, max 30 s) runs out. Returns `OK`, or
/// `Error: ...` with the number of writes still pending.
fn flush_persistence(timeout_ms: String) -> String {
    let timeout_ms = timeout_ms
        .trim()
        .parse::<u64>()
        .unwrap_or(DEFAULT_FLUSH_TIMEOUT_MS)
        .min(MAX_FLUSH_TIMEOUT_MS);
    wait_for_pending(Duration::from_millis(timeout_ms))
}

/// Forgets every loaded record (players, organizations, garages, lockers) so
/// they are read again, once every queued write has finished. A game that also
/// hosts calls this when a mission starts: memory lasts until Arma closes, and
/// the saved data may have changed since. Keeps everything and returns
/// `Error: ...` when the writes do not finish in time.
fn reset_persistence(timeout_ms: String) -> String {
    let flushed = flush_persistence(timeout_ms);
    if flushed != "OK" {
        return flushed;
    }

    let cleared = actor::hot_service()
        .clear()
        .and_then(|()| bank::hot_service().clear())
        .and_then(|()| garage::hot_service().clear())
        .and_then(|()| locker::hot_service().clear())
        .and_then(|()| org::hot_service().clear())
        .and_then(|()| v_garage::hot_service().clear())
        .and_then(|()| v_locker::hot_service().clear());
    match cleared {
        Ok(()) => "OK".to_string(),
        Err(error) => format!("Error: {error}"),
    }
}

fn wait_for_pending(timeout: Duration) -> String {
    let deadline = Instant::now() + timeout;
    loop {
        let pending = PENDING_PERSISTENCE.load(Ordering::SeqCst);
        if pending == 0 {
            return "OK".to_string();
        }
        if Instant::now() >= deadline {
            crate::log::log(
                "persistence",
                "WARNING",
                &format!("Flush timed out with {pending} write(s) still pending."),
            );
            return format!("Error: flush timed out with {pending} write(s) still pending");
        }
        std::thread::sleep(Duration::from_millis(25));
    }
}

#[arma]
/// Initializes the extension: loads the config (so a bad config.toml is
/// logged at startup) and registers commands/groups.
fn init() -> Extension {
    config::load();
    Extension::build()
        .command("version", get_version)
        .command("status", get_status)
        .command("preload", preload::preload)
        .group(
            "persistence",
            Group::new()
                .command("pending", pending_persistence)
                .command("flush", flush_persistence)
                .command("reset", reset_persistence),
        )
        .group("api", api::group())
        .group("actor", actor::group())
        .group("bank", bank::group())
        .group("dispatch", dispatch::group())
        .group("garage", garage::group())
        .group("icom", icom::group())
        .group("locker", locker::group())
        .group("org", org::group())
        .group("phone", phone::group())
        .group("store", store::group())
        .group("task", task::group())
        .group("terrain", terrain::group())
        .group("transport", transport::group())
        .group(
            "owned",
            Group::new()
                .group("garage", v_garage::group())
                .group("locker", v_locker::group()),
        )
        .finish()
}

/// Returns the forge-webapi status: `connected (database: …)` or
/// `unavailable: <reason>`. The API is the only persistence backend,
/// so this is the persistence status. Intended for SQF polling before
/// issuing operations that require persistence.
fn get_status() -> String {
    crate::api::status()
}

/// Returns the extension version string for diagnostics and tooling.
pub fn get_version() -> String {
    format!("forge-server v{}", env!("CARGO_PKG_VERSION"))
}

#[cfg(test)]
mod tests {
    use super::{
        enqueue_persistence_task, enqueue_save, pending_persistence, reset_persistence,
        wait_for_pending,
    };
    use std::sync::{Arc, Mutex};
    use std::time::Duration;

    // One test so the shared pending counter is not touched by others in parallel.
    #[test]
    fn flush_waits_for_pending_writes_and_times_out() {
        enqueue_persistence_task("test", || {
            std::thread::sleep(Duration::from_millis(100));
            Ok(())
        });
        assert_eq!(pending_persistence(), "1");
        assert_eq!(wait_for_pending(Duration::from_secs(5)), "OK");
        assert_eq!(pending_persistence(), "0");

        enqueue_persistence_task("test", || {
            std::thread::sleep(Duration::from_millis(400));
            Ok(())
        });
        assert!(wait_for_pending(Duration::from_millis(20)).starts_with("Error:"));
        assert_eq!(wait_for_pending(Duration::from_secs(5)), "OK");

        // Saves of one record never overlap, however slow the first is, so
        // the last write always holds the newest value.
        let memory = Arc::new(Mutex::new(0));
        let stored = Arc::new(Mutex::new(0));
        for value in 1..=5u64 {
            *memory.lock().unwrap() = value;
            let (memory, stored) = (memory.clone(), stored.clone());
            enqueue_save("test", "record", move || {
                let snapshot = *memory.lock().unwrap();
                std::thread::sleep(Duration::from_millis(60 - value * 10));
                *stored.lock().unwrap() = snapshot;
                Ok(())
            });
            std::thread::sleep(Duration::from_millis(5));
        }
        assert_eq!(wait_for_pending(Duration::from_secs(5)), "OK");
        assert_eq!(*stored.lock().unwrap(), 5);

        // A reset waits for the queued writes, and keeps the records when
        // they do not finish in time.
        let uid = "76561190000000001";
        let bank = format!(
            r#"{{"uid":"{uid}","name":"Test","bank":5.0,"cash":0.0,"earnings":0.0,"pin":1234,"transactions":[]}}"#
        );
        let banks = crate::bank::hot_service();
        banks.override_bank(uid.to_string(), bank).unwrap();
        enqueue_persistence_task("test", || {
            std::thread::sleep(Duration::from_millis(200));
            Ok(())
        });
        assert!(reset_persistence("10".to_string()).starts_with("Error:"));
        assert!(banks.is_cached(uid).unwrap());
        assert_eq!(reset_persistence("5000".to_string()), "OK");
        assert_eq!(pending_persistence(), "0");
        assert!(!banks.is_cached(uid).unwrap());
    }
}
