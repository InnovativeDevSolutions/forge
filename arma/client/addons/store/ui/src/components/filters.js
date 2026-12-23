(function () {
    const StorefrontApp = (window.StorefrontApp = window.StorefrontApp || {});
    const { h } = StorefrontApp.runtime;
    const store = StorefrontApp.store;
    const getters = StorefrontApp.getters;
    const actions = StorefrontApp.actions;
    const { storeConfig } = StorefrontApp.data;

    StorefrontApp.componentFns = StorefrontApp.componentFns || {};

    function FilterLink({ id, label, count, isActive, isChild, onSelect }) {
        return h(
            "button",
            {
                key: id,
                type: "button",
                className: [
                    "filter-link",
                    isActive ? "is-active" : "",
                    isChild ? "is-child" : "",
                ]
                    .filter(Boolean)
                    .join(" "),
                "aria-pressed": isActive ? "true" : "false",
                onClick: onSelect,
            },
            h("span", { className: "filter-link-label" }, label),
            count === null || count === undefined
                ? null
                : h("span", { className: "filter-link-count" }, count),
        );
    }

    function FilterGroup(title, children) {
        return h(
            "section",
            { key: title, className: "filter-group" },
            h("h2", { className: "filter-title" }, title),
            children,
        );
    }

    StorefrontApp.componentFns.Filters = function Filters() {
        const state = getters.getStoreState(store);
        const departments = getters.getDepartmentLinks(state);
        const types = getters.getTypeOptions(state);
        const paymentSource = getters.getPaymentSourceById(
            storeConfig,
            state.selectedPaymentSource,
        );

        return [
            departments.length > 0
                ? FilterGroup(
                      "Department",
                      departments.map((department) =>
                          FilterLink(
                              Object.assign({}, department, {
                                  onSelect: () =>
                                      actions.selectDepartment(department.id),
                              }),
                          ),
                      ),
                  )
                : null,
            FilterGroup(
                "Price",
                h(
                    "label",
                    { className: "filter-check" },
                    h("input", {
                        type: "checkbox",
                        checked: state.affordableOnly,
                        disabled: !paymentSource,
                        onChange: (event) =>
                            actions.setAffordableOnly(event.target.checked),
                    }),
                    h(
                        "span",
                        null,
                        paymentSource
                            ? `Within ${paymentSource.label} (${getters.formatCurrency(paymentSource.balance)})`
                            : "Within my balance",
                    ),
                ),
            ),
            types.length > 0
                ? FilterGroup("Type", [
                      FilterLink({
                          id: "all-types",
                          label: "All types",
                          isActive: !state.typeFilter,
                          onSelect: () => actions.setTypeFilter(""),
                      }),
                      ...types.map(({ type, label, count }) =>
                          FilterLink({
                              id: type,
                              label,
                              count,
                              isActive: type === state.typeFilter,
                              onSelect: () => actions.setTypeFilter(type),
                          }),
                      ),
                  ])
                : null,
        ];
    };
})();
