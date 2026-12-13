(function () {
    const ChatApp = (window.ChatApp = window.ChatApp || {});
    const { h } = ChatApp.runtime;
    const store = ChatApp.store;
    const { Avatar, RoomAvatar } = ChatApp.componentFns;

    // The conversation, with its last message under its name.
    function Conversation() {
        const last = store.getMessages().at(-1);
        let preview = "No messages yet";
        if (last) {
            const who = last.uid === store.getUid() ? "You" : last.name;
            preview = `${who}: ${last.text}`;
        }

        return [
            RoomAvatar(),
            h(
                "span",
                { className: "conv-text" },
                h("span", { className: "conv-name" }, "Global chat"),
                h("span", { className: "conv-preview" }, preview),
            ),
            h("span", { className: "conv-time" }, last ? last.time : ""),
        ];
    }

    function Players() {
        const uid = store.getUid();
        const players = store.sortedPlayers();

        return [
            h("h2", { className: "side-title" }, `Online (${players.length})`),
            h(
                "ul",
                { className: "players" },
                players.map((player) =>
                    h(
                        "li",
                        { className: "player" },
                        Avatar(player.uid, player.name),
                        h(
                            "span",
                            { className: "player-name" },
                            player.uid === uid
                                ? `${player.name} (you)`
                                : player.name,
                        ),
                    ),
                ),
            ),
        ];
    }

    function RoomStatus() {
        return `${store.getPlayers().length} online`;
    }

    ChatApp.componentFns = ChatApp.componentFns || {};
    Object.assign(ChatApp.componentFns, { Conversation, Players, RoomStatus });
})();
