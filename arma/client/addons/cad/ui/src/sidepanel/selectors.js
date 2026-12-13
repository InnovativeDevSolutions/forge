// Selectors: read-only questions about the side panel state, such as the
// player's group, sorted groups and what the player may do. No DOM changes.
window.cadSidepanelSelectors = {
    describeAssignment(task) {
        const state = task.assignmentState || "unassigned";
        if (state === "unassigned") {
            return task.lastDeclinedGroupCallsign
                ? `Declined by ${task.lastDeclinedGroupCallsign}`
                : "Unassigned";
        }

        const assignedGroup = this.groups.find(
            (group) => group.groupId === (task.assignedGroupId || ""),
        );
        const callsign = assignedGroup
            ? assignedGroup.callsign
            : task.assignedGroupCallsign || task.assignedGroupId || "Unknown";
        return `${state}: ${callsign}`;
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
    getCurrentGroupCoordinates() {
        const currentGroup = this.getCurrentGroup();
        const position = Array.isArray(currentGroup?.position)
            ? currentGroup.position
            : [0, 0, 0];
        return window.mapUI.formatPosition(position);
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
    formatTypeLabel(entry) {
        const typeLabel = (entry.type || "task").replaceAll("_", " ");
        return this.isDispatchOrder(entry) ? "dispatch order" : typeLabel;
    },
    getRequestDefinition(typeID) {
        return this.requestTypes.find((entry) => entry.id === typeID) || null;
    },
    getRequestTypeLabel(typeID) {
        return this.getRequestDefinition(typeID)?.label || typeID;
    },
    canSubmitSupportRequest() {
        return this.mode === "operations" && this.isLeader();
    },
    getPlayerGroupId() {
        return this.session.groupId || "";
    },
    getCurrentGroup() {
        const currentGroupId = this.getPlayerGroupId();
        return (
            this.groups.find((group) => group.groupId === currentGroupId) ||
            null
        );
    },
    normalizeCollection(value) {
        if (Array.isArray(value)) {
            return value;
        }

        if (value && typeof value === "object") {
            return Object.values(value);
        }

        return [];
    },
    canDispatch() {
        return !!this.session.isDispatcher;
    },
    isDispatchMode() {
        return this.mode === "dispatch";
    },
    isDispatchMapMode() {
        return this.mode === "dispatch" && this.dispatchView === "map";
    },
    isLeader() {
        return !!this.session.isLeader;
    },
};
