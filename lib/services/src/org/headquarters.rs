//! Headquarters: which floors are taken, buying an office and its rooms,
//! trading it in or selling it, and taking an office back.
//!
//! The game server sends prices and requirements from its settings; this
//! module decides whether the organization may buy, and takes the money and
//! adds the purchase in one step.

use super::*;
use std::sync::MutexGuard;

impl<R: OrgRepository, H: OrgHotRepository> OrgHotStateService<R, H> {
    /// Reads the taken floors from storage. Nothing can be bought before
    /// this has succeeded once. Later calls keep what is in memory, which is
    /// newer than storage.
    pub fn load_headquarters(&self) -> Result<(), String> {
        if !matches!(*self.lock_offices()?, OfficeList::Loading) {
            return Ok(());
        }

        // Not locked while this waits for the API.
        let stored = self.service.repository.list_headquarters()?;
        let mut offices = self.lock_offices()?;
        if matches!(*offices, OfficeList::Loading) {
            *offices = match stored {
                Some(entries) => OfficeList::Ready(entries),
                None => OfficeList::Unsupported,
            };
        }
        Ok(())
    }

    /// The taken floors, and whether offices can be bought at all.
    pub fn headquarters_offices(&self) -> Result<OrgHeadquartersOffices, String> {
        let (status, offices) = match &*self.lock_offices()? {
            OfficeList::Loading => ("loading", Vec::new()),
            OfficeList::Unsupported => ("unsupported", Vec::new()),
            OfficeList::Ready(entries) => ("ready", entries.clone()),
        };
        Ok(OrgHeadquartersOffices {
            status: status.to_string(),
            offices,
        })
    }

    /// Buys an office (no `upgrade`) or a room in it. Charges nothing unless
    /// everything is allowed.
    pub fn buy_headquarters(
        &self,
        context: OrgHeadquartersBuyContext,
    ) -> Result<OrgMutationResult, String> {
        if context.org_id.trim().is_empty() {
            return Err("A valid organization is required.".to_string());
        }
        if !context.price.is_finite() || context.price < 0.0 {
            return Err("This purchase has no valid price.".to_string());
        }
        let trade_in = context.trade_in.as_ref();
        let credit = trade_in.map_or(0.0, |trade_in| trade_in.credit);
        if !credit.is_finite() || credit < 0.0 {
            return Err("This trade has no valid price.".to_string());
        }

        // Held until the purchase is in memory, so purchases run one at a time.
        let mut offices = self.lock_offices()?;
        let taken = match &mut *offices {
            OfficeList::Ready(entries) => entries,
            OfficeList::Loading => {
                return Err("Offices are still loading. Try again in a moment.".to_string());
            }
            OfficeList::Unsupported => {
                return Err("This server can't save offices yet.".to_string());
            }
        };

        let mut org = self.get_org(context.org_id.clone())?;
        if !context.granted
            && !can_manage_treasury(
                &org,
                &context.requester_uid,
                context.requester_is_default_org_ceo,
            )
        {
            return Err("Only the organization leader or CEO can buy this.".to_string());
        }

        let upgrade = context.upgrade.trim();
        if upgrade.is_empty() {
            if org.headquarters.is_some() && trade_in.is_none() {
                return Err("Your organization already has an office.".to_string());
            }
            if org.headquarters.is_none() && trade_in.is_some() {
                return Err("Your organization has no office to trade in.".to_string());
            }
            if context.site.trim().is_empty() {
                return Err("Choose a location.".to_string());
            }
            if taken
                .iter()
                .any(|office| office.site == context.site && office.floor == context.floor)
            {
                return Err("That floor was just taken. Choose another one.".to_string());
            }
        } else if trade_in.is_some() {
            return Err("Only an office can be traded in.".to_string());
        } else {
            let Some(headquarters) = &org.headquarters else {
                return Err("Buy an office first.".to_string());
            };
            if headquarters.has(upgrade) {
                return Err("Your organization already has this.".to_string());
            }
            if context.needs.iter().any(|need| !headquarters.has(need)) {
                return Err("Another room is needed first.".to_string());
            }
            if headquarters.room_count() < context.needs_rooms {
                return Err(format!(
                    "{} other rooms are needed first.",
                    context.needs_rooms
                ));
            }
        }

        if (org.reputation as f64) < context.reputation {
            return Err(format!(
                "This needs {} reputation. Your organization has {}.",
                context.reputation, org.reputation
            ));
        }
        // An old office that is worth more than the new one pays out the rest.
        let price = round_currency(context.price);
        let available = org.funds + round_currency(credit);
        if available < price {
            return Err(format!(
                "Organization funds are ${} short.",
                format_currency(price - available)
            ));
        }

        org.funds = round_currency(available - price);
        match (&mut org.headquarters, trade_in) {
            (Some(headquarters), Some(trade_in)) => {
                headquarters.site = context.site.clone();
                headquarters.floor = context.floor;
                headquarters
                    .upgrades
                    .retain(|room, _| !trade_in.dropped.contains(room));
            }
            (Some(headquarters), None) => {
                headquarters.upgrades.insert(upgrade.to_string(), 1);
            }
            (None, _) => {
                org.headquarters = Some(OrgHeadquarters {
                    site: context.site.clone(),
                    floor: context.floor,
                    upgrades: HashMap::new(),
                    other: HashMap::new(),
                });
            }
        }
        self.repository.save(&org)?;
        if upgrade.is_empty() {
            taken.retain(|office| office.org_id != org.id);
            taken.push(OrgOffice {
                org_id: org.id.clone(),
                name: org.name.clone(),
                site: context.site,
                floor: context.floor,
            });
        }

        Ok(OrgMutationResult {
            patch: build_org_patch(&org, &["funds", "headquarters"])?,
            member_uids: resolve_member_uids(&org, Some(&context.requester_uid)),
            message: String::new(),
            org,
        })
    }

