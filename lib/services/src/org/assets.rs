//! Assets: equipment and fleet vehicles granted to an organization.

use super::*;

impl<R: OrgRepository, H: OrgHotRepository> OrgHotStateService<R, H> {
    pub fn add_assets(
        &self,
        context: OrgGrantContext,
        assets: Vec<OrgAssetGrantSeed>,
    ) -> Result<OrgMutationResult, String> {
        if context.org_id.trim().is_empty() {
            return Err("A valid organization is required for asset updates.".to_string());
        }
        if assets.is_empty() {
            let org = self.get_org(context.org_id)?;
            return Ok(OrgMutationResult {
                org,
                patch: HashMap::new(),
                member_uids: Vec::new(),
                message: String::new(),
            });
        }

        let mut org = self.get_org(context.org_id)?;
        for asset in assets {
            if asset.classname.trim().is_empty() || asset.quantity <= 0 {
                continue;
            }
            let category = asset.category.trim().to_ascii_lowercase();
            let category_assets = org.assets.entry(category.clone()).or_default();
            let entry = category_assets
                .entry(asset.classname.clone())
                .or_insert_with(|| OrgAssetEntry {
                    classname: asset.classname.clone(),
                    asset_type: category.clone(),
                    quantity: 0,
                });
            entry.quantity += asset.quantity;
        }

        self.repository.save(&org)?;

        Ok(OrgMutationResult {
            patch: build_org_patch(&org, &["assets"])?,
            member_uids: resolve_member_uids(&org, Some(&context.requester_uid)),
            message: String::new(),
            org,
        })
    }

    pub fn add_fleet_vehicles(
        &self,
        context: OrgGrantContext,
        vehicles: Vec<OrgFleetGrantSeed>,
    ) -> Result<OrgMutationResult, String> {
        if context.org_id.trim().is_empty() {
            return Err("A valid organization is required for fleet updates.".to_string());
        }
        if vehicles.is_empty() {
            let org = self.get_org(context.org_id)?;
            return Ok(OrgMutationResult {
                org,
                patch: HashMap::new(),
                member_uids: Vec::new(),
                message: String::new(),
            });
        }

        let mut org = self.get_org(context.org_id)?;
        let mut fleet_index = org.fleet.len();
        for vehicle in vehicles {
            if vehicle.classname.trim().is_empty() {
                continue;
            }
            let fleet_type = vehicle.category.trim().to_ascii_lowercase();
            let mut fleet_key = format!("{}_{}", vehicle.classname, fleet_index);
            while org.fleet.contains_key(&fleet_key) {
                fleet_index += 1;
                fleet_key = format!("{}_{}", vehicle.classname, fleet_index);
            }

            org.fleet.insert(
                fleet_key,
                OrgFleetEntry {
                    classname: vehicle.classname.clone(),
                    name: vehicle.classname,
                    fleet_type,
                    status: "Ready".to_string(),
                    damage: "0%".to_string(),
                },
            );
            fleet_index += 1;
        }

        self.repository.save(&org)?;

        Ok(OrgMutationResult {
            patch: build_org_patch(&org, &["fleet"])?,
            member_uids: resolve_member_uids(&org, Some(&context.requester_uid)),
            message: String::new(),
            org,
        })
    }
}
