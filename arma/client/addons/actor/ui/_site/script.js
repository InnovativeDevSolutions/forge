/**
 * Interaction Menu - radial (pie) menu
 *
 * Selection is directional: the wedge under the cursor's angle from the centre is
 * highlighted, no matter how far out the cursor is, and a click anywhere outside
 * the hub picks it. The hub closes the menu, or goes back out of a sub-menu.
 *
 * Keyboard: 1-9 pick a wedge, arrow keys move the highlight, Enter/Space pick,
 * Backspace goes back, Tab/Escape close.
 *
 * SQF calls window.updateAvailableActions(actions) once the page has loaded.
 */

"use strict";

//=============================================================================
// #region DEFINITIONS
//=============================================================================

const SVG_NS = "http://www.w3.org/2000/svg";

// 24x24 stroke icons
const ICONS = {
    tablet: '<rect x="3" y="5" width="18" height="14" rx="2"/><rect x="6" y="8" width="10.5" height="8" rx=".5"/><path d="M19 11.2v1.6"/>',
    phone: '<rect x="7" y="2.5" width="10" height="19" rx="2"/><path d="M11 18.5h2"/>',
    atm: '<rect x="2.5" y="5.5" width="19" height="13" rx="2"/><path d="M2.5 10h19M6 15h4"/>',
    bank: '<path d="M3 9.5 12 4l9 5.5M4.5 20h15M6 10.5v7M10 10.5v7M14 10.5v7M18 10.5v7"/>',
    store: '<path d="M3 4h2.5l2.2 10.5h10.6L20.5 7H7"/><circle cx="9.5" cy="19" r="1.4"/><circle cx="17" cy="19" r="1.4"/>',
    device: '<rect x="6" y="6" width="12" height="12" rx="1.5"/><rect x="9.5" y="9.5" width="5" height="5"/><path d="M9 3v3M15 3v3M9 18v3M15 18v3M3 9h3M3 15h3M18 9h3M18 15h3"/>',
    garage: '<path d="M3 20V9l9-5 9 5v11"/><path d="M7 20v-7h10v7M7 16h10"/>',
    vg: '<path d="M5 16.5h14M4 16.5v-3.2l2-4.8h12l2 4.8v3.2"/><circle cx="7.5" cy="17" r="1.8"/><circle cx="16.5" cy="17" r="1.8"/>',
    va: '<path d="M12 3 4.5 6v5.5c0 4.5 3.2 8.2 7.5 9.5 4.3-1.3 7.5-5 7.5-9.5V6z"/>',
    player: '<circle cx="12" cy="8" r="3.5"/><path d="M5 20a7 7 0 0 1 14 0"/>',
    transport: '<circle cx="6" cy="18" r="2"/><circle cx="18" cy="6" r="2"/><path d="M8 18h7.5a3.5 3.5 0 0 0 0-7h-7a3.5 3.5 0 0 1 0-7H16"/>',
    missionSetup: '<path d="M5 21V4M5 4h11l-2 4 2 4H5"/>',
    headquarters: '<path d="M5 21V4h9v17M14 9h5v12M3 21h18"/><path d="M8 8h3M8 12h3M8 16h3M16.5 13h.01M16.5 17h.01"/>',
    destination: '<path d="M12 21s-6.5-6-6.5-11a6.5 6.5 0 0 1 13 0c0 5-6.5 11-6.5 11z"/><circle cx="12" cy="10" r="2.3"/>',
};

const baseMenuItems = [
    // CAD, Organization and other apps open from the tablet's home screen.
    { id: "tablet", title: "Tablet", description: "Open your tablet: CAD, organization and more", action: "actor::open::tablet" },
    { id: "phone", title: "Phone", description: "Access and manage your personal phone", action: "actor::open::phone" },
];

