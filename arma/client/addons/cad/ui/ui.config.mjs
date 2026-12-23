export default {
    addonName: "cad",
    title: "FORGE CAD",
    logLabel: "CAD UI",
    outputDir: "_site",
    generateIndex: false,
    jsBundles: [
        {
            name: "CAD shared bridge/runtime",
            output: "cad-shared.js",
            // The shared theme switch (ForgeWebUI.setTheme); the CAD pages do
            // not load the rest of the shared runtime.
            sources: ["../../common/ui/src/theme.js", "src/shared.js"],
        },
        {
            name: "CAD topbar app",
            output: "cad-topbar.js",
            sources: ["src/topbar.js"],
        },
        {
            name: "CAD sidepanel app",
            output: "cad-sidepanel.js",
            sources: [
                "src/sidepanel/requestTypes.js",
                "src/sidepanel/selectors.js",
                "src/sidepanel/layout.js",
                "src/sidepanel/actions.js",
                "src/sidepanel/requests.js",
                "src/sidepanel/contracts.js",
                "src/sidepanel/roster.js",
                "src/sidepanel/index.js",
            ],
        },
        {
            name: "CAD dispatcher app",
            output: "cad-dispatcher.js",
            sources: [
                "src/dispatcher/formatters.js",
                "src/dispatcher/modals.js",
                "src/dispatcher/render.js",
                "src/dispatcher/index.js",
            ],
        },
        {
            name: "CAD bottombar app",
            output: "cad-bottombar.js",
            sources: ["src/bottombar.js"],
        },
    ],
    cssBundles: [
        {
            name: "CAD common styles",
            output: "cad-common.css",
            sources: ["src/styles/common.css"],
            theme: "light",
        },
        {
            name: "CAD topbar styles",
            output: "cad-topbar.css",
            sources: ["src/styles/topbar.css"],
        },
        {
            name: "CAD sidepanel styles",
            output: "cad-sidepanel.css",
            sources: ["src/styles/sidepanel.css"],
            theme: "light",
        },
        {
            name: "CAD dispatcher styles",
            output: "cad-dispatcher.css",
            sources: ["src/styles/dispatcher.css"],
            theme: "light",
            themeOverrides: ["src/styles/dispatcher-dark.css"],
        },
        {
            name: "CAD bottombar styles",
            output: "cad-bottombar.css",
            sources: ["src/styles/bottombar.css"],
        },
    ],
    htmlTemplates: [
        {
            name: "CAD topbar page",
            output: "topbar.html",
            source: "src/topbar.html",
        },
        {
            name: "CAD sidepanel page",
            output: "sidepanel.html",
            source: "src/sidepanel.html",
        },
        {
            name: "CAD dispatcher page",
            output: "dispatcher.html",
            source: "src/dispatcher.html",
        },
        {
            name: "CAD bottombar page",
            output: "bottombar.html",
            source: "src/bottombar.html",
        },
    ],
    site: {},
};
