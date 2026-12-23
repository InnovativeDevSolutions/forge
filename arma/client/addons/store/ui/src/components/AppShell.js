(function () {
    const StorefrontApp = (window.StorefrontApp = window.StorefrontApp || {});
    const { h } = StorefrontApp.runtime;
    const { island } = window.ForgeWebUI;
    const WindowTitleBar = window.SharedUI.componentFns.WindowTitleBar;
    const store = StorefrontApp.store;
    const getters = StorefrontApp.getters;
    const actions = StorefrontApp.actions;
    const { catalog } = StorefrontApp.data;
    const scopeAttr = "data-ui-store-app-shell";

    StorefrontApp.components = StorefrontApp.components || {};
    StorefrontApp.componentFns = StorefrontApp.componentFns || {};

    function renderStoreBody(state) {
        const {
            DepartmentTile,
            ProductCard,
            EmptyStateCard,
            TileGrid,
            ProductGrid,
            CatalogPager,
        } = StorefrontApp.componentFns;

        if (getters.isShowingItems(state)) {
            const items = getters.getVisibleItems(state);
            const pagination = getters.getCatalogPagination(
                state,
                items.length,
            );
            const progress = getters.getCatalogProgress(state);
            const isFiltered = getters.hasActiveFilters(state);
            const quantityByCode = state.cartItems.reduce((acc, item) => {
                acc[item.code] = item.quantity;
                return acc;
            }, {});

            if (items.length === 0) {
                return ProductGrid(
                    progress.pending > 0
                        ? EmptyStateCard({
                              isLoading: true,
                              title: isFiltered
                                  ? "Searching inventory"
                                  : "Loading inventory",
                              copy:
                                  progress.total > 1
                                      ? `Checked ${progress.total - progress.pending} of ${progress.total} departments. The first search takes longer while they load.`
                                      : "Fetching the items in this department.",
                          })
                        : EmptyStateCard({
                              title: isFiltered
                                  ? "No matching items"
                                  : "Nothing in stock",
                              copy:
                                  progress.failed > 0
                                      ? `${progress.failed} department(s) did not load. Search again to retry.`
                                      : isFiltered
                                        ? "Nothing here fits your search and filters. Try fewer words or another department."
                                        : "This department has no items for sale.",
                              actionLabel: isFiltered
                                  ? "Clear search and filters"
                                  : "",
                              onAction: () => actions.clearSearchAndFilters(),
                          }),
                );
            }

            return [
                ProductGrid(
                    items
                        .slice(pagination.startIndex - 1, pagination.endIndex)
                        .map((item) =>
                            ProductCard(item, quantityByCode[item.code] || 0),
                        ),
                ),
                CatalogPager(pagination),
            ];
        }

        const cards =
            {
                weapons: catalog.weaponCards,
                vehicles: catalog.vehicleCards,
            }[state.view] || catalog.categoryCards;
        return TileGrid(cards.map((card) => DepartmentTile(card)));
    }

    StorefrontApp.components.App = function App() {
        const { ShopHeader, DepartmentStrip, ResultsBar, Filters, Cart } =
            StorefrontApp.componentFns;
        // The shell reads only what decides its layout. The header, strip,
        // filters, results and cart are islands that re-render on their own.
        const isShowingItems = getters.isShowingItems({
            view: store.getView(),
            typeFilter: store.getTypeFilter(),
            affordableOnly: store.getAffordableOnly(),
            searchQuery: store.getSearchQuery(),
        });
        const notice = store.getNotice();

        return h(
            "div",
            { [scopeAttr]: "" },
            WindowTitleBar({
                kicker: "FORGE Logistics",
                title: "Supply Exchange",
                onClose: () => actions.closeStore(),
                closeLabel: "Close store interface",
            }),
            island("store-header", () => ShopHeader()),
            h(
                "div",
                { className: "store-stage" },
                island("store-strip", () => DepartmentStrip()),
                h(
                    "div",
                    {
                        className: isShowingItems
                            ? "store-app has-sidebar"
                            : "store-app",
                    },
                    isShowingItems
                        ? h(
                              "aside",
                              {
                                  key: "sidebar",
                                  className: "store-sidebar",
                                  "data-preserve-scroll-id": "store-sidebar",
                              },
                              island("store-filters", () => Filters()),
                          )
                        : null,
                    h(
                        "main",
                        { key: "main", className: "store-main" },
                        island("store-results-bar", () => ResultsBar()),
                        island("store-body", () =>
                            renderStoreBody(getters.getStoreState(store)),
                        ),
                    ),
                ),
                island("store-cart", () => Cart()),
            ),
            notice.text
                ? h(
                      "div",
                      { key: "notice", className: "store-toast-stack" },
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
        );
    };
})();
