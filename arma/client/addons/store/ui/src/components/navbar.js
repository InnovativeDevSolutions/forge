(function () {
    const StorefrontApp = (window.StorefrontApp = window.StorefrontApp || {});
    const { h } = StorefrontApp.runtime;
    const getters = StorefrontApp.getters;
    const store = StorefrontApp.store;
    const actions = StorefrontApp.actions;
    const scopeAttr = "data-ui-store-navbar";

    StorefrontApp.componentFns = StorefrontApp.componentFns || {};

    StorefrontApp.componentFns.Navbar = function Navbar() {
        const state = getters.getStoreState(store);
        const items = getters.getStoreBreadcrumbs(state);
        const cartSummary = getters.summarizeCart(state.cartItems);

        return h(
            "nav",
            { [scopeAttr]: "" },
            h(
                "div",
                {
                    className: "store-breadcrumbs",
                    "aria-label": "Store navigation",
                },
                items.map((item, index) => {
                    const isCurrent = index === items.length - 1;

                    if (isCurrent) {
                        return h(
                            "span",
                            { className: "breadcrumb-current" },
                            item.label,
                        );
                    }

                    return [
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
                        h("span", { className: "breadcrumb-separator" }, "/"),
                    ];
                }),
            ),
            h(
                "button",
                {
                    type: "button",
                    className: "store-cart-btn",
                    onClick: () => actions.toggleCart(),
                    title: state.cartOpen ? "Close cart" : "Open cart",
                    "aria-label": state.cartOpen ? "Close cart" : "Open cart",
                },
                h("span", {
                    className: "cart-toggle-icon",
                    "aria-hidden": "true",
                }),
                cartSummary.itemCount > 0
                    ? h(
                          "span",
                          { className: "cart-count" },
                          cartSummary.itemCount,
                      )
                    : null,
            ),
        );
    };
})();
