//! Background loading of a player's persisted state into hot state.
//!
//! The hot-state `init` commands (`bank:hot:init`, `actor:hot:init`, ...)
//! read from forge-webapi on a cache miss, and `callExtension` blocks the
//! Arma server until they return. A slow API therefore froze the whole
//! server for up to the HTTP timeout while a player joined.
//!
//! `preload [module, uid]` returns `OK` at once and does that read on the
//! runtime instead. When it finishes it calls back into SQF
//! (`forge_server_extension_fnc_onPreload`) with
//! `[module, uid, success, error]`; SQF then runs the store's normal `init`,
//! which now finds the data in hot state and does not touch the API.

use arma_rs::Context;
use serde_json::json;

use crate::{RUNTIME, log};

/// Callback name and SQF function the result is delivered to. The name is
/// not `icom`, so `forge_server_main`'s `ExtensionCallback` handler calls the
/// function with the parsed JSON array as its arguments.
const CALLBACK_NAME: &str = "forge_server";
const CALLBACK_FUNCTION: &str = "forge_server_extension_fnc_onPreload";

/// Modules `preload` accepts; each maps to one hot-state service.
const MODULES: &[&str] = &[
    "actor",
    "bank",
    "garage",
    "vgarage",
    "locker",
    "vlocker",
    "org",
    "headquarters",
];

/// `preload [module, uid]` — queue a background load and return `OK`, or
/// `Error: ...` if the arguments are invalid (no callback is sent then).
pub(crate) fn preload(ctx: Context, module: String, uid: String) -> String {
    let uid = uid.trim().to_string();
    if uid.is_empty() {
        return "Error: preload needs a player UID".to_string();
    }
    if !MODULES.contains(&module.as_str()) {
        return format!(
            "Error: unknown preload module '{module}' (expected one of: {})",
            MODULES.join(", ")
        );
    }

    RUNTIME.spawn_blocking(move || {
        let result = load(&module, &uid);
        if let Err(error) = &result {
            log::log(
                "preload",
                "ERROR",
                &format!("Loading {module} for {uid} failed: {error}"),
            );
        }
        let payload = json!([
            module,
            uid,
            result.is_ok(),
            result.err().unwrap_or_default()
        ]);
        if let Err(error) = ctx.callback_data(CALLBACK_NAME, CALLBACK_FUNCTION, payload.to_string())
        {
            log::log(
                "preload",
                "ERROR",
                &format!("Could not deliver the {module} preload result for {uid}: {error}"),
            );
        }
    });

    "OK".to_string()
}

/// Warm the module's hot state for `uid`, reading from forge-webapi on a miss.
fn load(module: &str, uid: &str) -> Result<(), String> {
    match module {
        // A new player has no actor, bank account, virtual garage or
        // arsenal yet. The SQF stores create those (and seed starting
        // unlocks), so these only load what exists; a missing record is not
        // a failure. Garages and lockers are created on load as before.
        "actor" => crate::actor::hot_service()
            .preload_actor(uid.to_string())
            .map(drop),
        "bank" => crate::bank::hot_service()
            .preload_bank(uid.to_string())
            .map(drop),
        "garage" => crate::garage::hot_service()
            .init_garage(uid.to_string())
            .map(drop),
        "vgarage" => crate::v_garage::hot_service().preload_garage(uid).map(drop),
        "locker" => crate::locker::hot_service()
            .init_locker(uid.to_string())
            .map(drop),
        "vlocker" => crate::v_locker::hot_service().preload_locker(uid).map(drop),
        "org" => load_org(uid),
        // The taken floors of every organization, not one player's data.
        "headquarters" => crate::org::hot_service().load_headquarters(),
        _ => Err(format!("unknown preload module '{module}'")),
    }
}

/// The SQF org store's `init` reads the player's actor for their org id,
/// loads that org, and falls back to the `default` org if it is missing.
/// Warm all three so that `init` runs from hot state.
fn load_org(uid: &str) -> Result<(), String> {
    let actors = crate::actor::hot_service();
    let org_id = if actors.preload_actor(uid.to_string())? {
        actors
            .init_actor(uid.to_string())?
            .organization
            .trim()
            .to_string()
    } else {
        // New player: the actor store creates them in the default org.
        String::new()
    };
    let orgs = crate::org::hot_service();

    // A missing org is normal (the store falls back to `default`); log it
    // and still warm the default org.
    if !org_id.is_empty()
        && org_id != "default"
        && let Err(error) = orgs.init_org(org_id.clone())
    {
        log::log(
            "preload",
            "WARN",
            &format!("Org '{org_id}' for {uid} did not load: {error}"),
        );
    }

    orgs.init_org("default".to_string()).map(drop)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rejects_unknown_module() {
        assert!(load("tablet", "76561198000000000").is_err());
    }
}
