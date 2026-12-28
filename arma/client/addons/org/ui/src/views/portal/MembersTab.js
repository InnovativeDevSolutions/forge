// Org portal Members tab, and the invitations card the hub also shows.
(function () {
    const OrgPortal = (window.OrgPortal = window.OrgPortal || {});
    const { h } = OrgPortal.runtime;
    const store = OrgPortal.store;
    const getters = OrgPortal.getters;
    const actions = OrgPortal.actions;
    const ui = OrgPortal.ui;
    const parts = (OrgPortal.portalParts = OrgPortal.portalParts || {});
    const { creditFor, creditLimit } = parts;

    function invitationsCard(invites) {
        return ui.card(
            {
                title: "Invitations to you",
                subtitle: "Accepting moves you to that organization",
            },
            h(
                "div",
                { className: "org-list" },
                ...(invites.length
                    ? invites.map((invite) => {
                          const orgId = String(invite.orgId || "");
                          return h(
                              "div",
                              { className: "org-row" },
                              h(
                                  "span",
                                  { className: "org-grow" },
                                  h(
                                      "strong",
                                      null,
                                      invite.orgName || "Unknown organization",
                                  ),
                                  h(
                                      "div",
                                      { className: "org-muted org-small" },
                                      "Invited by " +
                                          (invite.inviterName || "unknown"),
                                  ),
                              ),
                              h(
                                  "button",
                                  {
                                      type: "button",
                                      className: "org-btn",
                                      onClick: () =>
                                          actions.declineInvite(orgId),
                                  },
                                  "Decline",
                              ),
                              h(
                                  "button",
                                  {
                                      type: "button",
                                      className: "org-btn is-primary",
                                      onClick: () =>
                                          actions.acceptInvite(orgId),
                                  },
                                  "Accept",
                              ),
                          );
                      })
                    : [ui.empty("No invitations.")]),
            ),
        );
    }

    function membersTab() {
        const members = getters.getRosterMembers(store.getMembers());
        const owner = getters.getOwner();
        const invites = store.getPendingInvites();
        const canManage = getters.canManageMembers();
        const canPay = getters.canManageTreasury();

        const ownerRow = owner
            ? (() => {
                  const line = creditFor(owner);
                  return h(
                      "div",
                      { className: "org-row" },
                      h(
                          "span",
                          { className: "org-avatar" },
                          ui.initials(owner.name),
                      ),
                      h(
                          "span",
                          { className: "org-grow" },
                          h("strong", null, owner.name),
                          getters.isOrgOwner()
                              ? h(
                                    "span",
                                    { className: "org-muted org-small" },
                                    " (you)",
                                )
                              : null,
                          h(
                              "div",
                              { className: "org-muted org-small org-num" },
                              owner.uid,
                          ),
                      ),
                      h("span", { className: "org-pill" }, "Owner"),
                      h(
                          "span",
                          {
                              className: "org-col org-muted org-small",
                              style: { width: "170px" },
                          },
                          line
                              ? `Credit ${ui.money(line.availableAmount)} of ${ui.money(creditLimit(line))}`
                              : "No credit line",
                      ),
                      canManage || canPay
                          ? h(
                                "span",
                                { className: "org-row-actions" },
                                canPay
                                    ? h(
                                          "button",
                                          {
                                              type: "button",
                                              className: "org-icon-btn",
                                              title: `Send funds to ${owner.name}`,
                                              onClick: () =>
                                                  actions.openModal(
                                                      "transfer",
                                                      owner.uid,
                                                  ),
                                          },
                                          ui.icon("send"),
                                      )
                                    : null,
                                canPay
                                    ? h(
                                          "button",
                                          {
                                              type: "button",
                                              className: "org-icon-btn",
                                              title: `Credit line for ${owner.name}`,
                                              onClick: () =>
                                                  actions.openModal(
                                                      "credit",
                                                      owner.uid,
                                                  ),
                                          },
                                          ui.icon("credit"),
                                      )
                                    : null,
                            )
                          : null,
                  );
              })()
            : null;

        const rows = members.map((member) => {
            const name = getters.getMemberName(member);
            const uid = getters.getMemberUid(member);
            const line = creditFor(member);
            const isOwner = getters.isOwnerMember(member);
            const isProtected = getters.isProtectedMember(member);

            return h(
                "div",
                { className: "org-row" },
                h("span", { className: "org-avatar" }, ui.initials(name)),
                h(
                    "span",
                    { className: "org-grow" },
                    h("strong", null, name),
                    getters.isCurrentMember(member)
                        ? h(
                              "span",
                              { className: "org-muted org-small" },
                              " (you)",
                          )
                        : null,
                    uid
                        ? h(
                              "div",
                              { className: "org-muted org-small org-num" },
                              uid,
                          )
                        : null,
                ),
                h(
                    "span",
                    { className: "org-pill" + (isOwner ? "" : " is-ok") },
                    isOwner ? "Owner" : "Member",
                ),
                h(
                    "span",
                    {
                        className: "org-col org-muted org-small",
                        style: { width: "170px" },
                    },
                    line
                        ? `Credit ${ui.money(line.availableAmount)} of ${ui.money(creditLimit(line))}`
                        : "No credit line",
                ),
                canManage || canPay
                    ? h(
                          "span",
                          { className: "org-row-actions" },
                          canPay && uid
                              ? h(
                                    "button",
                                    {
                                        type: "button",
                                        className: "org-icon-btn",
                                        title: `Send funds to ${name}`,
                                        onClick: () =>
                                            actions.openModal("transfer", uid),
                                    },
                                    ui.icon("send"),
                                )
                              : null,
                          canPay && uid
                              ? h(
                                    "button",
                                    {
                                        type: "button",
                                        className: "org-icon-btn",
                                        title: `Credit line for ${name}`,
                                        onClick: () =>
                                            actions.openModal("credit", uid),
                                    },
                                    ui.icon("credit"),
                                )
                              : null,
                          canManage && !isProtected
                              ? h(
                                    "button",
                                    {
                                        type: "button",
                                        className: "org-icon-btn is-danger",
                                        title: `Remove ${name}`,
                                        onClick: () =>
                                            actions.openModal(
                                                "remove",
                                                uid || name,
                                            ),
                                    },
                                    ui.icon("remove"),
                                )
                              : null,
                      )
                    : null,
            );
        });

        return [
            h(
                "div",
                { className: "org-split" },
                ui.card(
                    {
                        title: "Roster",
                        subtitle: `${members.length} ${members.length === 1 ? "member" : "members"}`,
                        actions: canManage
                            ? [
                                  h(
                                      "button",
                                      {
                                          type: "button",
                                          className: "org-btn is-primary",
                                          onClick: () =>
                                              actions.openModal("invite"),
                                      },
                                      ui.icon("plus"),
                                      "Invite member",
                                  ),
                              ]
                            : null,
                    },
                    h(
                        "div",
                        { className: "org-list" },
                        ...(ownerRow || rows.length
                            ? [ownerRow, ...rows].filter(Boolean)
                            : [ui.empty("No members.")]),
                    ),
                ),
                invitationsCard(invites),
            ),
        ];
    }

    Object.assign(parts, { invitationsCard, membersTab });
})();