const actionDefinitions = {
    atm: { id: "atm", title: "ATM", description: "Access the ATM", action: "actor::open::atm" },
    bank: { id: "bank", title: "Bank", description: "Access your bank account and manage finances", action: "actor::open::bank" },
    phone: { id: "phone", title: "Phone", description: "Access and manage your personal phone", action: "actor::open::phone" },
    missionSetup: { id: "missionSetup", title: "Mission Setup", description: "Open framework mission setup", action: "actor::open::missionSetup" },
    store: { id: "store", title: "Store", description: "Browse and purchase items from the store", action: "actor::open::store" },
    device: { id: "device", title: "Device", description: "Manage devices and settings", action: "actor::open::device" },
    garage: { id: "garage", title: "Garage", description: "Access and manage your vehicle collection", action: "actor::open::garage" },
    player: { id: "player", title: "Player", description: "Interact with player-specific actions", action: "actor::open::iplayer" },
    va: { id: "va", title: "Arsenal", description: "Access your virtual arsenal", action: "actor::open::vlocker" },
    vg: { id: "vg", title: "V. Garage", description: "Access your virtual garage", action: "actor::open::vgarage" },
    transport: { id: "transport", title: "Transport", description: "Show available travel destinations", action: "actor::show::transport" },
    headquarters: { id: "headquarters", title: "Headquarters", description: "Your organization's office", action: "actor::open::headquarters" },
};

//=============================================================================
// #region STATE
//=============================================================================

const state = {
    rootItems: [...baseMenuItems],
    // Stack of open menus; the last entry is shown. Each is { title, items }.
    stack: [{ title: "Interaction", items: [...baseMenuItems] }],
    active: -1, // highlighted wedge index, -1 none, -2 hub
    busy: false, // an action was picked and the menu is closing
};

const currentMenu = () => state.stack[state.stack.length - 1];

function buildRootItems(actionList) {
    const items = [...baseMenuItems];
    const seen = new Set(items.map((item) => item.id));

    (Array.isArray(actionList) ? actionList : []).forEach((entry) => {
        if (!Array.isArray(entry) || entry.length !== 2) {
            console.warn("Invalid action format:", entry);
            return;
        }

        const [type, value] = entry;
        const definition = actionDefinitions[type];
        if (!definition) {
            console.warn(`No definition found for: ${type}`);
            return;
        }

        const context = value && typeof value === "object" ? value : { value };

        // Two ATMs nearby should still be one wedge.
        const key = `${type}:${JSON.stringify(context)}`;
        if (seen.has(key) || (seen.has(type) && !["garage", "vg", "transport", "player", "headquarters"].includes(type))) return;
        seen.add(key);
        seen.add(type);

        const item = { ...definition, context };
        if (["garage", "vg"].includes(type)) {
            item.subtitle = context.name || context.garageType || "";
        } else if (type === "transport") {
            item.subtitle = context.label || "";
        } else if (type === "headquarters") {
            // Several entries: enter, visit, leave, blinds...
            item.title = context.title || item.title;
            item.description = context.description || item.description;
        } else if (type === "player" && typeof value === "string") {
            item.subtitle = value;
        }
        items.push(item);
    });

    return items;
}

function transportMenu(item) {
    const context = item.context || {};
    const destinations = Array.isArray(context.destinations) ? context.destinations : [];

    return {
        title: context.label || "Transport",
        items: destinations.map((destination, index) => ({
            id: `transport-destination-${index}`,
            icon: "destination",
            title: destination.label || destination.name || "Destination",
            subtitle: destination.cost ? `$${destination.cost}` : "",
            description: "Request transport to this destination",
            action: "actor::request::transport",
            context: { ...context, destination },
        })),
    };
}

//=============================================================================
// #region BRIDGE
//=============================================================================

function sendAlert(event, data = {}) {
    if (typeof A3API !== "undefined") {
        A3API.SendAlert(JSON.stringify({ event, data }));
    } else {
        console.log("[A3API missing] alert:", event, data);
    }
}

function closeMenu() {
    if (state.busy) return;
    state.busy = true;
    sendAlert("actor::close::menu");
}

function goBack() {
    if (state.stack.length > 1) {
        state.stack.pop();
        state.active = -1;
        render(true);
    } else {
        closeMenu();
    }
}

function activate(index) {
    if (state.busy) return;
    const item = currentMenu().items[index];
    if (!item) return;

    if (item.action === "actor::show::transport") {
        const menu = transportMenu(item);
        if (menu.items.length === 0) return;
        state.stack.push(menu);
        state.active = -1;
        render(true);
        return;
    }

    state.busy = true;
    const wedge = document.querySelector(`.wedge[data-index="${index}"]`);
    if (wedge) wedge.classList.add("pressed");
    // Let the press flash show before Arma closes the display.
    setTimeout(() => sendAlert(item.action, item.context || {}), 70);
}

