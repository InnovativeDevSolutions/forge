window.cadDispatcherFormatters = {
    // Text from the game, safe to put in HTML. Task descriptions may carry
    // markup meant for the Arma map, which is dropped.
    text(value) {
        return String(value ?? "")
            .replace(/<br\s*\/?>/gi, " ")
            .replace(/<\/?[a-z][^>]*>/gi, "")
            .replace(
                /[&<>"']/g,
                (character) => `&#${character.charCodeAt(0)};`,
            );
    },
    words(value) {
        return this.text(value).replaceAll("_", " ");
    },
    isOpenContract(task) {
        return (task.assignmentState || "unassigned") === "unassigned";
    },
    getOpenContracts() {
        return this.contracts.filter((task) => this.isOpenContract(task));
    },
    getAssignedContracts() {
        return this.contracts.filter((task) => !this.isOpenContract(task));
    },
    getGroupName(groupID, fallback = "") {
        const group = this.groups.find(
            (entry) => entry.groupId === (groupID || ""),
        );
        return (group && group.callsign) || fallback || groupID || "";
    },
    // Server uptime in seconds as h:mm:ss, or m:ss in the first hour.
    formatUptime(value) {
        const total = Math.max(0, Math.round(Number(value) || 0));
        const pad = (number) => String(number).padStart(2, "0");
        const hours = Math.floor(total / 3600);
        const minutes = Math.floor((total % 3600) / 60);
        return hours
            ? `${hours}:${pad(minutes)}:${pad(total % 60)}`
            : `${minutes}:${pad(total % 60)}`;
    },
    getDangerGroups() {
        return this.groups.filter((group) => (group.status || "") === "danger");
    },
    getSupportAlertRequests() {
        return this.requests.filter((request) =>
            ["medevac_9line", "fire_support", "air_support"].includes(
                request.type || "",
            ),
        );
    },
    // Urgent requests first.
    getSortedRequests() {
        const urgent = this.getSupportAlertRequests();
        return urgent.concat(
            this.requests.filter((request) => !urgent.includes(request)),
        );
    },
    buildSupportAlertMessage() {
        const alertRequests = this.getSupportAlertRequests();
        if (!alertRequests.length) {
            return "";
        }

        const labels = alertRequests.map((request) => {
            const groupLabel =
                request.groupCallsign || request.groupId || "Unknown Group";
            const typeLabel = this.getRequestTypeLabel(
                request.type || "request",
            );
            return `${groupLabel} ${typeLabel}`;
        });

        return `Support request alert: ${labels.join(", ")}`;
    },
    getSortedGroups() {
        return this.groups.slice().sort((left, right) => {
            const leftDanger = (left.status || "") === "danger" ? 0 : 1;
            const rightDanger = (right.status || "") === "danger" ? 0 : 1;

            if (leftDanger !== rightDanger) {
                return leftDanger - rightDanger;
            }

            const leftCallsign = left.callsign || left.groupId || "";
            const rightCallsign = right.callsign || right.groupId || "";
            return leftCallsign.localeCompare(rightCallsign);
        });
    },
    isDispatchOrder(entry) {
        return !!entry.isDispatchOrder;
    },
    describeOpenContract(task) {
        return task.lastDeclinedGroupCallsign
            ? `Declined by ${task.lastDeclinedGroupCallsign}`
            : "Unassigned";
    },
    formatTypeLabel(entry) {
        const typeLabel = (entry.type || "task").replaceAll("_", " ");
        return this.isDispatchOrder(entry) ? "dispatch order" : typeLabel;
    },
    getRequestTypeLabel(typeID) {
        switch (typeID) {
            case "medevac_9line":
                return "9-Line MEDEVAC";
            case "ace_lace":
                return "ACE/LACE";
            case "fire_support":
                return "Fire Support";
            case "air_support":
                return "Air Support";
            case "logreq":
                return "LOGREQ";
            default:
                return (typeID || "request").replaceAll("_", " ");
        }
    },
    // With a contract, groups whose organization can't take it (reputation
    // or standing with its issuer too low) are listed but disabled, and the
    // others show their status.
    buildGroupOptions(selectedGroupID, task = null) {
        return this.getSortedGroups()
            .map((group) => {
                const groupID = group.groupId || "";
                const reason = task ? this.groupLockLabel(group, task) : "";
                const note =
                    reason || (task ? this.words(group.status || "") : "");
                const name = this.text(group.callsign || groupID);
                const label = note ? `${name} (${note})` : name;
                return `<option value="${this.text(groupID)}" ${groupID === selectedGroupID ? "selected" : ""} ${reason ? "disabled" : ""}>${label}</option>`;
            })
            .join("");
    },
    groupLockLabel(group, task) {
        const mapUI = window.mapUI;
        const minimum = this.session && this.session.minContractStanding;
        if (!mapUI.meetsStanding(task, group.orgStandings, minimum)) {
            const issuer = String(task.issuer).toUpperCase();
            return `${mapUI.issuerLabel(task)} ${Number((group.orgStandings || {})[issuer]) || 0}`;
        }
        if (!mapUI.meetsReputation(task, group.orgReputation)) {
            return `${Number(group.orgReputation) || 0} rep`;
        }
        return "";
    },
    buildTaskTypeOptions(selectedTaskType) {
        return this.taskTypes
            .map((taskType) => {
                const value = taskType.value || "";
                const selected = value === selectedTaskType ? "selected" : "";
                return `<option value="${value}" ${selected}>${taskType.label || value}</option>`;
            })
            .join("");
    },
    formatRequestFieldLabel(fieldID) {
        return (fieldID || "field")
            .replaceAll("_", " ")
            .replace(/\b\w/g, (character) => character.toUpperCase());
    },
    formatRequestFieldValue(value) {
        if (Array.isArray(value)) {
            return value.join(", ");
        }

        if (value && typeof value === "object") {
            return JSON.stringify(value);
        }

        const text = String(value ?? "").trim();
        return text || "Not provided";
    },
    buildRequestOrderNote(request) {
        const typeLabel = this.getRequestTypeLabel(request.type || "request");
        const groupLabel =
            request.groupCallsign || request.groupId || "Unknown Group";
        const summary = (request.summary || "").trim();
        const fieldDetails =
            request.fields && typeof request.fields === "object"
                ? Object.entries(request.fields)
                      .map(([fieldID, value]) => {
                          const fieldValue =
                              this.formatRequestFieldValue(value);
                          if (fieldValue === "Not provided") {
                              return "";
                          }

                          return `${this.formatRequestFieldLabel(fieldID)} ${fieldValue}`;
                      })
                      .filter(Boolean)
                : [];
        const details = fieldDetails.length
            ? fieldDetails
            : [summary].filter(Boolean);

        return details.length
            ? `${typeLabel} requested by ${groupLabel}. ${details.join(" | ")}`
            : `${typeLabel} requested by ${groupLabel}.`;
    },
};
