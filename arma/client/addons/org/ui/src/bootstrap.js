(function () {
    const ForgeWebUI = window.ForgeWebUI;
    const RegistryApp = window.RegistryApp;
    const OrgPortal = window.OrgPortal;

    // Three mounts so a toast or a sync never redraws an open dialog (which
    // would clear what the player typed), and vice versa.
    const app = ForgeWebUI.createApp({
        name: "org",
        root: "#app",
        setup({ root }) {
            const { h } = ForgeWebUI;
            const main = h("div", { className: "org-main" });
            const toast = h("div");
            const modal = h("div");
            root.replaceChildren(
                h("div", { className: "org-root" }, main, toast, modal),
            );

            ForgeWebUI.mount(main, () => RegistryApp.components.App(), {
                preserveScroll: true,
            });
            ForgeWebUI.mount(toast, () => OrgPortal.componentFns.ToastLayer(), {
                preserveScroll: false,
            });
            ForgeWebUI.mount(modal, () => OrgPortal.componentFns.ModalLayer(), {
                preserveScroll: false,
            });

            RegistryApp.bridge.ready({ loaded: true });
            // The tablet is the org portal: load it straight away.
            RegistryApp.bridge.requestLogin({});
        },
    });

    app.start();
})();
