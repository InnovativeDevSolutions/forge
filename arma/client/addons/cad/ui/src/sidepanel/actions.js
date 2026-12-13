// Actions: what the player does from the side panel, sent to the game:
// task responses, group status and role, and focusing the map.
window.cadSidepanelActions = {
    claimTask(taskID) {
        this.setStatus("Claiming contract...", "info");
        window.mapUI.sendEvent("cad::tasks::claim", { taskID: taskID });
    },
    acceptTask(taskID) {
        this.setStatus("Accepting contract...", "info");
        window.mapUI.sendEvent("cad::tasks::accept", { taskID: taskID });
    },
    declineTask(taskID) {
        this.setStatus("Declining contract...", "info");
        window.mapUI.sendEvent("cad::tasks::decline", { taskID: taskID });
    },
    updateGroupStatus(groupID, status) {
        this.setStatus("Updating group status...", "info");
        window.mapUI.sendEvent("cad::groups::status", {
            groupID: groupID,
            status: status,
        });
    },
    updateGroupRole(groupID, role) {
        this.setStatus("Updating group role...", "info");
        window.mapUI.sendEvent("cad::groups::role", {
            groupID: groupID,
            role: role,
        });
    },
    focusGroup(groupID) {
        const group = this.groups.find((entry) => entry.groupId === groupID);
        if (!group) {
            this.setStatus("Selected group is no longer available.", "error");
            return;
        }

        this.selectedDispatchGroupId = groupID;
        this.selectedDispatchTaskId = "";
        this.selectedDispatchRequestId = "";
        this.selectedRosterMemberUid = "";
        const statusMessage = `Centering map on ${group.callsign || group.groupId || "group"}...`;
        this.setStatus(statusMessage, "info");
        this.clearFocusStatusSoon(statusMessage);
        window.mapUI.sendEvent("cad::groups::focus", {
            groupID: groupID,
        });
        this.render();
    },
    focusMember(uid) {
        let selectedMember = null;

        this.groups.some((group) =>
            this.normalizeCollection(group.members).some((member) => {
                if ((member.uid || "") !== uid) {
                    return false;
                }

                selectedMember = member;
                return true;
            }),
        );

        if (!selectedMember) {
            this.setStatus(
                "Selected group member is no longer available.",
                "error",
            );
            return;
        }

        const position = Array.isArray(selectedMember.position)
            ? selectedMember.position
            : [];
        if (position.length < 2) {
            this.setStatus(
                "Selected group member has no map position.",
                "error",
            );
            return;
        }

        this.selectedRosterMemberUid = uid;
        this.selectedDispatchGroupId = "";
        this.selectedDispatchTaskId = "";
        this.selectedDispatchRequestId = "";
        const statusMessage = `Centering map on ${selectedMember.name || "group member"}...`;
        this.setStatus(statusMessage, "info");
        this.clearFocusStatusSoon(statusMessage);
        window.mapUI.sendEvent("cad::members::focus", {
            uid: uid,
        });
        this.render();
    },
    focusTask(taskID) {
        const task = this.contracts.find((entry) => {
            const entryTaskID = entry.taskId || entry.taskID || "";
            return entryTaskID === taskID;
        });
        if (!task) {
            this.setStatus(
                "Selected contract is no longer available.",
                "error",
            );
            return;
        }

        this.selectedDispatchTaskId = taskID;
        this.selectedDispatchGroupId = "";
        this.selectedDispatchRequestId = "";
        this.selectedRosterMemberUid = "";
        const statusMessage = `Centering map on ${task.title || taskID}...`;
        this.setStatus(statusMessage, "info");
        this.clearFocusStatusSoon(statusMessage);
        window.mapUI.sendEvent("cad::tasks::focus", {
            taskID: taskID,
        });
        this.render();
    },
    focusRequest(requestID) {
        const request = this.requests.find(
            (entry) => (entry.requestId || "") === requestID,
        );
        if (!request) {
            this.setStatus("Selected request is no longer available.", "error");
            return;
        }

        const position = Array.isArray(request.position)
            ? request.position
            : [];
        if (position.length < 2) {
            this.setStatus("Selected request has no map position.", "error");
            return;
        }

        this.selectedDispatchRequestId = requestID;
        this.selectedDispatchGroupId = "";
        this.selectedDispatchTaskId = "";
        this.selectedRosterMemberUid = "";
        const statusMessage = `Centering map on ${request.title || requestID}...`;
        this.setStatus(statusMessage, "info");
        this.clearFocusStatusSoon(statusMessage);
        window.mapUI.sendEvent("cad::requests::focus", {
            requestID: requestID,
        });
        this.render();
    },
};
