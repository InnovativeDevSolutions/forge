// Org portal Headquarters tab: the office, and the rooms to add to it.
(function () {
    const OrgPortal = (window.OrgPortal = window.OrgPortal || {});
    const { h } = OrgPortal.runtime;
    const store = OrgPortal.store;
    const getters = OrgPortal.getters;
    const actions = OrgPortal.actions;
    const ui = OrgPortal.ui;
    const parts = (OrgPortal.portalParts = OrgPortal.portalParts || {});

    // Price and Buy button. Without the right to buy, the price alone.
    function buyRow(entry, type, block) {
        const canBuy = getters.canManageTreasury();
        return h(
            "div",
            { className: "org-hq-buy" },
            h("strong", { className: "org-num" }, ui.money(entry.price)),
            block
                ? h("span", { className: "org-muted org-small" }, block)
                : null,
            canBuy && !block
                ? h(
                      "button",
                      {
                          type: "button",
                          className: "org-btn is-primary",
                          onClick: () => actions.openModal(type, entry.id),
                      },
                      "Buy",
                  )
                : null,
        );
    }

    // A picture, or a plain panel until it has loaded.
    function picture(path, className) {
        const source = OrgPortal.media.getPicture(path);
        return h("div", {
            className: "org-hq-picture" + (className ? " " + className : ""),
            style: source ? { backgroundImage: `url("${source}")` } : {},
        });
    }

    function freeFloors(location) {
        return location.floors.filter((entry) => entry.free).length;
    }

    function officeBlock(location, status) {
        if (status === "loading") {
            return "Still loading, try again in a moment";
        }
        if (status !== "ready") {
            return "This server can't save offices yet";
        }
        return freeFloors(location) === 0
            ? "Every floor is taken"
            : getters.getPurchaseBlock(location, false);
    }

    // One property in the list; opens its own page.
    function propertyCard(location, status) {
        return h(
            "button",
            {
                type: "button",
                className: "org-card org-hq-card org-hq-property",
                onClick: () => store.setProperty(location.id),
            },
            picture(location.image, "is-large"),
            h("h3", null, location.title),
            h(
                "div",
                { className: "org-hq-buy" },
                h("strong", { className: "org-num" }, ui.money(location.price)),
                h(
                    "span",
                    { className: "org-muted org-small" },
                    status === "ready"
                        ? `${freeFloors(location)} of ${location.floors.length} floors free`
                        : "",
                ),
            ),
        );
    }

    function floorPill(entry, isReady) {
        const state = !isReady ? "" : entry.free ? " is-ok" : " is-taken";
        return h(
            "span",
            { className: "org-pill" + state },
            `Floor ${entry.floor}` + (isReady && !entry.free ? ", taken" : ""),
        );
    }

    function roomCard(room, isPreview) {
        return ui.card(
            { className: "org-hq-card" },
            picture(room.image),
            h("h3", null, room.title),
            h("p", { className: "org-muted org-small" }, room.description),
            isPreview
                ? h(
                      "div",
                      { className: "org-hq-buy" },
                      h(
                          "strong",
                          { className: "org-num" },
                          ui.money(room.price),
                      ),
                  )
                : room.owned
                  ? h(
                        "div",
                        { className: "org-hq-buy" },
                        h("span", { className: "org-pill is-ok" }, "Owned"),
                    )
                  : buyRow(room, "room", getters.getPurchaseBlock(room, true)),
        );
    }

    function section(title, cards) {
        return h(
            "div",
            { className: "org-hq-section" },
            h("h3", null, title),
            h("div", { className: "org-hq-grid" }, ...cards),
        );
    }

    function propertyList(locations, status) {
        return locations.length
            ? [
                  section(
                      "Properties for sale",
                      locations.map((entry) => propertyCard(entry, status)),
                  ),
              ]
            : [ui.empty("There are no properties on this map.")];
    }

    function propertyPage(location, status) {
        const rooms = getters
            .getRooms()
            .filter(
                (room) =>
                    !location.rooms.length || location.rooms.includes(room.id),
            );
        return [
            h(
                "div",
                { className: "org-btn-row org-hq-back" },
                h(
                    "button",
                    {
                        type: "button",
                        className: "org-btn",
                        onClick: () => store.setProperty(""),
                    },
                    "All properties",
                ),
            ),
            h(
                "div",
                { className: "org-card org-hq-hero" },
                picture(location.image, "is-large"),
                h(
                    "div",
                    { className: "org-hq-details" },
                    h("h2", null, location.title),
                    h("p", { className: "org-muted" }, location.description),
                    h(
                        "div",
                        { className: "org-hq-floors" },
                        ...location.floors.map((entry) =>
                            floorPill(entry, status === "ready"),
                        ),
                    ),
                    buyRow(location, "office", officeBlock(location, status)),
                ),
            ),
            section(
                "Rooms you can add later",
                rooms.map((room) => roomCard(room, true)),
            ),
        ];
    }

    function officePage(office) {
        const rooms = getters.getRooms();
        const owned = rooms.filter((room) => room.owned).length;
        return [
            h(
                "div",
                { className: "org-card org-hq-hero" },
                picture(office.image, "is-large"),
                h(
                    "div",
                    { className: "org-hq-details" },
                    h("h2", null, office.title),
                    h("p", { className: "org-muted" }, `Floor ${office.floor}`),
                    h(
                        "p",
                        { className: "org-muted" },
                        `${owned} of ${rooms.length} rooms`,
                    ),
                ),
            ),
            section(
                "Rooms",
                rooms.map((room) => roomCard(room, false)),
            ),
        ];
    }

    function headquartersTab() {
        const office = getters.getOffice();
        if (office) {
            return officePage(office);
        }

        const { status } = store.getHeadquarters();
        const locations = getters.getLocations();
        const chosen = locations.find(
            (entry) => entry.id === store.getProperty(),
        );
        return chosen
            ? propertyPage(chosen, status)
            : propertyList(locations, status);
    }

    Object.assign(parts, { headquartersTab });
})();