    /// Sells the office with all its rooms, and frees the floor.
    pub fn sell_headquarters(
        &self,
        context: OrgHeadquartersSellContext,
    ) -> Result<OrgMutationResult, String> {
        if !context.credit.is_finite() || context.credit < 0.0 {
            return Err("This sale has no valid price.".to_string());
        }

        let mut offices = self.lock_offices()?;
        let mut org = self.get_org(context.org_id)?;
        if !can_manage_treasury(
            &org,
            &context.requester_uid,
            context.requester_is_default_org_ceo,
        ) {
            return Err("Only the organization leader or CEO can sell the office.".to_string());
        }
        if org.headquarters.take().is_none() {
            return Err("Your organization has no office to sell.".to_string());
        }
        org.funds = round_currency(org.funds + context.credit);
        self.repository.save(&org)?;
        offices.release(&org.id);

        Ok(OrgMutationResult {
            patch: HashMap::new(),
            member_uids: resolve_member_uids(&org, Some(&context.requester_uid)),
            message: String::new(),
            org,
        })
    }

    /// Takes an organization's office and all its rooms away, without a
    /// refund, and frees the floor.
    pub fn revoke_headquarters(&self, org_id: String) -> Result<OrgMutationResult, String> {
        let mut offices = self.lock_offices()?;
        let mut org = self.get_org(org_id)?;
        if org.headquarters.take().is_none() {
            return Err("This organization has no office.".to_string());
        }
        self.repository.save(&org)?;
        offices.release(&org.id);

        Ok(OrgMutationResult {
            patch: HashMap::new(),
            member_uids: resolve_member_uids(&org, None),
            message: String::new(),
            org,
        })
    }

    /// Frees the floor of an organization that no longer exists.
    pub(super) fn release_office(&self, org_id: &str) -> Result<(), String> {
        self.lock_offices()?.release(org_id);
        Ok(())
    }

    pub(super) fn lock_offices(&self) -> Result<MutexGuard<'_, OfficeList>, String> {
        self.offices
            .lock()
            .map_err(|_| "Headquarters lock poisoned.".to_string())
    }
}

/// The taken floors, as far as they are known.
#[derive(Debug, Default)]
pub(super) enum OfficeList {
    #[default]
    Loading,
    /// The API is older than this feature and would drop a purchase.
    Unsupported,
    Ready(Vec<OrgOffice>),
}

impl OfficeList {
    fn release(&mut self, org_id: &str) {
        if let Self::Ready(entries) = self {
            entries.retain(|office| office.org_id != org_id);
        }
    }
}
