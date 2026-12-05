(function () {
    const OrgPortal = (window.OrgPortal = window.OrgPortal || {});
    const { h } = OrgPortal.runtime;

    const ICONS = {
        close: ["M6 6l12 12", "M18 6L6 18"],
        send: ["M5 12h14", "M13 6l6 6-6 6"],
        credit: [
            "M3 8a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z",
            "M3 10h18",
        ],
        remove: [
            "M5 7h14",
            "M10 11v6",
            "M14 11v6",
            "M6 7l1 12h10l1-12",
            "M9 7V4h6v3",
        ],
        plus: ["M12 5v14", "M5 12h14"],
    };

    function icon(name) {
        return h(
            "svg",
            { className: "icon", viewBox: "0 0 24 24", "aria-hidden": "true" },
            ...(ICONS[name] || []).map((d) => h("path", { d })),
        );
    }

    function money(value) {
        return "$" + Math.round(Number(value) || 0).toLocaleString("en-US");
    }

    function shortMoney(value) {
        const amount = Number(value) || 0;
        return Math.abs(amount) >= 1e6
            ? "$" + (amount / 1e6).toFixed(2) + "M"
            : money(amount);
    }

    // Credit interest arrives as a fraction (0.1) or a percentage (10).
    function percent(rate) {
        const value = Number(rate) || 0;
        return Math.round((value <= 1 ? value * 100 : value) * 10) / 10 + "%";
    }

    function initials(name) {
        return String(name || "?")
            .split(/[\s.]+/)
            .filter(Boolean)
            .map((part) => part[0].toUpperCase())
            .join("")
            .slice(0, 2);
    }

    function damageOf(unit) {
        const damage = parseInt(unit && unit.damage, 10);
        return Number.isFinite(damage) ? Math.min(100, Math.max(0, damage)) : 0;
    }

    function closeApp() {
        const bridge = window.RegistryApp && window.RegistryApp.bridge;
        if (bridge && typeof bridge.close === "function") {
            bridge.close({});
        }
    }

    function header(content) {
        return h(
            "header",
            { className: "org-hd" },
            ...content,
            // Closes the app: the tablet goes back to its home screen.
            h(
                "button",
                {
                    type: "button",
                    className: "org-close",
                    title: "Close",
                    "aria-label": "Close",
                    onClick: closeApp,
                },
                icon("close"),
            ),
        );
    }

    function card(props, ...children) {
        const { title, subtitle, actions, className } = props || {};
        return h(
            "section",
            { className: "org-card" + (className ? " " + className : "") },
            title
                ? h(
                      "div",
                      { className: "org-card-hd" },
                      h("h3", null, title),
                      subtitle ? h("p", null, subtitle) : null,
                      actions
                          ? h(
                                "div",
                                { className: "org-card-actions" },
                                ...actions,
                            )
                          : null,
                  )
                : null,
            ...children,
        );
    }

    function kpi(label, value, note) {
        return h(
            "div",
            { className: "org-kpi" },
            h("span", null, label),
            h("strong", { title: String(value) }, value),
            note ? h("small", null, note) : null,
        );
    }

    function empty(text) {
        return h("div", { className: "org-empty" }, text);
    }

    OrgPortal.ui = {
        icon,
        money,
        shortMoney,
        percent,
        initials,
        damageOf,
        closeApp,
        header,
        card,
        kpi,
        empty,
    };
})();
