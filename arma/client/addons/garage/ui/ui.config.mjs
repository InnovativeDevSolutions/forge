export default {
    addonName: "garage",
    title: "FORGE Vehicle Garage",
    logLabel: "Garage UI",
    outputDir: "_site",
    jsBundles: [
        {
            name: "Garage UI app",
            output: "garage-ui.js",
            sources: [
                "src/runtime.js",
                "src/media.js",
                "src/data.js",
                "src/registry/store.js",
                "src/bridge.js",
                "src/registry/events.js",
                "src/views/helpers.js",
                "src/components/widgets.js",
                "src/views/Toolbar.js",
                "src/views/VehicleList.js",
                "src/views/DetailPanel.js",
                "src/components/AppShell.js",
                "src/bootstrap.js",
            ],
        },
    ],
    cssBundles: [
        {
            name: "Garage UI styles",
            output: "garage-ui.css",
            sources: ["src/styles.css"],
            theme: "light",
            themeOverrides: ["src/theme-dark.css"],
        },
    ],
    site: {
        styles: ["garage-ui.css"],
        commonScripts: ["forge-webui.js"],
        scripts: ["garage-ui.js"],
    },
};
