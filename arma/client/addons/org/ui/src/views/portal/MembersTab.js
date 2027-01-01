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

    function creditColumn(line) {
        return h(
            "span",
            {
                className: "org-col org-muted org-small",
                style: { width: "170px" },
            },
            line
                ? `Credit ${ui.money(line.availableAmount)} of ${ui.money(creditLimit(line))}`
                : "No credit line",
        );
    }

    function membersTab() {
        const members = store.getMembers();
        const owner = getters.getOwner();
        const invites = store.getPendingInvites();
        const canManage = getters.canManage();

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
                          canManage
                              ? h(
                                    "div",
                                    {
                                        className:
                                            "org-muted org-small org-num",
                                    },
                                    owner.uid,
                                )
                              : null,
                      ),
                      h("span", { className: "org-pill" }, "Owner"),
                      canManage ? creditColumn(line) : null,
                      canManage
                          ? h(
                                "span",
                                { className: "org-row-actions" },
                                h(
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
                                ),
                                h(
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
                                ),
                            )
                          : null,
                  );
              })()
            : null;

        const rows = members.map((member) => {
            const name = getters.getMemberName(member);
            const uid = getters.getMemberUid(member);
            const line = creditFor(member);
            const isSelf = getters.isCurrentMember(member);

            return h(
                "div",
                { className: "org-row" },
                h("span", { className: "org-avatar" }, ui.initials(name)),
                h(
                    "span",
                    { className: "org-grow" },
                    h("strong", null, name),
                    isSelf
                        ? h(
                              "span",
                              { className: "org-muted org-small" },
                              " (you)",
                          )
                        : null,
                    canManage && uid
                        ? h(
                              "div",
                              { className: "org-muted org-small org-num" },
                              uid,
                          )
                        : null,
                ),
                h("span", { className: "org-pill is-ok" }, "Member"),
                canManage ? creditColumn(line) : null,
                canManage
                    ? h(
                          "span",
                          { className: "org-row-actions" },
                          uid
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
                          uid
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
                          !isSelf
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

        // Members answer invitations on the overview.
        return [
            h(
                "div",
                { className: canManage ? "org-split" : "org-split is-single" },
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
                canManage ? invitationsCard(invites) : null,
            ),
        ];
    }

    Object.assign(parts, { invitationsCard, membersTab });
})();
