(function () {
    const StorefrontApp = (window.StorefrontApp = window.StorefrontApp || {});
    const { h } = StorefrontApp.runtime;
    const store = StorefrontApp.store;
    const getters = StorefrontApp.getters;
    const actions = StorefrontApp.actions;
    const { storeConfig } = StorefrontApp.data;
    const scopeAttr = "data-ui-store-cart";

    StorefrontApp.componentFns = StorefrontApp.componentFns || {};

    StorefrontApp.componentFns.Cart = function Cart() {
        const state = getters.getStoreState(store);
        const summary = getters.summarizeCart(state.cartItems);
        const paymentSources = getters.getPaymentSources(storeConfig);
        const selectedPaymentSource =
            getters.getPaymentSourceById(
                storeConfig,
                state.selectedPaymentSource,
            ) || null;
        const availablePaymentSourceCount = paymentSources.filter(
            (source) => source.enabled !== false,
        ).length;
        const selectedPaymentLabel = selectedPaymentSource
            ? selectedPaymentSource.label
            : "Select Payment";
        const selectedPaymentBalance = selectedPaymentSource
            ? Number(selectedPaymentSource.balance || 0)
            : 0;
        const remainingSourceBalance = Math.max(
            0,
            selectedPaymentBalance - summary.total,
        );

        return h(
            "div",
            {
                className: state.cartOpen ? "is-open" : "",
                [scopeAttr]: "",
                "aria-hidden": state.cartOpen ? "false" : "true",
            },
            h(
                "aside",
                { className: "store-cart" },
                h(
                    "section",
                    { className: "cart-card" },
                    h(
                        "div",
                        { className: "cart-header" },
                        h(
                            "div",
                            null,
                            h("span", { className: "eyebrow" }, "Cart"),
                            h(
                                "h2",
                                { className: "section-title" },
                                "Acquisition Queue",
                            ),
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
                            "X",
                        ),
                    ),
                    h(
                        "div",
                        { className: "cart-kpi" },
                        h(
                            "div",
                            { className: "cart-kpi-card" },
                            h("span", { className: "kpi-label" }, "Items"),
                            h(
                                "span",
                                { className: "kpi-value" },
                                summary.lineCount,
                            ),
                        ),
                        h(
                            "div",
                            { className: "cart-kpi-card" },
                            h("span", { className: "kpi-label" }, "Payment"),
                            h(
                                "span",
                                { className: "kpi-value" },
                                selectedPaymentLabel,
                            ),
                        ),
                    ),
                    h(
                        "div",
                        { className: "cart-status" },
                        h("span", { className: "eyebrow" }, "Payment Source"),
                        h(
                            "div",
                            { className: "payment-source-field" },
                            h(
                                "select",
                                {
                                    className: "payment-source-select",
                                    value: state.selectedPaymentSource || "",
                                    onChange: (event) =>
                                        actions.selectPaymentSource(
                                            event.target.value,
                                        ),
                                },
                                h(
                                    "option",
                                    {
                                        value: "",
                                        disabled: true,
                                    },
                                    "Select Payment",
                                ),
                                paymentSources.map((source) =>
                                    h(
                                        "option",
                                        {
                                            value: source.id,
                                            disabled: source.enabled === false,
                                        },
                                        source.enabled === false
                                            ? `${source.label} (Locked)`
                                            : source.label,
                                    ),
                                ),
                            ),
                            selectedPaymentSource
                                ? h(
                                      "div",
                                      {
                                          className: "payment-source-meta",
                                      },
                                      h(
                                          "div",
                                          null,
                                          h(
                                              "div",
                                              {
                                                  className:
                                                      "payment-source-row",
                                              },
                                              h(
                                                  "span",
                                                  {
                                                      className:
                                                          "payment-source-label",
                                                  },
                                                  selectedPaymentSource.label,
                                              ),
                                              h(
                                                  "span",
                                                  {
                                                      className:
                                                          "payment-source-balance",
                                                  },
                                                  getters.formatCurrency(
                                                      selectedPaymentSource.balance,
                                                  ),
                                              ),
                                          ),
                                          h(
                                              "p",
                                              {
                                                  className:
                                                      "payment-source-detail",
                                              },
                                              selectedPaymentSource.detail,
                                          ),
                                      ),
                                      h(
                                          "span",
                                          {
                                              className: "payment-source-state",
                                          },
                                          availablePaymentSourceCount > 0
                                              ? selectedPaymentSource.enabled ===
                                                false
                                                  ? "Locked"
                                                  : "Available"
                                              : "Unavailable",
                                      ),
                                  )
                                : h(
                                      "div",
                                      {
                                          className: "payment-source-meta",
                                      },
                                      h(
                                          "span",
                                          {
                                              className: "payment-source-label",
                                          },
                                          "Select Payment",
                                      ),
                                      h(
                                          "span",
                                          {
                                              className: "payment-source-state",
                                          },
                                          availablePaymentSourceCount > 0
                                              ? "Required"
                                              : "Unavailable",
                                      ),
                                  ),
                        ),
                    ),
                    h(
                        "div",
                        {
                            className: "cart-lines",
                            "data-preserve-scroll-id": "cart-lines",
                        },
                        summary.lineCount > 0
                            ? state.cartItems.map((item) =>
                                  h(
                                      "div",
                                      { className: "cart-line" },
                                      h(
                                          "div",
                                          { className: "cart-line-top" },
                                          h(
                                              "div",
                                              {
                                                  className: "cart-line-copy",
                                              },
                                              h(
                                                  "div",
                                                  {
                                                      className:
                                                          "cart-line-title",
                                                  },
                                                  item.name,
                                              ),
                                          ),
                                          h(
                                              "strong",
                                              null,
                                              getters.formatCurrency(
                                                  getters.parsePrice(
                                                      item.price,
                                                  ) * item.quantity,
                                              ),
                                          ),
                                      ),
                                      h(
                                          "div",
                                          { className: "cart-line-controls" },
                                          h(
                                              "div",
                                              { className: "qty-controls" },
                                              h(
                                                  "button",
                                                  {
                                                      type: "button",
                                                      className:
                                                          "store-btn store-btn-secondary qty-btn",
                                                      onClick: () =>
                                                          actions.decrementCartItem(
                                                              item.code,
                                                          ),
                                                  },
                                                  "-",
                                              ),
                                              h(
                                                  "span",
                                                  { className: "qty-badge" },
                                                  item.quantity,
                                              ),
                                              h(
                                                  "button",
                                                  {
                                                      type: "button",
                                                      className:
                                                          "store-btn store-btn-secondary qty-btn",
                                                      onClick: () =>
                                                          actions.incrementCartItem(
                                                              item.code,
                                                          ),
                                                  },
                                                  "+",
                                              ),
                                          ),
                                          h(
                                              "button",
                                              {
                                                  type: "button",
                                                  className:
                                                      "store-btn store-btn-secondary remove-btn",
                                                  onClick: () =>
                                                      actions.removeCartItem(
                                                          item.code,
                                                      ),
                                              },
                                              "Remove",
                                          ),
                                      ),
                                  ),
                              )
                            : h(
                                  "div",
                                  { className: "cart-empty" },
                                  "No items are queued yet. Add products from the catalog to build a checkout payload.",
                              ),
                    ),
                    h(
                        "div",
                        { className: "cart-summary" },
                        h(
                            "div",
                            { className: "summary-row" },
                            h("span", { className: "summary-label" }, "Items"),
                            h(
                                "span",
                                { className: "summary-value" },
                                summary.itemCount,
                            ),
                        ),
                        h(
                            "div",
                            { className: "summary-row" },
                            h(
                                "span",
                                { className: "summary-label" },
                                "Subtotal",
                            ),
                            h(
                                "span",
                                { className: "summary-value" },
                                getters.formatCurrency(summary.subtotal),
                            ),
                        ),
                        h(
                            "div",
                            { className: "summary-row" },
                            h(
                                "span",
                                { className: "summary-label" },
                                "Remaining Source",
                            ),
                            h(
                                "span",
                                { className: "summary-value" },
                                getters.formatCurrency(remainingSourceBalance),
                            ),
                        ),
                        h(
                            "div",
                            { className: "summary-row total" },
                            h("span", { className: "summary-label" }, "Total"),
                            h(
                                "span",
                                { className: "summary-value" },
                                getters.formatCurrency(summary.total),
                            ),
                        ),
                    ),
                    h(
                        "div",
                        { className: "summary-actions" },
                        h(
                            "button",
                            {
                                type: "button",
                                className: "store-btn store-btn-primary",
                                disabled:
                                    summary.lineCount === 0 ||
                                    !selectedPaymentSource ||
                                    state.isCheckingOut,
                                onClick: () => actions.requestCheckout(),
                            },
                            state.isCheckingOut
                                ? "Submitting Request..."
                                : "Submit Checkout",
                        ),
                    ),
                ),
            ),
        );
    };
})();
