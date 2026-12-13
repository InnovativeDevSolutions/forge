(function () {
    const ForgeWebUI = window.ForgeWebUI;
    const TabletApp = window.TabletApp;
    const { AppGrid, Hero, Home, StatusBar } = TabletApp.componentFns;

    const islands = [
        { id: "tablet-status-root", render: StatusBar },
        { id: "tablet-hero-root", render: Hero },
        { id: "tablet-apps-root", render: AppGrid },
    ];

    const app = ForgeWebUI.createApp({
        name: "tablet-home",
        root: "#app",
        setup({ root }) {
            root.replaceChildren(Home());

            islands.forEach((island) => {
                ForgeWebUI.mount(
                    document.getElementById(island.id),
                    island.render,
                    {
                        preserveScroll: false,
                    },
                );
            });

            TabletApp.bridge.notifyReady();
        },
    });

    app.start();
})();
