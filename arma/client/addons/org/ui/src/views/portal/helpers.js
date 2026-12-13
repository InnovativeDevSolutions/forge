// Org portal helpers shared by the tabs: the player's role, credit lines
// and status pills.
(function () {
    const OrgPortal = (window.OrgPortal = window.OrgPortal || {});
    const { h } = OrgPortal.runtime;
    const { session } = OrgPortal.data;
    const store = OrgPortal.store;
    const getters = OrgPortal.getters;
    const parts = (OrgPortal.portalParts = OrgPortal.portalParts || {});

    function roleLabel() {
        if (getters.isOrgOwner()) {
            return "Owner";
        }

        if (getters.isDefaultOrg() && getters.isSessionCeo()) {
            return "CEO";
        }

        return getters.formatDisplayName(session.role) || "Member";
    }

    function creditFor(member) {
        const uid = getters.getMemberUid(member);
        const name = getters.getMemberName(member);
        return store
            .getCreditLines()
            .find((line) =>
                uid && line.uid ? line.uid === uid : line.member === name,
            );
    }

    function creditLimit(line) {
        return Number(line.approvedAmount || line.amount || 0);
    }

    function statusPill(status) {
        const text = getters.formatDisplayName(status) || "Unknown";
        const key = text.toLowerCase();
        const tone =
            key === "ready" || key === "available" || key === "operational"
                ? " is-ok"
                : key === "damaged" || key === "repairing"
                  ? " is-warn"
                  : key === "destroyed" || key === "lost"
                    ? " is-danger"
                    : "";
        return h(
            "span",
            { className: "org-pill" + tone, style: { width: "80px" } },
            text,
        );
    }

    Object.assign(parts, { roleLabel, creditFor, creditLimit, statusPill });
})();
