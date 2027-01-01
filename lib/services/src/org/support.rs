//! Helpers shared by the organization service modules.

use super::*;

pub(super) fn can_manage_treasury(
    org: &HotOrgRecord,
    requester_uid: &str,
    requester_is_default_org_ceo: bool,
) -> bool {
    org.owner == requester_uid
        || ((org.id.eq_ignore_ascii_case("default") || org.owner.eq_ignore_ascii_case("server"))
            && requester_is_default_org_ceo)
}

pub(super) fn resolve_member_uids(org: &HotOrgRecord, requester_uid: Option<&str>) -> Vec<String> {
    let mut member_uids = org.members.keys().cloned().collect::<Vec<_>>();
    // The owner is not a member, but still receives org syncs/payroll.
    if !org.owner.trim().is_empty()
        && !org.owner.eq_ignore_ascii_case("server")
        && !member_uids
            .iter()
            .any(|member_uid| member_uid == &org.owner)
    {
        member_uids.push(org.owner.clone());
    }
    if let Some(uid) = requester_uid
        && !uid.is_empty()
        && !member_uids.iter().any(|member_uid| member_uid == uid)
    {
        member_uids.push(uid.to_string());
    }
    member_uids
}

pub(super) fn build_org_patch(
    org: &HotOrgRecord,
    fields: &[&str],
) -> Result<HashMap<String, Value>, String> {
    let mut patch = HashMap::new();
    for field in fields {
        patch.insert((*field).to_string(), current_org_field_value(org, field)?);
    }
    Ok(patch)
}

pub(super) fn current_org_field_value(org: &HotOrgRecord, field: &str) -> Result<Value, String> {
    match field {
        "id" => Ok(json!(org.id)),
        "owner" => Ok(json!(org.owner)),
        "name" => Ok(json!(org.name)),
        "funds" => Ok(json!(org.funds)),
        "reputation" => Ok(json!(org.reputation)),
        "standings" => Ok(json!(org.standings)),
        "headquarters" => Ok(json!(org.headquarters)),
        "credit_lines" => serde_json::to_value(&org.credit_lines)
            .map_err(|error| format!("Failed to serialize org credit lines: {}", error)),
        "assets" => serde_json::to_value(&org.assets)
            .map_err(|error| format!("Failed to serialize org assets: {}", error)),
        "fleet" => serde_json::to_value(&org.fleet)
            .map_err(|error| format!("Failed to serialize org fleet: {}", error)),
        "members" => serde_json::to_value(&org.members)
            .map_err(|error| format!("Failed to serialize org members: {}", error)),
        "pending_invites" => serde_json::to_value(&org.pending_invites)
            .map_err(|error| format!("Failed to serialize org invites: {}", error)),
        _ => Err(format!("Unknown field: {}", field)),
    }
}

pub(super) fn format_currency(amount: f64) -> String {
    let total_cents = (amount.max(0.0) * 100.0).round() as i64;
    let digits = (total_cents / 100).to_string();
    let cents = total_cents % 100;
    let mut formatted = String::new();

    for (index, character) in digits.chars().rev().enumerate() {
        if index > 0 && index % 3 == 0 {
            formatted.push(',');
        }
        formatted.push(character);
    }

    let whole: String = formatted.chars().rev().collect();
    if cents == 0 {
        whole
    } else {
        format!("{}.{:02}", whole, cents)
    }
}

pub(super) fn round_currency(amount: f64) -> f64 {
    (amount.max(0.0) * 100.0).round() / 100.0
}
