// CAD side panel: the store (state below) joined with the parts in this
// folder. Every part is a set of methods that share `this`, so a method in
// one part can call a method in another.
//
//   selectors.js  read-only questions about the state
//   layout.js     tabs, mode and status line
//   actions.js    player actions sent to the game
//   requests.js   support requests and alerts
//   contracts.js  contracts tab
//   roster.js     roster and activity tabs
const sidepanelSelectors = window.cadSidepanelSelectors || {};
const sidepanelLayout = window.cadSidepanelLayout || {};
const sidepanelActions = window.cadSidepanelActions || {};
const sidepanelRequests = window.cadSidepanelRequests || {};
const sidepanelContracts = window.cadSidepanelContracts || {};
const sidepanelRoster = window.cadSidepanelRoster || {};

window.cadTasks = {
    contracts: [],
    requests: [],
    groups: [],
    activity: [],
    session: {},
    dispatchEnabled: false,
    mode: "operations",
    dispatchView: "board",
    activeTab: "contracts",
    selectedDispatchGroupId: "",
    selectedDispatchTaskId: "",
    selectedDispatchRequestId: "",
    selectedRosterMemberUid: "",
    focusStatusTimer: null,
    requestModalType: "",
    statuses: [
        "available",
        "en_route",
        "on_task",
        "holding",
        "danger",
        "unavailable",
    ],
    roles: ["infantry", "recon", "armor", "air", "logistics", "support"],
    requestTypes: window.cadSidepanelRequestTypes || [],
    ...sidepanelSelectors,
    ...sidepanelLayout,
    ...sidepanelActions,
    ...sidepanelRequests,
    ...sidepanelContracts,
    ...sidepanelRoster,
    init() {
        document.querySelectorAll(".cad-tab").forEach((tab) => {
            tab.addEventListener("click", () => {
                this.setActiveTab(tab.dataset.tab || "contracts");
            });
        });

        document
            .getElementById("cadRequestModalCloseBtn")
            .addEventListener("click", () => {
                this.closeRequestModal();
            });

        document
            .getElementById("cadRequestModalSaveBtn")
            .addEventListener("click", () => {
                this.submitSupportRequest();
            });

        document
            .querySelector("#cadRequestModal .cad-modal-backdrop")
            .addEventListener("click", () => {
                this.closeRequestModal();
            });

        window.ForgeBridge.on("cad::hydrate", (payload) => {
            this.setHydratePayload(payload || {});
        });

        window.ForgeBridge.on("cad::assignment::response", (payload) => {
            this.handleServerResponse(!!payload.success, payload.message || "");
        });

        window.ForgeBridge.on("cad::group::response", (payload) => {
            this.handleServerResponse(!!payload.success, payload.message || "");
        });

        window.ForgeBridge.on("cad::request::response", (payload) => {
            this.handleServerResponse(!!payload.success, payload.message || "");
        });

        window.ForgeBridge.ready({ loaded: true });
    },
    setHydratePayload(payload) {
        if ("contracts" in payload) {
            this.contracts = Array.isArray(payload.contracts)
                ? payload.contracts
                : [];
        }
        if ("requests" in payload) {
            this.requests = Array.isArray(payload.requests)
                ? payload.requests
                : [];
        }
        if ("groups" in payload) {
            this.groups = Array.isArray(payload.groups) ? payload.groups : [];
        }
        if ("activity" in payload) {
            this.activity = Array.isArray(payload.activity)
                ? payload.activity
                : [];
        }
        if ("dispatchEnabled" in payload) {
            this.dispatchEnabled = !!payload.dispatchEnabled;
        }
        if ("session" in payload) {
            this.session =
                payload.session && typeof payload.session === "object"
                    ? payload.session
                    : {};
        }
        if ("mode" in payload) {
            this.mode =
                payload && typeof payload.mode === "string"
                    ? payload.mode
                    : "operations";
        }
        if ("dispatchView" in payload) {
            this.dispatchView =
                payload && typeof payload.dispatchView === "string"
                    ? payload.dispatchView
                    : "board";
        }

        const statusEl = document.getElementById("cadStatusMessage");
        if (
            statusEl &&
            (!statusEl.dataset.type || statusEl.dataset.type === "info")
        ) {
            this.setStatus("", "");
        }

        if (
            this.selectedDispatchGroupId &&
            !this.groups.some(
                (group) => group.groupId === this.selectedDispatchGroupId,
            )
        ) {
            this.selectedDispatchGroupId = "";
        }

        if (this.selectedRosterMemberUid) {
            const memberExists = this.groups.some((group) =>
                this.normalizeCollection(group.members).some(
                    (member) =>
                        (member.uid || "") === this.selectedRosterMemberUid,
                ),
            );

            if (!memberExists) {
                this.selectedRosterMemberUid = "";
            }
        }

        if (
            this.selectedDispatchTaskId &&
            !this.contracts.some((task) => {
                const taskId = task.taskId || task.taskID || "";
                return taskId === this.selectedDispatchTaskId;
            })
        ) {
            this.selectedDispatchTaskId = "";
        }

        if (
            this.selectedDispatchRequestId &&
            !this.requests.some(
                (request) =>
                    (request.requestId || "") ===
                    this.selectedDispatchRequestId,
            )
        ) {
            this.selectedDispatchRequestId = "";
        }

        if (
            this.mode === "dispatch" &&
            this.dispatchView === "map" &&
            !["contracts", "roster", "requests"].includes(this.activeTab)
        ) {
            this.activeTab = "contracts";
        }

        this.render();
    },
    render() {
        // TEMPORARY timing; see window.mapUI.perf in shared.js.
        window.mapUI.perf.time("sidepanel", () => {
            this.updateDangerAlert();
            this.updateRequestAlert();
            this.syncLayoutState();
            this.applyDispatchGating();
            this.renderContracts();
            this.renderRoster();
            this.renderRequests();
            this.renderActivity();
            this.setActiveTab(this.activeTab);
        });
    },
};

window.cadTasks.init();
