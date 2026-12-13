(function () {
    const ChatApp = (window.ChatApp = window.ChatApp || {});

    // Keep in step with MAX_LENGTH in the server addon's
    // fnc_initChatStore.sqf.
    const MAX_LENGTH = 300;
    // Messages from one sender closer together than this share a group.
    const GROUP_SECONDS = 180;
    // A longer silence than this gets a time heading.
    const HEADING_SECONDS = 600;
    // The server drops old messages past this many; so does the page.
    const MAX_MESSAGES = 100;
    // No reply to a sent message in this long counts as a failure.
    const SEND_TIMEOUT_MS = 10000;
    const PLAYERS_REFRESH_MS = 15000;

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

    // The same player always gets the same colour.
    function hueOf(key) {
        let hash = 0;
        for (const char of String(key)) {
            hash = (hash * 31 + char.charCodeAt(0)) >>> 0;
        }
        return (hash * 137) % 360;
    }

    function isSameGroup(a, b) {
        return (
            Boolean(a && b) &&
            a.uid === b.uid &&
            Math.abs(b.sentAt - a.sentAt) < GROUP_SECONDS
        );
    }

    ChatApp.data = {
        HEADING_SECONDS,
        MAX_LENGTH,
        MAX_MESSAGES,
        PLAYERS_REFRESH_MS,
        SEND_TIMEOUT_MS,
        hueOf,
        initials,
        isSameGroup,
    };
})();
