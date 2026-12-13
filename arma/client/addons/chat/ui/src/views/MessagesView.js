(function () {
    const ChatApp = (window.ChatApp = window.ChatApp || {});
    const { h } = ChatApp.runtime;
    const store = ChatApp.store;
    const actions = ChatApp.actions;
    const { HEADING_SECONDS, MAX_LENGTH, isSameGroup } = ChatApp.data;
    const { Avatar, Icon } = ChatApp.componentFns;

    function Message(message, previous, next, uid) {
        const mine = message.uid === uid;
        const first = !isSameGroup(previous, message);
        const last = !isSameGroup(message, next);
        const classes = ["msg"];
        if (mine) {
            classes.push("is-mine");
        }
        if (first) {
            classes.push("is-first");
        }
        if (last) {
            classes.push("is-last");
        }

        let side = null;
        if (!mine) {
            side = last
                ? Avatar(message.uid, message.name)
                : h("span", { className: "avatar-gap" });
        }

        return h(
            "div",
            { className: classes.join(" ") },
            side,
            h(
                "div",
                { className: "msg-body" },
                first && !mine
                    ? h("div", { className: "msg-name" }, message.name)
                    : null,
                h(
                    "div",
                    { className: "bubble", title: message.time },
                    message.text,
                ),
                last ? h("div", { className: "msg-meta" }, message.time) : null,
            ),
        );
    }

    function Outgoing(entry) {
        const link = (label, onClick) =>
            h("button", { type: "button", className: "link", onClick }, label);

        return h(
            "div",
            {
                className: `msg is-mine is-first is-last ${
                    entry.error ? "is-failed" : "is-sending"
                }`,
            },
            h(
                "div",
                { className: "msg-body" },
                h("div", { className: "bubble" }, entry.text),
                h(
                    "div",
                    { className: "msg-meta" },
                    entry.error || "Sending…",
                    entry.error
                        ? [
                              " ",
                              link("Try again", () => actions.retry(entry)),
                              " ",
                              link("Discard", () => actions.discard(entry)),
                          ]
                        : null,
                ),
            ),
        );
    }

    function Messages() {
        const messages = store.getMessages();
        const outbox = store.getOutbox();
        const uid = store.getUid();
        const rows = [];

        messages.forEach((message, index) => {
            const previous = messages[index - 1];
            if (
                !previous ||
                message.sentAt - previous.sentAt > HEADING_SECONDS
            ) {
                rows.push(
                    h("div", { className: "time-heading" }, message.time),
                );
            }
            rows.push(Message(message, previous, messages[index + 1], uid));
        });

        outbox.forEach((entry) => rows.push(Outgoing(entry)));

        if (!rows.length) {
            const loaded = store.getLoaded();
            rows.push(
                h(
                    "div",
                    { className: "empty" },
                    h(
                        "strong",
                        null,
                        loaded ? "No messages yet" : "Loading messages…",
                    ),
                    loaded
                        ? h(
                              "span",
                              null,
                              "Everyone on the server sees what you send.",
                          )
                        : null,
                ),
            );
        }

        return rows;
    }

    function JumpButton() {
        const unseen = store.getUnseen();
        return h(
            "button",
            {
                type: "button",
                className: "jump",
                hidden: unseen === 0,
                onClick: () => actions.scrollToBottom(),
            },
            unseen === 1 ? "1 new message" : `${unseen} new messages`,
        );
    }

    // What is typed stays in the textarea, which is never redrawn; only the
    // counter and the send button follow it.
    function SendControls() {
        const left = MAX_LENGTH - store.getDraftLength();
        return [
            h(
                "span",
                {
                    className: left < 0 ? "count is-over" : "count",
                    hidden: left > 50,
                },
                left,
            ),
        ];
    }

    function SendButton() {
        return h(
            "button",
            {
                type: "button",
                className: "send",
                title: "Send",
                "aria-label": "Send",
                disabled: !actions.canSend(),
                onClick: () =>
                    actions.submit(document.getElementById("chat-input")),
            },
            Icon("send"),
        );
    }

    ChatApp.componentFns = ChatApp.componentFns || {};
    Object.assign(ChatApp.componentFns, {
        JumpButton,
        Messages,
        SendButton,
        SendControls,
    });
})();
