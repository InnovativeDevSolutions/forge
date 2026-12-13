(function () {
    const ChatApp = (window.ChatApp = window.ChatApp || {});
    const { batch } = ChatApp.runtime;
    const store = ChatApp.store;
    const bridge = window.ForgeWebUI.createBridge({
        closeEvent: "chat::close",
        globalName: "ForgeBridge",
        readyEvent: "chat::ready",
    });

    bridge.on("chat::history", (data) => {
        batch(() => {
            store.setUid(data.uid || "");
            store.setLoaded(true);
            ChatApp.actions.receiveMessages(data.messages || []);
        });
        ChatApp.actions.scrollToBottom();
    });

    bridge.on("chat::message", (message) => {
        ChatApp.actions.receiveLive(message);
    });

    bridge.on("chat::send::failure", (data) => {
        ChatApp.actions.failOutgoing(data.nonce, data.message || "Not sent.");
    });

    bridge.on("chat::players", (data) => {
        batch(() => {
            if (data.uid) {
                store.setUid(data.uid);
            }
            store.setPlayers(data.players || []);
        });
    });

    ChatApp.bridge = {
        notifyReady() {
            return bridge.ready({ loaded: true });
        },
        receive: bridge.receive,
        requestClose() {
            return bridge.close({});
        },
        requestPlayers() {
            return bridge.send("chat::players", {});
        },
        requestSend(payload) {
            return bridge.send("chat::send", payload);
        },
        sendEvent: bridge.send,
    };
})();
