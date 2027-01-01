(function () {
    const RegistryApp = (window.RegistryApp = window.RegistryApp || {});
    const OrgPortal = window.OrgPortal;
    const store = RegistryApp.store;

    RegistryApp.components = RegistryApp.components || {};

    // The portal, or the hub while connecting and registering an org.
    RegistryApp.components.App = function App() {
        return store.getView() === "portal"
            ? OrgPortal.componentFns.PortalView()
            : RegistryApp.componentFns.HubView();
    };
})();
