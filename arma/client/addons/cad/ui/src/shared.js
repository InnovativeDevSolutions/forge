/**
 * Shared JavaScript for Map UI
 * Provides common utilities and state management across all UI components
 */

window.mapUIState = {
    layersPanelVisible: true,
    sidePanelElement: null,
};

window.mapUI = {
    formatGridCoordinate(value) {
        return Math.round(Number(value) || 0)
            .toString()
            .padStart(4, "0");
    },
    formatPosition(position) {
        const safePosition = Array.isArray(position) ? position : [0, 0, 0];
        return `X: ${this.formatGridCoordinate(safePosition[0])} Y: ${this.formatGridCoordinate(safePosition[1])}`;
    },
    // Org reputation a contract asks for; 0 when anyone can take it.
    requiredReputation(task) {
        const value = Math.round(Number(task && task.requiredReputation) || 0);
        return value > 0 ? value : 0;
    },
    meetsReputation(task, reputation) {
        return this.requiredReputation(task) <= (Number(reputation) || 0);
    },
    factionLabel(faction) {
        return (
            {
                WEST: "BLUFOR",
                EAST: "OPFOR",
                GUER: "Independent",
                CIV: "Civilians",
            }[String(faction || "").toUpperCase()] || ""
        );
    },
    // The name of the faction offering a contract. Custom factions are only
    // known to the server, which sends their name with the contract.
    issuerLabel(task) {
        const label =
            (task && task.issuerLabel) ||
            this.factionLabel(task && task.issuer);
        return String(label || "").replace(
            /[&<>"']/g,
            (character) => `&#${character.charCodeAt(0)};`,
        );
    },
    // Whether an org with these standings may take a contract from its issuer.
    meetsStanding(task, standings, minimum) {
        const issuer = String((task && task.issuer) || "").toUpperCase();
        const min = Number(minimum);
        // Starter contracts are open whatever the standing.
        if (task && task.ignoresStanding === true) {
            return true;
        }
        if (!issuer || !Number.isFinite(min)) {
            return true;
        }
        return (Number((standings || {})[issuer]) || 0) >= min;
    },
    // Why an org can't take a contract, or "" when it can.
    contractLockReason(task, reputation, standings, minimum) {
        if (!this.meetsStanding(task, standings, minimum)) {
            const issuer = String(task.issuer).toUpperCase();
            const standing = Number((standings || {})[issuer]) || 0;
            return `${this.issuerLabel(task)} won't offer this contract: standing ${standing}, needs ${Number(minimum)}.`;
        }
        if (!this.meetsReputation(task, reputation)) {
            return `Needs ${this.requiredReputation(task)} reputation; your organization has ${Number(reputation) || 0}.`;
        }
        return "";
    },
    issuerTag(task) {
        const label = this.issuerLabel(task);
        return label ? `<span class="issuer-tag">${label}</span>` : "";
    },
    // Badge for a contract card, or "" when the contract has no requirement.
    // Pass the viewer's org reputation to mark it locked when short.
    reputationBadge(task, reputation) {
        const required = this.requiredReputation(task);
        if (!required) {
            return "";
        }
        const locked =
            reputation !== undefined && !this.meetsReputation(task, reputation);
        return `<span class="rep-req ${locked ? "is-locked" : ""}">${locked ? "Locked: " : ""}${required} rep</span>`;
    },
    sendEvent(event, data) {
        A3API.SendAlert(JSON.stringify({ event: event, data: data }));
    },
    // Lists are redrawn on every sync. Writing the same HTML again would
    // rebuild the list, reset selects being used and cost a layout, so an
    // unchanged list is left alone. Use replaceHTML for forms that must be
    // reset even when their HTML is the same.
    setHTML(element, html) {
        if (!element) {
            return false;
        }
        const next = String(html ?? "");
        if (element.__cadHtml === next) {
            return false;
        }
        element.innerHTML = next;
        element.__cadHtml = next;
        return true;
    },
    replaceHTML(element, html) {
        if (!element) {
            return;
        }
        element.innerHTML = String(html ?? "");
        element.__cadHtml = undefined;
    },
    // TEMPORARY render timing, like ForgeWebUI.perf (common/ui/src/perf.js):
    // tallies render times per label and sends a "ui::perf" summary every
    // 10 seconds, which forge_client_common_fnc_handleUIPerf logs to the RPT.
    perf: {
        enabled: true,
        SLOW_MS: 8,
        tallies: {},
        timer: null,
        time(label, fn) {
            if (!this.enabled) {
                return fn();
            }
            const started = performance.now();
            try {
                return fn();
            } finally {
                this.record(label, performance.now() - started);
            }
        },
        record(label, ms) {
            const tally = (this.tallies[label] = this.tallies[label] || {
                renders: 0,
                totalMs: 0,
                maxMs: 0,
                slow: 0,
            });
            tally.renders += 1;
            tally.totalMs += ms;
            tally.maxMs = Math.max(tally.maxMs, ms);
            if (ms > this.SLOW_MS) {
                tally.slow += 1;
            }
            if (!this.timer) {
                this.timer = setInterval(() => this.report(), 10000);
            }
        },
        report() {
            const round = (value) => Math.round(value * 100) / 100;
            const sections = Object.entries(this.tallies)
                .filter(([, tally]) => tally.renders > 0)
                .map(([label, tally]) => ({
                    label,
                    renders: tally.renders,
                    avgMs: round(tally.totalMs / tally.renders),
                    maxMs: round(tally.maxMs),
                    slow: tally.slow,
                }));
            this.tallies = {};
            if (sections.length === 0) {
                return;
            }
            const page = (location.pathname.split("/").pop() || "cad").replace(
                ".html",
                "",
            );
            window.mapUI.sendEvent("ui::perf", {
                page: "cad/" + page,
                kind: "summary",
                sections,
            });
        },
    },
    updateCoordinates(x, y) {
        const coordDisplay = document.getElementById("coordsDisplay");
        if (coordDisplay) {
            coordDisplay.textContent = this.formatPosition([x, y, 0]);
        }
    },
    updateScale(scale) {
        const scaleDisplay = document.getElementById("scaleDisplay");
        if (scaleDisplay) {
            scaleDisplay.textContent = `Scale: 1:${Math.round(scale)}`;
        }
    },
    updateStatus(text) {
        const statusText = document.getElementById("statusText");
        if (statusText) {
            statusText.textContent = text;
        }
    },
};

window.updateCoordinates = window.mapUI.updateCoordinates;
window.updateScale = window.mapUI.updateScale;
window.updateStatus = window.mapUI.updateStatus;

window.ForgeBridge = window.ForgeBridge || {
    _handlers: {},
    on(event, handler) {
        this._handlers[event] = this._handlers[event] || [];
        this._handlers[event].push(handler);
    },
    ready(payload) {
        window.mapUI.sendEvent("cad::ready", payload || {});
        return true;
    },
    receive(payload) {
        if (!payload || typeof payload !== "object") {
            return;
        }

        const handlers = this._handlers[payload.event] || [];
        handlers.forEach((handler) => handler(payload.data || {}));
    },
    send(event, data) {
        window.mapUI.sendEvent(event, data || {});
        return true;
    },
    close(data) {
        window.mapUI.sendEvent("map::close", data || {});
        return true;
    },
};
