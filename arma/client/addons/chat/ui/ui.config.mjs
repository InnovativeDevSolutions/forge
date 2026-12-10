export default {
    addonName: "chat",
    title: "Chat",
    logLabel: "Chat UI",
    outputDir: "_site",
    jsBundles: [
        {
            name: "Chat UI app",
            output: "chat-ui.js",
            sources: ["src/app.js"],
        },
    ],
    cssBundles: [
        {
            name: "Chat UI styles",
            output: "chat-ui.css",
            sources: ["src/styles.css"],
        },
    ],
    site: {
        styles: ["chat-ui.css"],
        commonScripts: ["forge-webui.js"],
        scripts: ["chat-ui.js"],
    },
};
