(function () {
    const ForgeWebUI = window.ForgeWebUI;
    const TabletApp = window.TabletApp;

    const app = ForgeWebUI.createApp({
        name: "tablet-nav",
        root: "#app",
        setup({ root }) {
            ForgeWebUI.mount(root, TabletApp.componentFns.Keys, {
                preserveScroll: false,
            });

            TabletApp.bridge.notifyReady();
        },
    });

    app.start();
})();
