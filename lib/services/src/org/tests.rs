use super::*;
use forge_repositories::InMemoryOrgHotRepository;

#[test]
fn format_currency_shows_cents_only_when_present() {
    assert_eq!(format_currency(0.5), "0.50");
    assert_eq!(format_currency(110.0), "110");
    assert_eq!(format_currency(1234567.8), "1,234,567.80");
}

#[derive(Clone, Default)]
struct TestOrgRepository {
    /// When set, the org's funds change here while it is being written.
    changes_during_save: Option<InMemoryOrgHotRepository>,
}

impl OrgRepository for TestOrgRepository {
    fn create(&self, org: &Org) -> Result<(), String> {
        if let Some(memory) = &self.changes_during_save {
            let mut changed = memory.get(org.id())?.unwrap();
            changed.funds = 555.0;
            memory.save(&changed)?;
        }
        Ok(())
    }

    fn get_by_id(&self, _id: &str) -> Result<Option<Org>, String> {
        Ok(None)
    }

    fn update(&self, _org: &Org) -> Result<(), String> {
        Ok(())
    }

    fn delete(&self, _id: &str) -> Result<(), String> {
        Ok(())
    }

    fn exists(&self, _id: &str) -> Result<bool, String> {
        Ok(false)
    }

    fn add_member(&self, _org_id: &str, _member_uid: &str) -> Result<(), String> {
        Ok(())
    }

    fn get_members(&self, _org_id: &str) -> Result<Vec<MemberSummary>, String> {
        Ok(Vec::new())
    }

    fn remove_member(&self, _org_id: &str, _member_uid: &str) -> Result<(), String> {
        Ok(())
    }

    fn get_assets(
        &self,
        _org_id: &str,
    ) -> Result<HashMap<String, HashMap<String, OrgAssetEntry>>, String> {
        Ok(HashMap::new())
    }

    fn update_assets(
        &self,
        _org_id: &str,
        _assets: &HashMap<String, HashMap<String, OrgAssetEntry>>,
    ) -> Result<(), String> {
        Ok(())
    }

    fn get_fleet(&self, _org_id: &str) -> Result<HashMap<String, OrgFleetEntry>, String> {
        Ok(HashMap::new())
    }

    fn update_fleet(
        &self,
        _org_id: &str,
        _fleet: &HashMap<String, OrgFleetEntry>,
    ) -> Result<(), String> {
        Ok(())
    }
}

fn test_hot_org() -> HotOrgRecord {
    let mut members = HashMap::new();
    members.insert(
        "member".to_string(),
        MemberSummary {
            uid: "member".to_string(),
            name: "Medic Patient".to_string(),
        },
    );

    HotOrgRecord {
        id: "org".to_string(),
        owner: "owner".to_string(),
        name: "Test Org".to_string(),
        funds: 500.0,
        reputation: 0,
        standings: HashMap::new(),
        credit_lines: HashMap::new(),
        assets: HashMap::new(),
        fleet: HashMap::new(),
        members,
        pending_invites: HashMap::new(),
    }
}

fn test_service(
    hot_repository: InMemoryOrgHotRepository,
) -> OrgHotStateService<TestOrgRepository, InMemoryOrgHotRepository> {
    OrgHotStateService::new(TestOrgRepository::default(), hot_repository)
}

#[test]
fn org_funds_checkout_without_member_debt_only_reduces_funds() {
    let hot_repository = InMemoryOrgHotRepository::new();
    hot_repository.save(&test_hot_org()).unwrap();
    let service = test_service(hot_repository);

    let result = service
        .charge_checkout(OrgCheckoutContext {
            requester_uid: "member".to_string(),
            requester_name: String::new(),
            org_id: "org".to_string(),
            requester_is_default_org_ceo: false,
            allow_member_charge: true,
            record_member_debt: false,
            source: "org_funds".to_string(),
            amount: 125.0,
            commit: true,
        })
        .unwrap();

    assert_eq!(result.org.funds, 375.0);
    assert!(result.org.credit_lines.is_empty());
    assert!(result.patch.contains_key("funds"));
    assert!(!result.patch.contains_key("credit_lines"));
}

#[test]
fn org_funds_checkout_can_record_member_debt() {
    let hot_repository = InMemoryOrgHotRepository::new();
    hot_repository.save(&test_hot_org()).unwrap();
    let service = test_service(hot_repository);

    let result = service
        .charge_checkout(OrgCheckoutContext {
            requester_uid: "member".to_string(),
            requester_name: String::new(),
            org_id: "org".to_string(),
            requester_is_default_org_ceo: false,
            allow_member_charge: true,
            record_member_debt: true,
            source: "org_funds".to_string(),
            amount: 100.0,
            commit: true,
        })
        .unwrap();

    let credit_line = result.org.credit_lines.get("member").unwrap();
    assert_eq!(result.org.funds, 400.0);
    assert_eq!(credit_line.uid, "member");
    assert_eq!(credit_line.name, "Medic Patient");
    assert_eq!(credit_line.outstanding_principal, 100.0);
    assert_eq!(credit_line.amount_due, 100.0);
    assert_eq!(credit_line.available_amount, 0.0);
    assert!(result.patch.contains_key("funds"));
    assert!(result.patch.contains_key("credit_lines"));
}

