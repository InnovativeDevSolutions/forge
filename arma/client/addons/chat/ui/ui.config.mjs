export default {
    addonName: "chat",
    title: "Chat",
    logLabel: "Chat UI",
    outputDir: "_site",
    jsBundles: [
        {
            name: "Chat UI app",
            output: "chat-ui.js",
            sources: [
                "src/runtime.js",
                "src/data.js",
                "src/registry/store.js",
                "src/bridge.js",
                "src/registry/events.js",
                "src/components/common.js",
                "src/views/SideView.js",
                "src/views/MessagesView.js",
                "src/components/AppShell.js",
                "src/bootstrap.js",
            ],
        },
    ],
    cssBundles: [
        {
            name: "Chat UI styles",
            output: "chat-ui.css",
            sources: ["src/styles.css"],
            theme: "light",
        },
    ],
    site: {
        styles: ["chat-ui.css"],
        commonScripts: ["forge-webui.js"],
        scripts: ["chat-ui.js"],
    },
};
