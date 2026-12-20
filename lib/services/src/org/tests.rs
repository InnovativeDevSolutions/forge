use super::*;
use forge_repositories::InMemoryOrgHotRepository;

#[test]
fn format_currency_shows_cents_only_when_present() {
    assert_eq!(format_currency(0.5), "0.50");
    assert_eq!(format_currency(110.0), "110");
    assert_eq!(format_currency(1234567.8), "1,234,567.80");
}

#[derive(Clone, Default)]
struct TestOrgRepository;

impl OrgRepository for TestOrgRepository {
    fn create(&self, _org: &Org) -> Result<(), String> {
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
    OrgHotStateService::new(TestOrgRepository, hot_repository)
}

#[test]
fn org_funds_checkout_without_member_debt_only_reduces_funds() {
    let hot_repository = InMemoryOrgHotRepository::new();
    hot_repository.save(&test_hot_org()).unwrap();
    let service = test_service(hot_repository);

    let result = service
        .charge_checkout(OrgCheckoutContext {
            requester_uid: "member".to_string(),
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
