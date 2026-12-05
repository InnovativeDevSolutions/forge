(function () {
    const OrgPortal = (window.OrgPortal = window.OrgPortal || {});
    const { h } = OrgPortal.runtime;
    const { portalData, session } = OrgPortal.data;
    const store = OrgPortal.store;
    const getters = OrgPortal.getters;
    const actions = OrgPortal.actions;
    const ui = OrgPortal.ui;

    const TABS = [
        { id: "overview", label: "Overview" },
        {
            id: "members",
            label: "Members",
            count: () => store.getMembers().length,
        },
        { id: "fleet", label: "Fleet and assets" },
        { id: "treasury", label: "Treasury" },
        { id: "settings", label: "Settings" },
    ];

    OrgPortal.componentFns = OrgPortal.componentFns || {};

    function roleLabel() {
        if (getters.isOrgOwner()) {
            return "Owner";
        }

        if (getters.isDefaultOrg() && getters.isSessionCeo()) {
            return "CEO";
        }

        return getters.formatDisplayName(session.role) || "Member";
    }

    function creditFor(member) {
        const uid = getters.getMemberUid(member);
        const name = getters.getMemberName(member);
        return store
            .getCreditLines()
            .find((line) =>
                uid && line.uid ? line.uid === uid : line.member === name,
            );
    }

    function creditLimit(line) {
        return Number(line.approvedAmount || line.amount || 0);
    }

    function header() {
        return ui.header([
            portalData.org.tag
                ? h("span", { className: "org-tag" }, portalData.org.tag)
                : null,
            h(
                "span",
                { className: "org-name" },
                portalData.org.name || "Organization",
            ),
            h("span", { className: "org-role" }, roleLabel()),
            h(
                "div",
                { className: "org-hd-stats" },
                h(
                    "div",
                    { className: "org-hd-stat" },
                    h("span", null, "Org funds"),
                    h("strong", null, ui.money(store.getFunds())),
                ),
                h(
                    "div",
                    { className: "org-hd-stat" },
                    h("span", null, "Reputation"),
                    h("strong", null, String(store.getReputation() || 0)),
                ),
            ),
        ]);
    }

    function tabs(active) {
        return h(
            "nav",
            { className: "org-tabs" },
            ...TABS.map((tab) =>
                h(
                    "button",
                    {
                        type: "button",
                        className:
                            "org-tab" + (tab.id === active ? " is-on" : ""),
                        onClick: () => store.setTab(tab.id),
                    },
                    tab.label,
                    tab.count
                        ? h(
                              "span",
                              { className: "org-count" },
                              String(tab.count()),
                          )
                        : null,
                ),
            ),
        );
    }

    // ---------------------------------------------------------------- tabs

    function overviewTab() {
        const members = store.getMembers();
        const fleet = store.getFleet();
        const activity = store.getActivity();
        const invites = store.getPendingInvites();
        const readiness = getters.getAssetReadiness();
        const damaged = fleet.filter((unit) => ui.damageOf(unit) >= 25);

        const attention = [
            getters.isDefaultOrg()
                ? h(
                      "div",
                      { className: "org-row" },
                      h("span", { className: "org-dot" }),
                      h(
                          "span",
                          { className: "org-grow" },
                          "You're in the default organization",
                      ),
                      h(
                          "button",
                          {
                              type: "button",
                              className: "org-btn is-primary",
                              onClick: () =>
                                  window.RegistryApp.store.setView("create"),
                          },
                          "Register your own",
                      ),
                  )
                : null,
            ...damaged.map((unit) =>
                h(
                    "div",
                    { className: "org-row" },
                    h("span", { className: "org-dot is-warn" }),
                    h(
                        "span",
                        { className: "org-grow" },
                        `${unit.name} is damaged`,
                    ),
                    h(
                        "span",
                        { className: "org-pill is-warn" },
                        ui.damageOf(unit) + "%",
                    ),
                ),
            ),
            ...store
                .getCreditLines()
                .filter((line) => Number(line.amountDue) > 0)
                .map((line) =>
                    h(
                        "div",
                        { className: "org-row" },
                        h("span", { className: "org-dot" }),
                        h(
                            "span",
                            { className: "org-grow" },
                            `${line.member} owes ${ui.money(line.amountDue)} on credit`,
                        ),
                    ),
                ),
            ...invites.map((invite) =>
                h(
                    "div",
                    { className: "org-row" },
                    h("span", { className: "org-dot" }),
                    h(
                        "span",
                        { className: "org-grow" },
                        `Invitation from ${invite.orgName || "an organization"}`,
                    ),
                    h(
                        "button",
                        {
                            type: "button",
                            className: "org-btn",
                            onClick: () => store.setTab("members"),
                        },
                        "View",
                    ),
                ),
            ),
        ].filter(Boolean);

        return [
            h(
                "div",
                { className: "org-grid4" },
                ui.kpi(
                    "Org funds",
                    ui.shortMoney(store.getFunds()),
                    "Treasury balance",
                ),
                ui.kpi("Reputation", String(store.getReputation() || 0)),
                ui.kpi("Members", String(members.length)),
                ui.kpi(
                    "Fleet readiness",
                    readiness === null ? "No fleet" : readiness + "%",
                    fleet.length
                        ? `${damaged.length} of ${fleet.length} damaged`
                        : "",
                ),
            ),
            h(
                "div",
                { className: "org-split" },
                ui.card(
                    { title: "Activity", subtitle: "Latest org events" },
                    h(
                        "div",
                        { className: "org-list" },
                        ...(activity.length
                            ? activity.map((item) =>
                                  h(
                                      "div",
                                      { className: "org-row" },
                                      h(
                                          "span",
                                          { className: "org-time" },
                                          item.time || "",
                                      ),
                                      h(
                                          "span",
                                          { className: "org-grow" },
                                          item.text || "",
                                      ),
                                  ),
                              )
                            : [ui.empty("No activity yet.")]),
                    ),
                ),
                ui.card(
                    { title: "Needs attention" },
                    h(
                        "div",
                        { className: "org-list" },
                        ...(attention.length
                            ? attention
                            : [ui.empty("Nothing needs attention.")]),
                    ),
                ),
            ),
        ];
    }

    function membersTab() {
        const members = store.getMembers();
        const invites = store.getPendingInvites();
        const canManage = getters.canManageMembers();
        const canPay = getters.canManageTreasury();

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
                        ...(rows.length ? rows : [ui.empty("No members.")]),
                    ),
                ),
                invitationsCard(invites),
            ),
        ];
    }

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

    function statusPill(status) {
        const text = getters.formatDisplayName(status) || "Unknown";
        const key = text.toLowerCase();
        const tone =
            key === "ready" || key === "available" || key === "operational"
                ? " is-ok"
                : key === "damaged" || key === "repairing"
                  ? " is-warn"
                  : key === "destroyed" || key === "lost"
                    ? " is-danger"
                    : "";
        return h(
            "span",
            { className: "org-pill" + tone, style: { width: "80px" } },
            text,
        );
    }

    function fleetTab() {
        const fleet = store.getFleet();
        const assets = store.getAssets();

        return [
            h(
                "div",
                { className: "org-split is-even" },
                ui.card(
                    {
                        title: "Fleet",
                        subtitle: `${fleet.length} ${fleet.length === 1 ? "vehicle" : "vehicles"}`,
                    },
                    h(
                        "div",
                        { className: "org-list" },
                        ...(fleet.length
                            ? fleet.map((unit) => {
                                  const health = 100 - ui.damageOf(unit);
                                  return h(
                                      "div",
                                      { className: "org-row" },
                                      h(
                                          "span",
                                          { className: "org-grow" },
                                          h(
                                              "strong",
                                              null,
                                              unit.name || "Vehicle",
                                          ),
                                          h(
                                              "div",
                                              {
                                                  className:
                                                      "org-muted org-small",
                                              },
                                              getters.formatVehicleType(
                                                  unit.type,
                                              ),
                                          ),
                                      ),
                                      h(
                                          "span",
                                          {
                                              className:
                                                  "org-bar" +
                                                  (health <= 75
                                                      ? " is-warn"
                                                      : ""),
                                              title: `Health ${health}%`,
                                          },
                                          h("i", {
                                              style: { width: health + "%" },
                                          }),
                                      ),
                                      h(
                                          "span",
                                          {
                                              className:
                                                  "org-col org-muted org-small org-num",
                                              style: { width: "72px" },
                                          },
                                          `${health}% health`,
                                      ),
                                      statusPill(unit.status),
                                  );
                              })
                            : [ui.empty("The organization has no vehicles.")]),
                    ),
                ),
                ui.card(
                    { title: "Assets", subtitle: "Supplies and equipment" },
                    h(
                        "div",
                        { className: "org-list" },
                        ...(assets.length
                            ? assets.map((asset) =>
                                  h(
                                      "div",
                                      { className: "org-row" },
                                      h(
                                          "span",
                                          { className: "org-grow" },
                                          asset.name || "Asset",
                                          h(
                                              "div",
                                              {
                                                  className:
                                                      "org-muted org-small",
                                              },
                                              getters.formatAssetType(
                                                  asset.type,
                                              ),
                                          ),
                                      ),
                                      h(
                                          "strong",
                                          { className: "org-num" },
                                          String(asset.quantity || 0),
                                      ),
                                  ),
                              )
                            : [ui.empty("The organization has no assets.")]),
                    ),
                ),
            ),
        ];
    }

    function treasuryTab() {
        const lines = store.getCreditLines();
        const canPay = getters.canManageTreasury();
        const sum = (pick) =>
            lines.reduce((total, line) => total + (Number(pick(line)) || 0), 0);

        return [
            h(
                "div",
                { className: "org-grid4" },
                ui.kpi("Org funds", ui.money(store.getFunds())),
                ui.kpi(
                    "Credit issued",
                    ui.money(sum(creditLimit)),
                    `${lines.length} credit ${lines.length === 1 ? "line" : "lines"}`,
                ),
                ui.kpi(
                    "Credit available",
                    ui.money(sum((line) => line.availableAmount)),
                ),
                ui.kpi(
                    "Owed to the org",
                    ui.money(sum((line) => line.amountDue)),
                ),
            ),
            canPay
                ? h(
                      "div",
                      { className: "org-btn-row" },
                      h(
                          "button",
                          {
                              type: "button",
                              className: "org-btn is-primary",
                              onClick: () => actions.openModal("payroll"),
                          },
                          "Run payroll",
                      ),
                      h(
                          "button",
                          {
                              type: "button",
                              className: "org-btn",
                              onClick: () => actions.openModal("transfer"),
                          },
                          "Send funds to a member",
                      ),
                      h(
                          "button",
                          {
                              type: "button",
                              className: "org-btn",
                              onClick: () => actions.openModal("credit"),
                          },
                          "Issue credit line",
                      ),
                  )
                : h(
                      "div",
                      { className: "org-note" },
                      "Only the owner or a leader can pay out or issue credit from the treasury.",
                  ),
            ui.card(
                {
                    title: "Credit lines",
                    subtitle: "Money members can draw from the treasury",
                    className: "is-grow",
                },
                h(
                    "div",
                    { className: "org-list" },
                    ...(lines.length
                        ? [
                              h(
                                  "div",
                                  { className: "org-row is-head" },
                                  h(
                                      "span",
                                      { className: "org-grow" },
                                      "Member",
                                  ),
                                  h(
                                      "span",
                                      {
                                          className: "org-col",
                                          style: { width: "120px" },
                                      },
                                      "Limit",
                                  ),
                                  h(
                                      "span",
                                      {
                                          className: "org-col",
                                          style: { width: "120px" },
                                      },
                                      "Available",
                                  ),
                                  h(
                                      "span",
                                      {
                                          className: "org-col",
                                          style: { width: "120px" },
                                      },
                                      "Owed",
                                  ),
                                  h(
                                      "span",
                                      {
                                          className: "org-col",
                                          style: { width: "60px" },
                                      },
                                      "Rate",
                                  ),
                              ),
                              ...lines.map((line) =>
                                  h(
                                      "div",
                                      { className: "org-row" },
                                      h(
                                          "strong",
                                          { className: "org-grow" },
                                          line.member || "Member",
                                      ),
                                      h(
                                          "span",
                                          {
                                              className: "org-col org-num",
                                              style: { width: "120px" },
                                          },
                                          ui.money(creditLimit(line)),
                                      ),
                                      h(
                                          "span",
                                          {
                                              className: "org-col org-num",
                                              style: { width: "120px" },
                                          },
                                          ui.money(line.availableAmount),
                                      ),
                                      h(
                                          "span",
                                          {
                                              className: "org-col org-num",
                                              style: { width: "120px" },
                                          },
                                          ui.money(line.amountDue),
                                      ),
                                      h(
                                          "span",
                                          {
                                              className: "org-col",
                                              style: { width: "60px" },
                                          },
                                          ui.percent(line.interestRate),
                                      ),
                                  ),
                              ),
                          ]
                        : [ui.empty("No credit lines yet.")]),
                ),
            ),
        ];
    }

    function settingsTab() {
        const org = portalData.org;
        const membership = getters.canLeaveOrg()
            ? h(
                  "div",
                  { className: "org-row" },
                  h(
                      "span",
                      { className: "org-grow" },
                      `Leave ${org.name}. You can only come back by invite.`,
                  ),
                  h(
                      "button",
                      {
                          type: "button",
                          className: "org-btn",
                          onClick: () => actions.openModal("leave"),
                      },
                      "Leave organization",
                  ),
              )
            : getters.isDefaultOrg()
              ? // Default-org leaders/CEOs see this portal instead of the
                // hub, so registering a new organization has to live here.
                h(
                    "div",
                    { className: "org-row" },
                    h(
                        "span",
                        { className: "org-grow" },
                        "Start your own organization for $50,000 from your personal funds. You'll leave the default organization and become its owner.",
                    ),
                    h(
                        "button",
                        {
                            type: "button",
                            className: "org-btn is-primary",
                            onClick: () =>
                                window.RegistryApp.store.setView("create"),
                        },
                        "Register organization",
                    ),
                )
              : h(
                    "div",
                    { className: "org-row" },
                    h(
                        "span",
                        { className: "org-grow org-muted" },
                        "The owner can't leave. Disband the organization instead.",
                    ),
                );

        return [
            h(
                "div",
                { className: "org-split is-even is-auto" },
                ui.card(
                    { title: "Organization" },
                    h(
                        "dl",
                        { className: "org-facts" },
                        h("dt", null, "Name"),
                        h("dd", null, org.name || ""),
                        h("dt", null, "Tag"),
                        h("dd", null, org.tag || ""),
                        h("dt", null, "Owner"),
                        h("dd", null, org.owner || ""),
                        h("dt", null, "Status"),
                        h("dd", null, org.status || ""),
                        h("dt", null, "Headquarters"),
                        h("dd", null, org.headquarters || ""),
                    ),
                ),
                ui.card({ title: "Membership" }, membership),
            ),
            getters.canDisbandOrg()
                ? ui.card(
                      { title: "Danger zone", className: "is-danger" },
                      h(
                          "div",
                          { className: "org-row" },
                          h(
                              "span",
                              { className: "org-grow" },
                              `Disbanding removes the organization for all ${store.getMembers().length} members. It can't be undone.`,
                          ),
                          h(
                              "button",
                              {
                                  type: "button",
                                  className: "org-btn is-danger",
                                  onClick: () => actions.openModal("disband"),
                              },
                              "Disband organization",
                          ),
                      ),
                  )
                : null,
        ];
    }

    function disbandedBody() {
        return h(
            "div",
            { className: "org-hub is-single" },
            ui.card(
                null,
                h("h2", null, `${portalData.org.name} was disbanded`),
                h(
                    "p",
                    null,
                    "Its members, treasury, fleet and assets are no longer available.",
                ),
                h(
                    "div",
                    null,
                    h(
                        "button",
                        {
                            type: "button",
                            className: "org-btn is-primary",
                            onClick: () =>
                                window.RegistryApp.bridge.returnToHub(
                                    "Organization disbanded.",
                                ),
                        },
                        "Continue",
                    ),
                ),
            ),
        );
    }

    const VIEWS = {
        overview: overviewTab,
        members: membersTab,
        fleet: fleetTab,
        treasury: treasuryTab,
        settings: settingsTab,
    };

    OrgPortal.componentFns.PortalView = function PortalView() {
        if (store.getOrgDisbanded()) {
            return h(
                "div",
                { className: "org-app" },
                header(),
                disbandedBody(),
            );
        }

        const active = VIEWS[store.getTab()] ? store.getTab() : "overview";
        return h(
            "div",
            { className: "org-app" },
            header(),
            tabs(active),
            h("main", { className: "org-body" }, ...VIEWS[active]()),
        );
    };

    OrgPortal.componentFns.InvitationsCard = invitationsCard;
})();
