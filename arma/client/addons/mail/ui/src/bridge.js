(function () {
    const MailApp = (window.MailApp = window.MailApp || {});
    const { batch } = MailApp.runtime;
    const store = MailApp.store;
    const { normalize } = MailApp.data;
    const bridge = window.ForgeWebUI.createBridge({
        closeEvent: "mail::close",
        globalName: "ForgeBridge",
        readyEvent: "mail::ready",
    });

    bridge.on("mail::mailbox", (data) => {
        batch(() => {
            if (data.uid) {
                store.setUid(data.uid);
            }
            store.setLoaded(true);
            store.setEmails((data.emails || []).map(normalize));
        });
    });

    bridge.on("mail::email", (raw) => {
        const email = normalize(raw);
        if (!store.getEmails.peek().some((entry) => entry.id === email.id)) {
            store.setEmails((emails) => emails.concat(email));
        }
    });

    bridge.on("mail::read", (data) => {
        store.updateEmail(data.id, { read: true });
    });

    bridge.on("mail::deleted", (data) => {
        batch(() => {
            store.setEmails((emails) =>
                emails.filter((email) => email.id !== data.id),
            );
            if (data.id === store.getSelectedId.peek()) {
                store.setSelectedId("");
            }
        });
    });

    bridge.on("mail::sent", (data) => {
        if (MailApp.actions) {
            MailApp.actions.finishSend(data.success === true);
        }
    });

    bridge.on("mail::people", (data) => {
        const people = data.people || [];
        const before = JSON.stringify([...store.getPeople.peek().values()]);
        batch(() => {
            if (data.uid) {
                store.setUid(data.uid);
            }
            // The list is resent every few seconds; only redraw on a change.
            if (JSON.stringify(people) !== before) {
                store.setPeople(
                    new Map(people.map((person) => [person.uid, person])),
                );
            }
        });
    });

    MailApp.bridge = {
        notifyReady() {
            return bridge.ready({ loaded: true });
        },
        receive: bridge.receive,
        requestClose() {
            return bridge.close({});
        },
        requestDelete(id) {
            return bridge.send("mail::delete", { id });
        },
        requestMarkRead(id) {
            return bridge.send("mail::read", { id });
        },
        requestSend(payload) {
            return bridge.send("mail::send", payload);
        },
        sendEvent: bridge.send,
    };
})();
