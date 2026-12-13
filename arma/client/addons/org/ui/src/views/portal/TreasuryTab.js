// Org portal Treasury tab: funds, payroll, transfers and credit lines.
(function () {
    const OrgPortal = (window.OrgPortal = window.OrgPortal || {});
    const { h } = OrgPortal.runtime;
    const store = OrgPortal.store;
    const getters = OrgPortal.getters;
    const actions = OrgPortal.actions;
    const ui = OrgPortal.ui;
    const parts = (OrgPortal.portalParts = OrgPortal.portalParts || {});
    const { creditLimit } = parts;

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

    Object.assign(parts, { treasuryTab });
})();
