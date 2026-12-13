// What the portal shows after the organization is disbanded.
(function () {
    const OrgPortal = (window.OrgPortal = window.OrgPortal || {});
    const { h } = OrgPortal.runtime;
    const { portalData } = OrgPortal.data;
    const ui = OrgPortal.ui;
    const parts = (OrgPortal.portalParts = OrgPortal.portalParts || {});

    function disbandedBody() {
        return h(
            "div",
            { className: "org-hub is-single" },
            ui.card(
                null,
                h("h2", null, `${portalData.org.name} was disbanded`),
                h(
                    "p",
                    null,
                    "Its members, treasury, fleet and assets are no longer available.",
                ),
                h(
                    "div",
                    null,
                    h(
                        "button",
                        {
                            type: "button",
                            className: "org-btn is-primary",
                            onClick: () =>
                                window.RegistryApp.bridge.returnToHub(
                                    "Organization disbanded.",
                                ),
                        },
                        "Continue",
                    ),
                ),
            ),
        );
    }

    Object.assign(parts, { disbandedBody });
})();
