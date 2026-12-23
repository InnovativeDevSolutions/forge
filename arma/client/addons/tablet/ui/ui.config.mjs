export default {
    addonName: "tablet",
    title: "FORGE Tablet",
    logLabel: "Tablet UI",
    outputDir: "_site",
    generateIndex: false,
    jsBundles: [
        {
            name: "Tablet home screen",
            output: "tablet-home.js",
            sources: [
                "src/runtime.js",
                "src/registry/store.js",
                "src/bridge.js",
                "src/views/HomeView.js",
                "src/home.js",
            ],
        },
        {
            name: "Tablet bezel keys",
            output: "tablet-nav.js",
            sources: [
                "src/runtime.js",
                "src/registry/store.js",
                "src/bridge.js",
                "src/views/KeysView.js",
                "src/nav.js",
            ],
        },
    ],
    cssBundles: [
        {
            name: "Tablet device frame styles",
            output: "tablet-frame.css",
            sources: ["src/styles/frame.css"],
        },
        {
            name: "Tablet home screen styles",
            output: "tablet-home.css",
            sources: ["src/styles/home.css"],
            theme: "light",
            themeOverrides: ["src/styles/theme-dark.css"],
        },
        {
            name: "Tablet bezel key styles",
            output: "tablet-nav.css",
            sources: ["src/styles/nav.css"],
        },
    ],
    // The home screen and the bezel keys are separate browser controls, so
    // each gets its own page. The frame is static, with no script.
    pages: [
        {
            name: "Tablet home screen page",
            output: "home.html",
            title: "FORGE Tablet",
            logLabel: "Tablet home",
            site: {
                styles: ["tablet-home.css"],
                commonScripts: ["forge-webui.js"],
                scripts: ["tablet-home.js"],
            },
        },
        {
            name: "Tablet bezel keys page",
            output: "nav.html",
            title: "FORGE Tablet keys",
            logLabel: "Tablet keys",
            site: {
                styles: ["tablet-nav.css"],
                commonScripts: ["forge-webui.js"],
                scripts: ["tablet-nav.js"],
            },
        },
    ],
    htmlTemplates: [
        {
            name: "Tablet device frame page",
            output: "frame.html",
            source: "src/frame.html",
        },
        {
            name: "Tablet unloaded app page",
            output: "blank.html",
            source: "src/blank.html",
        },
    ],
    site: {},
};
