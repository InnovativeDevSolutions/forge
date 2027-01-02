// Detail panel: the selected vehicle's picture, condition and damage, with
// its actions pinned to the bottom.
(function () {
    const GarageApp = (window.GarageApp = window.GarageApp || {});
    const { h } = GarageApp.runtime;
    const actions = GarageApp.actions;
    const { session } = GarageApp.data;
    const parts = (GarageApp.parts = GarageApp.parts || {});
    const {
        categoryLabel,
        damagedParts,
        distanceLabel,
        plateLabel,
        vehicleMeters,
        vehicleName,
        vehiclePicture,
    } = parts;

    const MAX_DAMAGE_ROWS = 8;

    function damageList(vehicle) {
        const rows = damagedParts(vehicle.hitPoints);
        const hidden = rows.length - MAX_DAMAGE_ROWS;

        return h(
            "div",
            { className: "garage-damage" },
            h("h3", null, "Damage"),
            rows.length === 0
                ? h("p", { className: "garage-note" }, "No damaged parts.")
                : rows
                      .slice(0, MAX_DAMAGE_ROWS)
                      .map((row) =>
                          h(
                              "div",
                              { className: "garage-damage-row" },
                              h("span", null, row.label),
                              h("strong", null, `${row.percent}%`),
                          ),
                      ),
            hidden > 0
                ? h("p", { className: "garage-note" }, `And ${hidden} more.`)
                : null,
        );
    }

    function button(label, isPrimary, disabled, onClick) {
        return h(
            "button",
            {
                type: "button",
                className: isPrimary ? "garage-btn is-primary" : "garage-btn",
                disabled,
                onClick,
            },
            label,
        );
    }

    function storedActions(pending) {
        return [
            button(
                pending === "retrieve" ? "Retrieving..." : "Retrieve vehicle",
                true,
                Boolean(pending) || session.spawnBlocked,
                () => actions.requestRetrieveSelected(),
            ),
            h(
                "p",
                { className: "garage-note" },
                session.spawnBlocked
                    ? "The spawn lane is blocked. Clear it, then refresh."
                    : "Retrieve it to refuel, repair or rearm it.",
            ),
        ];
    }

    function nearbyActions(vehicle, pending) {
        const isCrewed = vehicle.isEmpty === false;
        const isFull = session.capacityUsed >= session.capacityMax;
        const isBusy = Boolean(pending);
        const isOthers = Boolean(vehicle.isOthers);

        return [
            button(
                pending === "store" ? "Storing..." : "Store vehicle",
                true,
                isBusy || isCrewed || isOthers,
                () => actions.requestStoreSelected(),
            ),
            h(
                "div",
                { className: "garage-services" },
                button(
                    pending === "refuel" ? "Refueling..." : "Refuel",
                    false,
                    isBusy || Number(vehicle.fuel || 0) >= 0.999,
                    () => actions.requestRefuelSelected(),
                ),
                button(
                    pending === "repair" ? "Repairing..." : "Repair",
                    false,
                    isBusy || Number(vehicle.health || 0) >= 0.999,
                    () => actions.requestRepairSelected(),
                ),
                button(
                    pending === "rearm" ? "Rearming..." : "Rearm",
                    false,
                    isBusy,
                    () => actions.requestRearmSelected(),
                ),
            ),
            h(
                "p",
                { className: "garage-note" },
                isOthers
                    ? "It belongs to another player. Only they can store it."
                    : isCrewed
                      ? "Everyone must get out before it can be stored."
                      : isFull
                        ? "The garage is full. Retrieve a vehicle to free a slot."
                        : "Fuel, repairs and ammo are billed to your organization.",
            ),
        ];
    }

    function detailPanel(vehicle, state) {
        if (!vehicle) {
            return h(
                "aside",
                { key: "none", className: "garage-detail is-empty" },
                h("p", { className: "garage-empty" }, "Select a vehicle."),
            );
        }

        const isStored = vehicle.entryKind === "stored";
        const pending = String(state.pendingAction || "");
        const facts = [
            categoryLabel(vehicle.category),
            isStored ? "Stored" : `${distanceLabel(vehicle.distance)} away`,
            isStored || vehicle.plate
                ? `Plate ${plateLabel(vehicle.plate)}`
                : "",
        ].filter(Boolean);

        return h(
            "aside",
            { key: "vehicle", className: "garage-detail" },
            h(
                "div",
                {
                    className: "garage-detail-body",
                    "data-preserve-scroll-id": "garage-detail",
                },
                vehiclePicture(vehicle),
                h("h2", null, vehicleName(vehicle)),
                h("p", { className: "garage-facts" }, facts.join(" | ")),
                vehicleMeters(vehicle),
                damageList(vehicle),
            ),
            h(
                "div",
                {
                    key: isStored ? "stored" : "nearby",
                    className: "garage-actions",
                },
                isStored
                    ? storedActions(pending)
                    : nearbyActions(vehicle, pending),
            ),
        );
    }

    Object.assign(parts, { detailPanel });
})();
