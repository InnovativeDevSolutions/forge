//! Membership: registering organizations, members, invites, leaving and
//! disbanding.

use super::*;

impl<R: OrgRepository, H: OrgHotRepository> OrgHotStateService<R, H> {
    pub fn register_org(&self, context: OrgRegisterContext) -> Result<OrgRegisterResult, String> {
        if context.requester_uid.trim().is_empty() || context.org_id.trim().is_empty() {
            return Err("A valid requester and organization ID are required.".to_string());
        }
        if context.org_name.trim().is_empty() {
            return Err("Organization name cannot be empty.".to_string());
        }
        if !context.existing_org_id.trim().is_empty()
            && !context.existing_org_id.eq_ignore_ascii_case("default")
        {
            return Err("Player already belongs to an organization.".to_string());
        }
        if self.service.org_exists(context.org_id.clone())?
            || self.repository.get(&context.org_id)?.is_some()
        {
            return Err("An organization already exists for this phone number.".to_string());
        }

        let org = Org {
            id: context.org_id.clone(),
            owner: context.requester_uid.clone(),
            name: context.org_name,
            funds: 0.0,
            reputation: 0,
            standings: HashMap::new(),
            credit_lines: HashMap::new(),
        };
        org.validate()
            .map_err(|error| format!("Validation failed: {}", error))?;

        let json_data = serde_json::to_string(&org)
            .map_err(|error| format!("Failed to serialize org: {}", error))?;
        let persisted_org = self.service.create_org(context.org_id.clone(), json_data)?;
        // The owner is separate from members (Dec 26, 2026): registering
        // does not put the owner on the roster.
        let hot_org =
            HotOrgRecord::from_parts(persisted_org, HashMap::new(), HashMap::new(), Vec::new());
        self.repository.save(&hot_org)?;

        if context.existing_org_id.eq_ignore_ascii_case("default") {
            let mut default_org = self.init_org("default".to_string())?;
            default_org.members.remove(&context.requester_uid);
            self.repository.save(&default_org)?;
        }

        Ok(OrgRegisterResult {
            org: hot_org,
            actor_organization: context.org_id,
            message: String::new(),
        })
    }

    pub fn ensure_member(&self, context: OrgEnsureMemberContext) -> Result<HotOrgRecord, String> {
        if context.org_id.trim().is_empty() || context.member_uid.trim().is_empty() {
            return Err("A valid organization and member UID are required.".to_string());
        }

        let mut org = self.get_org(context.org_id)?;
        if org.owner == context.member_uid {
            // The owner is separate from members: never added to the
            // roster. Drop a legacy owner row if one is still stored.
            if org.members.remove(&context.member_uid).is_some() {
                self.repository.save(&org)?;
            }
            return Ok(org);
        }
        let member_name = if context.member_name.trim().is_empty() {
            "Unknown".to_string()
        } else {
            context.member_name
        };
        let should_refresh_member_name = org
            .members
            .get(&context.member_uid)
            .map(|member| {
                let existing_name = member.name.trim();
                !member_name.eq_ignore_ascii_case("unknown")
                    && (existing_name.is_empty() || existing_name.eq_ignore_ascii_case("unknown"))
            })
            .unwrap_or(false);

        if !org.members.contains_key(&context.member_uid) || should_refresh_member_name {
            org.members.insert(
                context.member_uid.clone(),
                MemberSummary {
                    uid: context.member_uid,
                    name: member_name,
                },
            );
            self.repository.save(&org)?;
        }

        Ok(org)
    }

    pub fn get_member_invites(&self, member_uid: String) -> Result<Vec<OrgInviteRecord>, String> {
        if member_uid.trim().is_empty() {
            return Ok(Vec::new());
        }

        let mut invites = Vec::new();
        for org_id in self.repository.keys()? {
            let Some(org) = self.repository.get(&org_id)? else {
                continue;
            };

            if let Some(invite) = org.pending_invites.get(&member_uid) {
                invites.push(invite.clone());
            }
        }

        invites.sort_by(|left, right| left.org_name.cmp(&right.org_name));
        Ok(invites)
    }

