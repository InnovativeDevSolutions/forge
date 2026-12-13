// Layout: tabs, operations or dispatch mode, and the status line.
window.cadSidepanelLayout = {
    setActiveTab(tabName) {
        this.activeTab = tabName || "contracts";

        document.querySelectorAll(".cad-tab").forEach((tab) => {
            tab.classList.toggle(
                "is-active",
                tab.dataset.tab === this.activeTab,
            );
        });

        document.querySelectorAll("[data-panel]").forEach((panel) => {
            panel.classList.toggle(
                "is-active",
                panel.dataset.panel === this.activeTab,
            );
        });
    },
    syncLayoutState() {
        const tabsEl = document.querySelector(".cad-tabs");
        const contractsTab = document.getElementById("tabContractsBtn");
        const rosterTab = document.getElementById("tabRosterBtn");
        const requestsTab = document.getElementById("tabRequestsBtn");
        const activityTab = document.getElementById("tabActivityBtn");
        const contractsPanel = document.getElementById("contractsPanel");
        const rosterPanel = document.getElementById("rosterPanel");
        const requestsPanel = document.getElementById("requestsPanel");
        const activityPanel = document.getElementById("activityPanel");
        const contractsHeader = contractsPanel?.querySelector(
            ".cad-section-header",
        );
        const rosterHeader = rosterPanel?.querySelector(".cad-section-header");

        if (this.isDispatchMapMode()) {
            if (tabsEl) {
                tabsEl.style.display = "";
                tabsEl.classList.remove("is-two-col");
                tabsEl.classList.add("is-three-col");
            }
            if (contractsTab) {
                contractsTab.style.display = "";
            }
            if (rosterTab) {
                rosterTab.textContent = "Groups";
            }
            if (activityTab) {
                activityTab.style.display = "none";
            }
            if (requestsTab) {
                requestsTab.style.display = "";
            }
            if (activityPanel) {
                activityPanel.classList.remove("is-active");
                activityPanel.style.display = "none";
            }
            if (requestsPanel) {
                requestsPanel.style.display = "";
            }
            if (rosterPanel) {
                rosterPanel.style.display = "";
            }
            if (rosterHeader) {
                rosterHeader.textContent = "Active Groups";
            }
            if (contractsPanel) {
                contractsPanel.style.display = "";
            }
            if (contractsHeader) {
                contractsHeader.textContent = "Contracts";
            }
            if (!["contracts", "roster", "requests"].includes(this.activeTab)) {
                this.activeTab = "contracts";
            }
            return;
        }

        if (tabsEl) {
            tabsEl.style.display = "";
            tabsEl.classList.remove("is-three-col");
            tabsEl.classList.remove("is-two-col");
        }
        if (contractsTab) {
            contractsTab.style.display = "";
        }
        if (rosterTab) {
            rosterTab.textContent = "Roster";
        }
        if (activityTab) {
            activityTab.style.display = "";
        }
        if (requestsTab) {
            requestsTab.style.display = "";
        }
        if (contractsPanel) {
            contractsPanel.style.display = "";
        }
        if (activityPanel) {
            activityPanel.style.display = "";
        }
        if (requestsPanel) {
            requestsPanel.style.display = "";
        }
        if (rosterPanel) {
            rosterPanel.style.display = "";
        }
        if (rosterHeader) {
            rosterHeader.textContent = "Roster";
        }
        if (contractsHeader) {
            contractsHeader.textContent = "Contracts";
        }
    },
    // Requests and activity come from the optional dispatch addon; hide their
    // tabs entirely when the server does not run it.
    applyDispatchGating() {
        if (this.dispatchEnabled) {
            return;
        }

        ["tabRequestsBtn", "tabActivityBtn", "requestsPanel", "activityPanel"]
            .map((id) => document.getElementById(id))
            .filter(Boolean)
            .forEach((element) => {
                element.style.display = "none";
                element.classList.remove("is-active");
            });

        const tabsEl = document.querySelector(".cad-tabs");
        if (tabsEl) {
            tabsEl.classList.remove("is-three-col");
            tabsEl.classList.add("is-two-col");
        }

        if (["requests", "activity"].includes(this.activeTab)) {
            this.activeTab = "contracts";
        }
    },
    setStatus(message, type) {
        const statusEl = document.getElementById("cadStatusMessage");
        if (!statusEl) {
            return;
        }

        statusEl.textContent = message || "";
        statusEl.dataset.type = type || "";
    },
    clearFocusStatusSoon(message) {
        if (this.focusStatusTimer) {
            window.clearTimeout(this.focusStatusTimer);
        }

        this.focusStatusTimer = window.setTimeout(() => {
            const statusEl = document.getElementById("cadStatusMessage");
            if (!statusEl) {
                return;
            }

            if (
                statusEl.dataset.type === "info" &&
                statusEl.textContent === message
            ) {
                this.setStatus("", "");
            }
        }, 1800);
    },
    handleServerResponse(success, message) {
        this.setStatus(
            message ||
                (success ? "CAD update succeeded." : "CAD update failed."),
            success ? "success" : "error",
        );
    },
};
