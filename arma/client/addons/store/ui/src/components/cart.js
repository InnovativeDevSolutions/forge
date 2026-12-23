(function () {
    const StorefrontApp = (window.StorefrontApp = window.StorefrontApp || {});
    const { h } = StorefrontApp.runtime;
    const store = StorefrontApp.store;
    const getters = StorefrontApp.getters;
    const actions = StorefrontApp.actions;
    const { storeConfig } = StorefrontApp.data;
    const scopeAttr = "data-ui-store-cart";

    StorefrontApp.componentFns = StorefrontApp.componentFns || {};

    function CartLine(item) {
        const { ItemImage, QuantityStepper } = StorefrontApp.componentFns;
        const price = getters.parsePrice(item.price);

        return h(
            "div",
            { key: "line:" + item.code, className: "cart-line" },
            ItemImage(item.image || "", item.name),
            h(
                "div",
                { className: "cart-line-info" },
                h("span", { className: "cart-line-title" }, item.name),
                item.quantity > 1
                    ? h(
                          "span",
                          { key: "each", className: "cart-line-each" },
                          `${getters.formatCurrency(price)} each`,
                      )
                    : null,
                h(
                    "div",
                    { key: "controls", className: "cart-line-controls" },
                    QuantityStepper(item.code, item.quantity),
                    h(
                        "button",
                        {
                            type: "button",
                            className: "cart-remove",
                            onClick: () => actions.removeCartItem(item.code),
                        },
                        "Remove",
                    ),
                ),
            ),
            h(
                "strong",
                { className: "cart-line-total" },
                getters.formatCurrency(price * item.quantity),
            ),
        );
    }

    function PaymentPicker(state, sources, selected) {
        return h(
            "label",
            { className: "cart-payment" },
            h("span", { className: "cart-label" }, "Pay with"),
            h(
                "select",
                {
                    value: state.selectedPaymentSource || "",
                    onChange: (event) =>
                        actions.selectPaymentSource(event.target.value),
                },
                h(
                    "option",
                    { value: "", disabled: true },
                    "Select a payment source",
                ),
                sources.map((source) =>
                    h(
                        "option",
                        {
                            value: source.id,
                            disabled: source.enabled === false,
                        },
                        source.enabled === false
                            ? `${source.label} (locked)`
                            : `${source.label} (${getters.formatCurrency(source.balance)})`,
                    ),
                ),
            ),
            selected && selected.detail
                ? h("span", { className: "cart-note" }, selected.detail)
                : null,
        );
    }

    StorefrontApp.componentFns.Cart = function Cart() {
        const state = getters.getStoreState(store);
        const summary = getters.summarizeCart(state.cartItems);
        const sources = getters.getPaymentSources(storeConfig);
        const selected = getters.getPaymentSourceById(
            storeConfig,
            state.selectedPaymentSource,
        );
        const remaining = selected ? selected.balance - summary.total : 0;
        const isShort = Boolean(selected) && remaining < 0;
        const isEmpty = summary.lineCount === 0;

        return h(
            "div",
            {
                className: state.cartOpen ? "is-open" : "",
                [scopeAttr]: "",
                "aria-hidden": state.cartOpen ? "false" : "true",
            },
            h("div", {
                className: "cart-scrim",
                onClick: () => actions.closeCart(),
            }),
            h(
                "aside",
                { className: "store-cart" },
                h(
                    "div",
                    { className: "cart-top" },
                    h(
                        "h2",
                        null,
                        isEmpty
                            ? "Your cart"
                            : `Your cart (${summary.itemCount})`,
                    ),
                    h(
                        "button",
                        {
                            type: "button",
                            className: "cart-close",
                            "aria-label": "Close cart",
                            title: "Close cart",
                            onClick: () => actions.closeCart(),
                        },
                        StorefrontApp.componentFns.Icon(
                            "M6 6l12 12",
                            "M18 6L6 18",
                        ),
                    ),
                ),
                h(
                    "div",
                    {
                        className: "cart-lines",
                        "data-preserve-scroll-id": "cart-lines",
                    },
                    isEmpty
                        ? h(
                              "div",
                              { key: "empty", className: "cart-empty" },
                              h("strong", null, "Your cart is empty"),
                              h(
                                  "span",
                                  null,
                                  "Items you add will show up here.",
                              ),
                          )
                        : state.cartItems.map(CartLine),
                ),
                h(
                    "div",
                    { className: "cart-summary" },
                    PaymentPicker(state, sources, selected),
                    h(
                        "div",
                        { className: "summary-row" },
                        h("span", null, "Balance after purchase"),
                        h(
                            "span",
                            { className: isShort ? "is-short" : "" },
                            !selected
                                ? "-"
                                : isShort
                                  ? `${getters.formatCurrency(-remaining)} short`
                                  : getters.formatCurrency(remaining),
                        ),
                    ),
                    h(
                        "div",
                        { className: "summary-row is-total" },
                        h("span", null, "Total"),
                        h("span", null, getters.formatCurrency(summary.total)),
                    ),
                    h(
                        "button",
                        {
                            type: "button",
                            className: "store-btn store-btn-primary",
                            disabled:
                                isEmpty ||
                                !selected ||
                                isShort ||
                                state.isCheckingOut,
                            onClick: () => actions.requestCheckout(),
                        },
                        state.isCheckingOut
                            ? "Placing order..."
                            : isShort
                              ? "Not enough funds"
                              : "Check out",
                    ),
                ),
            ),
        );
    };
})();
