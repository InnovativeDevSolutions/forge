// Org portal Fleet and assets tab.
(function () {
    const OrgPortal = (window.OrgPortal = window.OrgPortal || {});
    const { h } = OrgPortal.runtime;
    const store = OrgPortal.store;
    const getters = OrgPortal.getters;
    const ui = OrgPortal.ui;
    const parts = (OrgPortal.portalParts = OrgPortal.portalParts || {});
    const { statusPill } = parts;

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

    Object.assign(parts, { fleetTab });
})();
