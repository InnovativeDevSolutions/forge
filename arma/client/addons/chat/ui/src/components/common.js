(function () {
    const ChatApp = (window.ChatApp = window.ChatApp || {});
    const { h } = ChatApp.runtime;
    const { hueOf, initials } = ChatApp.data;

    const ICONS = {
        globe:
            '<circle cx="12" cy="12" r="9" /><path d="M3 12h18" />' +
            '<path d="M12 3c3 3 3 15 0 18M12 3c-3 3-3 15 0 18" />',
        close: '<path d="M6 6l12 12M18 6L6 18" />',
        chat: '<path d="M5 5h14v10H10l-4 4v-4H5z" />',
        send: '<path d="M4 12l16-8-6 16-3-7z" />',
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
                ref: (node) =>
                    node.style.setProperty("--hue", hueOf(uid || name)),
            },
            initials(name),
        );
    }

    function RoomAvatar() {
        return h("span", { className: "avatar avatar-room" }, Icon("globe"));
    }

    ChatApp.componentFns = ChatApp.componentFns || {};
    Object.assign(ChatApp.componentFns, { Avatar, Icon, RoomAvatar });
})();
