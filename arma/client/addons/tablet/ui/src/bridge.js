(function () {
    const TabletApp = (window.TabletApp = window.TabletApp || {});
    const store = TabletApp.store;
    const bridge = window.ForgeWebUI.createBridge({
        closeEvent: "tablet::close",
        globalName: "ForgeBridge",
        readyEvent: "tablet::ready",
    });

    bridge.on("tablet::state", (state) => store.applyState(state || {}));

    TabletApp.bridge = {
        notifyReady() {
            return bridge.ready({ loaded: true });
        },
        receive: bridge.receive,
        requestClose() {
            return bridge.close({});
        },
        requestHome() {
            return bridge.send("tablet::home", {});
        },
        requestLaunch(app) {
            return bridge.send("tablet::launch", { app });
        },
        requestThemeMode(mode) {
            return bridge.send("tablet::theme", { mode });
        },
        sendEvent: bridge.send,
    };
})();
