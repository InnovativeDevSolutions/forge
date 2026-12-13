// Org portal Overview tab.
(function () {
    const OrgPortal = (window.OrgPortal = window.OrgPortal || {});
    const { h } = OrgPortal.runtime;
    const store = OrgPortal.store;
    const getters = OrgPortal.getters;
    const ui = OrgPortal.ui;
    const parts = (OrgPortal.portalParts = OrgPortal.portalParts || {});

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

    Object.assign(parts, { overviewTab });
})();
