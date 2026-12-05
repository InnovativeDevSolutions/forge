(function () {
    const RegistryApp = (window.RegistryApp = window.RegistryApp || {});
    const OrgPortal = window.OrgPortal;
    const store = RegistryApp.store;

    RegistryApp.components = RegistryApp.components || {};

    // Members of a real org (and the CEO in the default org) get the portal;
    // everyone else gets the hub: register an org or answer invitations.
    RegistryApp.components.App = function App() {
        const view = store.getView();
        const getters = OrgPortal.getters;
        const showPortal =
            view === "portal" &&
            (!getters.isDefaultOrg() || getters.isOrgLeaderOrCeo());

        return showPortal
            ? OrgPortal.componentFns.PortalView()
            : RegistryApp.componentFns.HubView();
    };
})();
