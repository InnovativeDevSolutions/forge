(function () {
    // Icons for CfgForgeTablet app entries (icon = "..."). Unknown names use
    // "default".
    const ICONS = {
        dispatch:
            '<circle cx="12" cy="12" r="8" /><circle cx="12" cy="12" r="3" />' +
            '<path d="M12 2v4M12 18v4M2 12h4M18 12h4" />',
        org:
            '<path d="M4 21V8l8-5 8 5v13" /><path d="M9 21v-6h6v6" />' +
            '<path d="M8 10h.01M12 10h.01M16 10h.01" />',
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

    function send(event, data) {
        if (typeof A3API === "undefined") {
            return false;
        }

        A3API.SendAlert(JSON.stringify({ event: event, data: data || {} }));
        return true;
    }

    function formatDate(date) {
        if (!Array.isArray(date) || date.length < 3) {
            return "";
        }

        const [year, month, day] = date;
        return `${day} ${MONTHS[month - 1] || ""} ${year}`;
    }

    function iconSvg(name) {
        const svg = document.createElementNS(
            "http://www.w3.org/2000/svg",
            "svg",
        );
        svg.setAttribute("viewBox", "0 0 24 24");
        svg.setAttribute("aria-hidden", "true");
        svg.innerHTML = ICONS[name] || ICONS.default;
        return svg;
    }

    function textEl(tag, className, text) {
        const el = document.createElement(tag);
        el.className = className;
        el.textContent = text || "";
        return el;
    }

    function renderApps(apps) {
        const grid = document.getElementById("appGrid");
        grid.replaceChildren();

        if (!apps.length) {
            grid.appendChild(
                textEl(
                    "p",
                    "app-empty",
                    "No apps are installed on this tablet.",
                ),
            );
            return;
        }

        apps.forEach((app) => {
            const tile = document.createElement("button");
            tile.type = "button";
            tile.className = "app-tile";
            tile.addEventListener("click", () =>
                send("tablet::launch", { app: app.id }),
            );

            const icon = document.createElement("span");
            icon.className = "app-icon";
            icon.appendChild(iconSvg(app.icon));

            const text = document.createElement("span");
            text.className = "app-text";
            text.appendChild(textEl("span", "app-title", app.title || app.id));
            if (app.description) {
                text.appendChild(textEl("span", "app-desc", app.description));
            }

            tile.append(icon, text);
            grid.appendChild(tile);
        });
    }

    function render(state) {
        const time = state.time || "--:--";
        document.getElementById("statusClock").textContent = time;
        document.getElementById("heroClock").textContent = time;
        document.getElementById("heroDate").textContent = formatDate(
            state.date,
        );
        document.getElementById("statusPlayer").textContent =
            state.player || "";

        // The clock refreshes every few seconds; only redraw the grid when
        // the app list changes.
        const appsKey = JSON.stringify(state.apps || []);
        if (appsKey !== window.ForgeTablet.appsKey) {
            window.ForgeTablet.appsKey = appsKey;
            renderApps(state.apps || []);
        }
    }

    window.ForgeTablet = {
        appsKey: null,
        receive(state) {
            render(state || {});
        },
    };

    send("tablet::ready");
})();
