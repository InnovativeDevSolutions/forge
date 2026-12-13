(function () {
    const MailApp = (window.MailApp = window.MailApp || {});
    const { createSignal } = MailApp.runtime;
    const { emptyDraft, isSystem, sentAt } = MailApp.data;

    class MailStore {
        constructor() {
            [this.getUid, this.setUid] = createSignal("");
            [this.getLoaded, this.setLoaded] = createSignal(false);
            [this.getEmails, this.setEmails] = createSignal([]);
            // uid -> {uid, name, email, online, canEmail}
            [this.getPeople, this.setPeople] = createSignal(new Map());
            [this.getFolder, this.setFolder] = createSignal("inbox");
            [this.getSearch, this.setSearch] = createSignal("");
            [this.getSelectedId, this.setSelectedId] = createSignal("");
            [this.getComposing, this.setComposing] = createSignal(false);
            [this.getSending, this.setSending] = createSignal(false);
            [this.getComposeError, this.setComposeError] = createSignal("");

            // What is typed is kept here, not in a signal, so typing never
            // redraws the form.
            this.draft = emptyDraft();
        }

        nameOf(uid) {
            if (uid === this.getUid()) {
                return "You";
            }
            // Mail from the game carries the sender's name in the uid.
            if (isSystem(uid)) {
                return uid.slice(7);
            }

            const person = this.getPeople().get(uid);
            if (person && person.name) {
                return person.name;
            }
            return uid === "field_commander"
                ? "Field Commander"
                : "Unknown player";
        }

        canEmail(uid) {
            return (
                Boolean(uid) &&
                uid !== this.getUid() &&
                uid !== "field_commander" &&
                !isSystem(uid)
            );
        }

        isSent(email) {
            const uid = this.getUid();
            return email.from === uid && email.to !== uid;
        }

        isUnread(email) {
            return !this.isSent(email) && !email.read;
        }

        inFolder(folder) {
            return this.getEmails()
                .filter((email) => this.isSent(email) === (folder === "sent"))
                .sort((a, b) => sentAt(b) - sentAt(a));
        }

        unreadCount() {
            return this.inFolder("inbox").filter((email) =>
                this.isUnread(email),
            ).length;
        }

        visibleEmails() {
            const term = this.getSearch().trim().toLowerCase();
            return this.inFolder(this.getFolder()).filter(
                (email) =>
                    !term ||
                    [
                        email.subject,
                        email.body,
                        this.nameOf(this.isSent(email) ? email.to : email.from),
                    ].some((value) => value.toLowerCase().includes(term)),
            );
        }

        selected() {
            const id = this.getSelectedId();
            return this.getEmails().find((email) => email.id === id);
        }

        // People the typed name or address could mean, online first. Read
        // without tracking, so the open form is not redrawn when the list of
        // people refreshes.
        matchPeople(typed) {
            const term = typed.trim().toLowerCase();
            return [...this.getPeople.peek().values()]
                .filter(
                    (person) =>
                        person.canEmail &&
                        this.canEmail(person.uid) &&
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
        exactPerson(typed) {
            const term = typed.trim().toLowerCase();
            const found = this.matchPeople(typed).filter((person) =>
                [
                    person.name.toLowerCase(),
                    person.email.toLowerCase(),
                ].includes(term),
            );
            return term && found.length === 1 ? found[0] : null;
        }

        updateEmail(id, changes) {
            this.setEmails((emails) =>
                emails.map((email) =>
                    email.id === id ? { ...email, ...changes } : email,
                ),
            );
        }
    }

    MailApp.store = new MailStore();
})();
