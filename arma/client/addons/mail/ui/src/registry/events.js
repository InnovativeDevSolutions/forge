(function () {
    const MailApp = (window.MailApp = window.MailApp || {});
    const { batch } = MailApp.runtime;
    const store = MailApp.store;
    const bridge = MailApp.bridge;
    const { MAX_BODY, MAX_SUBJECT, SEND_TIMEOUT_MS, emptyDraft } = MailApp.data;

    let sendTimer = null;

    function openMail(id) {
        if (store.getSending()) {
            return;
        }

        const email = store.getEmails.peek().find((entry) => entry.id === id);

        batch(() => {
            store.setSelectedId(id);
            store.setComposing(false);
            if (email && store.isUnread(email)) {
                store.updateEmail(id, { read: true });
                bridge.requestMarkRead(id);
            }
        });
    }

    // An unfinished mail is kept; only a reply replaces it.
    function compose(draft) {
        if (store.getSending()) {
            return;
        }
        if (draft) {
            store.draft = draft;
        }

        batch(() => {
            store.setComposeError("");
            store.setComposing(true);
        });
    }

    function reply(email) {
        const name = store.nameOf(email.from);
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
    }

    function discardDraft() {
        store.draft = emptyDraft();
        batch(() => {
            store.setComposeError("");
            store.setComposing(false);
        });
    }

    // Returns the field to focus when the mail can't be sent yet.
    function submit() {
        const draft = store.draft;
        const person = draft.to ? null : store.exactPerson(draft.toText);
        if (person) {
            draft.to = person.uid;
            draft.toText = person.name;
        }
        if (!draft.to) {
            store.setComposeError("Pick who to send this to.");
            return "to";
        }
        if (!draft.body.trim()) {
            store.setComposeError("Write a message first.");
            return "body";
        }

        setSending(true);
        const sent = bridge.requestSend({
            to: draft.to,
            subject: draft.subject.trim(),
            body: draft.body.trim(),
        });
        if (!sent) {
            finishSend(false, "Not sent: the game isn't connected.");
        }
        return "";
    }

    // Locks the form while the server has the mail.
    function setSending(on) {
        clearTimeout(sendTimer);
        sendTimer = on
            ? setTimeout(
                  () =>
                      finishSend(false, "Not sent: no reply from the server."),
                  SEND_TIMEOUT_MS,
              )
            : null;

        batch(() => {
            store.setComposeError("");
            store.setSending(on);
        });
    }

    function finishSend(success, message) {
        if (!store.getSending.peek()) {
            return;
        }

        setSending(false);
        if (!success) {
            store.setComposeError(message || "The mail was not sent.");
            return;
        }

        store.draft = emptyDraft();
        store.setComposing(false);
    }

    function showFolder(folder) {
        store.setFolder(folder);
        const list = document.getElementById("mail-list-root");
        if (list) {
            list.scrollTop = 0;
        }
    }

    function deleteMail(id) {
        return bridge.requestDelete(id);
    }

    function closeMail() {
        return bridge.requestClose();
    }

    MailApp.actions = {
        closeMail,
        compose,
        deleteMail,
        discardDraft,
        finishSend,
        openMail,
        reply,
        showFolder,
        submit,
    };
})();
