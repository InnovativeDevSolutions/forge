// Roster and activity tabs: groups, their members, and recent events.
window.cadSidepanelRoster = {
    renderRoster() {
        const listEl = document.getElementById("rosterList");
        if (!listEl) {
            return;
        }

        if (this.isDispatchMapMode()) {
            if (!this.groups.length) {
                window.mapUI.setHTML(
                    listEl,
                    '<div class="placeholder-message"><p>No active groups are currently available.</p></div>',
                );
                return;
            }

            window.mapUI.setHTML(
                listEl,
                this.getSortedGroups()
                    .map((group) => {
                        const isSelected =
                            (group.groupId || "") ===
                            this.selectedDispatchGroupId;
                        const isDanger = (group.status || "") === "danger";
                        return `
                        <button
                            type="button"
                            class="task-card roster-member-card dispatch-map-group-card ${isSelected ? "is-selected" : ""} ${isDanger ? "is-danger" : ""}"
                            data-group-id="${group.groupId || ""}"
                            onclick="window.cadTasks.focusGroup('${group.groupId || ""}')"
                        >
                            <div class="task-card-header">
                                <strong>${group.callsign || group.groupId || "Unknown Group"}</strong>
                                <span class="task-type">${group.role || "group"}</span>
                                ${isDanger ? '<span class="task-alert-badge">Danger</span>' : ""}
                            </div>
                            <div class="task-meta">
                                <span>Leader: ${group.leaderName || "Unknown"}</span>
                                <span>Status: ${group.status || "unknown"}</span>
                            </div>
                            <div class="task-meta">
                                <span>Members: ${this.normalizeCollection(group.members).length}</span>
                                <span>Task: ${group.currentTaskTitle || group.currentTaskId || "None"}</span>
                            </div>
                        </button>
                    `;
                    })
                    .join(""),
            );
            return;
        }

        const currentGroup = this.getCurrentGroup();
        if (!currentGroup) {
            window.mapUI.setHTML(
                listEl,
                '<div class="placeholder-message"><p>Your group is not currently available.</p></div>',
            );
            return;
        }

        const roster = this.normalizeCollection(currentGroup.members);
        const isDanger = (currentGroup.status || "") === "danger";

        if (!roster.length) {
            window.mapUI.setHTML(
                listEl,
                '<div class="placeholder-message"><p>No roster members are currently available.</p></div>',
            );
            return;
        }

        window.mapUI.setHTML(
            listEl,
            `
            <div class="roster-summary-card ${isDanger ? "is-danger" : ""}">
                <div class="task-card-header">
                    <strong>${currentGroup.callsign || currentGroup.groupId || "Current Group"}</strong>
                    <span class="task-type">${roster.length} member${roster.length === 1 ? "" : "s"}</span>
                    ${isDanger ? '<span class="task-alert-badge">Danger</span>' : ""}
                </div>
                <div class="task-meta">
                    <span>Leader: ${currentGroup.leaderName || "Unknown"}</span>
                    <span>Status: ${currentGroup.status || "unknown"}</span>
                </div>
                <div class="task-meta">
                    <span>Role: ${currentGroup.role || "unassigned"}</span>
                    <span>Task: ${currentGroup.currentTaskTitle || currentGroup.currentTaskId || "None"}</span>
                </div>
            </div>
            ${roster
                .map((member) => {
                    const lifeState = (
                        member.lifeState || "unknown"
                    ).replaceAll("_", " ");
                    const leaderBadge = member.isLeader
                        ? '<span class="roster-leader-badge">Leader</span>'
                        : "";
                    const memberUid = member.uid || "";
                    const isSelected =
                        memberUid && memberUid === this.selectedRosterMemberUid;

                    return `
                    <div
                        class="task-card roster-member-card dispatch-map-group-card ${isSelected ? "is-selected" : ""}"
                        data-member-id="${memberUid}"
                        role="button"
                        tabindex="0"
                        onclick="window.cadTasks.focusMember('${memberUid}')"
                        onkeydown="if (event.key === 'Enter' || event.key === ' ') { event.preventDefault(); window.cadTasks.focusMember('${memberUid}'); }"
                    >
                        <div class="task-card-header">
                            <strong>${member.name || "Unknown Operator"}</strong>
                            <span class="task-type">${lifeState}</span>
                        </div>
                        <div class="task-meta">
                            <span>${member.uid || "No UID"}</span>
                            <span>${leaderBadge}</span>
                        </div>
                    </div>
                `;
                })
                .join("")}
        `,
        );
    },
    renderActivity() {
        const listEl = document.getElementById("activityList");
        if (!listEl) {
            return;
        }

        if (!this.activity.length) {
            window.mapUI.setHTML(
                listEl,
                '<div class="placeholder-message"><p>No recent activity.</p></div>',
            );
            return;
        }

        window.mapUI.setHTML(
            listEl,
            this.activity
                .slice()
                .reverse()
                .slice(0, 8)
                .map(
                    (entry) => `
                    <div class="task-card">
                        <div class="task-card-header">
                            <strong>${entry.type || "activity"}</strong>
                            <span class="task-type">${Math.round(entry.timestamp || 0)}s</span>
                        </div>
                        <p class="task-description">${entry.message || ""}</p>
                    </div>
                `,
                )
                .join(""),
        );
    },
};
