(function () {
    const TabletApp = (window.TabletApp = window.TabletApp || {});
    const { h } = TabletApp.runtime;
    const store = TabletApp.store;
    const bridge = TabletApp.bridge;

    // Icons for CfgForgeTablet app entries (icon = "..."). Unknown names use
    // "default".
    const ICONS = {
        dispatch:
            '<circle cx="12" cy="12" r="8" /><circle cx="12" cy="12" r="3" />' +
            '<path d="M12 2v4M12 18v4M2 12h4M18 12h4" />',
        org:
            '<path d="M4 21V8l8-5 8 5v13" /><path d="M9 21v-6h6v6" />' +
            '<path d="M8 10h.01M12 10h.01M16 10h.01" />',
        chat:
            '<path d="M21 11.5a8.4 8.4 0 0 1-12.3 7.4L3 21l2.1-5.7A8.4 8.4 0 1 1 21 11.5z" />' +
            '<path d="M9 11.5h.01M12.5 11.5h.01M16 11.5h.01" />',
        mail:
            '<rect x="3" y="5" width="18" height="14" rx="2" />' +
            '<path d="M3.5 7.5L12 13.5l8.5-6" />',
        default:
            '<rect x="4" y="4" width="7" height="7" rx="1.5" />' +
            '<rect x="13" y="4" width="7" height="7" rx="1.5" />' +
            '<rect x="4" y="13" width="7" height="7" rx="1.5" />' +
            '<rect x="13" y="13" width="7" height="7" rx="1.5" />',
    };

    const MONTHS = [
        "January",
        "February",
        "March",
        "April",
        "May",
        "June",
        "July",
        "August",
        "September",
        "October",
        "November",
        "December",
    ];

    function formatDate(date) {
        if (date.length < 3) {
            return "";
        }

        const [year, month, day] = date;
        return `${day} ${MONTHS[month - 1] || ""} ${year}`;
    }

    function AppIcon(name) {
        return h("svg", {
            viewBox: "0 0 24 24",
            "aria-hidden": "true",
            ref: (node) => {
                node.innerHTML = ICONS[name] || ICONS.default;
            },
        });
    }

    function StatusBar() {
        return [
            h("span", { className: "status-player" }, store.getPlayer()),
            " ",
            h("span", { className: "status-clock" }, store.getTime()),
        ];
    }

    function Hero() {
        return [
            h("div", { className: "hero-clock" }, store.getTime()),
            h("div", { className: "hero-date" }, formatDate(store.getDate())),
        ];
    }

    function AppTile(app) {
        const badge = app.badge > 99 ? "99+" : String(app.badge);
        return h(
            "button",
            {
                type: "button",
                className: "app-tile",
                onClick: () => bridge.requestLaunch(app.id),
            },
            h("span", { className: "app-icon" }, AppIcon(app.icon)),
            h(
                "span",
                { className: "app-text" },
                h("span", { className: "app-title" }, app.title || app.id),
                app.description
                    ? h("span", { className: "app-desc" }, app.description)
                    : null,
            ),
            app.badge > 0 ? h("span", { className: "app-badge" }, badge) : null,
        );
    }

    function AppGrid() {
        const apps = store.getApps();
        if (!apps.length) {
            return h(
                "p",
                { className: "app-empty" },
                "No apps are installed on this tablet.",
            );
        }
        return apps.map(AppTile);
    }

    // Drawn once; the status bar, clock and apps are islands
    // (see home.js), so a clock tick never redraws the app tiles.
    function Home() {
        return h(
            "div",
            { className: "home" },
            h(
                "header",
                { className: "status-bar" },
                h("span", { className: "os-name" }, "FORGE OS"),
                h("div", {
                    id: "tablet-status-root",
                    className: "status-right",
                }),
            ),
            h(
                "main",
                { className: "home-main" },
                h("section", { id: "tablet-hero-root", className: "hero" }),
                h("section", {
                    id: "tablet-apps-root",
                    className: "app-grid",
                    "aria-label": "Apps",
                }),
            ),
            h(
                "footer",
                { className: "home-hint" },
                "Press F1 on the tablet to come back here.",
            ),
        );
    }

    TabletApp.componentFns = TabletApp.componentFns || {};
    Object.assign(TabletApp.componentFns, { AppGrid, Hero, Home, StatusBar });
})();
