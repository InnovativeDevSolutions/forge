export default {
    addonName: "org",
    title: "Organization",
    logLabel: "Org UI",
    outputDir: "_site",
    jsBundles: [
        {
            name: "Org UI app",
            output: "org-ui.js",
            sources: [
                "src/runtime.js",
                "src/registry/store.js",
                "src/bridge.js",
                "src/portal/data.js",
                "src/portal/store.js",
                "src/portal/getters.js",
                "src/portal/actions.js",
                "src/components/ui.js",
                "src/components/ModalLayer.js",
                "src/views/PortalView.js",
                "src/views/HubView.js",
                "src/components/AppShell.js",
                "src/bootstrap.js",
            ],
        },
    ],
    cssBundles: [
        {
            name: "Org UI styles",
            output: "org-ui.css",
            sources: ["src/styles.css"],
        },
    ],
    site: {
        styles: ["org-ui.css"],
        commonScripts: ["forge-webui.js"],
        scripts: ["org-ui.js"],
    },
};
