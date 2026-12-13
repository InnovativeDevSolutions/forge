// Garage page: the title bar, notices, and the sidebar, main panel and
// footer from views/. Helpers and widgets live in views/helpers.js and
// components/widgets.js, all shared on GarageApp.parts.
(function () {
    const GarageApp = (window.GarageApp = window.GarageApp || {});
    const { h } = GarageApp.runtime;
    const WindowTitleBar = window.SharedUI.componentFns.WindowTitleBar;
    const store = GarageApp.store;
    const actions = GarageApp.actions;
    const { garage, nearby } = GarageApp.data;
    const { selectedEntry, visibleVehicles, sidebar, mainPanel, footerBar } =
        GarageApp.parts;

    GarageApp.components = GarageApp.components || {};

    GarageApp.components.App = function App() {
        const state = {
            categoryFilter: store.getCategoryFilter(),
            notice: store.getNotice(),
            pendingAction: store.getPendingAction(),
            searchQuery: store.getSearchQuery(),
            selectedId: store.getSelectedId(),
            selectedKind: store.getSelectedKind(),
        };
        const currentSelection = selectedEntry(state);
        const storedVehicles = visibleVehicles(garage.vehicles || [], state);
        const nearbyVehicles = visibleVehicles(nearby.vehicles || [], state);
        const searchLabel = state.searchQuery
            ? `Search: ${state.searchQuery}`
            : "Live";

        return h(
            "div",
            { className: "garage-shell" },
            WindowTitleBar({
                kicker: "FORGE Logistics",
                title: "Vehicle Garage",
                onClose: () => actions.closeGarage(),
                closeLabel: "Close garage interface",
            }),
            state.notice.text
                ? h(
                      "div",
                      { className: "garage-toast-stack" },
                      h(
                          "div",
                          {
                              className:
                                  state.notice.type === "error"
                                      ? "garage-toast is-error"
                                      : "garage-toast is-success",
                          },
                          state.notice.text,
                      ),
                  )
                : null,
            h(
                "div",
                { className: "garage-layout" },
                sidebar(state, searchLabel),
                mainPanel(
                    state,
                    currentSelection,
                    storedVehicles,
                    nearbyVehicles,
                ),
            ),
            footerBar(),
        );
    };
})();
