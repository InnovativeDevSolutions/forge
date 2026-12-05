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
            sources: ["src/home.js"],
        },
        {
            name: "Tablet bezel keys",
            output: "tablet-nav.js",
            sources: ["src/nav.js"],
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
        },
        {
            name: "Tablet bezel key styles",
            output: "tablet-nav.css",
            sources: ["src/styles/nav.css"],
        },
    ],
    htmlTemplates: [
        {
            name: "Tablet device frame page",
            output: "frame.html",
            source: "src/frame.html",
        },
        {
            name: "Tablet home screen page",
            output: "home.html",
            source: "src/home.html",
        },
        {
            name: "Tablet bezel keys page",
            output: "nav.html",
            source: "src/nav.html",
        },
    ],
    site: {},
};
