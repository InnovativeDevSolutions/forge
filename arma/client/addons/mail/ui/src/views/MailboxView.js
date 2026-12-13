(function () {
    const MailApp = (window.MailApp = window.MailApp || {});
    const { h } = MailApp.runtime;
    const store = MailApp.store;
    const actions = MailApp.actions;
    const { sentAt, shortTime } = MailApp.data;
    const { Avatar, Button, Icon } = MailApp.componentFns;

    function Folders() {
        const folder = store.getFolder();
        const unread = store.unreadCount();

        return [
            h(
                "button",
                {
                    type: "button",
                    className: folder === "inbox" ? "folder is-on" : "folder",
                    onClick: () => actions.showFolder("inbox"),
                },
                Icon("mail"),
                h("span", null, "Inbox"),
                h("span", { className: "badge", hidden: unread === 0 }, unread),
            ),
            Button({
                className: folder === "sent" ? "folder is-on" : "folder",
                label: "Sent",
                icon: "send",
                onClick: () => actions.showFolder("sent"),
            }),
        ];
    }

    function MailItem(email, selectedId, composing) {
        const sent = store.isSent(email);
        const other = sent ? email.to : email.from;
        const name = store.nameOf(other);
        const classes = ["item"];
        if (store.isUnread(email)) {
            classes.push("is-unread");
        }
        if (!composing && email.id === selectedId) {
            classes.push("is-on");
        }

        return h(
            "button",
            {
                type: "button",
                className: classes.join(" "),
                onClick: () => actions.openMail(email.id),
            },
            Avatar(other, name),
            h(
                "span",
                { className: "item-text" },
                h(
                    "span",
                    { className: "item-top" },
                    h(
                        "span",
                        { className: "item-name" },
                        sent ? `To ${name}` : name,
                    ),
                    h(
                        "span",
                        { className: "item-time" },
                        shortTime(sentAt(email)),
                    ),
                ),
                h("span", { className: "item-subject" }, email.subject),
                h(
                    "span",
                    { className: "item-preview" },
                    email.body.replace(/\s+/g, " "),
                ),
            ),
        );
    }

    function MailList() {
        const emails = store.visibleEmails();
        const selectedId = store.getSelectedId();
        const composing = store.getComposing();

        if (emails.length) {
            return emails.map((email) =>
                MailItem(email, selectedId, composing),
            );
        }

        let text = "Loading mail…";
        if (store.getLoaded()) {
            text =
                store.getFolder() === "sent"
                    ? "You have not sent any mail"
                    : "Your inbox is empty";
            if (store.getSearch().trim()) {
                text = "No mail matches your search";
            }
        }
        return h("p", { className: "empty" }, text);
    }

    MailApp.componentFns = MailApp.componentFns || {};
    Object.assign(MailApp.componentFns, { Folders, MailList });
})();
