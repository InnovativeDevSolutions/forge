(function () {
    const StorefrontApp = (window.StorefrontApp = window.StorefrontApp || {});
    const { h } = StorefrontApp.runtime;
    const { island } = window.ForgeWebUI;
    const WindowTitleBar = window.SharedUI.componentFns.WindowTitleBar;
    const store = StorefrontApp.store;
    const getters = StorefrontApp.getters;
    const actions = StorefrontApp.actions;
    const { catalog, session, storeConfig } = StorefrontApp.data;
    const scopeAttr = "data-ui-store-app-shell";

    StorefrontApp.components = StorefrontApp.components || {};
    StorefrontApp.componentFns = StorefrontApp.componentFns || {};

    function renderStoreBody(state) {
        const {
            CategoryCard,
            SubcategoryCard,
            ProductCard,
            EmptyStateCard,
            CategoryGrid,
            SubcategoryGrid,
            ProductGrid,
            CatalogPager,
        } = StorefrontApp.componentFns;

        if (state.view === "weapons" || state.view === "vehicles") {
            const slotType = state.view === "vehicles" ? "vehicle" : "weapon";
            const items = getters.getVisibleSubcategoryCards(state, catalog);

            return SubcategoryGrid(
                items.length > 0
                    ? items.map((category) =>
                          SubcategoryCard(category, slotType),
                      )
                    : EmptyStateCard({
                          title: "No matching slots",
                          copy: "Try a different search query or clear the current filter.",
                          actionLabel: "Clear Search",
                          onAction: () => actions.clearSearch(),
                      }),
            );
        }

        if (state.view === "items") {
            const items = getters.getVisibleItems(state, catalog);
            const pagedItems = getters.getVisibleItemsPage(state, catalog);
            const pagination = getters.getCatalogPagination(state, catalog);
            const quantityByCode = state.cartItems.reduce((acc, item) => {
                acc[item.code] = item.quantity;
                return acc;
            }, {});
            const selectionKey = String(
                getters.getSelectionKey(state) || "",
            ).toLowerCase();

            return [
                ProductGrid(
                    state.isCatalogLoading &&
                        state.catalogRequestKey === selectionKey &&
                        items.length === 0
                        ? EmptyStateCard({
                              title: "Loading inventory",
                              copy: "Pulling live category items from the game engine.",
                          })
                        : items.length > 0
                          ? pagedItems.map((item) =>
                                ProductCard(
                                    item,
                                    quantityByCode[item.code] || 0,
                                ),
                            )
                          : EmptyStateCard({
                                title: "No category items",
                                copy: state.searchQuery
                                    ? "Your search filter excluded the live inventory returned for this category."
                                    : "The game engine did not return any items for this category yet.",
                                actionLabel: "Clear Search",
                                onAction: () => actions.clearSearch(),
                            }),
                ),
                items.length > 0 ? CatalogPager(pagination) : null,
            ];
        }

        const items = getters.getVisibleCategoryCards(state, catalog);
        return CategoryGrid(
            items.length > 0
                ? items.map((category) => CategoryCard(category))
                : EmptyStateCard({
                      title: "No matching departments",
                      copy: "Your search filter excluded every top-level department.",
                      actionLabel: "Clear Search",
                      onAction: () => actions.clearSearch(),
                  }),
        );
    }

    StorefrontApp.components.App = function App() {
        const Navbar = StorefrontApp.componentFns.Navbar;
        const Cart = StorefrontApp.componentFns.Cart;
        // The shell reads only what it shows, so cart changes and catalog
        // pages don't re-render it. The navbar, catalog body and cart are
        // islands that re-render on their own.
        const state = {
            view: store.getView(),
            selectedCategory: store.getSelectedCategory(),
            selectedWeaponSlot: store.getSelectedWeaponSlot(),
            selectedVehicleSlot: store.getSelectedVehicleSlot(),
            selectedPaymentSource: store.getSelectedPaymentSource(),
            searchQuery: store.getSearchQuery(),
            isCatalogLoading: store.getIsCatalogLoading(),
        };
        const header = getters.getStoreHeader(state);
        const notice = store.getNotice();
        const activeQuery = state.searchQuery;
        const paymentSources = getters.getPaymentSources(storeConfig);
        const availablePaymentSourceCount = paymentSources.filter(
            (source) => source.enabled !== false,
        ).length;
        const filterDepartment =
            state.view === "items"
                ? actions.formatTitle(
                      getters.getSelectionKey(state) || "Catalog",
                  )
                : actions.formatTitle(state.view);
        const selectedPaymentSource =
            getters.getPaymentSourceById(
                storeConfig,
                state.selectedPaymentSource,
            ) || null;

        return h(
            "div",
            { [scopeAttr]: "" },
            WindowTitleBar({
                kicker: "FORGE Logistics",
                title: "Supply Exchange",
                onClose: () => actions.closeStore(),
                closeLabel: "Close store interface",
            }),
            notice.text
                ? h(
                      "div",
                      { className: "store-toast-stack" },
                      h(
                          "div",
                          {
                              className:
                                  notice.type === "error"
                                      ? "store-toast is-error"
                                      : "store-toast is-success",
                          },
                          notice.text,
                      ),
                  )
                : null,
            h(
                "div",
                { className: "store-app" },
                h(
                    "aside",
                    { className: "store-sidebar" },
                    h(
                        "section",
                        { className: "module-card search-module" },
                        h(
                            "div",
                            { className: "module-header" },
                            h(
                                "div",
                                null,
                                h("span", { className: "eyebrow" }, "Search"),
                                h(
                                    "h2",
                                    { className: "section-title" },
                                    "Inventory Search",
                                ),
                            ),
                            h("span", { className: "pill" }, "Live"),
                        ),
                        h(
                            "div",
                            { className: "search-form" },
                            h("input", {
                                id: "store-search-input",
                                type: "text",
                                className: "search-input",
                                placeholder:
                                    "Search inventory, classes, or suppliers",
                                value: activeQuery,
                            }),
                            h(
                                "div",
                                {
                                    style: {
                                        display: "flex",
                                        gap: "0.65rem",
                                    },
                                },
                                h(
                                    "button",
                                    {
                                        type: "button",
                                        className:
                                            "store-btn store-btn-primary",
                                        onClick: () =>
                                            actions.applySearchQuery(
                                                document.getElementById(
                                                    "store-search-input",
                                                )?.value || "",
                                            ),
                                    },
                                    "Apply Search",
                                ),
                                h(
                                    "button",
                                    {
                                        type: "button",
                                        className:
                                            "store-btn store-btn-secondary",
                                        onClick: () => actions.clearSearch(),
                                    },
                                    "Clear",
                                ),
                            ),
                        ),
                        h(
                            "div",
                            { className: "quick-tags" },
                            (storeConfig.searchTags || []).map((tag) =>
                                h("span", { className: "quick-tag" }, tag),
                            ),
                        ),
                    ),
                    h(
                        "section",
                        { className: "module-card" },
                        h(
                            "div",
                            { className: "module-header" },
                            h(
                                "div",
                                null,
                                h("span", { className: "eyebrow" }, "Filter"),
                                h(
                                    "h2",
                                    { className: "section-title" },
                                    "Procurement Filters",
                                ),
                            ),
                            h(
                                "span",
                                { className: "pill" },
                                storeConfig.moduleState,
                            ),
                        ),
                        h(
                            "div",
                            { className: "filter-stack" },
                            h(
                                "div",
                                { className: "filter-group" },
                                h(
                                    "span",
                                    { className: "filter-label" },
                                    "Department",
                                ),
                                h(
                                    "div",
                                    { className: "filter-value" },
                                    h(
                                        "span",
                                        { className: "filter-placeholder" },
                                        filterDepartment,
                                    ),
                                ),
                            ),
                            h(
                                "div",
                                { className: "filter-group" },
                                h(
                                    "span",
                                    { className: "filter-label" },
                                    "Availability",
                                ),
                                h(
                                    "div",
                                    { className: "filter-value" },
                                    h(
                                        "span",
                                        { className: "filter-placeholder" },
                                        storeConfig.availability,
                                    ),
                                ),
                            ),
                            h(
                                "div",
                                { className: "filter-group" },
                                h(
                                    "span",
                                    { className: "filter-label" },
                                    "Payment",
                                ),
                                h(
                                    "div",
                                    { className: "filter-value" },
                                    h(
                                        "span",
                                        { className: "filter-placeholder" },
                                        selectedPaymentSource
                                            ? selectedPaymentSource.label
                                            : "Select Payment",
                                    ),
                                ),
                            ),
                        ),
                    ),
                ),
                h(
                    "main",
                    { className: "store-main" },
                    h(
                        "section",
                        { className: "store-panel" },
                        island("store-navbar", () => Navbar()),
                        h(
                            "div",
                            { className: "store-panel-header" },
                            h(
                                "div",
                                null,
                                h(
                                    "span",
                                    { className: "eyebrow" },
                                    header.eyebrow,
                                ),
                                h(
                                    "h1",
                                    { className: "section-title" },
                                    header.title,
                                ),
                            ),
                            h("span", { className: "pill" }, header.badge),
                        ),
                        h(
                            "div",
                            { className: "store-panel-intro" },
                            h("p", { className: "section-copy" }, header.copy),
                        ),
                        island("store-body", () =>
                            renderStoreBody(getters.getStoreState(store)),
                        ),
                    ),
                    island("store-cart", () => Cart()),
                ),
            ),
            h(
                "footer",
                { className: "store-footer-bar" },
                h(
                    "div",
                    { className: "store-footer" },
                    h(
                        "div",
                        { className: "footer-block" },
                        h(
                            "span",
                            { className: "footer-title" },
                            "Procurement Desk",
                        ),
                        h(
                            "span",
                            { className: "footer-copy" },
                            "Authorized supply browsing for personnel loadout preparation and mission staging.",
                        ),
                    ),
                    h(
                        "div",
                        { className: "footer-block" },
                        h(
                            "span",
                            { className: "footer-title" },
                            "Catalog Scope",
                        ),
                        h(
                            "span",
                            { className: "footer-copy" },
                            "Uniforms, protective gear, weapon slots, vehicles, units, ammunition groups, and general support inventory.",
                        ),
                    ),
                    h(
                        "div",
                        { className: "footer-block" },
                        h(
                            "span",
                            { className: "footer-title" },
                            "Purchase Access",
                        ),
                        h(
                            "span",
                            { className: "footer-copy" },
                            `${session.approval} approval. ${availablePaymentSourceCount} payment source(s) currently available${session.orgName ? ` for ${session.orgName}.` : "."}`,
                        ),
                    ),
                ),
            ),
        );
    };
})();
