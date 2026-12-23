window.CADBottombar = window.CADBottombar || {
    init() {
        // The game answers a page's ready event with the theme.
        window.mapUI.sendEvent("cad::bottombar::ready", {});
        return true;
    },
};

window.CADBottombar.init();