    pub fn invite_member(&self, context: OrgInviteContext) -> Result<OrgInviteResult, String> {
        if context.requester_uid.trim().is_empty()
            || context.target_uid.trim().is_empty()
            || context.org_id.trim().is_empty()
        {
            return Err("A valid organization invite request is required.".to_string());
        }

        let mut org = self.get_org(context.org_id.clone())?;
        if !can_manage_treasury(
            &org,
            &context.requester_uid,
            context.requester_is_default_org_ceo,
        ) {
            return Err(
                "Only the organization leader or CEO can send organization invites.".to_string(),
            );
        }
        if context.target_uid == context.requester_uid {
            return Err("You cannot invite yourself to the organization.".to_string());
        }
        if org.owner == context.target_uid {
            return Err("Selected player already owns this organization.".to_string());
        }
        if org.members.contains_key(&context.target_uid) {
            return Err("Selected player is already a member of this organization.".to_string());
        }
        if !context.target_org_id.trim().is_empty()
            && !context.target_org_id.eq_ignore_ascii_case("default")
        {
            return Err(
                "Selected player must leave their current organization before joining another."
                    .to_string(),
            );
        }

        let target_name = if context.target_name.trim().is_empty() {
            "Unknown".to_string()
        } else {
            context.target_name.clone()
        };
        let inviter_name = if context.requester_name.trim().is_empty() {
            "Unknown".to_string()
        } else {
            context.requester_name.clone()
        };

        org.pending_invites.insert(
            context.target_uid.clone(),
            OrgInviteRecord {
                org_id: org.id.clone(),
                org_name: org.name.clone(),
                inviter_uid: context.requester_uid,
                inviter_name,
                target_uid: context.target_uid.clone(),
                target_name: target_name.clone(),
            },
        );
        self.repository.save(&org)?;

        Ok(OrgInviteResult {
            org,
            target_uid: context.target_uid,
            message: format!("Invitation sent to {}.", target_name),
        })
    }

    pub fn accept_invite(
        &self,
        context: OrgInviteDecisionContext,
    ) -> Result<OrgInviteDecisionResult, String> {
        if context.requester_uid.trim().is_empty() || context.org_id.trim().is_empty() {
            return Err("A valid organization invite acceptance is required.".to_string());
        }
        if !context.existing_org_id.trim().is_empty()
            && !context.existing_org_id.eq_ignore_ascii_case("default")
            && !context
                .existing_org_id
                .eq_ignore_ascii_case(&context.org_id)
        {
            return Err(
                "Leave your current organization before accepting another invite.".to_string(),
            );
        }

        let mut invited_org = self.get_org(context.org_id.clone())?;
        let invite = invited_org
            .pending_invites
            .remove(&context.requester_uid)
            .ok_or_else(|| "That organization invite is no longer available.".to_string())?;

        if invited_org.members.contains_key(&context.requester_uid) {
            self.repository.save(&invited_org)?;
            return Ok(OrgInviteDecisionResult {
                previous_org: None,
                actor_organization: invited_org.id.clone(),
                message: "You are already a member of that organization.".to_string(),
                invited_org,
            });
        }

        let requester_name = if context.requester_name.trim().is_empty() {
            invite.target_name
        } else {
            context.requester_name
        };

        let mut previous_org = None;
        if !context.existing_org_id.trim().is_empty()
            && !context
                .existing_org_id
                .eq_ignore_ascii_case(&invited_org.id)
        {
            let mut current_org = self.init_org(context.existing_org_id.clone())?;
            current_org.members.remove(&context.requester_uid);
            self.repository.save(&current_org)?;
            previous_org = Some(current_org);
        }

        invited_org.members.insert(
            context.requester_uid.clone(),
            MemberSummary {
                uid: context.requester_uid,
                name: requester_name,
            },
        );
        self.repository.save(&invited_org)?;

        Ok(OrgInviteDecisionResult {
            previous_org,
            actor_organization: invited_org.id.clone(),
            message: format!("You joined {}.", invited_org.name),
            invited_org,
        })
    }

