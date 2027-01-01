// Org portal Overview tab.
(function () {
    const OrgPortal = (window.OrgPortal = window.OrgPortal || {});
    const { h } = OrgPortal.runtime;
    const store = OrgPortal.store;
    const getters = OrgPortal.getters;
    const ui = OrgPortal.ui;
    const parts = (OrgPortal.portalParts = OrgPortal.portalParts || {});
    const { creditLimit } = parts;

    // One row per faction: a bar from -100 to 100 around a neutral centre.
    function standingRow(entry) {
        const value = Math.max(-100, Math.min(100, Number(entry.value) || 0));
        const tier = entry.tier || "Neutral";
        const tone =
            tier === "Trusted" || tier === "Friendly"
                ? "is-ok"
                : tier === "Hostile"
                  ? "is-danger"
                  : tier === "Unfriendly"
                    ? "is-warn"
                    : "";
        const half = Math.abs(value) / 2;
        return h(
            "div",
            { className: "org-row org-standing" },
            h(
                "span",
                { className: "org-standing-name" },
                entry.label || entry.faction,
            ),
            h(
                "span",
                { className: "org-standing-bar" },
                h("span", {
                    className: `org-standing-fill ${value < 0 ? "is-negative" : ""}`,
                    style:
                        value < 0
                            ? { left: "", right: "50%", width: `${half}%` }
                            : { left: "50%", right: "", width: `${half}%` },
                }),
            ),
            h(
                "span",
                { className: "org-standing-value" },
                (value > 0 ? "+" : "") + value,
            ),
            h("span", { className: `org-pill ${tone}` }, tier),
        );
    }

    // What the player can still spend on the organization's account and owes
    // it. Members only get their own credit line.
    function creditCard() {
        const line = store.getCreditLines()[0];
        return ui.card(
            {
                title: "My credit",
                subtitle: "Pay with it at stores, pay it back in the bank app",
            },
            line
                ? h(
                      "dl",
                      { className: "org-facts" },
                      h("dt", null, "Available"),
                      h("dd", null, ui.money(line.availableAmount)),
                      h("dt", null, "Limit"),
                      h("dd", null, ui.money(creditLimit(line))),
                      h("dt", null, "Owed"),
                      h("dd", null, ui.money(line.amountDue)),
                      h("dt", null, "Interest"),
                      h("dd", null, ui.percent(line.interestRate)),
                  )
                : ui.empty("You have no credit line."),
        );
    }

    // For members of the default organization: how to get another one.
    function joinCards(invites) {
        return h(
            "div",
            { className: "org-split is-even is-auto" },
            window.RegistryApp.componentFns.RegisterCard(),
            parts.invitationsCard(invites),
        );
    }

    function overviewTab() {
        const canManage = getters.canManage();
        const members = store.getMembers();
        const fleet = store.getFleet();
        const activity = store.getActivity();
        const invites = store.getPendingInvites();
        const readiness = getters.getAssetReadiness();
        const damaged = fleet.filter((unit) => ui.damageOf(unit) >= 25);

        const attention = [
            canManage && getters.isDefaultOrg()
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
            ...(canManage ? store.getCreditLines() : [])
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
            ...(canManage ? invites : []).map((invite) =>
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

        const join =
            !canManage && getters.isDefaultOrg() ? joinCards(invites) : null;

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
            invites.length ? join : null,
            h(
                "div",
                { className: "org-split" },
                !canManage
                    ? creditCard()
                    : ui.card(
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
            store.getStandings().length
                ? ui.card(
                      {
                          title: "Faction standing",
                          subtitle:
                              "Changes with contracts and conduct; drifts back toward neutral over time",
                      },
                      h(
                          "div",
                          { className: "org-list" },
                          ...store.getStandings().map(standingRow),
                      ),
                  )
                : null,
            invites.length ? null : join,
        ];
    }

    Object.assign(parts, { overviewTab });
})();