#[test]
fn register_org_does_not_add_owner_as_member() {
    let service = test_service(InMemoryOrgHotRepository::new());

    let result = service
        .register_org(OrgRegisterContext {
            requester_uid: "76561198000000001".to_string(),
            requester_name: "Olivia Owner".to_string(),
            org_id: "neworg".to_string(),
            org_name: "New Org".to_string(),
            existing_org_id: String::new(),
        })
        .unwrap();

    assert_eq!(result.org.owner, "76561198000000001");
    assert!(result.org.members.is_empty());
}

#[test]
fn ensure_member_does_not_add_the_owner() {
    let hot_repository = InMemoryOrgHotRepository::new();
    hot_repository.save(&test_hot_org()).unwrap();
    let service = test_service(hot_repository);

    let result = service
        .ensure_member(OrgEnsureMemberContext {
            org_id: "org".to_string(),
            member_uid: "owner".to_string(),
            member_name: "Olivia Owner".to_string(),
        })
        .unwrap();

    assert!(!result.members.contains_key("owner"));
    assert!(result.members.contains_key("member"));
}

#[test]
fn disbanding_moves_members_and_the_owner_to_default() {
    let hot_repository = InMemoryOrgHotRepository::new();
    hot_repository.save(&test_hot_org()).unwrap();
    let mut default_org = test_hot_org();
    default_org.id = "default".to_string();
    default_org.owner = "server".to_string();
    default_org.members.clear();
    hot_repository.save(&default_org).unwrap();
    let service = test_service(hot_repository);

    let result = service
        .disband_org(OrgLeaveContext {
            requester_uid: "owner".to_string(),
            requester_name: "Olivia Owner".to_string(),
            org_id: "org".to_string(),
        })
        .unwrap();

    assert_eq!(result.members.len(), 2);
    let default_org = service.get_org("default".to_string()).unwrap();
    assert_eq!(default_org.members["owner"].name, "Olivia Owner");
    assert!(default_org.members.contains_key("member"));
}

// The test repository has no stored orgs, so reading from it would fail.
#[test]
fn an_org_without_members_is_read_from_memory() {
    let hot_repository = InMemoryOrgHotRepository::new();
    let mut org = test_hot_org();
    org.members.clear();
    hot_repository.save(&org).unwrap();

    let loaded = test_service(hot_repository)
        .get_org("org".to_string())
        .unwrap();

    assert_eq!(loaded.funds, 500.0);
    assert!(loaded.members.is_empty());
}

#[test]
fn a_change_made_while_saving_is_kept() {
    let hot_repository = InMemoryOrgHotRepository::new();
    hot_repository.save(&test_hot_org()).unwrap();
    let service = OrgHotStateService::new(
        TestOrgRepository {
            changes_during_save: Some(hot_repository.clone()),
        },
        hot_repository,
    );

    service.save_org("org".to_string()).unwrap();

    assert_eq!(service.get_org("org".to_string()).unwrap().funds, 555.0);
}

#[test]
fn owner_can_hold_a_credit_line_without_being_a_member() {
    let hot_repository = InMemoryOrgHotRepository::new();
    hot_repository.save(&test_hot_org()).unwrap();
    let service = test_service(hot_repository);

    let result = service
        .assign_credit_line(OrgCreditLineContext {
            requester_uid: "owner".to_string(),
            org_id: "org".to_string(),
            requester_is_default_org_ceo: false,
            member_uid: "owner".to_string(),
            member_name: "Olivia Owner".to_string(),
            amount: 100.0,
        })
        .unwrap();

    let credit_line = result.org.credit_lines.get("owner").unwrap();
    assert_eq!(credit_line.name, "Olivia Owner");
    assert!(!result.org.members.contains_key("owner"));
    // The owner still receives org syncs even though they are not a member.
    assert!(result.member_uids.iter().any(|uid| uid == "owner"));
}

#[test]
fn org_funds_checkout_records_owner_debt_under_the_owners_name() {
    let hot_repository = InMemoryOrgHotRepository::new();
    hot_repository.save(&test_hot_org()).unwrap();
    let service = test_service(hot_repository);

    let result = service
        .charge_checkout(OrgCheckoutContext {
            requester_uid: "owner".to_string(),
            requester_name: "Olivia Owner".to_string(),
            org_id: "org".to_string(),
            requester_is_default_org_ceo: false,
            allow_member_charge: true,
            record_member_debt: true,
            source: "org_funds".to_string(),
            amount: 100.0,
            commit: true,
        })
        .unwrap();

    let credit_line = result.org.credit_lines.get("owner").unwrap();
    assert_eq!(credit_line.name, "Olivia Owner");
    assert_eq!(credit_line.amount_due, 100.0);
}
