//! Hot state: loading an organization into the extension's memory, overriding
//! it, and saving it back to storage.

use super::*;

impl<R: OrgRepository, H: OrgHotRepository> OrgHotStateService<R, H> {
    pub fn new(repository: R, hot_repository: H) -> Self {
        Self {
            service: OrgService::new(repository),
            repository: hot_repository,
            offices: Mutex::default(),
        }
    }

    /// Forgets every loaded record, so the next read comes from storage.
    pub fn clear(&self) -> Result<(), String> {
        *self.lock_offices()? = Default::default();
        self.repository.clear()
    }

    pub fn init_org(&self, id: String) -> Result<HotOrgRecord, String> {
        if let Some(org) = self.repository.get(&id)? {
            return Ok(org);
        }

        let hot_org = self.hydrate_org(&id)?;
        // Another load may have finished first, and the organization may have
        // changed since: the record in memory wins.
        self.repository.save_if_absent(hot_org)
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
        // The caller sends back a copy of the whole organization, which may
        // be older than a purchase. Only the headquarters commands change it.
        if let Some(current) = self.repository.get(&hot_org.id)? {
            hot_org.headquarters = current.headquarters;
        }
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
        let target_members = hot_org.members.keys().cloned().collect::<HashSet<_>>();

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

        // Memory is left alone: it may have changed while this was writing.
        Ok(hot_org)
    }

    pub fn remove_org(&self, id: String) -> Result<(), String> {
        self.repository.delete(&id)?;
        self.release_office(&id)
    }

    fn hydrate_org(&self, id: &str) -> Result<HotOrgRecord, String> {
        let org = self
            .service
            .get_org(id.to_string())
            .map_err(|error| format!("Organization with ID '{}' not found: {}", id, error))?;
        let assets = self.service.get_assets(id.to_string())?;
        let fleet = self.service.get_fleet(id.to_string())?;
        let members = self.service.get_members(id.to_string())?;
        Ok(HotOrgRecord::from_parts(org, assets, fleet, members))
    }
}
