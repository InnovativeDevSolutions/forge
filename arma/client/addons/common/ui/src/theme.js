(function (global) {
    const ForgeWebUI = (global.ForgeWebUI = global.ForgeWebUI || {});

    // Light or dark for every Forge page. The game sends the theme when a
    // page reports ready (common fnc_applyUITheme) and again when the
    // setting changes. Pages style both from data-theme on <html>.
    const THEMES = ["light", "dark"];
    const STORAGE_KEY = "forge.theme";
    let current = "";

    // color-scheme goes on <body>, not <html>: on the root it also turns the
    // browser's own page background dark, which hides the game world behind
    // see-through screens such as the ATM.
    function ensureSchemeStyle() {
        if (document.getElementById("forge-theme-scheme")) return;
        const style = document.createElement("style");
        style.id = "forge-theme-scheme";
        style.textContent =
            ':root[data-theme="dark"] body{color-scheme:dark}:root[data-theme="light"] body{color-scheme:light}';
        (document.head || document.documentElement).appendChild(style);
    }

    function apply(theme) {
        document.documentElement.dataset.theme = theme;
        ensureSchemeStyle();
    }

    function setTheme(theme) {
        const next = THEMES.includes(theme) ? theme : "dark";
        const changed = next !== current;
        current = next;
        apply(next);

        try {
            global.localStorage.setItem(STORAGE_KEY, next);
        } catch (error) {
            // Storage can be unavailable; the game resends the theme anyway.
        }

        if (changed) {
            global.dispatchEvent(
                new CustomEvent("forge:theme", { detail: { theme: next } }),
            );
        }

        return next;
    }

    ForgeWebUI.setTheme = setTheme;
    ForgeWebUI.getTheme = () => current;

    // Start with the last theme used, so a page does not flash the other
    // one before the game's answer arrives.
    try {
        const saved = global.localStorage.getItem(STORAGE_KEY);
        if (THEMES.includes(saved)) {
            current = saved;
            apply(saved);
        }
    } catch (error) {
        // No stored theme: the stylesheet's default applies until then.
    }
})(window);
