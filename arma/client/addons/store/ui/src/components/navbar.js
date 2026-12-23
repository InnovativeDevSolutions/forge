(function () {
    const StorefrontApp = (window.StorefrontApp = window.StorefrontApp || {});
    const { h } = StorefrontApp.runtime;
    const getters = StorefrontApp.getters;
    const store = StorefrontApp.store;
    const actions = StorefrontApp.actions;
    const { catalog, session, storeConfig } = StorefrontApp.data;
    const scopeAttr = "data-ui-store-navbar";

    StorefrontApp.componentFns = StorefrontApp.componentFns || {};

    function Icon(...paths) {
        return h(
            "svg",
            {
                className: "store-icon",
                viewBox: "0 0 24 24",
                "aria-hidden": "true",
            },
            paths.map((d) => h("path", { d })),
        );
    }

    StorefrontApp.componentFns.Icon = Icon;

    function SearchBox() {
        return h(
            "div",
            { className: "shop-search", role: "search" },
            h("input", {
                id: "store-search-input",
                type: "text",
                className: "shop-search-input",
                placeholder: "Search by name, class, type or supplier",
                "aria-label": "Search the store",
                // The draft keeps half-typed text while results load.
                value: store.getSearchDraft(),
                onInput: (event) => store.setSearchDraft(event.target.value),
                onKeydown: (event) => {
                    if (event.key === "Enter") {
                        event.preventDefault();
                        actions.applySearchQuery(event.target.value);
                    }
                },
            }),
            store.getSearchDraft() || store.getSearchQuery()
                ? h(
                      "button",
                      {
                          key: "clear",
                          type: "button",
                          className: "shop-search-clear",
                          title: "Clear search",
                          "aria-label": "Clear search",
                          onClick: () => actions.clearSearch(),
                      },
                      Icon("M6 6l12 12", "M18 6L6 18"),
                  )
                : null,
            h(
                "button",
                {
                    key: "submit",
                    type: "button",
                    className: "shop-search-submit",
                    title: "Search",
                    "aria-label": "Search",
                    onClick: () =>
                        actions.applySearchQuery(store.getSearchDraft()),
                },
                Icon(
                    "M10.5 4a6.5 6.5 0 1 0 0 13a6.5 6.5 0 0 0 0-13",
                    "M15.5 15.5L21 21",
                ),
            ),
        );
    }

    // Search, the balance being spent, and the cart.
    StorefrontApp.componentFns.ShopHeader = function ShopHeader() {
        store.getConfigVersion();
        const summary = getters.summarizeCart(store.getCartItems());
        const isCartOpen = store.getCartOpen();
        const source = getters.getPaymentSourceById(
            storeConfig,
            store.getSelectedPaymentSource(),
        );

        return h(
            "header",
            { [scopeAttr]: "", className: "shop-header" },
            SearchBox(),
            h(
                "button",
                {
                    type: "button",
                    className: "shop-header-link",
                    title: "Change payment source",
                    onClick: () => actions.toggleCart(),
                },
                h(
                    "span",
                    { className: "shop-header-kicker" },
                    source
                        ? `Paying with ${source.label}`
                        : session.orgName || "Payment",
                ),
                h(
                    "strong",
                    null,
                    source
                        ? getters.formatCurrency(source.balance)
                        : "Not selected",
                ),
            ),
            h(
                "button",
                {
                    type: "button",
                    className: "shop-header-link shop-cart-btn",
                    title: isCartOpen ? "Close cart" : "Open cart",
                    "aria-label": isCartOpen ? "Close cart" : "Open cart",
                    onClick: () => actions.toggleCart(),
                },
                h(
                    "span",
                    { className: "shop-cart-icon" },
                    Icon(
                        "M2 4h3l2.4 11.2h11L21 7.5H6",
                        "M9 20.2a.9.9 0 1 0 0-.1",
                        "M17 20.2a.9.9 0 1 0 0-.1",
                    ),
                    summary.itemCount > 0
                        ? h(
                              "span",
                              { className: "shop-cart-count" },
                              summary.itemCount,
                          )
                        : null,
                ),
                h(
                    "span",
                    { className: "shop-cart-text" },
                    h("span", { className: "shop-header-kicker" }, "Cart"),
                    h("strong", null, getters.formatCurrency(summary.total)),
                ),
            ),
        );
    };

    StorefrontApp.componentFns.DepartmentStrip = function DepartmentStrip() {
        const state = getters.getStoreState(store);
        const selected = getters.getSelectedDepartment(state);
        const openId =
            StorefrontApp.data.departments.find(
                (department) => department.id === selected,
            )?.group || selected;

        return h(
            "nav",
            {
                [scopeAttr]: "",
                className: "shop-strip",
                "aria-label": "Departments",
            },
            [{ id: "all", label: "All" }, ...catalog.categoryCards].map(
                (card) =>
                    h(
                        "button",
                        {
                            key: card.id,
                            type: "button",
                            className:
                                card.id === openId
                                    ? "shop-strip-link is-active"
                                    : "shop-strip-link",
                            onClick: () => actions.browseDepartment(card.id),
                        },
                        card.label,
                    ),
            ),
        );
    };

    function FilterChip(label, onRemove) {
        return h(
            "button",
            {
                type: "button",
                className: "filter-chip",
                title: "Remove filter",
                onClick: onRemove,
            },
            label,
            Icon("M6 6l12 12", "M18 6L6 18"),
        );
    }

    function getResultText(state) {
        const progress = getters.getCatalogProgress(state);
        const total = getters.getVisibleItems(state).length;
        const page = getters.getCatalogPagination(state, total);
        const count =
            total > 0
                ? `${page.startIndex}-${page.endIndex} of ${total.toLocaleString()} items`
                : progress.pending > 0
                  ? "Loading"
                  : "0 items";

        if (progress.pending > 0 && progress.total > 1) {
            return `${count}, checking ${progress.pending} more department(s)`;
        }
        return progress.failed > 0
            ? `${count}, ${progress.failed} department(s) did not load`
            : count;
    }

    // Above the tiles or products: where you are, how many items there are,
    // the filters in use and the sort order.
    StorefrontApp.componentFns.ResultsBar = function ResultsBar() {
        const state = getters.getStoreState(store);
        const isShowingItems = getters.isShowingItems(state);
        const crumbs = getters.getStoreBreadcrumbs(state).slice(0, -1);

        return h(
            "div",
            { [scopeAttr]: "", className: "results-bar" },
            h(
                "div",
                { className: "results-main" },
                crumbs.length > 0
                    ? h(
                          "div",
                          {
                              key: "crumbs",
                              className: "store-breadcrumbs",
                              "aria-label": "Store navigation",
                          },
                          crumbs.map((item) => [
                              h(
                                  "button",
                                  {
                                      type: "button",
                                      className: "breadcrumb-link",
                                      onClick: () =>
                                          actions.navigateToBreadcrumb(item.id),
                                  },
                                  item.label,
                              ),
                              h(
                                  "span",
                                  { className: "breadcrumb-separator" },
                                  "›",
                              ),
                          ]),
                      )
                    : null,
                h(
                    "div",
                    { key: "title", className: "results-heading" },
                    h("h1", null, getters.getStoreHeader(state).title),
                    isShowingItems
                        ? h(
                              "span",
                              { className: "results-count" },
                              getResultText(state),
                          )
                        : null,
                ),
                getters.hasActiveFilters(state)
                    ? h(
                          "div",
                          { key: "chips", className: "filter-chips" },
                          state.searchQuery
                              ? FilterChip(`"${state.searchQuery}"`, () =>
                                    actions.clearSearch(),
                                )
                              : null,
                          state.typeFilter
                              ? FilterChip(
                                    getters.formatType(state.typeFilter),
                                    () => actions.setTypeFilter(""),
                                )
                              : null,
                          state.affordableOnly
                              ? FilterChip("Within my balance", () =>
                                    actions.setAffordableOnly(false),
                                )
                              : null,
                      )
                    : null,
                !isShowingItems && state.view === "categories"
                    ? h(
                          "div",
                          { key: "popular", className: "filter-chips" },
                          h(
                              "span",
                              { className: "results-count" },
                              "Popular searches",
                          ),
                          (storeConfig.searchTags || []).map((tag) =>
                              h(
                                  "button",
                                  {
                                      type: "button",
                                      className: "filter-chip",
                                      onClick: () =>
                                          actions.applySearchQuery(tag),
                                  },
                                  tag,
                              ),
                          ),
                      )
                    : null,
            ),
            isShowingItems
                ? h(
                      "label",
                      { className: "results-sort" },
                      h("span", null, "Sort by"),
                      h(
                          "select",
                          {
                              value: state.sortOrder,
                              onChange: (event) =>
                                  actions.setSortOrder(event.target.value),
                          },
                          [
                              ["match", "Best match"],
                              ["name", "Name (A-Z)"],
                              ["price-asc", "Price: low to high"],
                              ["price-desc", "Price: high to low"],
                          ].map(([value, label]) =>
                              h("option", { value }, label),
                          ),
                      ),
                  )
                : null,
        );
    };
})();
