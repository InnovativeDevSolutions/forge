(function () {
    // Keep in step with MAX_LENGTH in the server addon's
    // fnc_initChatStore.sqf.
    const MAX_LENGTH = 300;
    // Messages from one sender closer together than this share a group.
    const GROUP_SECONDS = 180;
    // A longer silence than this gets a time heading.
    const HEADING_SECONDS = 600;
    // The server drops old messages past this many; so does the page.
    const MAX_MESSAGES = 100;
    // No reply to a sent message in this long counts as a failure.
    const SEND_TIMEOUT_MS = 10000;
    const PLAYERS_REFRESH_MS = 15000;

    const bridge = window.ForgeWebUI.createBridge({
        closeEvent: "chat::close",
        globalName: "ForgeBridge",
        readyEvent: "chat::ready",
    });

    const state = {
        uid: "",
        loaded: false,
        messages: [], // from the server, oldest first
        outbox: [], // sent by this page, no reply yet: {nonce, text, error}
        players: [],
        unseen: 0, // arrived while scrolled up
    };

    let nonceCounter = 0;
    let els = {};

    // ------------------------------------------------------------ helpers

    function el(tag, className, text) {
        const node = document.createElement(tag);
        if (className) {
            node.className = className;
        }
        if (text !== undefined) {
            node.textContent = text;
        }
        return node;
    }

    function icon(paths) {
        const svg = document.createElementNS(
            "http://www.w3.org/2000/svg",
            "svg",
        );
        svg.setAttribute("viewBox", "0 0 24 24");
        svg.setAttribute("aria-hidden", "true");
        svg.setAttribute("class", "icon");
        svg.innerHTML = paths;
        return svg;
    }

    function initials(name) {
        const words = String(name || "")
            .split(/[^\p{L}\p{N}]+/u)
            .filter(Boolean);
        if (!words.length) {
            return "?";
        }

        const letters =
            words.length > 1
                ? Array.from(words[0])[0] + Array.from(words.at(-1))[0]
                : Array.from(words[0]).slice(0, 2).join("");
        return letters.toUpperCase();
    }

    // The same player always gets the same colour.
    function avatar(uid, name) {
        let hash = 0;
        for (const char of String(uid || name)) {
            hash = (hash * 31 + char.charCodeAt(0)) >>> 0;
        }

        const node = el("span", "avatar", initials(name));
        node.style.setProperty("--hue", String((hash * 137) % 360));
        return node;
    }

    function isNearBottom() {
        const list = els.messages;
        return list.scrollHeight - list.scrollTop - list.clientHeight < 60;
    }

    function scrollToBottom() {
        els.messages.scrollTop = els.messages.scrollHeight;
        state.unseen = 0;
        renderJump();
    }

    // ---------------------------------------------------------- rendering

    function isSameGroup(a, b) {
        return (
            Boolean(a && b) &&
            a.uid === b.uid &&
            Math.abs(b.sentAt - a.sentAt) < GROUP_SECONDS
        );
    }

    function renderMessage(message, previous, next) {
        const mine = message.uid === state.uid;
        const first = !isSameGroup(previous, message);
        const last = !isSameGroup(message, next);

        const row = el("div", "msg");
        row.classList.toggle("is-mine", mine);
        row.classList.toggle("is-first", first);
        row.classList.toggle("is-last", last);

        if (!mine) {
            row.appendChild(
                last
                    ? avatar(message.uid, message.name)
                    : el("span", "avatar-gap"),
            );
        }

        const body = el("div", "msg-body");
        if (first && !mine) {
            body.appendChild(el("div", "msg-name", message.name));
        }

        const bubble = el("div", "bubble", message.text);
        bubble.title = message.time;
        body.appendChild(bubble);

        if (last) {
            body.appendChild(el("div", "msg-meta", message.time));
        }

        row.appendChild(body);
        return row;
    }

    function renderOutgoing(entry) {
        const row = el("div", "msg is-mine is-first is-last");
        row.classList.add(entry.error ? "is-failed" : "is-sending");

        const body = el("div", "msg-body");
        body.appendChild(el("div", "bubble", entry.text));

        const meta = el("div", "msg-meta", entry.error || "Sending…");
        if (entry.error) {
            const retry = el("button", "link", "Try again");
            retry.type = "button";
            retry.addEventListener("click", () => {
                removeOutgoing(entry.nonce);
                send(entry.text);
            });

            const discard = el("button", "link", "Discard");
            discard.type = "button";
            discard.addEventListener("click", () => {
                removeOutgoing(entry.nonce);
                renderMessages();
            });
            meta.append(" ", retry, " ", discard);
        }

        body.appendChild(meta);
        row.appendChild(body);
        return row;
    }

    function renderMessages() {
        const rows = [];

        state.messages.forEach((message, index) => {
            const previous = state.messages[index - 1];
            if (
                !previous ||
                message.sentAt - previous.sentAt > HEADING_SECONDS
            ) {
                rows.push(el("div", "time-heading", message.time));
            }

            rows.push(
                renderMessage(message, previous, state.messages[index + 1]),
            );
        });

        state.outbox.forEach((entry) => rows.push(renderOutgoing(entry)));

        if (!rows.length) {
            const empty = el("div", "empty");
            empty.append(
                el(
                    "strong",
                    "",
                    state.loaded ? "No messages yet" : "Loading messages…",
                ),
            );
            if (state.loaded) {
                empty.append(
                    el(
                        "span",
                        "",
                        "Everyone on the server sees what you send.",
                    ),
                );
            }
            rows.push(empty);
        }

        els.messages.replaceChildren(...rows);
        renderPreview();
    }

    // Last message under the conversation's name in the side list.
    function renderPreview() {
        const last = state.messages.at(-1);
        if (!last) {
            els.preview.textContent = "No messages yet";
            els.previewTime.textContent = "";
            return;
        }

        const who = last.uid === state.uid ? "You" : last.name;
        els.preview.textContent = `${who}: ${last.text}`;
        els.previewTime.textContent = last.time;
    }

    function renderPlayers() {
        const players = state.players.slice().sort((a, b) => {
            if ((a.uid === state.uid) !== (b.uid === state.uid)) {
                return a.uid === state.uid ? -1 : 1;
            }
            return a.name.localeCompare(b.name);
        });

        els.status.textContent = `${players.length} online`;
        els.playersTitle.textContent = `Online (${players.length})`;
        els.players.replaceChildren(
            ...players.map((player) => {
                const row = el("li", "player");
                row.append(
                    avatar(player.uid, player.name),
                    el(
                        "span",
                        "player-name",
                        player.uid === state.uid
                            ? `${player.name} (you)`
                            : player.name,
                    ),
                );
                return row;
            }),
        );
    }

    function renderJump() {
        els.jump.hidden = state.unseen === 0;
        els.jump.textContent =
            state.unseen === 1
                ? "1 new message"
                : `${state.unseen} new messages`;
    }

    function renderComposer() {
        // The server counts characters, not the UTF-16 units .length counts.
        const length = Array.from(els.input.value.trim()).length;
        const left = MAX_LENGTH - length;

        els.send.disabled = length === 0 || left < 0;
        els.count.hidden = left > 50;
        els.count.textContent = String(left);
        els.count.classList.toggle("is-over", left < 0);

        // Grow with the text up to the CSS max-height.
        els.input.style.height = "auto";
        els.input.style.height = `${els.input.scrollHeight}px`;
    }

    // ------------------------------------------------------------ actions

    function removeOutgoing(nonce) {
        const index = state.outbox.findIndex((entry) => entry.nonce === nonce);
        if (index < 0) {
            return false;
        }

        clearTimeout(state.outbox[index].timer);
        state.outbox.splice(index, 1);
        return true;
    }

    function failOutgoing(nonce, error) {
        const entry = state.outbox.find((item) => item.nonce === nonce);
        if (!entry) {
            return;
        }

        clearTimeout(entry.timer);
        entry.error = error;
        renderMessages();
        scrollToBottom();
    }

    function send(text) {
        nonceCounter += 1;
        const nonce = `${Date.now()}-${nonceCounter}`;
        state.outbox.push({
            nonce,
            text,
            error: "",
            timer: setTimeout(
                () =>
                    failOutgoing(nonce, "Not sent: no reply from the server."),
                SEND_TIMEOUT_MS,
            ),
        });

        renderMessages();
        scrollToBottom();

        if (!bridge.send("chat::send", { text, nonce })) {
            failOutgoing(nonce, "Not sent: the game isn't connected.");
        }
    }

    function submit() {
        if (els.send.disabled) {
            return;
        }

        // Messages are one line; a pasted line break becomes a space.
        const text = els.input.value.replace(/\s+/g, " ").trim();
        els.input.value = "";
        renderComposer();
        send(text);
        els.input.focus();
    }

    // Adds messages the page does not have yet, in order. Returns the new ones.
    function addMessages(messages) {
        const known = new Set(state.messages.map((message) => message.id));
        const added = messages.filter((message) => !known.has(message.id));

        state.messages = state.messages
            .concat(added)
            .sort((a, b) => a.id - b.id)
            .slice(-MAX_MESSAGES);
        added
            .filter((message) => message.uid === state.uid)
            .forEach((message) => removeOutgoing(message.nonce));
        return added;
    }

    // ------------------------------------------------------------- events

    bridge.on("chat::history", (data) => {
        state.uid = data.uid || "";
        state.loaded = true;
        addMessages(data.messages || []);
        renderMessages();
        scrollToBottom();
    });

    bridge.on("chat::message", (message) => {
        const stick = isNearBottom();
        const added = addMessages([message]);
        if (!added.length) {
            return;
        }

        const scrollTop = els.messages.scrollTop;
        renderMessages();

        if (stick || message.uid === state.uid) {
            scrollToBottom();
            return;
        }

        els.messages.scrollTop = scrollTop;
        state.unseen += 1;
        renderJump();
    });

    bridge.on("chat::send::failure", (data) =>
        failOutgoing(data.nonce, data.message || "Not sent."),
    );

    bridge.on("chat::players", (data) => {
        state.uid = data.uid || state.uid;
        state.players = data.players || [];
        renderPlayers();
    });

    // ------------------------------------------------------------- layout

    const ICONS = {
        globe:
            '<circle cx="12" cy="12" r="9" /><path d="M3 12h18" />' +
            '<path d="M12 3c3 3 3 15 0 18M12 3c-3 3-3 15 0 18" />',
        close: '<path d="M6 6l12 12M18 6L6 18" />',
        send: '<path d="M4 12l16-8-6 16-3-7z" />',
    };

    function roomAvatar() {
        const node = el("span", "avatar avatar-room");
        node.appendChild(icon(ICONS.globe));
        return node;
    }

    function build() {
        els = {
            messages: el("div", "messages"),
            jump: el("button", "jump"),
            input: el("textarea", "input"),
            count: el("span", "count"),
            send: el("button", "send"),
            status: el("span", "room-status"),
            preview: el("span", "conv-preview"),
            previewTime: el("span", "conv-time"),
            players: el("ul", "players"),
            playersTitle: el("h2", "side-title"),
        };

        // Side list: the conversation, then who is online.
        const convText = el("span", "conv-text");
        convText.append(el("span", "conv-name", "Global chat"), els.preview);
        const conv = el("div", "conv");
        conv.append(roomAvatar(), convText, els.previewTime);

        const side = el("aside", "side");
        side.append(
            el("h1", "side-head", "Chats"),
            conv,
            els.playersTitle,
            els.players,
        );

        // Conversation header.
        const title = el("div", "room-title");
        title.append(el("span", "room-name", "Global chat"), els.status);
        const close = el("button", "icon-button");
        close.type = "button";
        close.title = "Back to the home screen";
        close.setAttribute("aria-label", close.title);
        close.appendChild(icon(ICONS.close));
        close.addEventListener("click", () => bridge.close());
        const head = el("header", "room-head");
        head.append(roomAvatar(), title, close);

        // Messages.
        els.messages.addEventListener("scroll", () => {
            if (state.unseen && isNearBottom()) {
                state.unseen = 0;
                renderJump();
            }
        });
        els.jump.type = "button";
        els.jump.addEventListener("click", scrollToBottom);
        const listWrap = el("div", "messages-wrap");
        listWrap.append(els.messages, els.jump);

        // Composer.
        els.input.rows = 1;
        els.input.placeholder = "Message everyone";
        els.input.setAttribute("aria-label", "Message");
        els.input.addEventListener("input", renderComposer);
        els.input.addEventListener("keydown", (event) => {
            if (event.key === "Enter" && !event.isComposing) {
                event.preventDefault();
                submit();
            }
        });
        els.send.type = "button";
        els.send.title = "Send";
        els.send.setAttribute("aria-label", "Send");
        els.send.appendChild(icon(ICONS.send));
        els.send.addEventListener("click", submit);
        const field = el("div", "field");
        field.append(els.input, els.count);
        const composer = el("footer", "composer");
        composer.append(field, els.send);

        const room = el("main", "room");
        room.append(head, listWrap, composer);

        const chat = el("div", "chat");
        chat.append(side, room);
        document.getElementById("app").replaceChildren(chat);
    }

    build();
    renderMessages();
    renderPlayers();
    renderJump();
    renderComposer();
    bridge.ready();
    setInterval(() => bridge.send("chat::players"), PLAYERS_REFRESH_MS);
})();
