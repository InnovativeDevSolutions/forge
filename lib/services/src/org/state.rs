//! Hot state: loading an organization into the extension's memory, overriding
//! it, and saving it back to storage.

use super::*;

impl<R: OrgRepository, H: OrgHotRepository> OrgHotStateService<R, H> {
    pub fn new(repository: R, hot_repository: H) -> Self {
        Self {
            service: OrgService::new(repository),
            repository: hot_repository,
        }
    }

    pub fn init_org(&self, id: String) -> Result<HotOrgRecord, String> {
        if let Some(org) = self.repository.get(&id)? {
            if !org.members.is_empty() || !org.assets.is_empty() || !org.fleet.is_empty() {
                return Ok(org);
            }

            let hydrated_org = self.hydrate_org(&id)?;
            if !hydrated_org.members.is_empty()
                || !hydrated_org.assets.is_empty()
                || !hydrated_org.fleet.is_empty()
            {
                self.repository.save(&hydrated_org)?;
                return Ok(hydrated_org);
            }

            return Ok(org);
        }

        let hot_org = self.hydrate_org(&id)?;
        self.repository.save(&hot_org)?;
        Ok(hot_org)
    }

    pub fn get_org(&self, id: String) -> Result<HotOrgRecord, String> {
        self.init_org(id)
    }

    pub fn override_org(
        &self,
        id: String,
        mut hot_org: HotOrgRecord,
    ) -> Result<HotOrgRecord, String> {
        hot_org.id = id;
        // The owner is separate from members; drop any legacy owner row.
        hot_org.members.remove(&hot_org.owner.clone());
        self.repository.save(&hot_org)?;
        Ok(hot_org)
    }

    pub fn save_org(&self, id: String) -> Result<HotOrgRecord, String> {
        let hot_org = self
            .repository
            .get(&id)?
            .ok_or_else(|| format!("Organization with ID '{}' not found", id))?;

        let core_org = hot_org.clone().into_org();
        let current_members = self
            .service
            .get_members(id.clone())?
            .into_iter()
            .map(|member| member.uid)
            .collect::<HashSet<_>>();
        // The owner is separate from members: never pushed to the API
        // roster, and a legacy owner row there is removed by the diff.
        let target_members = hot_org
            .members
            .keys()
            .filter(|uid| *uid != &hot_org.owner)
            .cloned()
            .collect::<HashSet<_>>();

        if self.service.org_exists(id.clone())? {
            self.service.repository.update(&core_org)?;
        } else {
            self.service.repository.create(&core_org)?;
        }

        self.service
            .repository
            .update_assets(&id, &hot_org.assets)?;
        self.service.repository.update_fleet(&id, &hot_org.fleet)?;

        for member_uid in target_members.difference(&current_members) {
            self.service.repository.add_member(&id, member_uid)?;
        }

        for member_uid in current_members.difference(&target_members) {
            self.service.repository.remove_member(&id, member_uid)?;
        }

        self.repository.save(&hot_org)?;
        Ok(hot_org)
    }

    pub fn remove_org(&self, id: String) -> Result<(), String> {
        self.repository.delete(&id)
    }

    fn hydrate_org(&self, id: &str) -> Result<HotOrgRecord, String> {
        let org = self
            .service
            .get_org(id.to_string())
            .map_err(|error| format!("Organization with ID '{}' not found: {}", id, error))?;
        let assets = self.service.get_assets(id.to_string())?;
        let fleet = self.service.get_fleet(id.to_string())?;
        let members = self
            .service
            .get_members(id.to_string())?
            .into_iter()
            // The owner is separate from members; drop any legacy row.
            .filter(|member| member.uid != org.owner)
            .collect();
        Ok(HotOrgRecord::from_parts(org, assets, fleet, members))
    }
}
