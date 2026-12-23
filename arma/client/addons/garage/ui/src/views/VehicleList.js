// Vehicle cards in two groups: stored in the garage, and parked nearby.
(function () {
    const GarageApp = (window.GarageApp = window.GarageApp || {});
    const { h } = GarageApp.runtime;
    const actions = GarageApp.actions;
    const { garage, nearby, session } = GarageApp.data;
    const parts = (GarageApp.parts = GarageApp.parts || {});
    const {
        distanceLabel,
        entryId,
        plateLabel,
        sameEntry,
        vehicleMeters,
        vehicleName,
        vehiclePicture,
        visibleVehicles,
    } = parts;

    function vehicleCard(vehicle, selected) {
        const id = entryId(vehicle);
        const isNearby = vehicle.entryKind === "nearby";

        return h(
            "button",
            {
                key: `${vehicle.entryKind}-${id}`,
                type: "button",
                className: sameEntry(vehicle, selected)
                    ? "garage-card is-selected"
                    : "garage-card",
                onClick: () => actions.selectEntry(vehicle.entryKind, id),
            },
            vehiclePicture(vehicle),
            h("span", { className: "garage-card-name" }, vehicleName(vehicle)),
            h(
                "span",
                { className: "garage-card-meta" },
                h(
                    "span",
                    null,
                    isNearby
                        ? `${distanceLabel(vehicle.distance)} away`
                        : `Plate ${plateLabel(vehicle.plate)}`,
                ),
                isNearby && vehicle.isEmpty === false
                    ? h("span", { className: "garage-badge is-warn" }, "Crewed")
                    : null,
            ),
            vehicleMeters(vehicle),
        );
    }

    function vehicleGroup(title, count, vehicles, total, emptyText, selected) {
        return h(
            "section",
            { className: "garage-group" },
            h(
                "div",
                { className: "garage-group-hd" },
                h("h2", null, title),
                h("span", { className: "garage-count" }, count),
            ),
            vehicles.length > 0
                ? h(
                      "div",
                      { key: "cards", className: "garage-cards" },
                      vehicles.map((vehicle) => vehicleCard(vehicle, selected)),
                  )
                : h(
                      "p",
                      { key: "empty", className: "garage-empty" },
                      total > 0
                          ? "No vehicles match your search or filter."
                          : emptyText,
                  ),
        );
    }

    function vehicleGroups(state, selected) {
        const stored = garage.vehicles || [];
        const parked = nearby.vehicles || [];

        return h(
            "main",
            {
                className: "garage-list",
                "data-preserve-scroll-id": "garage-list",
            },
            vehicleGroup(
                "Stored",
                `${session.capacityUsed} of ${session.capacityMax}`,
                visibleVehicles(stored, state),
                stored.length,
                "Nothing stored yet. Park an empty vehicle nearby, select it and store it.",
                selected,
            ),
            vehicleGroup(
                "Nearby",
                String(parked.length),
                visibleVehicles(parked, state),
                parked.length,
                "No vehicles nearby. Drive one up to the garage, then refresh.",
                selected,
            ),
        );
    }

    Object.assign(parts, { vehicleGroups });
})();
