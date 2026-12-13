(function () {
    const ChatApp = (window.ChatApp = window.ChatApp || {});
    const { batch } = ChatApp.runtime;
    const store = ChatApp.store;
    const bridge = ChatApp.bridge;
    const { MAX_LENGTH, SEND_TIMEOUT_MS } = ChatApp.data;

    const timers = new Map(); // nonce -> send timeout
    let nonceCounter = 0;

    function messagesNode() {
        return document.getElementById("chat-messages-root");
    }

    function isNearBottom() {
        const list = messagesNode();
        return (
            !list || list.scrollHeight - list.scrollTop - list.clientHeight < 60
        );
    }

    // Ending a batch draws any waiting changes straight away, so the newest
    // message is on the page before it scrolls. Several messages arriving at
    // once each stay in view this way.
    function scrollToBottom() {
        batch(() => store.setUnseen(0));
        const list = messagesNode();
        if (list) {
            list.scrollTop = list.scrollHeight;
        }
    }

    function handleScroll() {
        if (store.getUnseen.peek() && isNearBottom()) {
            store.setUnseen(0);
        }
    }

    function removeOutgoing(nonce) {
        clearTimeout(timers.get(nonce));
        timers.delete(nonce);
        store.setOutbox((outbox) =>
            outbox.filter((entry) => entry.nonce !== nonce),
        );
    }

    function failOutgoing(nonce, error) {
        if (!timers.has(nonce)) {
            return;
        }

        clearTimeout(timers.get(nonce));
        timers.set(nonce, null);
        store.setOutbox((outbox) =>
            outbox.map((entry) =>
                entry.nonce === nonce ? { ...entry, error } : entry,
            ),
        );
        scrollToBottom();
    }

    // Our own messages coming back replace their "Sending…" copies.
    function receiveMessages(messages) {
        const added = store.addMessages(messages);
        const uid = store.getUid.peek();
        added
            .filter((message) => message.uid === uid)
            .forEach((message) => removeOutgoing(message.nonce));
        return added;
    }

    function receiveLive(message) {
        const stick = isNearBottom();
        let added = [];
        batch(() => {
            added = receiveMessages([message]);
        });
        if (!added.length) {
            return;
        }

        if (stick || message.uid === store.getUid.peek()) {
            scrollToBottom();
            return;
        }
        store.setUnseen((unseen) => unseen + 1);
    }

    function send(text) {
        nonceCounter += 1;
        const nonce = `${Date.now()}-${nonceCounter}`;
        timers.set(
            nonce,
            setTimeout(
                () =>
                    failOutgoing(nonce, "Not sent: no reply from the server."),
                SEND_TIMEOUT_MS,
            ),
        );
        store.setOutbox((outbox) => outbox.concat({ nonce, text, error: "" }));
        scrollToBottom();

        if (!bridge.requestSend({ text, nonce })) {
            failOutgoing(nonce, "Not sent: the game isn't connected.");
        }
    }

    function retry(entry) {
        removeOutgoing(entry.nonce);
        send(entry.text);
    }

    // The server counts characters, not the UTF-16 units .length counts.
    function updateDraft(input) {
        store.setDraftLength(Array.from(input.value.trim()).length);

        // Grow with the text up to the CSS max-height.
        input.style.height = "auto";
        input.style.height = `${input.scrollHeight}px`;
    }

    function canSend() {
        const length = store.getDraftLength();
        return length > 0 && length <= MAX_LENGTH;
    }

    function submit(input) {
        if (!canSend()) {
            return;
        }

        // Messages are one line; a pasted line break becomes a space.
        const text = input.value.replace(/\s+/g, " ").trim();
        input.value = "";
        updateDraft(input);
        send(text);
        input.focus();
    }

    function closeChat() {
        return bridge.requestClose();
    }

    ChatApp.actions = {
        canSend,
        closeChat,
        discard: (entry) => removeOutgoing(entry.nonce),
        failOutgoing,
        handleScroll,
        receiveLive,
        receiveMessages,
        retry,
        scrollToBottom,
        submit,
        updateDraft,
    };
})();
