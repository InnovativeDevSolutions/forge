//! Store checkout command for the Arma 3 server extension.
//!
//! Checkout runs here on purpose, not through the API's
//! `POST /store/checkout`. It is one transaction over the server's live
//! in-memory bank/org/locker/vlocker/vgarage copies, which are what players
//! see in game. The API checkout charges and grants against the stored
//! records instead, so using it would bypass (and then be overwritten by) the
//! live copies. Durability still goes through the API: each domain saves its
//! hot state to forge-webapi on autosave, disconnect and mission end.

use arma_rs::Group;
use forge_models::{StoreCheckoutContext, StoreCheckoutResult};
use forge_services::StoreService;

pub fn group() -> Group {
    Group::new().command("checkout", checkout)
}

fn serialize_result(result: &StoreCheckoutResult) -> String {
    match serde_json::to_string(result) {
        Ok(json) => json,
        Err(error) => format!(
            "Error: Failed to serialize store checkout result: {}",
            error
        ),
    }
}

pub fn checkout(json_data: String) -> String {
    let context: StoreCheckoutContext = match serde_json::from_str(&json_data) {
        Ok(data) => data,
        Err(error) => return format!("Error: Invalid store checkout JSON: {}", error),
    };

    let service = StoreService::new(
        crate::bank::hot_service(),
        crate::org::hot_service(),
        crate::locker::hot_service(),
        crate::v_locker::hot_service(),
        crate::v_garage::hot_service(),
    );

    match service.checkout(context) {
        Ok(result) => serialize_result(&result),
        Err(error) => format!("Error: {}", error),
    }
}
