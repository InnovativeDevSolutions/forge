window.cadDispatcherRender = {
    setAlert(elementID, message) {
        const alertEl = document.getElementById(elementID);
        if (!alertEl) {
            return;
        }

        alertEl.textContent = message;
        alertEl.classList.toggle("is-hidden", !message);
    },
    // Shown above the other tabs, so an alert is not missed there. The
    // overview has the same ones at the top of "Needs attention".
    renderAlerts() {
        const isOverview = this.activeTab === "overview";
        const callsigns = this.getDangerGroups().map(
            (group) => group.callsign || group.groupId || "Unknown Group",
        );
        this.setAlert(
            "dispatcherDangerAlert",
            callsigns.length && !isOverview
                ? `Group in danger: ${callsigns.join(", ")}`
                : "",
        );
        this.setAlert(
            "dispatcherRequestAlert",
            this.dispatchEnabled && !isOverview
                ? this.buildSupportAlertMessage()
                : "",
        );
    },
    renderTabs() {
        // Requests come from the optional dispatch addon.
        if (!this.dispatchEnabled && this.activeTab === "requests") {
            this.activeTab = "overview";
        }

        document.querySelectorAll("[data-tab]").forEach((element) => {
            const tab = element.dataset.tab;
            element.classList.toggle("is-on", tab === this.activeTab);
            element.classList.toggle(
                "is-hidden",
                tab === "requests" && !this.dispatchEnabled,
            );
        });
        document.querySelectorAll("[data-page]").forEach((element) => {
            element.classList.toggle(
                "is-hidden",
                element.dataset.page !== this.activeTab,
            );
        });

        document.getElementById("tabCountContracts").textContent =
            this.getOpenContracts().length;
        document.getElementById("tabCountGroups").textContent =
            this.groups.length;
        document.getElementById("tabCountRequests").textContent =
            this.requests.length;
    },
    empty(message) {
        return `<div class="dispatch-empty">${message}</div>`;
    },
    pill(label, state = "") {
        return `<span class="dispatch-pill ${state}">${label}</span>`;
    },
    priorityPill(priority) {
        const value = priority || "priority";
        return this.pill(
            this.words(value),
            value === "emergency" ? "is-danger" : "is-muted",
        );
    },
    statusPill(status) {
        const states = {
            available: "is-ok",
            danger: "is-danger",
            holding: "is-warning",
            unavailable: "is-muted",
        };
        return this.pill(
            this.words(status || "unknown"),
            states[status || ""] || "",
        );
    },
    actionButton(action, id, label, modifier = "") {
        return `<button type="button" class="dispatch-btn ${modifier}" data-action="${action}" data-id="${this.text(id)}">${label}</button>`;
    },
    renderMetrics() {
        const danger = this.getDangerGroups().length;
        const metrics = [
            {
                label: "Open contracts",
                value: this.getOpenContracts().length,
                action: "show-contracts",
                id: "open",
            },
            {
                label: "Assigned contracts",
                value: this.getAssignedContracts().length,
                action: "show-contracts",
                id: "assigned",
            },
            {
                label: "Active groups",
                value: this.groups.length,
                action: "show-tab",
                id: "groups",
            },
            {
                label: "Groups in danger",
                value: danger,
                action: "show-tab",
                id: "groups",
                state: danger ? "is-danger" : "",
            },
        ];
        if (this.dispatchEnabled) {
            metrics.push({
                label: "Open requests",
                value: this.requests.length,
                action: "show-tab",
                id: "requests",
                state: this.getSupportAlertRequests().length
                    ? "is-warning"
                    : "",
            });
        }

        window.mapUI.setHTML(
            document.getElementById("dispatcherMetrics"),
            metrics
                .map(
                    (metric) => `
                    <button type="button" class="metric-card ${metric.state || ""}" data-action="${metric.action}" data-id="${metric.id}">
                        <span>${metric.label}</span>
                        <strong>${metric.value}</strong>
                    </button>
                `,
                )
                .join(""),
        );
    },
    attentionRow(state, title, detail, button) {
        return `
            <div class="dispatch-row">
                <i class="dispatch-dot ${state}"></i>
                <div class="dispatch-row-main">
                    <strong>${title}</strong>
                    <p>${detail}</p>
                </div>
                ${button}
            </div>
        `;
    },
    renderAttention() {
        const rows = this.getDangerGroups().map((group) =>
            this.attentionRow(
                "is-danger",
                `${this.text(group.callsign || group.groupId)} is in danger`,
                `Leader: ${this.text(group.leaderName || "Unknown")}`,
                this.actionButton("edit-group", group.groupId, "Manage"),
            ),
        );

        if (this.dispatchEnabled) {
            const urgent = this.getSupportAlertRequests();
            this.getSortedRequests().forEach((request) => {
                rows.push(
                    this.attentionRow(
                        urgent.includes(request) ? "is-warning" : "",
                        this.text(
                            request.title ||
                                this.getRequestTypeLabel(request.type),
                        ),
                        `Requested by ${this.text(request.groupCallsign || request.groupId || "Unknown")}`,
                        this.actionButton(
                            "view-request",
                            request.requestId,
                            "Open",
                        ),
                    ),
                );
            });
        }

        const open = this.getOpenContracts();
        open.filter((task) => task.lastDeclinedGroupCallsign).forEach(
            (task) => {
                rows.push(
                    this.attentionRow(
                        "",
                        this.text(task.title || task.taskId),
                        this.text(this.describeOpenContract(task)),
                        this.actionButton("show-contracts", "open", "Reassign"),
                    ),
                );
            },
        );
        const waiting = open.filter((task) => !task.lastDeclinedGroupCallsign);
        if (waiting.length) {
            rows.push(
                this.attentionRow(
                    "",
                    waiting.length === 1
                        ? "1 contract needs a group"
                        : `${waiting.length} contracts need a group`,
                    waiting
                        .slice(0, 3)
                        .map((task) => this.text(task.title || task.taskId))
                        .join(", ") + (waiting.length > 3 ? ", ..." : ""),
                    this.actionButton("show-contracts", "open", "Assign"),
                ),
            );
        }

        window.mapUI.setHTML(
            document.getElementById("dispatcherAttention"),
            rows.join("") || this.empty("Nothing needs attention."),
        );
    },
    renderActivity() {
        document
            .getElementById("dispatcherActivityPanel")
            .classList.toggle("is-hidden", !this.dispatchEnabled);

        window.mapUI.setHTML(
            document.getElementById("dispatcherActivity"),
            this.activity
                .slice()
                .reverse()
                .slice(0, 20)
                .map(
                    (entry) => `
                    <div class="dispatch-row">
                        <span class="dispatch-time" title="Server uptime">${this.formatUptime(entry.timestamp)}</span>
                        <div class="dispatch-row-main">
                            <p>${this.text(entry.message || entry.type || "Activity")}</p>
                        </div>
                    </div>
                `,
                )
                .join("") || this.empty("No recent activity."),
        );
    },
    renderFilter() {
        const filters = [
            ["open", "Open", this.getOpenContracts().length],
            ["assigned", "Assigned", this.getAssignedContracts().length],
        ];
        window.mapUI.setHTML(
            document.getElementById("dispatcherFilter"),
            filters
                .map(
                    ([id, label, count]) =>
                        `<button type="button" class="${id === this.contractFilter ? "is-on" : ""}" data-action="show-contracts" data-id="${id}">${label} (${count})</button>`,
                )
                .join(""),
        );
    },
    contractRow(task) {
        const mapUI = window.mapUI;
        const taskID = task.taskId || task.taskID || "";
        const isOpen = this.isOpenContract(task);
        const isOrder = this.isDispatchOrder(task);
        const target = this.getGroupName(
            task.targetGroupId,
            task.targetGroupCallsign,
        );
        const facts = [
            isOpen && task.lastDeclinedGroupCallsign
                ? this.text(this.describeOpenContract(task))
                : "",
            isOpen
                ? ""
                : `Group: ${this.text(this.getGroupName(task.assignedGroupId, "Unknown"))}`,
            target ? `Target: ${this.text(target)}` : "",
            Array.isArray(task.position)
                ? mapUI.formatPosition(task.position)
                : "",
        ].filter(Boolean);

        let actions = "";
        if (isOpen) {
            // Groups whose organization can't take the contract are listed
            // but can't be picked.
            actions = `
                <select class="dispatch-select" data-assign="${this.text(taskID)}">
                    <option value="">Assign to group</option>
                    ${this.buildGroupOptions("", task)}
                </select>
                ${this.actionButton("assign", taskID, "Assign", "is-primary")}
            `;
        } else {
            actions =
                this.pill(
                    this.words(task.assignmentState || "assigned"),
                    task.assignmentState === "assigned"
                        ? "is-warning"
                        : "is-ok",
                ) +
                (isOrder
                    ? this.actionButton("close-order", taskID, "Close")
                    : "");
        }

        return `
            <article class="dispatch-row">
                <div class="dispatch-row-main">
                    <div class="dispatch-row-title">
                        <strong>${this.text(task.title || taskID)}</strong>
                        ${this.pill(this.text(this.formatTypeLabel(task)))}
                        ${this.priorityPill(task.priority)}
                        ${mapUI.issuerTag(task)}
                        ${mapUI.reputationBadge(task)}
                    </div>
                    <p>${this.text(task.description)}</p>
                    <p class="dispatch-facts">${facts.map((fact) => `<span>${fact}</span>`).join("")}</p>
                </div>
                <div class="dispatch-row-actions">${actions}</div>
            </article>
        `;
    },
    renderContracts() {
        const container = document.getElementById("dispatcherContracts");
        const isOpen = this.contractFilter === "open";
        const contracts = isOpen
            ? this.getOpenContracts()
            : this.getAssignedContracts();

        // A sync can redraw the list while a group is picked but not yet
        // assigned; keep the pick.
        const picks = Array.from(
            container.querySelectorAll("[data-assign]"),
        ).filter((element) => element.value);
        const changed = window.mapUI.setHTML(
            container,
            contracts.map((task) => this.contractRow(task)).join("") ||
                this.empty(
                    isOpen ? "No open contracts." : "No assigned contracts.",
                ),
        );
        if (!changed) {
            return;
        }
        const selects = Array.from(container.querySelectorAll("[data-assign]"));
        picks.forEach((pick) => {
            const select = selects.find(
                (element) => element.dataset.assign === pick.dataset.assign,
            );
            const option =
                select &&
                Array.from(select.options).find(
                    (entry) => entry.value === pick.value && !entry.disabled,
                );
            if (option) {
                select.value = option.value;
            }
        });
    },
    renderGroups() {
        const rows = this.getSortedGroups().map(
            (group) => `
                <div class="dispatch-row dispatch-group-row ${group.status === "danger" ? "is-danger" : ""}">
                    <div class="dispatch-row-title">
                        <strong>${this.text(group.callsign || group.groupId)}</strong>
                        ${this.pill(this.words(group.role || "group"))}
                    </div>
                    <span>${this.text(group.leaderName || "Unknown")}</span>
                    <span>${this.text(group.orgId || "default")}</span>
                    <span>${this.text(group.currentTaskTitle || group.currentTaskId || "None")}</span>
                    <span>${this.statusPill(group.status)}</span>
                    ${this.actionButton("edit-group", group.groupId, "Manage")}
                </div>
            `,
        );

        window.mapUI.setHTML(
            document.getElementById("dispatcherGroups"),
            rows.length
                ? `
                <div class="dispatch-row dispatch-group-row is-head">
                    <span>Group</span><span>Leader</span><span>Organization</span><span>Current task</span><span>Status</span><span></span>
                </div>
                ${rows.join("")}
            `
                : this.empty("No active groups."),
        );
    },
    renderRequests() {
        const urgent = this.getSupportAlertRequests();
        window.mapUI.setHTML(
            document.getElementById("dispatcherRequests"),
            this.getSortedRequests()
                .map((request) => {
                    const id = request.requestId || "";
                    return `
                    <article class="dispatch-row ${urgent.includes(request) ? "is-warning" : ""}">
                        <div class="dispatch-row-main">
                            <div class="dispatch-row-title">
                                <strong>${this.text(request.title || id || "Support Request")}</strong>
                                ${this.pill(this.text(this.getRequestTypeLabel(request.type)))}
                                ${this.priorityPill(request.priority)}
                            </div>
                            <p>${this.text(request.summary)}</p>
                            <p class="dispatch-facts"><span>Group: ${this.text(request.groupCallsign || request.groupId || "Unknown")}</span></p>
                        </div>
                        <div class="dispatch-row-actions">
                            ${this.actionButton("view-request", id, "Details")}
                            ${this.actionButton("close-request", id, "Close")}
                            ${this.actionButton("convert-request", id, "Convert to order", "is-primary")}
                        </div>
                    </article>
                `;
                })
                .join("") || this.empty("No active support requests."),
        );
    },
    // Orders, generated tasks, requests and activity come from the optional
    // dispatch addon; hide their controls when the server does not run it.
    applyDispatchGating() {
        ["dispatcherRequestTaskBtn", "dispatcherCreateOrderBtn"].forEach(
            (id) => {
                document
                    .getElementById(id)
                    .classList.toggle("is-hidden", !this.dispatchEnabled);
            },
        );
    },
    render() {
        // TEMPORARY timing; see window.mapUI.perf in shared.js.
        window.mapUI.perf.time("dispatcher", () => {
            this.applyDispatchGating();
            this.renderTabs();
            this.renderAlerts();
            this.renderMetrics();
            this.renderAttention();
            this.renderActivity();
            this.renderFilter();
            this.renderContracts();
            this.renderGroups();
            this.renderRequests();
        });
    },
};
