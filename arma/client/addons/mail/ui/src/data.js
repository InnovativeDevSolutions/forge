(function () {
    const MailApp = (window.MailApp = window.MailApp || {});

    const MAX_SUBJECT = 100;
    const MAX_BODY = 4000;
    // No reply to a sent mail in this long counts as a failure.
    const SEND_TIMEOUT_MS = 15000;
    const MAX_SUGGESTIONS = 8;

    function emptyDraft() {
        return { to: "", toText: "", subject: "", body: "" };
    }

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

    // The same sender always gets the same colour.
    function hueOf(uid) {
        let hash = 0;
        for (const char of String(uid)) {
            hash = (hash * 31 + char.charCodeAt(0)) >>> 0;
        }
        return (hash * 137) % 360;
    }

    function isSystem(uid) {
        return uid.startsWith("system:");
    }

    // The id ends in the time it was sent, in nanoseconds. The timestamp
    // field counts from the mission start, so it is not a date.
    function sentAt(email) {
        const match = /:(\d{16,})$/.exec(email.id);
        return match ? Number(match[1].slice(0, -6)) : 0;
    }

    function shortTime(ms) {
        if (!ms) {
            return "";
        }

        const date = new Date(ms);
        const now = new Date();
        if (date.toDateString() === now.toDateString()) {
            return date.toLocaleTimeString("en-GB", {
                hour: "2-digit",
                minute: "2-digit",
            });
        }

        const options = { day: "numeric", month: "short" };
        if (date.getFullYear() !== now.getFullYear()) {
            options.year = "numeric";
        }
        return date.toLocaleDateString("en-GB", options);
    }

    function longTime(ms) {
        return ms
            ? new Date(ms).toLocaleString("en-GB", {
                  day: "numeric",
                  month: "long",
                  year: "numeric",
                  hour: "2-digit",
                  minute: "2-digit",
              })
            : "";
    }

    function normalize(raw) {
        const text = (key) => (typeof raw[key] === "string" ? raw[key] : "");
        return {
            id: text("id"),
            from: text("from"),
            to: text("to"),
            subject: text("subject") || "No subject",
            body: text("body"),
            read: raw.read === true,
        };
    }

    MailApp.data = {
        MAX_BODY,
        MAX_SUBJECT,
        MAX_SUGGESTIONS,
        SEND_TIMEOUT_MS,
        emptyDraft,
        hueOf,
        initials,
        isSystem,
        longTime,
        normalize,
        sentAt,
        shortTime,
    };
})();