    pub fn decline_invite(
        &self,
        context: OrgInviteDecisionContext,
    ) -> Result<OrgInviteDecisionResult, String> {
        if context.requester_uid.trim().is_empty() || context.org_id.trim().is_empty() {
            return Err("A valid organization invite decline is required.".to_string());
        }

        let mut invited_org = self.get_org(context.org_id.clone())?;
        let invite = invited_org
            .pending_invites
            .remove(&context.requester_uid)
            .ok_or_else(|| "That organization invite is no longer available.".to_string())?;
        self.repository.save(&invited_org)?;

        Ok(OrgInviteDecisionResult {
            previous_org: None,
            actor_organization: context.existing_org_id,
            message: format!("Invitation from {} declined.", invite.org_name),
            invited_org,
        })
    }

    pub fn leave_org(&self, context: OrgLeaveContext) -> Result<OrgLeaveResult, String> {
        if context.requester_uid.trim().is_empty() {
            return Err("A valid player UID is required.".to_string());
        }
        if context.org_id.trim().is_empty() || context.org_id.eq_ignore_ascii_case("default") {
            return Err("You are already assigned to the default organization.".to_string());
        }

        let mut org = self.get_org(context.org_id)?;
        if org.owner == context.requester_uid {
            return Err(
                "Organization owners must disband the organization instead of leaving it."
                    .to_string(),
            );
        }

        let org_name = org.name.clone();
        org.members.remove(&context.requester_uid);
        self.repository.save(&org)?;

        let mut default_org = self.init_org("default".to_string())?;
        let requester_uid = context.requester_uid.clone();
        default_org.members.insert(
            requester_uid.clone(),
            MemberSummary {
                uid: requester_uid,
                name: if context.requester_name.trim().is_empty() {
                    "Unknown".to_string()
                } else {
                    context.requester_name
                },
            },
        );
        self.repository.save(&default_org)?;

        Ok(OrgLeaveResult {
            actor_organization: "default".to_string(),
            message: format!(
                "You left {} and returned to the default organization.",
                org_name
            ),
        })
    }

    pub fn disband_org(&self, context: OrgLeaveContext) -> Result<OrgDisbandResult, String> {
        if context.requester_uid.trim().is_empty() {
            return Err("A valid player UID is required.".to_string());
        }
        if context.org_id.trim().is_empty() || context.org_id.eq_ignore_ascii_case("default") {
            return Err("Only active player organizations can be disbanded.".to_string());
        }

        let org = self.get_org(context.org_id.clone())?;
        if org.owner != context.requester_uid {
            return Err("Only the organization owner can disband this organization.".to_string());
        }

        let org_name = org.name.clone();
        let mut default_org = self.init_org("default".to_string())?;
        let mut member_results = Vec::new();
        let mut seen = HashSet::new();

        for (member_uid, member) in &org.members {
            if seen.insert(member_uid.clone()) {
                default_org
                    .members
                    .insert(member_uid.clone(), member.clone());
                member_results.push(OrgDisbandMemberResult {
                    uid: member_uid.clone(),
                    requester: member_uid == &context.requester_uid,
                    actor_organization: "default".to_string(),
                    message: if member_uid == &context.requester_uid {
                        format!("Your organization, {}, has been disbanded.", org_name)
                    } else {
                        format!("{} has been disbanded.", org_name)
                    },
                });
            }
        }

        if seen.insert(context.requester_uid.clone()) {
            default_org.members.insert(
                context.requester_uid.clone(),
                MemberSummary {
                    uid: context.requester_uid.clone(),
                    name: if context.requester_name.trim().is_empty() {
                        "Unknown".to_string()
                    } else {
                        context.requester_name
                    },
                },
            );
            member_results.push(OrgDisbandMemberResult {
                uid: context.requester_uid,
                requester: true,
                actor_organization: "default".to_string(),
                message: format!("Your organization, {}, has been disbanded.", org_name),
            });
        }

        self.repository.save(&default_org)?;
        self.service.delete_org(context.org_id.clone())?;
        self.repository.delete(&context.org_id)?;

        Ok(OrgDisbandResult {
            message: format!("{} has been disbanded.", org_name),
            members: member_results,
        })
    }
}
