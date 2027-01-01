// Org portal: the header, tab bar and the active tab. Each tab is its own
// file in views/portal and registers itself on OrgPortal.portalParts.
(function () {
    const OrgPortal = (window.OrgPortal = window.OrgPortal || {});
    const { h } = OrgPortal.runtime;
    const store = OrgPortal.store;
    const getters = OrgPortal.getters;
    const {
        header,
        tabs,
        overviewTab,
        membersTab,
        fleetTab,
        headquartersTab,
        treasuryTab,
        settingsTab,
        disbandedBody,
        invitationsCard,
    } = OrgPortal.portalParts;

    OrgPortal.componentFns = OrgPortal.componentFns || {};

    const VIEWS = {
        overview: overviewTab,
        members: membersTab,
        fleet: fleetTab,
        headquarters: headquartersTab,
        treasury: treasuryTab,
        settings: settingsTab,
    };

    OrgPortal.componentFns.PortalView = function PortalView() {
        if (store.getOrgDisbanded()) {
            return h(
                "div",
                { className: "org-app" },
                header(),
                disbandedBody(),
            );
        }

        const tab = store.getTab();
        const active =
            VIEWS[tab] && (tab !== "headquarters" || getters.hasHeadquarters())
                ? tab
                : "overview";
        return h(
            "div",
            { className: "org-app" },
            header(),
            tabs(active),
            h("main", { className: "org-body" }, ...VIEWS[active]()),
        );
    };

    OrgPortal.componentFns.InvitationsCard = invitationsCard;
})();
