// Garage sidebar: search, category filter and the garage summary.
(function () {
    const GarageApp = (window.GarageApp = window.GarageApp || {});
    const { h } = GarageApp.runtime;
    const actions = GarageApp.actions;
    const { categories, session } = GarageApp.data;
    const parts = (GarageApp.parts = GarageApp.parts || {});
    const { stat } = parts;

    // Search box for vehicle records.
    function searchModule(state, searchLabel) {
        return h(
            "section",
            { className: "garage-module" },
            h(
                "div",
                { className: "garage-module-header" },
                h(
                    "div",
                    null,
                    h("span", { className: "garage-eyebrow" }, "Search"),
                    h(
                        "h2",
                        { className: "garage-section-title" },
                        "Vehicle Records",
                    ),
                ),
                h("span", { className: "garage-pill" }, searchLabel),
            ),
            h(
                "div",
                { className: "garage-search-form" },
                h("input", {
                    id: "garage-search-input",
                    type: "text",
                    className: "garage-search-input",
                    placeholder: "Search by name, plate, or category",
                    value: state.searchQuery,
                }),
                h(
                    "div",
                    { className: "garage-search-actions" },
                    h(
                        "button",
                        {
                            type: "button",
                            className: "garage-btn garage-btn-primary",
                            onClick: () =>
                                actions.applySearchQuery(
                                    document.getElementById(
                                        "garage-search-input",
                                    )?.value || "",
                                ),
                        },
                        "Apply Search",
                    ),
                    h(
                        "button",
                        {
                            type: "button",
                            className: "garage-btn garage-btn-secondary",
                            onClick: () => actions.clearSearch(),
                        },
                        "Clear",
                    ),
                ),
            ),
        );
    }

    // Category filter chips.
    function categoryModule(state) {
        return h(
            "section",
            { className: "garage-module" },
            h(
                "div",
                { className: "garage-module-header" },
                h(
                    "div",
                    null,
                    h("span", { className: "garage-eyebrow" }, "Filter"),
                    h(
                        "h2",
                        { className: "garage-section-title" },
                        "Vehicle Categories",
                    ),
                ),
            ),
            h(
                "div",
                { className: "garage-category-grid" },
                categories.map((category) =>
                    h(
                        "button",
                        {
                            type: "button",
                            className:
                                state.categoryFilter === category.id
                                    ? "garage-chip is-active"
                                    : "garage-chip",
                            onClick: () => actions.selectCategory(category.id),
                        },
                        category.label,
                    ),
                ),
            ),
        );
    }

    // Stored, nearby and spawn lane summary, with Refresh.
    function summaryModule(state) {
        return h(
            "section",
            { className: "garage-module" },
            h(
                "div",
                { className: "garage-module-header" },
                h(
                    "div",
                    null,
                    h("span", { className: "garage-eyebrow" }, "Status"),
                    h(
                        "h2",
                        { className: "garage-section-title" },
                        "Garage Summary",
                    ),
                ),
                h(
                    "button",
                    {
                        type: "button",
                        className: "garage-btn garage-btn-secondary",
                        disabled: Boolean(state.pendingAction),
                        onClick: () => actions.refreshGarage(),
                    },
                    "Refresh",
                ),
            ),
            h(
                "div",
                { className: "garage-summary-grid" },
                stat(
                    "Stored",
                    `${session.capacityUsed}/${session.capacityMax}`,
                ),
                stat("Nearby", session.nearbyCount, "accent"),
                stat(
                    "Spawn Lane",
                    session.spawnStatus,
                    session.spawnBlocked ? "danger" : "",
                ),
            ),
        );
    }

    function sidebar(state, searchLabel) {
        return h(
            "aside",
            { className: "garage-sidebar" },
            searchModule(state, searchLabel),
            categoryModule(state),
            summaryModule(state),
        );
    }

    Object.assign(parts, { sidebar });
})();
