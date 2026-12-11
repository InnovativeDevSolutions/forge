(function () {
    const MAX_SUBJECT = 100;
    const MAX_BODY = 4000;
    // No reply to a sent mail in this long counts as a failure.
    const SEND_TIMEOUT_MS = 15000;
    const MAX_SUGGESTIONS = 8;

    const ICONS = {
        mail:
            '<rect x="3" y="5" width="18" height="14" rx="2" />' +
            '<path d="M3.5 7.5L12 13.5l8.5-6" />',
        close: '<path d="M6 6l12 12M18 6L6 18" />',
        pen: '<path d="M4 20l1-5L16 4l4 4L9 19z" />',
        send: '<path d="M4 12l16-8-6 16-3-7z" />',
        reply: '<path d="M10 6l-6 6 6 6M4 12h10a6 6 0 0 1 6 6" />',
        trash: '<path d="M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13" />',
    };

    const bridge = window.ForgeWebUI.createBridge({
        closeEvent: "mail::close",
        globalName: "ForgeBridge",
        readyEvent: "mail::ready",
    });

    const state = {
        uid: "",
        loaded: false,
        emails: [],
        people: new Map(), // uid -> {uid, name, email, online, canEmail}
        folder: "inbox",
        search: "",
        selectedId: "",
        composing: false,
        draft: emptyDraft(),
        sending: null, // send timeout while waiting for the server
    };

    let els = {};

    // ------------------------------------------------------------ helpers

    function emptyDraft() {
        return { to: "", toText: "", subject: "", body: "" };
    }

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

    function button(className, label, onClick, iconPaths) {
        const node = el("button", className);
        node.type = "button";
        if (iconPaths) {
            node.appendChild(icon(iconPaths));
        }
        if (label) {
            node.appendChild(el("span", "", label));
        }
        node.addEventListener("click", onClick);
        return node;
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

    // The same sender always gets the same colour.
    function avatar(uid, name) {
        let hash = 0;
        for (const char of String(uid)) {
            hash = (hash * 31 + char.charCodeAt(0)) >>> 0;
        }

        const node = el("span", "avatar", initials(name));
        node.style.setProperty("--hue", String((hash * 137) % 360));
        return node;
    }

    function isSystem(uid) {
        return uid.startsWith("system:");
    }

    function nameOf(uid) {
        if (uid === state.uid) {
            return "You";
        }
        // Mail from the game carries the sender's name in the uid.
        if (isSystem(uid)) {
            return uid.slice(7);
        }

        const person = state.people.get(uid);
        if (person && person.name) {
            return person.name;
        }
        return uid === "field_commander" ? "Field Commander" : "Unknown player";
    }

    function canEmail(uid) {
        return (
            Boolean(uid) &&
            uid !== state.uid &&
            uid !== "field_commander" &&
            !isSystem(uid)
        );
    }

    // The id ends in the time it was sent, in nanoseconds. The timestamp
    // field counts from the mission start, so it is not a date.
    function sentAt(email) {
        const match = /:(\d{16,})$/.exec(email.id);
        return match ? Number(match[1].slice(0, -6)) : 0;
    }

    function shortTime(ms) {
        if (!ms) {
            return "";
        }

        const date = new Date(ms);
        const now = new Date();
        if (date.toDateString() === now.toDateString()) {
            return date.toLocaleTimeString("en-GB", {
                hour: "2-digit",
                minute: "2-digit",
            });
        }

        const options = { day: "numeric", month: "short" };
        if (date.getFullYear() !== now.getFullYear()) {
            options.year = "numeric";
        }
        return date.toLocaleDateString("en-GB", options);
    }

    function longTime(ms) {
        return ms
            ? new Date(ms).toLocaleString("en-GB", {
                  day: "numeric",
                  month: "long",
                  year: "numeric",
                  hour: "2-digit",
                  minute: "2-digit",
              })
            : "";
    }

    function normalize(raw) {
        const text = (key) => (typeof raw[key] === "string" ? raw[key] : "");
        return {
            id: text("id"),
            from: text("from"),
            to: text("to"),
            subject: text("subject") || "No subject",
            body: text("body"),
            read: raw.read === true,
        };
    }

    function isSent(email) {
        return email.from === state.uid && email.to !== state.uid;
    }

    function isUnread(email) {
        return !isSent(email) && !email.read;
    }

    function inFolder(folder) {
        return state.emails
            .filter((email) => isSent(email) === (folder === "sent"))
            .sort((a, b) => sentAt(b) - sentAt(a));
    }

    function visibleEmails() {
        const term = state.search.trim().toLowerCase();
        return inFolder(state.folder).filter(
            (email) =>
                !term ||
                [
                    email.subject,
                    email.body,
                    nameOf(isSent(email) ? email.to : email.from),
                ].some((value) => value.toLowerCase().includes(term)),
        );
    }

    function selected() {
        return state.emails.find((email) => email.id === state.selectedId);
    }

    // ---------------------------------------------------------- rendering

    function renderFolders() {
        const unread = inFolder("inbox").filter(isUnread).length;
        els.unread.textContent = String(unread);
        els.unread.hidden = unread === 0;
        els.inbox.classList.toggle("is-on", state.folder === "inbox");
        els.sent.classList.toggle("is-on", state.folder === "sent");
    }

    function renderItem(email) {
        const sent = isSent(email);
        const other = sent ? email.to : email.from;
        const name = nameOf(other);

        const item = button("item", "", () => openMail(email.id));
        item.classList.toggle("is-unread", isUnread(email));
        item.classList.toggle(
            "is-on",
            !state.composing && email.id === state.selectedId,
        );

        const top = el("span", "item-top");
        top.append(
            el("span", "item-name", sent ? `To ${name}` : name),
            el("span", "item-time", shortTime(sentAt(email))),
        );
        const text = el("span", "item-text");
        text.append(
            top,
            el("span", "item-subject", email.subject),
            el("span", "item-preview", email.body.replace(/\s+/g, " ")),
        );
        item.append(avatar(other, name), text);
        return item;
    }

    function renderList() {
        const emails = visibleEmails();
        const scrollTop = els.list.scrollTop;

        if (emails.length) {
            els.list.replaceChildren(...emails.map(renderItem));
        } else {
            let text = "Loading mail…";
            if (state.loaded) {
                text =
                    state.folder === "sent"
                        ? "You have not sent any mail"
                        : "Your inbox is empty";
                if (state.search.trim()) {
                    text = "No mail matches your search";
                }
            }
            els.list.replaceChildren(el("p", "empty", text));
        }

        els.list.scrollTop = scrollTop;
    }

    function renderMailbox() {
        renderFolders();
        renderList();
    }

    function renderReader() {
        const email = selected();
        if (!email) {
            const empty = el("div", "empty empty-reader");
            empty.append(icon(ICONS.mail), el("span", "", "Select a mail"));
            els.pane.replaceChildren(empty);
            return;
        }

        const sent = isSent(email);
        const other = sent ? email.to : email.from;

        const actions = el("div", "actions");
        if (!sent && canEmail(email.from)) {
            actions.appendChild(
                button("btn", "Reply", () => reply(email), ICONS.reply),
            );
        }

        // The first click asks, the second deletes.
        const remove = button(
            "btn is-danger",
            "Delete",
            () => {
                if (!remove.classList.contains("is-armed")) {
                    remove.classList.add("is-armed");
                    remove.lastChild.textContent = "Delete for good?";
                    return;
                }
                bridge.send("mail::delete", { id: email.id });
                disarm();
            },
            ICONS.trash,
        );
        function disarm() {
            remove.classList.remove("is-armed");
            remove.lastChild.textContent = "Delete";
        }
        remove.addEventListener("mouseleave", disarm);
        actions.appendChild(remove);

        const meta = el("div", "read-meta");
        meta.append(
            el("strong", "", sent ? `To ${nameOf(other)}` : nameOf(other)),
            el("span", "", longTime(sentAt(email))),
        );
        const from = el("div", "read-from");
        from.append(avatar(other, nameOf(other)), meta, actions);

        const head = el("div", "read-head");
        head.append(el("h2", "", email.subject), from);
        els.pane.replaceChildren(head, el("div", "read-body", email.body));
    }

    // People the typed name or address could mean, online first.
    function matchPeople(typed) {
        const term = typed.trim().toLowerCase();
        return [...state.people.values()]
            .filter(
                (person) =>
                    person.canEmail &&
                    canEmail(person.uid) &&
                    `${person.name} ${person.email}`
                        .toLowerCase()
                        .includes(term),
            )
            .sort(
                (a, b) =>
                    Number(b.online) - Number(a.online) ||
                    a.name.localeCompare(b.name),
            );
    }

    // The one person whose full name or address was typed, if any.
    function exactPerson(typed) {
        const term = typed.trim().toLowerCase();
        const found = matchPeople(typed).filter((person) =>
            [person.name.toLowerCase(), person.email.toLowerCase()].includes(
                term,
            ),
        );
        return term && found.length === 1 ? found[0] : null;
    }

    function renderComposer() {
        const draft = state.draft;
        const error = el("p", "error");
        error.setAttribute("role", "alert");

        const to = el("input");
        to.value = draft.toText;
        to.placeholder = "Name or email address";
        to.autocomplete = "off";
        const suggestions = el("div", "suggestions");
        suggestions.hidden = true;

        function choose(person) {
            draft.to = person.uid;
            draft.toText = person.name;
            to.value = person.name;
            suggestions.hidden = true;
            error.textContent = "";
        }

        function suggest() {
            const rows = matchPeople(draft.toText)
                .slice(0, MAX_SUGGESTIONS)
                .map((person) => {
                    const text = el("span", "suggestion-text");
                    const details = [
                        person.online ? "Online" : "",
                        person.email,
                    ];
                    text.append(
                        el("span", "", person.name),
                        el("small", "", details.filter(Boolean).join(" · ")),
                    );
                    const row = el("button", "suggestion");
                    row.type = "button";
                    row.append(avatar(person.uid, person.name), text);
                    // mousedown: before the input's blur hides the list.
                    row.addEventListener("mousedown", (event) => {
                        event.preventDefault();
                        choose(person);
                    });
                    return row;
                });
            if (!rows.length) {
                rows.push(
                    el(
                        "p",
                        "empty",
                        "No match. Offline players must be in your phone contacts.",
                    ),
                );
            }
            suggestions.replaceChildren(...rows);
            suggestions.hidden = false;
        }

        to.addEventListener("focus", () => {
            if (!draft.to) {
                suggest();
            }
        });
        to.addEventListener("blur", () => {
            suggestions.hidden = true;
        });
        to.addEventListener("input", () => {
            draft.to = "";
            draft.toText = to.value;
            suggest();
        });
        to.addEventListener("keydown", (event) => {
            if (event.key === "Enter" && !event.isComposing) {
                event.preventDefault();
                const [first] = matchPeople(draft.toText);
                if (!draft.to && draft.toText.trim() && first) {
                    choose(first);
                }
                subject.focus();
            }
        });

        const subject = el("input");
        subject.value = draft.subject;
        subject.maxLength = MAX_SUBJECT;
        subject.addEventListener("input", () => {
            draft.subject = subject.value;
        });

        const body = el("textarea");
        body.value = draft.body;
        body.maxLength = MAX_BODY;
        body.placeholder = "Write your mail";
        body.setAttribute("aria-label", "Message");
        body.addEventListener("input", () => {
            draft.body = body.value;
        });

        function submit() {
            const person = draft.to ? null : exactPerson(draft.toText);
            if (person) {
                choose(person);
            }
            if (!draft.to) {
                to.focus();
                error.textContent = "Pick who to send this to.";
                return;
            }
            if (!draft.body.trim()) {
                body.focus();
                error.textContent = "Write a message first.";
                return;
            }

            error.textContent = "";
            setSending(true);
            const sent = bridge.send("mail::send", {
                to: draft.to,
                subject: draft.subject.trim(),
                body: draft.body.trim(),
            });
            if (!sent) {
                finishSend(false, "Not sent: the game isn't connected.");
            }
        }

        function discardDraft() {
            state.draft = emptyDraft();
            state.composing = false;
            renderList();
            renderReader();
        }

        const send = button("btn is-primary", "Send", submit, ICONS.send);
        const discard = button("btn", "Discard", discardDraft);

        function field(label, input) {
            const row = el("label", "field");
            row.append(el("span", "", label), input);
            return row;
        }

        const toRow = field("To", to);
        toRow.appendChild(suggestions);
        const actions = el("div", "compose-actions");
        actions.append(error, discard, send);

        els.compose = { error, send, discard, to, subject, body };
        els.pane.replaceChildren(
            toRow,
            field("Subject", subject),
            body,
            actions,
        );
        (draft.to ? body : to).focus();
    }

    // ------------------------------------------------------------ actions

    function openMail(id) {
        if (state.sending) {
            return;
        }

        state.selectedId = id;
        state.composing = false;

        const email = selected();
        if (email && isUnread(email)) {
            email.read = true;
            bridge.send("mail::read", { id });
        }

        renderMailbox();
        renderReader();
    }

    // An unfinished mail is kept; only a reply replaces it.
    function compose(draft) {
        if (state.sending) {
            return;
        }
        if (draft) {
            state.draft = draft;
        }

        state.composing = true;
        renderList();
        renderComposer();
    }

    function reply(email) {
        const name = nameOf(email.from);
        const quoted = email.body.replace(/^/gm, "> ");
        const subject = /^re:/i.test(email.subject)
            ? email.subject
            : `Re: ${email.subject}`;
        compose({
            to: email.from,
            toText: name,
            subject: subject.slice(0, MAX_SUBJECT),
            body: `\n\n${name} wrote:\n${quoted}`.slice(0, MAX_BODY),
        });
        els.compose.body.setSelectionRange(0, 0);
        els.compose.body.scrollTop = 0;
    }

    // Locks the form while the server has the mail.
    function setSending(on) {
        clearTimeout(state.sending);
        state.sending = on
            ? setTimeout(
                  () =>
                      finishSend(false, "Not sent: no reply from the server."),
                  SEND_TIMEOUT_MS,
              )
            : null;

        const { send, discard, to, subject, body } = els.compose;
        [send, discard, to, subject, body].forEach((node) => {
            node.disabled = on;
        });
        send.lastChild.textContent = on ? "Sending…" : "Send";
    }

    function finishSend(success, message) {
        if (!state.sending) {
            return;
        }

        setSending(false);
        if (!success) {
            els.compose.error.textContent = message || "The mail was not sent.";
            return;
        }

        state.draft = emptyDraft();
        state.composing = false;
        renderMailbox();
        renderReader();
    }

    function showFolder(folder) {
        state.folder = folder;
        els.list.scrollTop = 0;
        renderMailbox();
    }

    // ------------------------------------------------------------- events

    bridge.on("mail::mailbox", (data) => {
        state.uid = data.uid || state.uid;
        state.loaded = true;
        state.emails = (data.emails || []).map(normalize);
        renderMailbox();
        if (!state.composing) {
            renderReader();
        }
    });

    bridge.on("mail::email", (raw) => {
        const email = normalize(raw);
        if (!state.emails.some((entry) => entry.id === email.id)) {
            state.emails.push(email);
            renderMailbox();
        }
    });

    bridge.on("mail::read", (data) => {
        const email = state.emails.find((entry) => entry.id === data.id);
        if (email) {
            email.read = true;
            renderMailbox();
        }
    });

    bridge.on("mail::deleted", (data) => {
        state.emails = state.emails.filter((email) => email.id !== data.id);
        renderMailbox();
        if (data.id === state.selectedId) {
            state.selectedId = "";
            if (!state.composing) {
                renderReader();
            }
        }
    });

    bridge.on("mail::sent", (data) => finishSend(data.success === true));

    bridge.on("mail::people", (data) => {
        const before = JSON.stringify([...state.people.values()]);
        state.uid = data.uid || state.uid;
        state.people = new Map(
            (data.people || []).map((person) => [person.uid, person]),
        );
        if (JSON.stringify([...state.people.values()]) === before) {
            return;
        }

        renderMailbox();
        if (!state.composing) {
            renderReader();
        }
    });

    // ------------------------------------------------------------- layout

    function build() {
        els = {
            list: el("div", "list"),
            pane: el("main", "pane"),
            unread: el("span", "badge"),
            inbox: button(
                "folder",
                "Inbox",
                () => showFolder("inbox"),
                ICONS.mail,
            ),
            sent: button(
                "folder",
                "Sent",
                () => showFolder("sent"),
                ICONS.send,
            ),
        };
        els.inbox.appendChild(els.unread);

        const close = button("close", "", () => bridge.close(), ICONS.close);
        close.title = "Back to the home screen";
        close.setAttribute("aria-label", close.title);
        const head = el("header", "head");
        head.append(icon(ICONS.mail), el("h1", "", "Mail"), close);

        const side = el("nav", "side");
        side.append(
            button("btn is-primary", "New mail", () => compose(), ICONS.pen),
            els.inbox,
            els.sent,
        );

        const search = el("input", "search");
        search.placeholder = "Search mail";
        search.setAttribute("aria-label", search.placeholder);
        search.addEventListener("input", () => {
            state.search = search.value;
            renderList();
        });
        const column = el("section", "column");
        column.append(search, els.list);

        const main = el("div", "main");
        main.append(side, column, els.pane);
        const app = el("div", "mail");
        app.append(head, main);
        document.getElementById("app").replaceChildren(app);
    }

    build();
    renderMailbox();
    renderReader();
    bridge.ready();
})();
