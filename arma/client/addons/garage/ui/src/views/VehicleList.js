// Vehicle lists: stored and nearby vehicles, one row each.
(function () {
    const GarageApp = (window.GarageApp = window.GarageApp || {});
    const { h } = GarageApp.runtime;
    const actions = GarageApp.actions;
    const { nearby } = GarageApp.data;
    const parts = (GarageApp.parts = GarageApp.parts || {});
    const { pct, categoryLabel, distanceLabel, plateLabel, sameEntry, meter } =
        parts;

    function vehicleItem(vehicle, currentSelection) {
        const id =
            vehicle.entryKind === "stored"
                ? String(vehicle.plate || "")
                : String(vehicle.netId || "");
        const isNearby = vehicle.entryKind === "nearby";

        return h(
            "button",
            {
                type: "button",
                className: sameEntry(vehicle, currentSelection)
                    ? "garage-vehicle-item is-selected"
                    : "garage-vehicle-item",
                onClick: () => actions.selectEntry(vehicle.entryKind, id),
            },
            h(
                "div",
                { className: "garage-vehicle-item-head" },
                h(
                    "div",
                    { className: "garage-vehicle-copy" },
                    h(
                        "span",
                        { className: "garage-vehicle-title" },
                        vehicle.displayName || vehicle.classname || "Vehicle",
                    ),
                    h(
                        "span",
                        { className: "garage-vehicle-meta" },
                        isNearby
                            ? `Nearby ${distanceLabel(vehicle.distance)}`
                            : `Plate ${plateLabel(vehicle.plate)}`,
                    ),
                ),
                h(
                    "span",
                    {
                        className:
                            isNearby && vehicle.isEmpty === false
                                ? "garage-badge is-warning"
                                : "garage-badge",
                    },
                    isNearby
                        ? vehicle.isEmpty === false
                            ? "Crewed"
                            : "Empty"
                        : categoryLabel(vehicle.category),
                ),
            ),
            h(
                "div",
                { className: "garage-inline-meters" },
                meter("Health", pct(vehicle.health), "health"),
                meter("Fuel", pct(vehicle.fuel), "fuel"),
            ),
        );
    }

    function vehicleList(title, eyebrow, scrollId, vehicles, currentSelection) {
        return h(
            "section",
            { className: "garage-card garage-list-card" },
            h(
                "div",
                { className: "garage-card-header" },
                h(
                    "div",
                    null,
                    h("span", { className: "garage-eyebrow" }, eyebrow),
                    h("h2", { className: "garage-section-title" }, title),
                ),
                h(
                    "span",
                    { className: "garage-pill" },
                    `${vehicles.length} ${vehicles.length === 1 ? "Vehicle" : "Vehicles"}`,
                ),
            ),
            h(
                "div",
                {
                    className: "garage-card-body garage-scroll-body",
                    "data-preserve-scroll-id": scrollId,
                },
                vehicles.length > 0
                    ? vehicles.map((vehicle) =>
                          vehicleItem(vehicle, currentSelection),
                      )
                    : h(
                          "div",
                          { className: "garage-empty-state" },
                          h(
                              "h3",
                              { className: "garage-empty-title" },
                              "No matching vehicles",
                          ),
                          h(
                              "p",
                              { className: "garage-empty-copy" },
                              "Adjust the current search or category filter to view more records.",
                          ),
                      ),
            ),
        );
    }

    Object.assign(parts, { vehicleItem, vehicleList });
})();
