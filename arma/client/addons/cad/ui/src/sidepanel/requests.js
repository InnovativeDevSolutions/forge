// Support requests: the request form, sending and closing requests, the
// request list, and the danger and request alerts.
window.cadSidepanelRequests = {
    openRequestModal(typeID) {
        const definition = this.getRequestDefinition(typeID);
        if (!definition) {
            return;
        }

        this.requestModalType = typeID;
        document.getElementById("cadRequestModalTitle").textContent =
            definition.label;
        document.getElementById("cadRequestPrioritySelect").value =
            definition.defaultPriority || "priority";
        this.renderRequestFields(definition);
        document
            .getElementById("cadRequestModal")
            .classList.remove("is-hidden");
    },
    closeRequestModal() {
        this.requestModalType = "";
        window.mapUI.replaceHTML(
            document.getElementById("cadRequestFields"),
            "",
        );
        document.getElementById("cadRequestModal").classList.add("is-hidden");
    },
    renderRequestFields(definition) {
        const container = document.getElementById("cadRequestFields");
        if (!container || !definition) {
            return;
        }

        const coords = this.getCurrentGroupCoordinates();
        window.mapUI.replaceHTML(
            container,
            definition.fields
                .map((field) => {
                    const defaultValue = field.defaultFromGroupPosition
                        ? coords
                        : "";

                    if (field.type === "select") {
                        return `
                        <label class="cad-field">
                            <span>${field.label}</span>
                            <select id="cadRequestField_${field.id}" class="cad-select">
                                ${field.options
                                    .map(
                                        (option) =>
                                            `<option value="${option}">${option.replaceAll("_", " ")}</option>`,
                                    )
                                    .join("")}
                            </select>
                        </label>
                    `;
                    }

                    if (field.type === "textarea") {
                        return `
                        <label class="cad-field">
                            <span>${field.label}</span>
                            <textarea id="cadRequestField_${field.id}" class="cad-textarea" rows="3">${defaultValue}</textarea>
                        </label>
                    `;
                    }

                    return `
                    <label class="cad-field">
                        <span>${field.label}</span>
                        <input id="cadRequestField_${field.id}" class="cad-input" type="text" value="${defaultValue}" />
                    </label>
                `;
                })
                .join(""),
        );
    },
    submitSupportRequest() {
        const definition = this.getRequestDefinition(this.requestModalType);
        if (!definition) {
            return;
        }

        const fields = {};
        definition.fields.forEach((field) => {
            const input = document.getElementById(
                `cadRequestField_${field.id}`,
            );
            fields[field.id] = input ? String(input.value || "").trim() : "";
        });

        const priority = document.getElementById(
            "cadRequestPrioritySelect",
        ).value;
        this.setStatus("Submitting support request...", "info");
        window.mapUI.sendEvent("cad::supportRequest::submit", {
            type: definition.id,
            fields: fields,
            priority: priority,
        });
        this.closeRequestModal();
    },
    closeSupportRequest(requestID) {
        if (!requestID) {
            return;
        }

        this.setStatus(
            this.isDispatchMode()
                ? "Closing support request..."
                : "Cancelling support request...",
            "info",
        );
        window.mapUI.sendEvent("cad::supportRequest::close", {
            requestID: requestID,
        });
    },
    renderRequests() {
        const listEl = document.getElementById("requestList");
        if (!listEl) {
            return;
        }

        if (this.isDispatchMapMode()) {
            const dispatchRequests = this.requests
                .slice()
                .sort((left, right) => {
                    const leftTitle = left.title || left.requestId || "";
                    const rightTitle = right.title || right.requestId || "";
                    return leftTitle.localeCompare(rightTitle);
                });

            if (!dispatchRequests.length) {
                window.mapUI.setHTML(
                    listEl,
                    '<div class="placeholder-message"><p>No support requests are currently active.</p></div>',
                );
                return;
            }

            window.mapUI.setHTML(
                listEl,
                dispatchRequests
                    .map((request) => {
                        const requestID = request.requestId || "";
                        const position = Array.isArray(request.position)
                            ? request.position
                            : [0, 0, 0];
                        const isSelected =
                            requestID === this.selectedDispatchRequestId;
                        const isWarning = [
                            "medevac_9line",
                            "fire_support",
                            "air_support",
                        ].includes(request.type || "");

                        return `
                        <button
                            type="button"
                            class="task-card dispatch-map-card ${isSelected ? "is-selected" : ""} ${isWarning ? "is-warning" : ""}"
                            data-request-id="${requestID}"
                            onclick="window.cadTasks.focusRequest('${requestID}')"
                        >
                            <div class="task-card-header">
                                <strong>${request.title || requestID || "Support Request"}</strong>
                                <span class="task-type">${this.getRequestTypeLabel(request.type || "request")}</span>
                            </div>
                            <p class="task-description">${request.summary || ""}</p>
                            <div class="task-meta">
                                <span>Group: ${request.groupCallsign || request.groupId || "Unknown"}</span>
                                <span>${(request.priority || "priority").replaceAll("_", " ")}</span>
                            </div>
                            <div class="task-meta">
                                <span>${window.mapUI.formatPosition(position)}</span>
                                <span>${requestID || "request"}</span>
                            </div>
                        </button>
                    `;
                    })
                    .join(""),
            );
            return;
        }

        const requestButtons = this.canSubmitSupportRequest()
            ? `
                <div class="cad-request-actions">
                    ${this.requestTypes
                        .map(
                            (requestType) => `
                                <button
                                    type="button"
                                    class="task-secondary-btn cad-request-btn"
                                    onclick="window.cadTasks.openRequestModal('${requestType.id}')"
                                >
                                    ${requestType.label}
                                </button>
                            `,
                        )
                        .join("")}
                </div>
            `
            : "";

        if (!this.requests.length) {
            window.mapUI.setHTML(
                listEl,
                `
                ${requestButtons}
                <div class="placeholder-message"><p>No support requests are currently active.</p></div>
            `,
            );
            return;
        }

        window.mapUI.setHTML(
            listEl,
            `
            ${requestButtons}
            ${this.requests
                .map((request) => {
                    const isOwnGroupLeader =
                        this.isLeader() &&
                        (request.groupId || "") === this.getPlayerGroupId();
                    const canClose = this.canDispatch() || isOwnGroupLeader;
                    const requestActionLabel = this.isDispatchMode()
                        ? "Close"
                        : "Cancel";
                    const requestID = request.requestId || "";
                    const isSelected =
                        requestID === this.selectedDispatchRequestId;
                    return `
                        <div
                            class="task-card cad-request-card dispatch-map-card ${isSelected ? "is-selected" : ""}"
                            data-request-id="${requestID}"
                            role="button"
                            tabindex="0"
                            onclick="window.cadTasks.focusRequest('${requestID}')"
                            onkeydown="if (event.key === 'Enter' || event.key === ' ') { event.preventDefault(); window.cadTasks.focusRequest('${requestID}'); }"
                        >
                            <div class="task-card-header">
                                <strong>${request.title || this.getRequestTypeLabel(request.type || "")}</strong>
                                <span class="task-type">${(request.priority || "priority").replaceAll("_", " ")}</span>
                            </div>
                            <p class="task-description">${request.summary || ""}</p>
                            <div class="task-meta">
                                <span>Group: ${request.groupCallsign || request.groupId || "Unknown"}</span>
                                <span>${this.getRequestTypeLabel(request.type || "")}</span>
                            </div>
                            ${
                                canClose
                                    ? `<div class="task-action-row">
                                        <button type="button" class="task-secondary-btn" onclick="event.stopPropagation(); window.cadTasks.closeSupportRequest('${requestID}')">${requestActionLabel}</button>
                                    </div>`
                                    : ""
                            }
                        </div>
                    `;
                })
                .join("")}
        `,
        );
    },
    updateDangerAlert() {
        const alertEl = document.getElementById("cadDangerAlert");
        if (!alertEl) {
            return;
        }

        if (!this.isDispatchMapMode()) {
            alertEl.textContent = "";
            alertEl.classList.add("is-hidden");
            return;
        }

        const dangerGroups = this.getDangerGroups();
        if (!dangerGroups.length) {
            alertEl.textContent = "";
            alertEl.classList.add("is-hidden");
            return;
        }

        const callsigns = dangerGroups.map(
            (group) => group.callsign || group.groupId || "Unknown Group",
        );
        alertEl.textContent = `Danger alert active: ${callsigns.join(", ")}`;
        alertEl.classList.remove("is-hidden");
    },
    updateRequestAlert() {
        const alertEl = document.getElementById("cadRequestAlert");
        if (!alertEl) {
            return;
        }

        if (!this.isDispatchMapMode()) {
            alertEl.textContent = "";
            alertEl.classList.add("is-hidden");
            return;
        }

        const alertMessage = this.buildSupportAlertMessage();
        if (!alertMessage) {
            alertEl.textContent = "";
            alertEl.classList.add("is-hidden");
            return;
        }

        alertEl.textContent = alertMessage;
        alertEl.classList.remove("is-hidden");
    },
};
