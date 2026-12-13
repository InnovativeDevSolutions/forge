(function () {
    const MailApp = (window.MailApp = window.MailApp || {});
    const { h } = MailApp.runtime;
    const store = MailApp.store;
    const actions = MailApp.actions;
    const { longTime, sentAt } = MailApp.data;
    const { Avatar, Button, Icon } = MailApp.componentFns;

    // The first click asks, the second deletes. Kept on the button itself:
    // moving the pointer away is enough to back out.
    function DeleteButton(email) {
        function disarm(node) {
            node.classList.remove("is-armed");
            node.lastChild.textContent = "Delete";
        }

        return Button({
            className: "btn is-danger",
            label: "Delete",
            icon: "trash",
            onClick: (event) => {
                const node = event.currentTarget;
                if (!node.classList.contains("is-armed")) {
                    node.classList.add("is-armed");
                    node.lastChild.textContent = "Delete for good?";
                    return;
                }
                actions.deleteMail(email.id);
                disarm(node);
            },
            onMouseleave: (event) => disarm(event.currentTarget),
        });
    }

    function Reader() {
        const email = store.selected();
        if (!email) {
            return h(
                "div",
                { className: "empty empty-reader" },
                Icon("mail"),
                h("span", null, "Select a mail"),
            );
        }

        const sent = store.isSent(email);
        const other = sent ? email.to : email.from;
        const name = store.nameOf(other);

        return [
            h(
                "div",
                { className: "read-head" },
                h("h2", null, email.subject),
                h(
                    "div",
                    { className: "read-from" },
                    Avatar(other, name),
                    h(
                        "div",
                        { className: "read-meta" },
                        h("strong", null, sent ? `To ${name}` : name),
                        h("span", null, longTime(sentAt(email))),
                    ),
                    h(
                        "div",
                        { className: "actions" },
                        !sent && store.canEmail(email.from)
                            ? Button({
                                  className: "btn",
                                  label: "Reply",
                                  icon: "reply",
                                  onClick: () => actions.reply(email),
                              })
                            : null,
                        DeleteButton(email),
                    ),
                ),
            ),
            h("div", { className: "read-body" }, email.body),
        ];
    }

    MailApp.componentFns = MailApp.componentFns || {};
    MailApp.componentFns.Reader = Reader;
})();
