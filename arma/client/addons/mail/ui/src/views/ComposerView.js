(function () {
    const MailApp = (window.MailApp = window.MailApp || {});
    const { h } = MailApp.runtime;
    const store = MailApp.store;
    const actions = MailApp.actions;
    const { MAX_BODY, MAX_SUBJECT, MAX_SUGGESTIONS } = MailApp.data;
    const { Avatar, Button } = MailApp.componentFns;

    // Which field to focus after the form is next drawn.
    let focusNext = "";

    function field(label, input) {
        return h(
            "label",
            { className: "field" },
            h("span", null, label),
            input,
        );
    }

    // Redrawn only when the form opens, sends, or shows an error: typed text
    // lives in store.draft, and the suggestion list is updated in place.
    function Composer() {
        const draft = store.draft;
        const sending = store.getSending();
        const error = store.getComposeError();
        const refs = {};

        function choose(person) {
            draft.to = person.uid;
            draft.toText = person.name;
            refs.to.value = person.name;
            refs.suggestions.hidden = true;
            store.setComposeError("");
        }

        function suggest() {
            const rows = store
                .matchPeople(draft.toText)
                .slice(0, MAX_SUGGESTIONS)
                .map((person) =>
                    h(
                        "button",
                        {
                            type: "button",
                            className: "suggestion",
                            // mousedown: before the input's blur hides the list.
                            onMousedown: (event) => {
                                event.preventDefault();
                                choose(person);
                            },
                        },
                        Avatar(person.uid, person.name),
                        h(
                            "span",
                            { className: "suggestion-text" },
                            h("span", null, person.name),
                            h(
                                "small",
                                null,
                                [person.online ? "Online" : "", person.email]
                                    .filter(Boolean)
                                    .join(" · "),
                            ),
                        ),
                    ),
                );
            if (!rows.length) {
                rows.push(
                    h(
                        "p",
                        { className: "empty" },
                        "No match. Offline players must be in your phone contacts.",
                    ),
                );
            }
            refs.suggestions.replaceChildren(...rows);
            refs.suggestions.hidden = false;
        }

        function submit() {
            focusNext = actions.submit();
        }

        const toInput = h("input", {
            value: draft.toText,
            placeholder: "Name or email address",
            autocomplete: "off",
            disabled: sending,
            ref: (node) => (refs.to = node),
            onFocus: () => {
                if (!draft.to) {
                    suggest();
                }
            },
            onBlur: () => {
                refs.suggestions.hidden = true;
            },
            onInput: (event) => {
                draft.to = "";
                draft.toText = event.target.value;
                suggest();
            },
            onKeydown: (event) => {
                if (event.key === "Enter" && !event.isComposing) {
                    event.preventDefault();
                    const [first] = store.matchPeople(draft.toText);
                    if (!draft.to && draft.toText.trim() && first) {
                        choose(first);
                    }
                    refs.subject.focus();
                }
            },
        });

        const toRow = field("To", toInput);
        toRow.appendChild(
            h("div", {
                className: "suggestions",
                hidden: true,
                ref: (node) => (refs.suggestions = node),
            }),
        );

        const form = [
            toRow,
            field(
                "Subject",
                h("input", {
                    value: draft.subject,
                    maxLength: MAX_SUBJECT,
                    disabled: sending,
                    ref: (node) => (refs.subject = node),
                    onInput: (event) => {
                        draft.subject = event.target.value;
                    },
                }),
            ),
            h("textarea", {
                value: draft.body,
                maxLength: MAX_BODY,
                placeholder: "Write your mail",
                "aria-label": "Message",
                disabled: sending,
                ref: (node) => (refs.body = node),
                onInput: (event) => {
                    draft.body = event.target.value;
                },
            }),
            h(
                "div",
                { className: "compose-actions" },
                h("p", { className: "error", role: "alert" }, error),
                Button({
                    className: "btn",
                    label: "Discard",
                    disabled: sending,
                    onClick: () => actions.discardDraft(),
                }),
                Button({
                    className: "btn is-primary",
                    label: sending ? "Sending…" : "Send",
                    icon: "send",
                    disabled: sending,
                    onClick: submit,
                }),
            ),
        ];

        // A reply starts at the top of the message, above the quote.
        if (!sending) {
            const target = focusNext || (draft.to ? "body" : "to");
            focusNext = "";
            requestAnimationFrame(() => {
                const node = refs[target];
                node.focus();
                if (target === "body") {
                    node.setSelectionRange(0, 0);
                    node.scrollTop = 0;
                }
            });
        }

        return form;
    }

    MailApp.componentFns = MailApp.componentFns || {};
    MailApp.componentFns.Composer = Composer;
})();
