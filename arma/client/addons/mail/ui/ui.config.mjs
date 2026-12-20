export default {
    addonName: "mail",
    title: "Mail",
    logLabel: "Mail UI",
    outputDir: "_site",
    jsBundles: [
        {
            name: "Mail UI app",
            output: "mail-ui.js",
            sources: [
                "src/runtime.js",
                "src/data.js",
                "src/registry/store.js",
                "src/bridge.js",
                "src/registry/events.js",
                "src/components/common.js",
                "src/views/MailboxView.js",
                "src/views/ReaderView.js",
                "src/views/ComposerView.js",
                "src/components/AppShell.js",
                "src/bootstrap.js",
            ],
        },
    ],
    cssBundles: [
        {
            name: "Mail UI styles",
            output: "mail-ui.css",
            sources: ["src/styles.css"],
            theme: "light",
        },
    ],
    site: {
        styles: ["mail-ui.css"],
        commonScripts: ["forge-webui.js"],
        scripts: ["mail-ui.js"],
    },
};
