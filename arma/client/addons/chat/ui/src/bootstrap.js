(function () {
    const ForgeWebUI = window.ForgeWebUI;
    const ChatApp = window.ChatApp;
    const { PLAYERS_REFRESH_MS } = ChatApp.data;
    const fns = ChatApp.componentFns;

    const islands = [
        { id: "chat-conversation-root", render: fns.Conversation },
        { id: "chat-players-root", render: fns.Players },
        { id: "chat-status-root", render: fns.RoomStatus },
        { id: "chat-messages-root", render: fns.Messages },
        { id: "chat-jump-root", render: fns.JumpButton },
        { id: "chat-count-root", render: fns.SendControls },
        { id: "chat-send-root", render: fns.SendButton },
    ];

    const app = ForgeWebUI.createApp({
        name: "chat",
        root: "#app",
        setup({ root }) {
            root.replaceChildren(ChatApp.components.App());

            islands.forEach((island) => {
                ForgeWebUI.mount(
                    document.getElementById(island.id),
                    island.render,
                    {
                        preserveScroll: false,
                    },
                );
            });

            ChatApp.bridge.notifyReady();
            setInterval(
                () => ChatApp.bridge.requestPlayers(),
                PLAYERS_REFRESH_MS,
            );
        },
    });

    app.start();
})();
