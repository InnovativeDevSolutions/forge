(function () {
    const ForgeWebUI = window.ForgeWebUI;
    const MailApp = window.MailApp;
    const store = MailApp.store;
    const { Composer, Folders, MailList, Reader } = MailApp.componentFns;

    const islands = [
        { id: "mail-folders-root", render: Folders },
        { id: "mail-list-root", render: MailList },
        // Only the signals the shown view reads are tracked, so incoming
        // mail redraws the reader but never an open form.
        {
            id: "mail-pane-root",
            render: () => (store.getComposing() ? Composer() : Reader()),
        },
    ];

    const app = ForgeWebUI.createApp({
        name: "mail",
        root: "#app",
        setup({ root }) {
            root.replaceChildren(MailApp.components.App());

            islands.forEach((island) => {
                ForgeWebUI.mount(
                    document.getElementById(island.id),
                    island.render,
                    {
                        preserveScroll: false,
                    },
                );
            });

            MailApp.bridge.notifyReady();
        },
    });

    app.start();
})();
