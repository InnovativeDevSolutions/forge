// Org portal Settings tab.
(function () {
    const OrgPortal = (window.OrgPortal = window.OrgPortal || {});
    const { h } = OrgPortal.runtime;
    const { portalData } = OrgPortal.data;
    const store = OrgPortal.store;
    const getters = OrgPortal.getters;
    const actions = OrgPortal.actions;
    const ui = OrgPortal.ui;
    const parts = (OrgPortal.portalParts = OrgPortal.portalParts || {});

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
              ? h(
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
                        ...(getters.hasHeadquarters()
                            ? [
                                  h("dt", null, "Headquarters"),
                                  h("dd", null, getters.getOfficeLabel()),
                              ]
                            : []),
                    ),
                ),
                // Members of the default organization have this on Overview.
                getters.canManage() || !getters.isDefaultOrg()
                    ? ui.card({ title: "Membership" }, membership)
                    : null,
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

    Object.assign(parts, { settingsTab });
})();
