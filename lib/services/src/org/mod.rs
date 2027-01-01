//! Organization service layer providing business logic for organization management operations.
//!
//! Implements the service layer of the organization management system, handling business logic,
//! validation, and orchestration.
//!
//! The service is split by topic:
//!
//! - [`records`]: stored organizations, members, assets and fleet ([`OrgService`])
//! - [`state`]: the in-memory hot state ([`OrgHotStateService`])
//! - [`membership`]: registering, invites, leaving and disbanding
//! - [`treasury`]: credit lines, repayments and checkouts
//! - [`headquarters`]: offices, their rooms and the taken floors
//! - [`assets`]: equipment and fleet grants
//! - [`support`]: shared helpers
//!
//! For full documentation, architecture, and examples, see the [crate README](../README.md).

use forge_models::{
    CreditLineSummary, DEFAULT_CREDIT_LINE_INTEREST_RATE, HotOrgRecord, MemberSummary, Org,
    OrgAssetEntry, OrgAssetGrantSeed, OrgCheckoutContext, OrgCreditLineContext,
    OrgCreditLineRepaymentContext, OrgCreditLineRepaymentResult, OrgDisbandMemberResult,
    OrgDisbandResult, OrgEnsureMemberContext, OrgFleetEntry, OrgFleetGrantSeed, OrgGrantContext,
    OrgHeadquarters, OrgHeadquartersBuyContext, OrgHeadquartersOffices, OrgHeadquartersSellContext,
    OrgInviteContext, OrgInviteDecisionContext, OrgInviteDecisionResult, OrgInviteRecord,
    OrgInviteResult, OrgLeaveContext, OrgLeaveResult, OrgMutationResult, OrgOffice,
    OrgRegisterContext, OrgRegisterResult,
};
use forge_repositories::{OrgHotRepository, OrgRepository};
use serde_json::{Value, json};
use std::collections::{HashMap, HashSet};
use std::sync::Mutex;

/// Service layer implementation for organization business logic and operations.
///
/// Orchestrates organization management operations, handling business logic, validation,
/// and data transformation. See [crate README](../README.md) for details.
///
/// # Thread Safety
/// Thread-safe when used with a thread-safe repository.
pub struct OrgService<R: OrgRepository> {
    /// The repository instance used for all data persistence operations.
    ///
    /// This repository handles the actual storage and retrieval of organization
    /// and member data, abstracting away the specific database implementation details.
    repository: R,
}

pub struct OrgHotStateService<R: OrgRepository, H: OrgHotRepository> {
    service: OrgService<R>,
    repository: H,
    offices: Mutex<headquarters::OfficeList>,
}

mod assets;
mod headquarters;
mod membership;
mod records;
mod state;
mod support;
mod treasury;

#[cfg(test)]
mod tests;

use support::*;