//=============================================================================
// #region GEOMETRY
//=============================================================================

const geom = { size: 0, cx: 0, cy: 0, outer: 0, inner: 0, step: 0 };

function computeGeometry(count) {
    const size = Math.round(Math.max(340, Math.min(window.innerHeight * 0.62, 640)));
    geom.size = size;
    geom.cx = size / 2;
    geom.cy = size / 2;
    geom.outer = size / 2 - 12;
    geom.inner = geom.outer * 0.42;
    geom.step = count > 0 ? 360 / count : 360;
}

const rad = (deg) => (deg * Math.PI) / 180;
const polar = (r, deg) => [geom.cx + r * Math.cos(rad(deg)), geom.cy + r * Math.sin(rad(deg))];

// Centre angle of wedge i; wedge 0 sits at 12 o'clock.
const wedgeAngle = (i) => -90 + i * geom.step;

function wedgePath(i, count) {
    const { outer, inner } = geom;
    const gap = count > 1 ? 3 : 0; // px between wedges, parallel-sided

    if (count === 1) {
        // Full annulus: two circles, even-odd fill.
        const circle = (r) =>
            `M ${geom.cx + r} ${geom.cy} A ${r} ${r} 0 1 1 ${geom.cx - r} ${geom.cy} A ${r} ${r} 0 1 1 ${geom.cx + r} ${geom.cy} Z`;
        return `${circle(outer)} ${circle(inner)}`;
    }

    const half = geom.step / 2;
    const centre = wedgeAngle(i);
    const offOuter = (Math.asin(gap / 2 / outer) * 180) / Math.PI;
    const offInner = (Math.asin(gap / 2 / inner) * 180) / Math.PI;

    const [x1, y1] = polar(outer, centre - half + offOuter);
    const [x2, y2] = polar(outer, centre + half - offOuter);
    const [x3, y3] = polar(inner, centre + half - offInner);
    const [x4, y4] = polar(inner, centre - half + offInner);
    const large = geom.step > 180 ? 1 : 0;

    return [
        `M ${x1} ${y1}`,
        `A ${outer} ${outer} 0 ${large} 1 ${x2} ${y2}`,
        `L ${x3} ${y3}`,
        `A ${inner} ${inner} 0 ${large} 0 ${x4} ${y4}`,
        "Z",
    ].join(" ");
}

// Which wedge (or the hub) a screen point is aiming at.
function hitTest(clientX, clientY) {
    const ring = document.querySelector(".radial");
    if (!ring) return -1;

    const box = ring.getBoundingClientRect();
    const dx = clientX - (box.left + box.width / 2);
    const dy = clientY - (box.top + box.height / 2);
    const scale = box.width / geom.size || 1;

    if (Math.hypot(dx, dy) < geom.inner * scale) return -2;

    const count = currentMenu().items.length;
    if (count === 0) return -1;

    const deg = (Math.atan2(dy, dx) * 180) / Math.PI; // -180..180, 0 = east
    const fromTop = (deg + 90 + geom.step / 2 + 720) % 360;
    return Math.floor(fromTop / geom.step) % count;
}

//=============================================================================
// #region RENDER
//=============================================================================

function el(tag, className, text) {
    const node = document.createElement(tag);
    if (className) node.className = className;
    if (text !== undefined) node.textContent = text;
    return node;
}

function svgEl(tag, attrs) {
    const node = document.createElementNS(SVG_NS, tag);
    Object.entries(attrs).forEach(([k, v]) => node.setAttribute(k, v));
    return node;
}

function iconSvg(name) {
    const markup = ICONS[name];
    if (!markup) return null;
    const svg = svgEl("svg", { viewBox: "0 0 24 24" });
    svg.innerHTML = markup;
    return svg;
}

