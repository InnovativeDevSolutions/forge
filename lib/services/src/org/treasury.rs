//! Treasury: credit lines, repayments, and paying store checkouts from
//! organization funds.

use super::*;

impl<R: OrgRepository, H: OrgHotRepository> OrgHotStateService<R, H> {
    pub fn assign_credit_line(
        &self,
        context: OrgCreditLineContext,
    ) -> Result<OrgMutationResult, String> {
        if context.requester_uid.trim().is_empty()
            || context.member_uid.trim().is_empty()
            || context.org_id.trim().is_empty()
        {
            return Err("A valid requester, member, and organization are required.".to_string());
        }
        if context.amount <= 0.0 {
            return Err("A valid credit amount is required.".to_string());
        }

        let mut org = self.get_org(context.org_id)?;
        if !can_manage_treasury(
            &org,
            &context.requester_uid,
            context.requester_is_default_org_ceo,
        ) {
            return Err(
                "Only the organization leader or CEO can manage treasury actions.".to_string(),
            );
        }

        // The owner is separate from members but may still hold a
        // credit line.
        let member_record = match org.members.get(&context.member_uid) {
            Some(member) => member.clone(),
            None if org.owner == context.member_uid => MemberSummary {
                uid: context.member_uid.clone(),
                name: if context.member_name.trim().is_empty() {
                    "Unknown".to_string()
                } else {
                    context.member_name.clone()
                },
            },
            None => {
                return Err("Selected member was not found in the organization roster.".to_string());
            }
        };
        let member_name = if context.member_name.trim().is_empty() {
            member_record.name
        } else {
            context.member_name
        };

        let mut credit_line = org
            .credit_lines
            .get(&context.member_uid)
            .cloned()
            .unwrap_or_else(|| CreditLineSummary {
                uid: context.member_uid.clone(),
                name: member_name.clone(),
                approved_amount: 0.0,
                available_amount: 0.0,
                outstanding_principal: 0.0,
                interest_rate: DEFAULT_CREDIT_LINE_INTEREST_RATE,
                amount_due: 0.0,
                amount: 0.0,
            });
        credit_line.normalize();

        let next_reserved_amount = round_currency(context.amount);
        let previous_reserved_amount = round_currency(credit_line.available_amount);
        let treasury_delta = round_currency(next_reserved_amount - previous_reserved_amount);
        if treasury_delta > 0.0 && org.funds < treasury_delta {
            return Err("Organization funds cannot cover that credit assignment.".to_string());
        }

        org.funds = round_currency(org.funds - treasury_delta);
        credit_line.uid = context.member_uid.clone();
        credit_line.name = member_name.clone();
        credit_line.approved_amount = next_reserved_amount;
        credit_line.available_amount = next_reserved_amount;
        credit_line.amount = next_reserved_amount;
        if credit_line.interest_rate <= 0.0 {
            credit_line.interest_rate = DEFAULT_CREDIT_LINE_INTEREST_RATE;
        }

        org.credit_lines
            .insert(context.member_uid.clone(), credit_line);
        self.repository.save(&org)?;

        Ok(OrgMutationResult {
            patch: build_org_patch(&org, &["funds", "credit_lines"])?,
            member_uids: resolve_member_uids(&org, Some(&context.requester_uid)),
            message: format!(
                "Credit line for {} set to ${}.",
                member_name,
                format_currency(next_reserved_amount)
            ),
            org,
        })
    }

