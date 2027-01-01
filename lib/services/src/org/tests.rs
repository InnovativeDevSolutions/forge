use super::*;
use forge_models::OrgHeadquartersTradeIn;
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
    /// Stored offices; `None` is an API that cannot hold them.
    offices: Option<Vec<OrgOffice>>,
    /// When set, this org is what storage returns, and memory gets a newer
    /// one while it is being read.
    loaded_meanwhile: Option<(Org, InMemoryOrgHotRepository)>,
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
        let Some((org, memory)) = &self.loaded_meanwhile else {
            return Ok(None);
        };
        memory.save(&test_hot_org())?;
        Ok(Some(org.clone()))
    }

    fn update(&self, _org: &Org) -> Result<(), String> {
        Ok(())
    }

    fn delete(&self, _id: &str) -> Result<(), String> {
        Ok(())
    }

    fn exists(&self, _id: &str) -> Result<bool, String> {
        Ok(self.loaded_meanwhile.is_some())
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

    fn list_headquarters(&self) -> Result<Option<Vec<OrgOffice>>, String> {
        Ok(self.offices.clone())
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
        headquarters: None,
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
            ..Default::default()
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

/// Two organizations with $500 each, and floor 5 taken by someone else.
fn office_service() -> OrgHotStateService<TestOrgRepository, InMemoryOrgHotRepository> {
    let memory = InMemoryOrgHotRepository::new();
    memory.save(&test_hot_org()).unwrap();
    let mut rival = test_hot_org();
    rival.id = "rival".to_string();
    memory.save(&rival).unwrap();
    let service = OrgHotStateService::new(
        TestOrgRepository {
            offices: Some(vec![OrgOffice {
                org_id: "offline".to_string(),
                name: "Offline".to_string(),
                site: "tower".to_string(),
                floor: 5,
            }]),
            ..Default::default()
        },
        memory,
    );
    service.load_headquarters().unwrap();
    service
}

fn office(floor: i64) -> OrgHeadquartersBuyContext {
    OrgHeadquartersBuyContext {
        org_id: "org".to_string(),
        requester_uid: "owner".to_string(),
        requester_is_default_org_ceo: false,
        granted: false,
        upgrade: String::new(),
        site: "tower".to_string(),
        floor,
        price: 200.0,
        reputation: 0.0,
        needs: Vec::new(),
        needs_rooms: 0,
        trade_in: None,
    }
}

fn trade_in(floor: i64, credit: f64, dropped: &[&str]) -> OrgHeadquartersBuyContext {
    OrgHeadquartersBuyContext {
        trade_in: Some(OrgHeadquartersTradeIn {
            credit,
            dropped: dropped.iter().map(|room| room.to_string()).collect(),
        }),
        ..office(floor)
    }
}

fn sale(requester: &str, credit: f64) -> OrgHeadquartersSellContext {
    OrgHeadquartersSellContext {
        org_id: "org".to_string(),
        requester_uid: requester.to_string(),
        requester_is_default_org_ceo: false,
        credit,
    }
}

fn room(id: &str) -> OrgHeadquartersBuyContext {
    OrgHeadquartersBuyContext {
        upgrade: id.to_string(),
        price: 100.0,
        ..office(0)
    }
}

fn org_named(
    service: &OrgHotStateService<TestOrgRepository, InMemoryOrgHotRepository>,
    id: &str,
) -> HotOrgRecord {
    service.get_org(id.to_string()).unwrap()
}

#[test]
fn buying_an_office_and_a_room_charges_once() {
    let service = office_service();

    let bought = service.buy_headquarters(office(9)).unwrap();
    assert_eq!(bought.org.funds, 300.0);
    assert!(bought.member_uids.contains(&"member".to_string()));
    service.buy_headquarters(room("armory")).unwrap();

    // A second click on either changes nothing.
    assert!(service.buy_headquarters(office(7)).is_err());
    assert!(service.buy_headquarters(room("armory")).is_err());

    let org = org_named(&service, "org");
    let headquarters = org.headquarters.unwrap();
    assert_eq!(org.funds, 200.0);
    assert_eq!(
        (headquarters.site.as_str(), headquarters.floor),
        ("tower", 9)
    );
    assert!(headquarters.has("armory"));
}

#[test]
fn refused_purchases_cost_nothing() {
    let service = office_service();
    let refuse = |context: OrgHeadquartersBuyContext, reason: &str| {
        let error = service.buy_headquarters(context).unwrap_err();
        assert!(error.contains(reason), "{error}");
    };

    refuse(room("armory"), "office first");
    refuse(office(5), "just taken");
    let mut context = office(9);
    context.requester_uid = "member".to_string();
    refuse(context, "Only the organization leader");
    let mut context = office(9);
    context.price = 500.5;
    refuse(context, "$0.50 short");
    for price in [-1.0, f64::NAN] {
        let mut context = office(9);
        context.price = price;
        refuse(context, "valid price");
    }
    let mut context = office(9);
    context.reputation = 10.0;
    refuse(context, "needs 10 reputation");
    assert!(org_named(&service, "org").headquarters.is_none());
    assert_eq!(org_named(&service, "org").funds, 500.0);

    service.buy_headquarters(office(9)).unwrap();
    let mut context = room("helideck");
    context.needs = vec!["garage".to_string()];
    refuse(context, "Another room");
    let mut context = room("second_floor");
    context.needs_rooms = 2;
    refuse(context, "2 other rooms");
    assert_eq!(org_named(&service, "org").funds, 300.0);
}

#[test]
fn a_floor_is_free_again_after_disbanding_or_taking_it_back() {
    let service = office_service();
    let rival_office = || OrgHeadquartersBuyContext {
        org_id: "rival".to_string(),
        ..office(9)
    };
    service.buy_headquarters(office(9)).unwrap();
    assert!(service.buy_headquarters(rival_office()).is_err());

    service.revoke_headquarters("org".to_string()).unwrap();
    assert!(org_named(&service, "org").headquarters.is_none());
    assert!(service.revoke_headquarters("org".to_string()).is_err());
    service.buy_headquarters(rival_office()).unwrap();

    let mut default_org = test_hot_org();
    default_org.id = "default".to_string();
    service
        .override_org("default".to_string(), default_org)
        .unwrap();
    service
        .disband_org(OrgLeaveContext {
            requester_uid: "owner".to_string(),
            requester_name: "Olivia Owner".to_string(),
            org_id: "rival".to_string(),
        })
        .unwrap();
    service.buy_headquarters(office(9)).unwrap();
}

#[test]
fn trading_in_moves_the_rooms_and_frees_the_old_floor() {
    let service = office_service();
    service.buy_headquarters(office(9)).unwrap();
    service.buy_headquarters(room("armory")).unwrap();
    service.buy_headquarters(room("garage")).unwrap();
    assert_eq!(org_named(&service, "org").funds, 100.0);

    // 200 for the new one, 100 for the old one and 50 for the garage.
    service
        .buy_headquarters(trade_in(7, 150.0, &["garage"]))
        .unwrap();

    let org = org_named(&service, "org");
    let headquarters = org.headquarters.unwrap();
    assert_eq!(org.funds, 50.0);
    assert_eq!(headquarters.floor, 7);
    assert!(headquarters.has("armory"));
    assert!(!headquarters.has("garage"));
    let floors: Vec<i64> = service
        .headquarters_offices()
        .unwrap()
        .offices
        .iter()
        .filter(|office| office.org_id == "org")
        .map(|office| office.floor)
        .collect();
    assert_eq!(floors, [7]);
}

#[test]
fn a_cheaper_office_pays_the_difference() {
    let service = office_service();
    service.buy_headquarters(office(9)).unwrap();

    let mut context = trade_in(7, 100.0, &[]);
    context.price = 40.0;
    service.buy_headquarters(context).unwrap();

    assert_eq!(org_named(&service, "org").funds, 360.0);
}

#[test]
fn refused_trades_and_sales_change_nothing() {
    let service = office_service();
    let refuse = |context: OrgHeadquartersBuyContext, reason: &str| {
        let error = service.buy_headquarters(context).unwrap_err();
        assert!(error.contains(reason), "{error}");
    };

    refuse(trade_in(9, 100.0, &[]), "no office to trade in");
    assert!(service.sell_headquarters(sale("owner", 100.0)).is_err());

    service.buy_headquarters(office(9)).unwrap();
    refuse(trade_in(9, 100.0, &[]), "just taken");
    refuse(trade_in(5, 100.0, &[]), "just taken");
    refuse(trade_in(7, f64::NAN, &[]), "valid price");
    refuse(trade_in(7, -1.0, &[]), "valid price");
    let mut context = trade_in(7, 100.0, &[]);
    context.price = 500.0;
    refuse(context, "$100 short");
    let mut context = trade_in(7, 100.0, &[]);
    context.requester_uid = "member".to_string();
    refuse(context, "Only the organization leader");
    let mut context = trade_in(7, 100.0, &[]);
    context.upgrade = "armory".to_string();
    refuse(context, "Only an office");
    assert!(service.sell_headquarters(sale("member", 100.0)).is_err());
    assert!(service.sell_headquarters(sale("owner", -1.0)).is_err());

    let org = org_named(&service, "org");
    assert_eq!(org.funds, 300.0);
    assert_eq!(org.headquarters.unwrap().floor, 9);
}

#[test]
fn selling_pays_once_and_frees_the_floor() {
    let service = office_service();
    service.buy_headquarters(office(9)).unwrap();

    service.sell_headquarters(sale("owner", 100.0)).unwrap();
    assert!(service.sell_headquarters(sale("owner", 100.0)).is_err());

    let org = org_named(&service, "org");
    assert_eq!(org.funds, 400.0);
    assert!(org.headquarters.is_none());
    service
        .buy_headquarters(OrgHeadquartersBuyContext {
            org_id: "rival".to_string(),
            ..office(9)
        })
        .unwrap();
}

#[test]
fn an_older_copy_of_the_org_does_not_undo_a_purchase() {
    let service = office_service();
    let copy = org_named(&service, "org");
    service.buy_headquarters(office(9)).unwrap();

    service.override_org("org".to_string(), copy).unwrap();

    assert!(org_named(&service, "org").headquarters.is_some());
}

#[test]
fn a_slower_load_does_not_replace_the_org_in_memory() {
    let memory = InMemoryOrgHotRepository::new();
    let mut stored = test_hot_org();
    stored.funds = 1.0;
    let service = OrgHotStateService::new(
        TestOrgRepository {
            loaded_meanwhile: Some((stored.into_org(), memory.clone())),
            ..Default::default()
        },
        memory,
    );

    assert_eq!(service.init_org("org".to_string()).unwrap().funds, 500.0);
    assert_eq!(org_named(&service, "org").funds, 500.0);
}

#[test]
fn offices_need_the_list_of_taken_floors() {
    let memory = InMemoryOrgHotRepository::new();
    memory.save(&test_hot_org()).unwrap();
    let service = test_service(memory);

    assert_eq!(service.headquarters_offices().unwrap().status, "loading");
    assert!(service.buy_headquarters(office(9)).is_err());

    service.load_headquarters().unwrap();
    assert_eq!(
        service.headquarters_offices().unwrap().status,
        "unsupported"
    );
    assert!(service.buy_headquarters(office(9)).is_err());
}

#[test]
fn headquarters_fields_from_a_newer_version_survive() {
    let json = r#"{"site":"tower","floor":9,"upgrades":{"armory":1},"cards":{"a":["b"]}}"#;
    let headquarters: OrgHeadquarters = serde_json::from_str(json).unwrap();
    assert_eq!(
        serde_json::to_value(&headquarters).unwrap(),
        serde_json::from_str::<Value>(json).unwrap()
    );
}
