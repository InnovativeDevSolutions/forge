(function () {
    const MailApp = (window.MailApp = window.MailApp || {});
    const { h } = MailApp.runtime;
    const store = MailApp.store;
    const actions = MailApp.actions;
    const { Button, Icon } = MailApp.componentFns;

    // Drawn once. The folders, the list and the open mail are islands
    // (see bootstrap.js), so the search box keeps its focus while the list
    // under it changes.
    MailApp.components = MailApp.components || {};
    MailApp.components.App = function App() {
        return h(
            "div",
            { className: "mail" },
            h(
                "header",
                { className: "head" },
                Icon("mail"),
                h("h1", null, "Mail"),
                Button({
                    className: "close",
                    icon: "close",
                    title: "Back to the home screen",
                    "aria-label": "Back to the home screen",
                    onClick: () => actions.closeMail(),
                }),
            ),
            h(
                "div",
                { className: "main" },
                h(
                    "nav",
                    { className: "side" },
                    Button({
                        className: "btn is-primary",
                        label: "New mail",
                        icon: "pen",
                        onClick: () => actions.compose(),
                    }),
                    h("div", { id: "mail-folders-root", className: "folders" }),
                ),
                h(
                    "section",
                    { className: "column" },
                    h("input", {
                        className: "search",
                        placeholder: "Search mail",
                        "aria-label": "Search mail",
                        onInput: (event) => store.setSearch(event.target.value),
                    }),
                    h("div", { id: "mail-list-root", className: "list" }),
                ),
                h("main", { id: "mail-pane-root", className: "pane" }),
            ),
        );
    };
})();
