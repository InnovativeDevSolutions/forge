(function () {
    const MailApp = (window.MailApp = window.MailApp || {});
    const { h } = MailApp.runtime;
    const { hueOf, initials } = MailApp.data;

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

    function Icon(name) {
        return h("svg", {
            className: "icon",
            viewBox: "0 0 24 24",
            "aria-hidden": "true",
            ref: (node) => {
                node.innerHTML = ICONS[name] || "";
            },
        });
    }

    function Avatar(uid, name) {
        return h(
            "span",
            {
                className: "avatar",
                ref: (node) => node.style.setProperty("--hue", hueOf(uid)),
            },
            initials(name),
        );
    }

    function Button({ className, label, icon, onClick, ...props }) {
        return h(
            "button",
            { type: "button", className, onClick, ...props },
            icon ? Icon(icon) : null,
            label ? h("span", null, label) : null,
        );
    }

    MailApp.componentFns = MailApp.componentFns || {};
    Object.assign(MailApp.componentFns, { Avatar, Button, Icon });
})();
