(function () {
    const TabletApp = (window.TabletApp = window.TabletApp || {});
    const { h } = TabletApp.runtime;
    const store = TabletApp.store;
    const bridge = TabletApp.bridge;

    // Hardware keys in the bottom bezel. F1 goes to the home screen and is lit
    // while it shows; F2 and F3 have no function yet; power closes the tablet.
    function Keys() {
        const onHome = !store.getActiveApp();
        const spare = (label) =>
            h(
                "button",
                { type: "button", className: "key key-spare", tabindex: "-1" },
                label,
            );

        return h(
            "div",
            { className: "keys" },
            h(
                "button",
                {
                    type: "button",
                    className: onHome ? "key is-active" : "key",
                    title: "Home",
                    onClick: () => bridge.requestHome(),
                },
                "F1",
            ),
            spare("F2"),
            spare("F3"),
            h(
                "button",
                {
                    type: "button",
                    className: "key key-power",
                    title: "Turn off the tablet",
                    "aria-label": "Turn off the tablet",
                    onClick: () => bridge.requestClose(),
                },
                h(
                    "svg",
                    { viewBox: "0 0 24 24", "aria-hidden": "true" },
                    h("path", { d: "M12 3v8" }),
                    h("path", { d: "M6.3 6.8a8 8 0 1 0 11.4 0" }),
                ),
            ),
        );
    }

    TabletApp.componentFns = TabletApp.componentFns || {};
    TabletApp.componentFns.Keys = Keys;
})();
