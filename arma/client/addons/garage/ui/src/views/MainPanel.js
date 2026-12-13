// Garage main panel (the operations bay with the vehicle lists and the
// detail panel) and the footer with the storage rules.
(function () {
    const GarageApp = (window.GarageApp = window.GarageApp || {});
    const { h } = GarageApp.runtime;
    const { session } = GarageApp.data;
    const parts = (GarageApp.parts = GarageApp.parts || {});
    const { vehicleList, detailPanel } = parts;

    // Operations bay: stored and nearby vehicles, and the selected one.
    function mainPanel(
        state,
        currentSelection,
        storedVehicles,
        nearbyVehicles,
    ) {
        return h(
            "main",
            { className: "garage-main" },
            h(
                "section",
                { className: "garage-panel" },
                h(
                    "div",
                    { className: "garage-panel-header" },
                    h(
                        "div",
                        null,
                        h(
                            "span",
                            { className: "garage-eyebrow" },
                            "Operations Bay",
                        ),
                        h(
                            "h1",
                            { className: "garage-title" },
                            session.garageName || "Vehicle Garage",
                        ),
                    ),
                    h(
                        "span",
                        { className: "garage-pill" },
                        `${session.capacityUsed}/${session.capacityMax} Stored`,
                    ),
                ),
                h(
                    "div",
                    { className: "garage-panel-intro" },
                    h(
                        "p",
                        { className: "garage-copy" },
                        "Retrieve stored vehicles into the active spawn lane or store nearby empty vehicles back into persistent ownership records.",
                    ),
                ),
                h(
                    "div",
                    { className: "garage-dashboard" },
                    vehicleList(
                        "Stored Vehicles",
                        "Persistent Records",
                        "garage-stored-list",
                        storedVehicles,
                        currentSelection,
                    ),
                    vehicleList(
                        "Nearby Vehicles",
                        "Store Window",
                        "garage-nearby-list",
                        nearbyVehicles,
                        currentSelection,
                    ),
                    detailPanel(currentSelection, state),
                ),
            ),
        );
    }

    // Footer: capacity, spawn lane and storage rules.
    function footerBar() {
        return h(
            "footer",
            { className: "garage-footer-bar" },
            h(
                "div",
                { className: "garage-footer" },
                h(
                    "div",
                    { className: "garage-footer-block" },
                    h(
                        "span",
                        { className: "garage-footer-title" },
                        "Storage Capacity",
                    ),
                    h(
                        "span",
                        { className: "garage-footer-copy" },
                        `${session.capacityUsed} of ${session.capacityMax} vehicle slot(s) are currently occupied.`,
                    ),
                ),
                h(
                    "div",
                    { className: "garage-footer-block" },
                    h(
                        "span",
                        { className: "garage-footer-title" },
                        "Retrieval Window",
                    ),
                    h(
                        "span",
                        { className: "garage-footer-copy" },
                        session.spawnBlocked
                            ? "Spawn lane is blocked. Clear the bay before retrieving another vehicle."
                            : "Spawn lane is clear. Stored vehicles can be retrieved immediately.",
                    ),
                ),
                h(
                    "div",
                    { className: "garage-footer-block" },
                    h(
                        "span",
                        { className: "garage-footer-title" },
                        "Store Rules",
                    ),
                    h(
                        "span",
                        { className: "garage-footer-copy" },
                        "Only nearby empty vehicles can be stored. Nearby count updates from the live world state.",
                    ),
                ),
            ),
        );
    }

    Object.assign(parts, { mainPanel, footerBar });
})();
