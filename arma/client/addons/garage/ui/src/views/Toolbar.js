// Garage toolbar: garage name, search, category filters, the spawn lane and
// Refresh.
(function () {
    const GarageApp = (window.GarageApp = window.GarageApp || {});
    const { h } = GarageApp.runtime;
    const actions = GarageApp.actions;
    const { categories, session } = GarageApp.data;
    const parts = (GarageApp.parts = GarageApp.parts || {});
    const { icon } = parts;

    function searchBox(state) {
        return h(
            "div",
            { className: "garage-search", role: "search" },
            icon(
                "M10.5 4a6.5 6.5 0 1 0 0 13a6.5 6.5 0 0 0 0-13",
                "M15.5 15.5L21 21",
            ),
            h("input", {
                type: "text",
                className: "garage-search-input",
                placeholder: "Search by name or plate",
                "aria-label": "Search vehicles",
                value: state.searchQuery,
                onInput: (event) =>
                    actions.applySearchQuery(event.target.value),
            }),
            state.searchQuery
                ? h(
                      "button",
                      {
                          key: "clear",
                          type: "button",
                          className: "garage-search-clear",
                          title: "Clear search",
                          "aria-label": "Clear search",
                          onClick: () => actions.clearSearch(),
                      },
                      icon("M6 6l12 12", "M18 6L6 18"),
                  )
                : null,
        );
    }

    function toolbar(state) {
        return h(
            "div",
            { className: "garage-toolbar" },
            h(
                "h1",
                { className: "garage-name" },
                session.garageName || "Vehicle Garage",
            ),
            searchBox(state),
            h(
                "div",
                { className: "garage-chips" },
                categories.map((category) =>
                    h(
                        "button",
                        {
                            type: "button",
                            className:
                                state.categoryFilter === category.id
                                    ? "garage-chip is-on"
                                    : "garage-chip",
                            onClick: () => actions.selectCategory(category.id),
                        },
                        category.label,
                    ),
                ),
            ),
            h(
                "span",
                {
                    className: session.spawnBlocked
                        ? "garage-lane is-blocked"
                        : "garage-lane",
                },
                session.spawnBlocked
                    ? "Spawn lane blocked"
                    : "Spawn lane clear",
            ),
            h(
                "button",
                {
                    type: "button",
                    className: "garage-icon-btn",
                    title: "Refresh",
                    "aria-label": "Refresh",
                    disabled: Boolean(state.pendingAction),
                    onClick: () => actions.refreshGarage(),
                },
                icon("M20 11a8 8 0 1 0-2.3 6.2", "M20 5v6h-6"),
            ),
        );
    }

    Object.assign(parts, { toolbar });
})();
