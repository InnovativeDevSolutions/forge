window.cadTopbar = {
    mode: "operations",
    dispatchView: "board",
    currentGroup: null,
    session: {},
    // Role/status picked in the dropdowns but not applied yet, e.g. { status: "danger" }.
    pending: {},
    pendingGroupId: null,
    selectFor(field) {
        return document.getElementById(
            field === "role" ? "operatorRoleSelect" : "operatorStatusSelect",
        );
    },
    savedValue(field) {
        const fallback = field === "role" ? "infantry" : "available";
        return (this.currentGroup && this.currentGroup[field]) || fallback;
    },
    refreshApply() {
        const button = document.getElementById("operatorApplyBtn");
        const changed = Object.keys(this.pending);
        button.disabled = changed.length === 0;
        button.classList.toggle("is-dirty", changed.length > 0);
        button.title =
            changed.length === 0
                ? "No changes to apply"
                : `Apply ${changed.join(" and ")} change`;

        ["role", "status"].forEach((field) => {
            this.selectFor(field).classList.toggle(
                "is-pending",
                field in this.pending,
            );
        });
    },
    applyPending() {
        if (!this.currentGroup || Object.keys(this.pending).length === 0) {
            return;
        }

        const groupID = this.currentGroup.groupId || "";
        if ("role" in this.pending) {
            window.mapUI.sendEvent("cad::groups::role", {
                groupID,
                role: this.pending.role,
            });
            this.currentGroup.role = this.pending.role;
        }
        if ("status" in this.pending) {
            window.mapUI.sendEvent("cad::groups::status", {
                groupID,
                status: this.pending.status,
            });
            this.currentGroup.status = this.pending.status;
        }

        // Treat as saved; if the server rejects it, the next state resets it.
        this.pending = {};
        this.refreshApply();
    },
    init() {
        document.getElementById("btnClose").addEventListener("click", () => {
            window.mapUI.sendEvent("map::close", null);
        });

        document
            .getElementById("modeToggle")
            .addEventListener("change", (event) => {
                window.mapUI.sendEvent("cad::mode::set", {
                    mode: event.target.checked ? "dispatch" : "operations",
                });
            });

        document
            .getElementById("dispatchRefreshBtn")
            .addEventListener("click", () => {
                window.mapUI.sendEvent("cad::refresh", {});
            });

        document
            .getElementById("dispatchBoardBtn")
            .addEventListener("click", () => {
                window.mapUI.sendEvent("cad::dispatchView::set", {
                    dispatchView: "board",
                });
            });

        document
            .getElementById("dispatchMapBtn")
            .addEventListener("click", () => {
                window.mapUI.sendEvent("cad::dispatchView::set", {
                    dispatchView: "map",
                });
            });

        // Role and status share one Apply button. Picking a value only marks
        // it pending; Apply sends just the fields that differ from the group.
        ["role", "status"].forEach((field) => {
            this.selectFor(field).addEventListener("change", (event) => {
                const saved = this.savedValue(field);
                if (event.target.value === saved) {
                    delete this.pending[field];
                } else {
                    this.pending[field] = event.target.value;
                }
                this.refreshApply();
            });
        });

        document
            .getElementById("operatorApplyBtn")
            .addEventListener("click", () => this.applyPending());

        window.mapUI.sendEvent("cad::topbar::ready", {});
    },
    formatLocation(group) {
        const position = Array.isArray(group?.position)
            ? group.position
            : [0, 0, 0];
        return window.mapUI.formatPosition(position);
    },
    receiveState(payload) {
        this.session =
            payload && payload.session && typeof payload.session === "object"
                ? payload.session
                : {};
        this.mode =
            payload && typeof payload.mode === "string"
                ? payload.mode
                : "operations";
        this.dispatchView =
            payload && typeof payload.dispatchView === "string"
                ? payload.dispatchView
                : "board";
        this.currentGroup =
            payload &&
            payload.currentGroup &&
            typeof payload.currentGroup === "object"
                ? payload.currentGroup
                : null;

        const modeControls = document.getElementById("modeControls");
        const canDispatch = !!this.session.isDispatcher;
        const canOperateGroup =
            !!this.currentGroup &&
            (!!this.session.isLeader || !!this.session.isDispatcher);
        const operatorStrip = document.getElementById("operatorStrip");
        const operatorControls = document.getElementById("operatorControls");
        const dispatchViewControls = document.getElementById(
            "dispatchViewControls",
        );
        const dispatchRefreshBtn =
            document.getElementById("dispatchRefreshBtn");
        const dispatchBoardBtn = document.getElementById("dispatchBoardBtn");
        const dispatchMapBtn = document.getElementById("dispatchMapBtn");

        modeControls.classList.toggle("is-hidden", !canDispatch);
        dispatchViewControls.classList.toggle(
            "is-hidden",
            !canDispatch || this.mode !== "dispatch",
        );
        operatorStrip.classList.toggle(
            "is-hidden",
            this.mode !== "operations" || !this.currentGroup,
        );
        operatorControls.classList.toggle("is-hidden", !canOperateGroup);

        document.body.dataset.mode = this.mode;
        document.body.dataset.dispatcher = canDispatch ? "true" : "false";

        document.getElementById("modeToggle").checked =
            this.mode === "dispatch";
        dispatchBoardBtn.classList.toggle(
            "is-active",
            this.dispatchView === "board",
        );
        dispatchMapBtn.classList.toggle(
            "is-active",
            this.dispatchView === "map",
        );
        dispatchRefreshBtn.title =
            this.mode === "dispatch" ? "Refresh dispatch board" : "Refresh CAD";
        dispatchRefreshBtn.setAttribute(
            "aria-label",
            this.mode === "dispatch" ? "Refresh dispatch board" : "Refresh CAD",
        );

        document.getElementById("operatorGroupName").textContent = this
            .currentGroup
            ? this.currentGroup.callsign ||
              this.currentGroup.groupId ||
              "Current Group"
            : "No Group";
        document.getElementById("operatorLocation").textContent = this
            .currentGroup
            ? this.formatLocation(this.currentGroup)
            : "Unavailable";

        // Keep a choice the player hasn't applied yet instead of overwriting it
        // with the incoming state, unless they've switched to another group.
        const groupId = this.currentGroup ? this.currentGroup.groupId : null;
        if (groupId !== this.pendingGroupId) {
            this.pending = {};
            this.pendingGroupId = groupId;
        }

        if (this.currentGroup) {
            ["role", "status"].forEach((field) => {
                if (this.pending[field] === this.savedValue(field)) {
                    delete this.pending[field];
                }
                this.selectFor(field).value =
                    field in this.pending
                        ? this.pending[field]
                        : this.savedValue(field);
            });
        }

        this.refreshApply();
    },
};

window.cadTopbar.init();
