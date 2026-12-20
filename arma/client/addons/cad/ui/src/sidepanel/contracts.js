// Contracts tab: the list of tasks offered to or assigned to the group.
window.cadSidepanelContracts = {
    renderContracts() {
        const listEl = document.getElementById("taskList");
        if (!listEl) {
            return;
        }

        if (this.isDispatchMapMode()) {
            if (!this.contracts.length) {
                window.mapUI.setHTML(
                    listEl,
                    '<div class="placeholder-message"><p>No contracts are currently available.</p></div>',
                );
                return;
            }

            const dispatchContracts = this.contracts
                .slice()
                .sort((left, right) => {
                    const leftAssigned =
                        (left.assignmentState || "unassigned") === "unassigned"
                            ? 0
                            : 1;
                    const rightAssigned =
                        (right.assignmentState || "unassigned") === "unassigned"
                            ? 0
                            : 1;

                    if (leftAssigned !== rightAssigned) {
                        return leftAssigned - rightAssigned;
                    }

                    const leftId = left.taskId || left.taskID || "";
                    const rightId = right.taskId || right.taskID || "";
                    return leftId.localeCompare(rightId);
                });

            window.mapUI.setHTML(
                listEl,
                dispatchContracts
                    .map((task) => {
                        const taskId = task.taskId || task.taskID || "";
                        const position = Array.isArray(task.position)
                            ? task.position
                            : [0, 0, 0];
                        const isSelected =
                            taskId === this.selectedDispatchTaskId;
                        const stateLabel = this.describeAssignment(task);

                        return `
                        <button
                            type="button"
                            class="task-card dispatch-map-card ${isSelected ? "is-selected" : ""}"
                            data-task-id="${taskId}"
                            onclick="window.cadTasks.focusTask('${taskId}')"
                        >
                            <div class="task-card-header">
                                <strong>${task.title || taskId}</strong>
                                <span class="task-type">${this.formatTypeLabel(task)}</span>
                            </div>
                            <p class="task-description">${task.description || ""}</p>
                            <div class="task-meta">
                                <span>${stateLabel} ${window.mapUI.issuerTag(task)} ${window.mapUI.reputationBadge(task)}</span>
                                <span>${window.mapUI.formatPosition(position)}</span>
                            </div>
                        </button>
                    `;
                    })
                    .join(""),
            );
            return;
        }

        const currentGroupId = this.getPlayerGroupId();
        // With no dispatcher online the server also sends the open board,
        // so group leaders can claim a contract themselves.
        const openBoard = !this.session.dispatcherOnline;
        const visibleContracts = this.contracts
            .filter(
                (task) =>
                    (task.assignedGroupId || "") === currentGroupId ||
                    (openBoard &&
                        (task.assignmentState || "unassigned") ===
                            "unassigned"),
            )
            .sort((left, right) => {
                const leftOwn = (left.assignedGroupId || "") === currentGroupId;
                const rightOwn =
                    (right.assignedGroupId || "") === currentGroupId;
                return Number(rightOwn) - Number(leftOwn);
            });

        const boardNotice = openBoard
            ? `<div class="placeholder-message"><p>No dispatcher on duty. ${this.isLeader() ? "As group leader you can claim one contract for your group." : "Your group leader can claim a contract."}</p></div>`
            : "";

        if (!visibleContracts.length) {
            window.mapUI.setHTML(
                listEl,
                openBoard
                    ? `${boardNotice}<div class="placeholder-message"><p>No contracts are currently available.</p></div>`
                    : '<div class="placeholder-message"><p>No contract is currently assigned to your group.</p></div>',
            );
            return;
        }

        window.mapUI.setHTML(
            listEl,
            boardNotice +
                visibleContracts
                    .map((task) => {
                        const taskId = task.taskId || task.taskID || "";
                        const position = Array.isArray(task.position)
                            ? task.position
                            : [0, 0, 0];
                        const assignedGroupId = task.assignedGroupId || "";
                        const assignmentState =
                            task.assignmentState || "unassigned";
                        const isAssignedToLeader =
                            this.isLeader() &&
                            assignedGroupId === currentGroupId;
                        const isSelected =
                            taskId === this.selectedDispatchTaskId;
                        const orgReputation = this.session.orgReputation || 0;
                        const lockReason = window.mapUI.contractLockReason(
                            task,
                            orgReputation,
                            this.session.orgStandings,
                            this.session.minContractStanding,
                        );
                        const isLocked = lockReason !== "";
                        const lockNote = isLocked
                            ? `<p class="rep-lock-note">${lockReason}</p>`
                            : "";

                        return `
                    <div
                        class="task-card dispatch-map-card ${isSelected ? "is-selected" : ""} ${isLocked ? "is-locked" : ""}"
                        data-task-id="${taskId}"
                        role="button"
                        tabindex="0"
                        onclick="window.cadTasks.focusTask('${taskId}')"
                        onkeydown="if (event.key === 'Enter' || event.key === ' ') { event.preventDefault(); window.cadTasks.focusTask('${taskId}'); }"
                    >
                        <div class="task-card-header">
                            <strong>${task.title || taskId}</strong>
                            <span class="task-type">${this.formatTypeLabel(task)}</span>
                        </div>
                        <p class="task-description">${task.description || ""}</p>
                        <div class="task-meta">
                            <span>${this.describeAssignment(task)} ${window.mapUI.issuerTag(task)} ${window.mapUI.reputationBadge(task, orgReputation)}</span>
                            <span>${window.mapUI.formatPosition(position)}</span>
                        </div>
                        ${lockNote}
                        ${
                            isAssignedToLeader && assignmentState === "assigned"
                                ? `<div class="task-action-row">
                                    <button type="button" class="task-accept-btn" ${isLocked ? "disabled" : ""} onclick="event.stopPropagation(); window.cadTasks.acceptTask('${taskId}')">Accept</button>
                                    <button type="button" class="task-secondary-btn" onclick="event.stopPropagation(); window.cadTasks.declineTask('${taskId}')">Decline</button>
                                </div>`
                                : ""
                        }
                        ${
                            this.session.canClaim &&
                            !isLocked &&
                            assignmentState === "unassigned"
                                ? `<div class="task-action-row">
                                    <button type="button" class="task-accept-btn" onclick="event.stopPropagation(); window.cadTasks.claimTask('${taskId}')">Claim</button>
                                </div>`
                                : ""
                        }
                    </div>
                `;
                    })
                    .join(""),
        );
    },
};
