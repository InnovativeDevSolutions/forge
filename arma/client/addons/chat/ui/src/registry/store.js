(function () {
    const ChatApp = (window.ChatApp = window.ChatApp || {});
    const { createSignal } = ChatApp.runtime;
    const { MAX_MESSAGES } = ChatApp.data;

    class ChatStore {
        constructor() {
            [this.getUid, this.setUid] = createSignal("");
            [this.getLoaded, this.setLoaded] = createSignal(false);
            // From the server, oldest first.
            [this.getMessages, this.setMessages] = createSignal([]);
            // Sent by this page, no reply yet: {nonce, text, error}.
            [this.getOutbox, this.setOutbox] = createSignal([]);
            [this.getPlayers, this.setPlayers] = createSignal([]);
            // Arrived while scrolled up.
            [this.getUnseen, this.setUnseen] = createSignal(0);
            // Characters typed, as the server counts them.
            [this.getDraftLength, this.setDraftLength] = createSignal(0);
        }

        // Adds messages the page does not have yet, in order. Returns the
        // new ones.
        addMessages(messages) {
            const current = this.getMessages.peek();
            const known = new Set(current.map((message) => message.id));
            const added = messages.filter((message) => !known.has(message.id));
            if (!added.length) {
                return added;
            }

            this.setMessages(
                current
                    .concat(added)
                    .sort((a, b) => a.id - b.id)
                    .slice(-MAX_MESSAGES),
            );
            return added;
        }

        sortedPlayers() {
            const uid = this.getUid();
            return this.getPlayers()
                .slice()
                .sort((a, b) => {
                    if ((a.uid === uid) !== (b.uid === uid)) {
                        return a.uid === uid ? -1 : 1;
                    }
                    return a.name.localeCompare(b.name);
                });
        }
    }

    ChatApp.store = new ChatStore();
})();
