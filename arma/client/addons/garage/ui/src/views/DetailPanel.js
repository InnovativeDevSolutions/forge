// Detail panel: the selected vehicle's condition, fuel, damage and the
// store or retrieve buttons.
(function () {
    const GarageApp = (window.GarageApp = window.GarageApp || {});
    const { h } = GarageApp.runtime;
    const store = GarageApp.store;
    const actions = GarageApp.actions;
    const { garage } = GarageApp.data;
    const { nearby } = GarageApp.data;
    const { session } = GarageApp.data;
    const parts = (GarageApp.parts = GarageApp.parts || {});
    const {
        pct,
        categoryLabel,
        distanceLabel,
        plateLabel,
        statusLabel,
        normalizeHitPointLabel,
        stat,
        meter,
    } = parts;

    function hitPointRows(hitPoints) {
        const rows = (Array.isArray(hitPoints) ? hitPoints : [])
            .slice()
            .sort(
                (left, right) =>
                    Number(right.value || 0) - Number(left.value || 0),
            )
            .slice(0, 6)
            .filter((row) => Number(row.value || 0) > 0);

        if (rows.length === 0) {
            return h(
                "div",
                { className: "garage-empty-inline" },
                "No subsystem damage reported.",
            );
        }

        return h(
            "div",
            { className: "garage-hitpoint-grid" },
            rows.map((row) =>
                h(
                    "div",
                    { className: "garage-hitpoint-row" },
                    h(
                        "div",
                        { className: "garage-hitpoint-copy" },
                        h(
                            "span",
                            { className: "garage-hitpoint-name" },
                            normalizeHitPointLabel(row.name) || "Subsystem",
                        ),
                        row.selection
                            ? h(
                                  "span",
                                  { className: "garage-hitpoint-selection" },
                                  row.selection,
                              )
                            : null,
                    ),
                    h(
                        "span",
                        { className: "garage-hitpoint-value" },
                        `${Math.round(Number(row.value || 0) * 100)}%`,
                    ),
                ),
            ),
        );
    }

    function detailPanel(currentSelection, state) {
        if (!currentSelection) {
            return h(
                "section",
                { className: "garage-card garage-detail-card" },
                h(
                    "div",
                    { className: "garage-card-header" },
                    h(
                        "div",
                        null,
                        h("span", { className: "garage-eyebrow" }, "Selection"),
                        h(
                            "h2",
                            { className: "garage-section-title" },
                            "Vehicle Detail",
                        ),
                    ),
                ),
                h(
                    "div",
                    { className: "garage-card-body garage-detail-empty" },
                    h(
                        "h3",
                        { className: "garage-empty-title" },
                        "Select a vehicle",
                    ),
                    h(
                        "p",
                        { className: "garage-empty-copy" },
                        "Choose a stored record to retrieve or a nearby vehicle to store.",
                    ),
                ),
            );
        }

        const isStored = currentSelection.entryKind === "stored";
        const pendingAction = String(state.pendingAction || "");
        const isBusy = Boolean(pendingAction);
        const canRetrieve = isStored && !session.spawnBlocked && !isBusy;
        const canStore =
            !isStored && currentSelection.isEmpty !== false && !isBusy;
        const canRefuel =
            !isStored && Number(currentSelection.fuel || 0) < 0.999 && !isBusy;
        const canRepair =
            !isStored &&
            Number(currentSelection.health || 0) < 0.999 &&
            !isBusy;
        const canRearm = !isStored && !isBusy;

        return h(
            "section",
            { className: "garage-card garage-detail-card" },
            h(
                "div",
                { className: "garage-card-header" },
                h(
                    "div",
                    null,
                    h(
                        "span",
                        { className: "garage-eyebrow" },
                        isStored ? "Stored Record" : "Nearby Vehicle",
                    ),
                    h(
                        "h2",
                        { className: "garage-section-title" },
                        currentSelection.displayName ||
                            currentSelection.classname ||
                            "Vehicle",
                    ),
                ),
                h(
                    "span",
                    {
                        className:
                            currentSelection.entryKind === "nearby" &&
                            currentSelection.isEmpty === false
                                ? "garage-badge is-warning"
                                : "garage-badge",
                    },
                    isStored
                        ? `Plate ${plateLabel(currentSelection.plate)}`
                        : currentSelection.isEmpty === false
                          ? "Crewed"
                          : "Ready",
                ),
            ),
            h(
                "div",
                { className: "garage-card-body garage-detail-body" },
                h(
                    "div",
                    { className: "garage-detail-grid" },
                    h(
                        "div",
                        { className: "garage-detail-copy" },
                        h(
                            "div",
                            { className: "garage-detail-meta" },
                            stat(
                                "Category",
                                categoryLabel(currentSelection.category),
                            ),
                            stat(
                                "Status",
                                statusLabel(currentSelection),
                                currentSelection.entryKind === "nearby" &&
                                    currentSelection.isEmpty === false
                                    ? "danger"
                                    : "",
                            ),
                            stat(
                                isStored ? "Record" : "Distance",
                                isStored
                                    ? plateLabel(currentSelection.plate)
                                    : distanceLabel(currentSelection.distance),
                                isStored ? "" : "accent",
                            ),
                        ),
                        h(
                            "div",
                            { className: "garage-meter-stack" },
                            meter(
                                "Health",
                                pct(currentSelection.health),
                                "health",
                            ),
                            meter("Fuel", pct(currentSelection.fuel), "fuel"),
                        ),
                        h(
                            "div",
                            { className: "garage-action-row" },
                            isStored
                                ? h(
                                      "button",
                                      {
                                          type: "button",
                                          className:
                                              "garage-btn garage-btn-primary",
                                          disabled: !canRetrieve,
                                          onClick: () =>
                                              actions.requestRetrieveSelected(),
                                      },
                                      pendingAction === "retrieve"
                                          ? "Retrieving..."
                                          : "Retrieve Vehicle",
                                  )
                                : h(
                                      "button",
                                      {
                                          type: "button",
                                          className:
                                              "garage-btn garage-btn-primary",
                                          disabled: !canStore,
                                          onClick: () =>
                                              actions.requestStoreSelected(),
                                      },
                                      pendingAction === "store"
                                          ? "Storing..."
                                          : "Store Vehicle",
                                  ),
                            h(
                                "button",
                                {
                                    type: "button",
                                    className:
                                        "garage-btn garage-btn-secondary",
                                    disabled: !canRefuel,
                                    onClick: () =>
                                        actions.requestRefuelSelected(),
                                },
                                pendingAction === "refuel"
                                    ? "Refueling..."
                                    : "Refuel",
                            ),
                            h(
                                "button",
                                {
                                    type: "button",
                                    className:
                                        "garage-btn garage-btn-secondary",
                                    disabled: !canRepair,
                                    onClick: () =>
                                        actions.requestRepairSelected(),
                                },
                                pendingAction === "repair"
                                    ? "Repairing..."
                                    : "Repair",
                            ),
                            h(
                                "button",
                                {
                                    type: "button",
                                    className:
                                        "garage-btn garage-btn-secondary",
                                    disabled: !canRearm,
                                    onClick: () =>
                                        actions.requestRearmSelected(),
                                },
                                pendingAction === "rearm"
                                    ? "Rearming..."
                                    : "Rearm",
                            ),
                            h(
                                "button",
                                {
                                    type: "button",
                                    className:
                                        "garage-btn garage-btn-secondary garage-action-refresh",
                                    disabled: isBusy,
                                    onClick: () => actions.refreshGarage(),
                                },
                                "Refresh",
                            ),
                        ),
                        h(
                            "p",
                            { className: "garage-detail-note" },
                            isStored
                                ? session.spawnBlocked
                                    ? "The garage spawn lane is currently blocked."
                                    : "Retrieve this stored vehicle into the active spawn lane before refuel, rearm, or repair service."
                                : currentSelection.isEmpty === false
                                  ? "Only empty nearby vehicles can be stored."
                                  : "Store this nearby vehicle or request organization-billed refuel, rearm, and repair service.",
                        ),
                    ),
                    h(
                        "div",
                        { className: "garage-detail-subsystems" },
                        h(
                            "div",
                            { className: "garage-subsystem-header" },
                            h(
                                "span",
                                { className: "garage-eyebrow" },
                                "Subsystems",
                            ),
                            h(
                                "span",
                                { className: "garage-detail-caption" },
                                "Highest damage first",
                            ),
                        ),
                        hitPointRows(currentSelection.hitPoints),
                    ),
                ),
            ),
        );
    }

    Object.assign(parts, { hitPointRows, detailPanel });
})();
