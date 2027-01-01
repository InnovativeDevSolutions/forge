// Org portal header and tab bar.
(function () {
    const OrgPortal = (window.OrgPortal = window.OrgPortal || {});
    const { h } = OrgPortal.runtime;
    const { portalData } = OrgPortal.data;
    const store = OrgPortal.store;
    const ui = OrgPortal.ui;
    const getters = OrgPortal.getters;
    const parts = (OrgPortal.portalParts = OrgPortal.portalParts || {});
    const { roleLabel } = parts;

    const TABS = [
        { id: "overview", label: "Overview" },
        {
            id: "members",
            label: "Members",
            count: () => store.getMembers().length,
        },
        { id: "fleet", label: "Fleet and assets" },
        {
            id: "headquarters",
            label: "Headquarters",
            isShown: () => getters.hasHeadquarters(),
        },
        {
            id: "treasury",
            label: "Treasury",
            isShown: () => getters.canManage(),
        },
        { id: "settings", label: "Settings" },
    ];

    function header() {
        return ui.header([
            portalData.org.tag
                ? h("span", { className: "org-tag" }, portalData.org.tag)
                : null,
            h(
                "span",
                { className: "org-name" },
                portalData.org.name || "Organization",
            ),
            h("span", { className: "org-role" }, roleLabel()),
            h(
                "div",
                { className: "org-hd-stats" },
                h(
                    "div",
                    { className: "org-hd-stat" },
                    h("span", null, "Org funds"),
                    h("strong", null, ui.money(store.getFunds())),
                ),
                h(
                    "div",
                    { className: "org-hd-stat" },
                    h("span", null, "Reputation"),
                    h("strong", null, String(store.getReputation() || 0)),
                ),
            ),
        ]);
    }

    function shownTabs() {
        return TABS.filter((tab) => !tab.isShown || tab.isShown());
    }

    function tabs(active) {
        return h(
            "nav",
            { className: "org-tabs" },
            ...shownTabs().map((tab) =>
                h(
                    "button",
                    {
                        type: "button",
                        className:
                            "org-tab" + (tab.id === active ? " is-on" : ""),
                        onClick: () => store.setTab(tab.id),
                    },
                    tab.label,
                    tab.count
                        ? h(
                              "span",
                              { className: "org-count" },
                              String(tab.count()),
                          )
                        : null,
                ),
            ),
        );
    }

    // ---------------------------------------------------------------- tabs

    Object.assign(parts, { header, shownTabs, tabs });
})();
