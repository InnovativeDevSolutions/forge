// Garage page: the title bar, notices, toolbar, vehicle cards and the
// selected vehicle. Views share their parts on GarageApp.parts.
(function () {
    const GarageApp = (window.GarageApp = window.GarageApp || {});
    const { h } = GarageApp.runtime;
    const WindowTitleBar = window.SharedUI.componentFns.WindowTitleBar;
    const store = GarageApp.store;
    const actions = GarageApp.actions;
    const { selectedEntry, toolbar, vehicleGroups, detailPanel } =
        GarageApp.parts;

    GarageApp.components = GarageApp.components || {};

    GarageApp.components.App = function App() {
        store.getDataVersion();
        const state = {
            categoryFilter: store.getCategoryFilter(),
            pendingAction: store.getPendingAction(),
            searchQuery: store.getSearchQuery(),
            selectedId: store.getSelectedId(),
            selectedKind: store.getSelectedKind(),
        };
        const notice = store.getNotice();
        const selected = selectedEntry(state);

        return h(
            "div",
            { className: "garage-shell" },
            WindowTitleBar({
                kicker: "FORGE Logistics",
                title: "Vehicle Garage",
                onClose: () => actions.closeGarage(),
                closeLabel: "Close garage interface",
            }),
            toolbar(state),
            h(
                "div",
                { className: "garage-layout" },
                vehicleGroups(state, selected),
                detailPanel(selected, state),
            ),
            notice.text
                ? h(
                      "div",
                      {
                          key: "notice",
                          className:
                              notice.type === "error"
                                  ? "garage-toast is-error"
                                  : "garage-toast is-success",
                      },
                      notice.text,
                  )
                : null,
        );
    };
})();
