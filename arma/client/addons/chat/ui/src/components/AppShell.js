(function () {
    const ChatApp = (window.ChatApp = window.ChatApp || {});
    const { h } = ChatApp.runtime;
    const actions = ChatApp.actions;
    const { Icon, RoomAvatar } = ChatApp.componentFns;

    // Drawn once. Everything that changes is an island (see bootstrap.js),
    // so the message box is never redrawn while someone types.
    ChatApp.components = ChatApp.components || {};
    ChatApp.components.App = function App() {
        const input = h("textarea", {
            id: "chat-input",
            className: "input",
            rows: 1,
            placeholder: "Message everyone",
            "aria-label": "Message",
            onInput: (event) => actions.updateDraft(event.target),
            onKeydown: (event) => {
                if (event.key === "Enter" && !event.isComposing) {
                    event.preventDefault();
                    actions.submit(event.target);
                }
            },
        });

        return h(
            "div",
            { className: "chat" },
            h(
                "header",
                { className: "head" },
                Icon("chat"),
                h("h1", null, "Chat"),
                h(
                    "button",
                    {
                        type: "button",
                        className: "close",
                        title: "Back to the home screen",
                        "aria-label": "Back to the home screen",
                        onClick: () => actions.closeChat(),
                    },
                    Icon("close"),
                ),
            ),
            h(
                "div",
                { className: "main" },
                h(
                    "aside",
                    { className: "side" },
                    h("h2", { className: "side-title" }, "Conversations"),
                    h("div", {
                        id: "chat-conversation-root",
                        className: "conv",
                    }),
                    h("div", { id: "chat-players-root", className: "island" }),
                ),
                h(
                    "main",
                    { className: "room" },
                    h(
                        "header",
                        { className: "room-head" },
                        RoomAvatar(),
                        h(
                            "div",
                            { className: "room-title" },
                            h(
                                "span",
                                { className: "room-name" },
                                "Global chat",
                            ),
                            h("span", {
                                id: "chat-status-root",
                                className: "room-status",
                            }),
                        ),
                    ),
                    h(
                        "div",
                        { className: "messages-wrap" },
                        h("div", {
                            id: "chat-messages-root",
                            className: "messages",
                            onScroll: () => actions.handleScroll(),
                        }),
                        h("div", { id: "chat-jump-root", className: "island" }),
                    ),
                    h(
                        "footer",
                        { className: "composer" },
                        h(
                            "div",
                            { className: "field" },
                            input,
                            h("div", {
                                id: "chat-count-root",
                                className: "island",
                            }),
                        ),
                        h("div", { id: "chat-send-root", className: "island" }),
                    ),
                ),
            ),
        );
    };
})();
