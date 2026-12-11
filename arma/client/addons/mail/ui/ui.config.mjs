export default {
    addonName: "mail",
    title: "Mail",
    logLabel: "Mail UI",
    outputDir: "_site",
    jsBundles: [
        {
            name: "Mail UI app",
            output: "mail-ui.js",
            sources: ["src/app.js"],
        },
    ],
    cssBundles: [
        {
            name: "Mail UI styles",
            output: "mail-ui.css",
            sources: ["src/styles.css"],
        },
    ],
    site: {
        styles: ["mail-ui.css"],
        commonScripts: ["forge-webui.js"],
        scripts: ["mail-ui.js"],
    },
};