function render(swap = false) {
    const root = document.getElementById("app");
    if (!root) return;

    const menu = currentMenu();
    const items = menu.items;
    computeGeometry(items.length);
    root.innerHTML = "";

    const ring = el("div", swap ? "radial swap" : "radial");
    ring.style.width = `${geom.size}px`;
    ring.style.height = `${geom.size}px`;

    const svg = svgEl("svg", { viewBox: `0 0 ${geom.size} ${geom.size}`, width: geom.size, height: geom.size });
    // Radial fills for the wedges; the colours come from the theme in style.css.
    const defs = svgEl("defs", {});
    const gradient = (id, stops) => {
        const g = svgEl("radialGradient", { id, gradientUnits: "userSpaceOnUse", cx: geom.cx, cy: geom.cy, r: geom.outer });
        stops.forEach(([offset, color]) => g.appendChild(svgEl("stop", { offset, style: `stop-color: var(${color})` })));
        defs.appendChild(g);
    };
    gradient("wedge-fill", [["0.4", "--wedge-inner"], ["1", "--wedge-outer"]]);
    gradient("wedge-fill-active", [["0.4", "--wedge-active-inner"], ["1", "--wedge-active-outer"]]);
    svg.appendChild(defs);

    svg.appendChild(svgEl("circle", { class: "outer-ring", cx: geom.cx, cy: geom.cy, r: geom.outer + 7 }));

    items.forEach((item, i) => {
        svg.appendChild(
            svgEl("path", {
                class: "wedge",
                "data-index": i,
                d: wedgePath(i, items.length),
                "fill-rule": "evenodd",
            }),
        );
    });

    // Small arrow on the inner edge that follows the cursor direction.
    const pointer = svgEl("g", { class: "pointer" });
    pointer.appendChild(
        svgEl("path", {
            d: `M ${geom.cx + geom.inner - 9} ${geom.cy - 6} L ${geom.cx + geom.inner - 2} ${geom.cy} L ${geom.cx + geom.inner - 9} ${geom.cy + 6} Z`,
        }),
    );
    svg.appendChild(pointer);
    ring.appendChild(svg);

    // Labels sit at the middle of each wedge.
    const labelRadius = (geom.outer + geom.inner) / 2;
    const band = geom.outer - geom.inner;
    const chord = items.length > 1 ? 2 * labelRadius * Math.sin(rad(geom.step / 2)) : band * 2;
    const labelWidth = Math.max(56, Math.min(band - 8, chord * 0.82));

    items.forEach((item, i) => {
        const [x, y] = items.length === 1 ? [geom.cx, geom.cy - labelRadius] : polar(labelRadius, wedgeAngle(i));
        const label = el("div", "label");
        label.dataset.index = i;
        label.style.left = `${x}px`;
        label.style.top = `${y}px`;
        label.style.width = `${labelWidth}px`;

        if (i < 9) label.appendChild(el("span", "hotkey", String(i + 1)));
        const icon = iconSvg(item.icon || item.id);
        if (icon) label.appendChild(icon);
        label.appendChild(el("div", "title", item.title));
        if (item.subtitle) label.appendChild(el("div", "subtitle", item.subtitle));
        ring.appendChild(label);
    });

    const hubSize = geom.inner * 2 - 16;
    const hub = el("div", "hub");
    hub.style.width = `${hubSize}px`;
    hub.style.height = `${hubSize}px`;
    hub.appendChild(el("div", "eyebrow"));
    hub.appendChild(el("div", "hub-title"));
    hub.appendChild(el("div", "hub-desc"));
    ring.appendChild(hub);

    root.appendChild(ring);

    if (items.length === 0) {
        hub.querySelector(".hub-desc").textContent = "No actions available";
    }

    let hints = document.querySelector(".hints");
    if (!hints) {
        hints = el("div", "hints");
        document.body.appendChild(hints);
    }
    hints.innerHTML = "";
    const hint = (key, text) => {
        const span = el("span");
        span.appendChild(el("kbd", "", key));
        span.appendChild(document.createTextNode(text));
        hints.appendChild(span);
    };
    hint("Click", "Select");
    if (items.length > 1) hint(`1-${Math.min(9, items.length)}`, "Quick select");
    if (state.stack.length > 1) hint("Bksp", "Back");
    hint("Tab", "Close");

    setActive(state.active, true);
}

