// TEMPORARY render timing. Remove this file (and its uses in runtime.js and
// the build list) once the slow pages are known and fixed.
//
// ForgeWebUI.mount times every render and DOM update and adds it to a
// per-section tally. Every 10 seconds, sections that rendered are reported:
// in Arma through A3API.SendAlert as a "ui::perf" event, which
// forge_client_common_fnc_handleUIPerf writes to the RPT; in a browser to
// the console. A single render over SLOW_MS is also reported right away,
// at most once a second per section.
//
// Turn it off from the page with ForgeWebUI.perf.enabled = false.
(function (global) {
    const ForgeWebUI = (global.ForgeWebUI = global.ForgeWebUI || {});

    const SLOW_MS = 8;
    const REPORT_EVERY_MS = 10000;
    const tallies = new Map();
    let reportTimer = null;

    const now = () =>
        global.performance && performance.now ? performance.now() : Date.now();

    function pageName() {
        const config = global.ForgeSiteConfig || {};
        return (
            config.addonName ||
            (global.location && global.location.pathname
                ? global.location.pathname.split("/").slice(-3).join("/")
                : "page")
        );
    }

    function send(kind, data) {
        const payload = { page: pageName(), kind, sections: data };
        if (global.A3API && typeof global.A3API.SendAlert === "function") {
            global.A3API.SendAlert(
                JSON.stringify({ event: "ui::perf", data: payload }),
            );
        }
        if (global.console && console.info) {
            console.info("[ForgeWebUI perf]", JSON.stringify(payload));
        }
    }

    function round(value) {
        return Math.round(value * 100) / 100;
    }

    function report() {
        const sections = [];
        tallies.forEach((tally, label) => {
            if (tally.count === 0) {
                return;
            }
            sections.push({
                label,
                renders: tally.count,
                avgMs: round(tally.totalMs / tally.count),
                maxMs: round(tally.maxMs),
                renderMs: round(tally.renderMs),
                patchMs: round(tally.patchMs),
                slow: tally.slow,
            });
            tally.count = 0;
            tally.totalMs = 0;
            tally.maxMs = 0;
            tally.renderMs = 0;
            tally.patchMs = 0;
            tally.slow = 0;
        });
        if (sections.length > 0) {
            send("summary", sections);
        }
    }

    // label: which mounted section. renderMs: building the tree with h().
    // patchMs: updating the page to match it.
    function record(label, renderMs, patchMs) {
        if (!perf.enabled) {
            return;
        }
        const totalMs = renderMs + patchMs;
        let tally = tallies.get(label);
        if (!tally) {
            tally = {
                count: 0,
                totalMs: 0,
                maxMs: 0,
                renderMs: 0,
                patchMs: 0,
                slow: 0,
            };
            tallies.set(label, tally);
        }
        tally.count += 1;
        tally.totalMs += totalMs;
        tally.renderMs += renderMs;
        tally.patchMs += patchMs;
        tally.maxMs = Math.max(tally.maxMs, totalMs);

        if (totalMs > SLOW_MS) {
            tally.slow += 1;
            const at = now();
            if (at - (tally.lastSlowAt || -Infinity) < 1000) {
                return;
            }
            tally.lastSlowAt = at;
            send("slow", [
                {
                    label,
                    ms: round(totalMs),
                    renderMs: round(renderMs),
                    patchMs: round(patchMs),
                },
            ]);
        }

        if (!reportTimer) {
            reportTimer = setInterval(report, REPORT_EVERY_MS);
        }
    }

    // A readable label for a mount container: its id, else its classes.
    function labelFor(container, options) {
        if (options && options.name) {
            return options.name;
        }
        if (!container) {
            return "unknown";
        }
        if (container.id) {
            return "#" + container.id;
        }
        const className =
            typeof container.className === "string" ? container.className : "";
        return className ? "." + className.split(/\s+/).join(".") : "root";
    }

    const perf = {
        enabled: true,
        SLOW_MS,
        now,
        record,
        report,
        labelFor,
        tallies,
    };

    ForgeWebUI.perf = perf;
})(window);
