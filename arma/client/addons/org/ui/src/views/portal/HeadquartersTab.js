// Org portal Headquarters tab: the office, the rooms to add to it, and the
// other properties to trade it in for.
(function () {
    const OrgPortal = (window.OrgPortal = window.OrgPortal || {});
    const { h } = OrgPortal.runtime;
    const store = OrgPortal.store;
    const getters = OrgPortal.getters;
    const actions = OrgPortal.actions;
    const ui = OrgPortal.ui;
    const parts = (OrgPortal.portalParts = OrgPortal.portalParts || {});

    // Price and button, or why it can't be bought.
    function buyRow(entry, type, block, label = "Buy") {
        return h(
            "div",
            { className: "org-hq-buy" },
            h("strong", { className: "org-num" }, ui.money(entry.price)),
            block
                ? h("span", { className: "org-muted org-small" }, block)
                : null,
            !block
                ? h(
                      "button",
                      {
                          type: "button",
                          className: "org-btn is-primary",
                          onClick: () => actions.openModal(type, entry.id),
                      },
                      label,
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
        if (freeFloors(location) === 0) {
            return "Every floor is taken";
        }
        const resale = getters.getResale(location);
        return getters.getPurchaseBlock(
            resale
                ? { ...location, price: location.price - resale.credit }
                : location,
            false,
        );
    }

    // What an office here costs with the current one traded in.
    function tradeInLine(location) {
        const resale = getters.getResale(location);
        if (!resale) {
            return null;
        }
        const price = location.price - resale.credit;
        return h(
            "p",
            null,
            price < 0
                ? `With your office traded in, you get ${ui.money(-price)} back.`
                : `${ui.money(price)} with your office traded in.`,
        );
    }

    function navButton(label, property) {
        return h(
            "button",
            {
                type: "button",
                className: "org-btn",
                onClick: () => store.setProperty(property),
            },
            label,
        );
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
        const hasOffice = Boolean(getters.getOffice());
        return [
            h(
                "div",
                { className: "org-btn-row org-hq-back" },
                navButton("All properties", "*"),
                hasOffice ? navButton("Your office", "") : null,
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
                    tradeInLine(location),
                    buyRow(
                        location,
                        "office",
                        officeBlock(location, status),
                        hasOffice ? "Trade in" : "Buy",
                    ),
                ),
            ),
            section(
                hasOffice ? "Rooms here" : "Rooms you can add later",
                getters
                    .getRoomsAt(location)
                    .map((room) => roomCard(room, !room.owned)),
            ),
        ];
    }

    function officePage(office) {
        const rooms = getters.getRooms();
        const owned = rooms.filter((room) => room.owned).length;
        const canManage = getters.canManage();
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
                    // Empty when the server can't let anybody in.
                    office.entrance
                        ? h(
                              "p",
                              { className: "org-muted" },
                              `Entrance at grid ${office.entrance}`,
                          )
                        : null,
                    h(
                        "p",
                        { className: "org-muted" },
                        canManage
                            ? `${owned} of ${rooms.length} rooms`
                            : `${owned} ${owned === 1 ? "room" : "rooms"}`,
                    ),
                    getters.getResale()
                        ? h(
                              "div",
                              { className: "org-btn-row org-hq-manage" },
                              navButton("Move to another property", "*"),
                              h(
                                  "button",
                                  {
                                      type: "button",
                                      className: "org-btn is-danger",
                                      onClick: () =>
                                          actions.openModal("sellOffice"),
                                  },
                                  "Sell office",
                              ),
                          )
                        : null,
                ),
            ),
            rooms.length
                ? section(
                      "Rooms",
                      rooms.map((room) => roomCard(room, false)),
                  )
                : ui.empty("The office has no extra rooms yet."),
        ];
    }

    function headquartersTab() {
        const office = getters.getOffice();
        // Other properties are only of use when the office can be traded in.
        if (office && (!store.getProperty() || !getters.getResale())) {
            return officePage(office);
        }

        // Members don't see what is for sale.
        if (!getters.canManage()) {
            return [ui.empty("The organization has no office yet.")];
        }

        const { status } = store.getHeadquarters();
        const locations = getters.getLocations();
        const chosen = locations.find(
            (entry) => entry.id === store.getProperty(),
        );
        if (chosen) {
            return propertyPage(chosen, status);
        }
        return [
            office
                ? h(
                      "div",
                      { className: "org-btn-row org-hq-back" },
                      navButton("Your office", ""),
                  )
                : null,
            ...propertyList(locations, status),
        ];
    }

    Object.assign(parts, { headquartersTab });
})();