function setActive(index, force = false) {
    if (index === state.active && !force) return;
    state.active = index;

    document.querySelectorAll(".wedge, .label").forEach((node) => {
        node.classList.toggle("active", Number(node.dataset.index) === index);
    });

    const menu = currentMenu();
    const hub = document.querySelector(".hub");
    const pointer = document.querySelector(".pointer");
    if (!hub) return;

    const eyebrow = hub.querySelector(".eyebrow");
    const title = hub.querySelector(".hub-title");
    const desc = hub.querySelector(".hub-desc");
    const isSub = state.stack.length > 1;

    hub.classList.toggle("active", index === -2);

    if (index >= 0 && menu.items[index]) {
        const item = menu.items[index];
        eyebrow.textContent = menu.title;
        title.textContent = item.subtitle ? `${item.title} \u00b7 ${item.subtitle}` : item.title;
        desc.textContent = item.description || "";
        if (pointer && menu.items.length > 1) {
            pointer.setAttribute("transform", `rotate(${wedgeAngle(index)} ${geom.cx} ${geom.cy})`);
            pointer.classList.add("visible");
        }
    } else {
        eyebrow.textContent = menu.title;
        title.textContent = isSub ? "Back" : "Close";
        desc.textContent =
            index === -2
                ? isSub
                    ? "Return to the interaction menu"
                    : "Close the interaction menu"
                : `${menu.items.length} action${menu.items.length === 1 ? "" : "s"}`;
        if (pointer) pointer.classList.remove("visible");
    }
}

//=============================================================================
// #region INPUT
//=============================================================================

function onMouseMove(e) {
    if (state.busy) return;
    setActive(hitTest(e.clientX, e.clientY));
}

function onMouseDown(e) {
    if (state.busy || e.button !== 0) return;
    const index = hitTest(e.clientX, e.clientY);
    if (index === -2) goBack();
    else if (index >= 0) activate(index);
}

function onContextMenu(e) {
    e.preventDefault();
    goBack();
}

// In game the browser control has no keyboard focus, so SQF forwards menu
// keys through window.menuKey. If a key also reaches the page directly, the
// second copy within a short window is dropped so it doesn't pick twice
// (e.g. "1" opening a sub-menu and then picking that sub-menu's first item).
const KEY_DEDUPE_MS = 150;
let lastKey = { key: "", time: 0 };

function isDuplicateKey(key) {
    const now = Date.now();
    const duplicate = lastKey.key === key && now - lastKey.time < KEY_DEDUPE_MS;
    lastKey = { key, time: now };
    return duplicate;
}

window.menuKey = function menuKey(key) {
    onKeyDown({ key: String(key), preventDefault() {} });
};

function onKeyDown(e) {
    if (e.key !== "Tab" && e.key !== "Escape" && isDuplicateKey(e.key)) {
        e.preventDefault();
        return;
    }

    const count = currentMenu().items.length;

    switch (e.key) {
        case "Tab":
        case "Escape":
            e.preventDefault();
            closeMenu();
            return;
        case "Backspace":
            e.preventDefault();
            goBack();
            return;
        case "Enter":
        case " ":
            e.preventDefault();
            if (state.active >= 0) activate(state.active);
            else if (state.active === -2) goBack();
            return;
        case "ArrowRight":
        case "ArrowDown":
            e.preventDefault();
            if (count) setActive(state.active < 0 ? 0 : (state.active + 1) % count);
            return;
        case "ArrowLeft":
        case "ArrowUp":
            e.preventDefault();
            if (count) setActive(state.active < 0 ? count - 1 : (state.active - 1 + count) % count);
            return;
        default:
            if (/^[1-9]$/.test(e.key)) {
                const index = Number(e.key) - 1;
                if (index < count) {
                    setActive(index);
                    activate(index);
                }
            }
    }
}

//=============================================================================
// #region SQF ENTRY POINTS
//=============================================================================

function updateAvailableActions(actionList) {
    state.rootItems = buildRootItems(actionList);
    state.stack = [{ title: "Interaction", items: state.rootItems }];
    state.active = -1;
    render();
}

window.updateAvailableActions = updateAvailableActions;

//=============================================================================
// #region INITIALIZATION
//=============================================================================

let initialized = false;

function initializeMenu() {
    if (initialized) return;
    initialized = true;

    document.addEventListener("mousemove", onMouseMove);
    document.addEventListener("mousedown", onMouseDown);
    document.addEventListener("contextmenu", onContextMenu);
    document.addEventListener("keydown", onKeyDown);
    window.addEventListener("resize", () => render());

    render();
    sendAlert("actor::get::actions");
}

if (document.readyState !== "loading") {
    initializeMenu();
} else {
    document.addEventListener("DOMContentLoaded", initializeMenu);
}