    pub fn charge_checkout(
        &self,
        context: OrgCheckoutContext,
    ) -> Result<OrgMutationResult, String> {
        if context.requester_uid.trim().is_empty() || context.org_id.trim().is_empty() {
            return Err("A valid requester and organization are required.".to_string());
        }
        if context.amount <= 0.0 {
            return Err("Checkout amount must be greater than zero.".to_string());
        }

        let mut org = self.get_org(context.org_id)?;
        let member_uids = resolve_member_uids(&org, Some(&context.requester_uid));

        match context.source.trim().to_ascii_lowercase().as_str() {
            "org_funds" => {
                let charged_amount = round_currency(context.amount);
                let can_charge_org_funds = can_manage_treasury(
                    &org,
                    &context.requester_uid,
                    context.requester_is_default_org_ceo,
                ) || (context.allow_member_charge
                    && org.members.contains_key(&context.requester_uid));

                if !can_charge_org_funds {
                    return Err(
                        "Only the organization leader or CEO can charge org funds.".to_string()
                    );
                }
                if org.funds < charged_amount {
                    return Err("Organization funds cannot cover this checkout.".to_string());
                }

                org.funds = round_currency(org.funds - charged_amount);
                if context.record_member_debt {
                    let member_name = org
                        .members
                        .get(&context.requester_uid)
                        .map(|member| member.name.clone())
                        // The owner is not on the member list.
                        .or_else(|| Some(context.requester_name.clone()))
                        .filter(|name| !name.trim().is_empty())
                        .unwrap_or_else(|| "Unknown".to_string());
                    let mut credit_line = org
                        .credit_lines
                        .get(&context.requester_uid)
                        .cloned()
                        .unwrap_or_else(|| CreditLineSummary {
                            uid: context.requester_uid.clone(),
                            name: member_name.clone(),
                            approved_amount: 0.0,
                            available_amount: 0.0,
                            outstanding_principal: 0.0,
                            interest_rate: DEFAULT_CREDIT_LINE_INTEREST_RATE,
                            amount_due: 0.0,
                            amount: 0.0,
                        });
                    credit_line.normalize();
                    credit_line.uid = context.requester_uid.clone();
                    credit_line.name = member_name;
                    if credit_line.interest_rate <= 0.0 {
                        credit_line.interest_rate = DEFAULT_CREDIT_LINE_INTEREST_RATE;
                    }
                    credit_line.outstanding_principal =
                        round_currency(credit_line.outstanding_principal + charged_amount);
                    credit_line.amount_due =
                        round_currency(credit_line.amount_due + charged_amount);
                    credit_line.amount = credit_line.available_amount;
                    org.credit_lines
                        .insert(context.requester_uid.clone(), credit_line);
                }
                self.repository.save(&org)?;

                let patch_fields = if context.record_member_debt {
                    vec!["funds", "credit_lines"]
                } else {
                    vec!["funds"]
                };

                Ok(OrgMutationResult {
                    patch: build_org_patch(&org, &patch_fields)?,
                    member_uids,
                    message: String::new(),
                    org,
                })
            }
            "credit_line" => {
                let mut credit_line = org
                    .credit_lines
                    .get(&context.requester_uid)
                    .cloned()
                    .ok_or_else(|| {
                        "Assigned credit line cannot cover this checkout.".to_string()
                    })?;

                credit_line.normalize();

                if credit_line.available_amount < context.amount {
                    return Err("Assigned credit line cannot cover this checkout.".to_string());
                }

                let charged_amount = round_currency(context.amount);
                credit_line.available_amount =
                    round_currency(credit_line.available_amount - charged_amount);
                credit_line.approved_amount = credit_line.available_amount;
                credit_line.outstanding_principal =
                    round_currency(credit_line.outstanding_principal + charged_amount);
                credit_line.amount_due = round_currency(
                    credit_line.amount_due + (charged_amount * (1.0 + credit_line.interest_rate)),
                );
                credit_line.amount = credit_line.available_amount;
                org.credit_lines
                    .insert(context.requester_uid.clone(), credit_line);
                self.repository.save(&org)?;

                Ok(OrgMutationResult {
                    patch: build_org_patch(&org, &["credit_lines"])?,
                    member_uids,
                    message: String::new(),
                    org,
                })
            }
            _ => Err("Selected organization payment source is unsupported.".to_string()),
        }
    }

    pub fn repay_credit_line(
        &self,
        context: OrgCreditLineRepaymentContext,
    ) -> Result<OrgCreditLineRepaymentResult, String> {
        if context.requester_uid.trim().is_empty() || context.org_id.trim().is_empty() {
            return Err("A valid requester and organization are required.".to_string());
        }
        if context.amount <= 0.0 {
            return Err("Repayment amount must be greater than zero.".to_string());
        }

        let mut org = self.get_org(context.org_id)?;
        let member_uids = resolve_member_uids(&org, Some(&context.requester_uid));
        let mut credit_line = org
            .credit_lines
            .get(&context.requester_uid)
            .cloned()
            .ok_or_else(|| "No active credit line is assigned to this member.".to_string())?;
        credit_line.normalize();

        if credit_line.amount_due <= 0.0 {
            return Err("This credit line has no outstanding balance.".to_string());
        }

        let paid_amount = round_currency(context.amount.min(credit_line.amount_due));
        let principal_paid = if paid_amount >= credit_line.amount_due {
            credit_line.outstanding_principal
        } else {
            round_currency(
                paid_amount * (credit_line.outstanding_principal / credit_line.amount_due),
            )
            .min(credit_line.outstanding_principal)
            .min(paid_amount)
        };
        let interest_paid = round_currency(paid_amount - principal_paid);

        credit_line.outstanding_principal =
            round_currency(credit_line.outstanding_principal - principal_paid);
        credit_line.amount_due = round_currency(credit_line.amount_due - paid_amount);
        if credit_line.outstanding_principal <= 0.0 {
            credit_line.outstanding_principal = 0.0;
        }
        if credit_line.amount_due <= 0.0 {
            credit_line.amount_due = 0.0;
        }
        credit_line.amount = credit_line.available_amount;

        org.funds = round_currency(org.funds + paid_amount);
        org.credit_lines
            .insert(context.requester_uid.clone(), credit_line.clone());
        self.repository.save(&org)?;

        Ok(OrgCreditLineRepaymentResult {
            patch: build_org_patch(&org, &["funds", "credit_lines"])?,
            member_uids,
            paid_amount,
            principal_paid,
            interest_paid,
            remaining_amount_due: credit_line.amount_due,
            message: if credit_line.amount_due > 0.0 {
                format!(
                    "Credit repayment posted. ${} paid with ${} still due.",
                    format_currency(paid_amount),
                    format_currency(credit_line.amount_due)
                )
            } else {
                format!(
                    "Credit repayment posted. ${} cleared the outstanding balance.",
                    format_currency(paid_amount)
                )
            },
            org,
        })
    }
}
