(function () {
    const OrgPortal = (window.OrgPortal = window.OrgPortal || {});
    const { h } = OrgPortal.runtime;
    const { portalData } = OrgPortal.data;
    const store = OrgPortal.store;
    const getters = OrgPortal.getters;
    const actions = OrgPortal.actions;
    const ui = OrgPortal.ui;

    OrgPortal.componentFns = OrgPortal.componentFns || {};

    // Errors are written straight into the dialog so typed values survive;
    // a re-render would clear the inputs.
    function showError(text) {
        const el = document.getElementById("org-modal-err");
        if (el) {
            el.textContent = text;
        }
    }

    function clearError() {
        showError("");
    }

    function value(id) {
        return actions.getInputValue(id);
    }

    function amount(id) {
        return actions.parseAmount(value(id));
    }

    function field(label, control) {
        return h("label", { className: "org-field" }, label, control);
    }

    function amountInput(id, placeholder, onInput) {
        return h("input", {
            id,
            type: "number",
            min: "1",
            step: "100",
            placeholder,
            onInput: () => {
                clearError();
                if (onInput) {
                    onInput();
                }
            },
        });
    }

    // Members plus the owner (separate from members, but can receive
    // funds and hold a credit line), for transfers and credit lines.
    function memberSelect(id, selectedUid) {
        const owner = getters.getOwner();
        const options = [
            ...(owner ? [owner] : []),
            ...store
                .getMembers()
                .filter((member) => getters.getMemberUid(member)),
        ];

        return h(
            "select",
            { id, value: selectedUid || "", onChange: clearError },
            ...options.map((member) =>
                h(
                    "option",
                    { value: getters.getMemberUid(member) },
                    getters.getMemberName(member),
                ),
            ),
        );
    }

    function findMember(key) {
        return store
            .getMembers()
            .find(
                (member) =>
                    getters.getMemberUid(member) === key ||
                    getters.getMemberName(member) === key,
            );
    }

    // Price, and what the treasury has left after it.
    function summaryLine(label, value) {
        return h(
            "div",
            { className: "org-summary" },
            h("span", null, label),
            h("strong", null, ui.money(value)),
        );
    }

    function priceSummary(entry) {
        const price = entry ? entry.price : 0;
        return [
            summaryLine("Price", price),
            summaryLine("Org funds afterwards", store.getFunds() - price),
        ];
    }

    // The new office, what the old one brings in, and the difference.
    function tradeSummary(location, resale) {
        const price = location.price - resale.credit;
        return [
            summaryLine("New office", location.price),
            summaryLine("For your office", resale.credit - resale.rooms),
            ...(resale.dropped.length
                ? [summaryLine("For rooms not offered there", resale.rooms)]
                : []),
            summaryLine(
                price < 0 ? "You get back" : "You pay",
                Math.abs(price),
            ),
            summaryLine("Org funds afterwards", store.getFunds() - price),
        ];
    }

    const DIALOGS = {
        payroll() {
            const count = getters.getPayrollRecipientCount(store.getMembers());
            const updateTotal = () => {
                const el = document.getElementById("org-payroll-total");
                if (el) {
                    el.textContent = ui.money(
                        Math.max(0, amount("org-payroll-amount")) * count,
                    );
                }
            };

            return {
                title: "Run payroll",
                body: [
                    h(
                        "p",
                        null,
                        "Pays the same amount to every member and the owner.",
                    ),
                    field(
                        "Amount per person",
                        amountInput("org-payroll-amount", "1500", updateTotal),
                    ),
                    h(
                        "div",
                        { className: "org-summary" },
                        h(
                            "span",
                            null,
                            `${count} ${count === 1 ? "person" : "people"}`,
                        ),
                        h("strong", { id: "org-payroll-total" }, ui.money(0)),
                    ),
                ],
                confirm: "Run payroll",
                submit() {
                    const each = amount("org-payroll-amount");
                    if (each <= 0) {
                        return "Enter an amount above $0.";
                    }
                    if (each * count > store.getFunds()) {
                        return "The treasury can't cover that.";
                    }
                    return actions.runPayroll(each) ? true : "";
                },
            };
        },

        transfer(uid) {
            return {
                title: "Send funds to a member",
                body: [
                    field("Member", memberSelect("org-transfer-member", uid)),
                    field("Amount", amountInput("org-transfer-amount", "1500")),
                    h(
                        "p",
                        null,
                        `From the org treasury (${ui.money(store.getFunds())}) to the member's bank account.`,
                    ),
                ],
                confirm: "Send funds",
                submit() {
                    const memberUid = value("org-transfer-member");
                    const sum = amount("org-transfer-amount");
                    if (!memberUid) {
                        return "There is no member to send funds to.";
                    }
                    if (sum <= 0) {
                        return "Enter an amount above $0.";
                    }
                    if (sum > store.getFunds()) {
                        return "The treasury can't cover that.";
                    }
                    return actions.sendFundsToMember(memberUid, sum)
                        ? true
                        : "";
                },
            };
        },

        credit(uid) {
            return {
                title: "Issue a credit line",
                body: [
                    field("Member", memberSelect("org-credit-member", uid)),
                    field(
                        "Credit limit",
                        amountInput("org-credit-amount", "5000"),
                    ),
                    h(
                        "p",
                        null,
                        "The member can spend up to this amount from the treasury and repays it with interest.",
                    ),
                ],
                confirm: "Issue credit",
                submit() {
                    const memberUid = value("org-credit-member");
                    const sum = amount("org-credit-amount");
                    if (!memberUid) {
                        return "There is no member to give credit to.";
                    }
                    if (sum <= 0) {
                        return "Enter a limit above $0.";
                    }
                    return actions.grantCreditLine(memberUid, sum) ? true : "";
                },
            };
        },

        invite() {
            const members = new Set(
                store
                    .getMembers()
                    .map((member) => getters.getMemberUid(member)),
            );
            const players = store
                .getInviteablePlayers()
                .filter(
                    (player) => player.uid && !members.has(String(player.uid)),
                );

            return {
                title: "Invite a member",
                body: players.length
                    ? [
                          field(
                              "Online player",
                              h(
                                  "select",
                                  {
                                      id: "org-invite-player",
                                      onChange: clearError,
                                  },
                                  ...players.map((player) =>
                                      h(
                                          "option",
                                          { value: String(player.uid) },
                                          player.name || String(player.uid),
                                      ),
                                  ),
                              ),
                          ),
                          h(
                              "p",
                              null,
                              "They get a notification and can accept from their own tablet.",
                          ),
                      ]
                    : [
                          h(
                              "p",
                              null,
                              "No online players can be invited right now.",
                          ),
                      ],
                confirm: "Send invite",
                disabled: players.length === 0,
                submit() {
                    return actions.sendInvite(value("org-invite-player"))
                        ? true
                        : "";
                },
            };
        },

        office(id) {
            const location = getters
                .getLocations()
                .find((entry) => entry.id === id);
            const floors = location
                ? location.floors.filter((entry) => entry.free)
                : [];
            const resale = location && getters.getResale(location);
            const dropped = resale
                ? getters
                      .getRooms()
                      .filter((room) => resale.dropped.includes(room.id))
                      .map((room) => room.title)
                : [];
            const building = location ? location.title : "this building";
            return {
                title: resale
                    ? `Move to ${building}?`
                    : `Buy an office in ${building}`,
                body: [
                    field(
                        "Floor",
                        h(
                            "select",
                            { id: "org-office-floor", onChange: clearError },
                            ...floors.map((entry) =>
                                h(
                                    "option",
                                    { value: String(entry.floor) },
                                    `Floor ${entry.floor}`,
                                ),
                            ),
                        ),
                    ),
                    ...(resale
                        ? [
                              ...tradeSummary(location, resale),
                              h(
                                  "p",
                                  null,
                                  dropped.length
                                      ? `Your rooms move along, except: ${dropped.join(", ")}.`
                                      : "All your rooms move along.",
                              ),
                              h(
                                  "p",
                                  null,
                                  "Everybody in the old office is sent to the street.",
                              ),
                          ]
                        : priceSummary(location)),
                ],
                confirm: resale ? "Trade in" : "Buy office",
                disabled: floors.length === 0,
                submit() {
                    return actions.buyHeadquarters({
                        location: id,
                        floor: Number(value("org-office-floor")),
                        ...(resale ? { credit: resale.credit } : {}),
                    })
                        ? true
                        : "";
                },
            };
        },

        room(id) {
            const room = getters.getRooms().find((entry) => entry.id === id);
            return {
                title: `Buy: ${room ? room.title : "room"}`,
                body: [
                    h("p", null, room ? room.description : ""),
                    ...priceSummary(room),
                ],
                confirm: "Buy room",
                disabled: !room || room.owned,
                submit() {
                    return actions.buyHeadquarters({ upgrade: id }) ? true : "";
                },
            };
        },

        sellOffice() {
            const resale = getters.getResale();
            const { credit, rooms } = resale || { credit: 0, rooms: 0 };
            return {
                title: "Sell your office?",
                body: [
                    summaryLine("For the office", credit - rooms),
                    summaryLine("For its rooms", rooms),
                    summaryLine("You get", credit),
                    summaryLine(
                        "Org funds afterwards",
                        store.getFunds() + credit,
                    ),
                    h(
                        "p",
                        null,
                        "Your organization loses the office and all its rooms. Everybody inside is sent to the street.",
                    ),
                ],
                confirm: "Sell office",
                danger: true,
                disabled: !resale,
                submit() {
                    return actions.sellHeadquarters(credit) ? true : "";
                },
            };
        },

        remove(key) {
            const member = findMember(key);
            const name = member ? getters.getMemberName(member) : "this member";
            return {
                title: `Remove ${name}?`,
                body: [
                    h(
                        "p",
                        null,
                        `${name} loses access to the organization and its treasury, and any credit line they have is closed.`,
                    ),
                ],
                confirm: "Remove member",
                danger: true,
                submit() {
                    if (!member || !actions.removeMember(member)) {
                        return "This member can't be removed.";
                    }
                    actions.closeModal();
                    actions.showTreasuryNotice(
                        "success",
                        `${name} was removed.`,
                    );
                    return true;
                },
            };
        },

        leave() {
            return {
                title: "Leave the organization?",
                body: [
                    h(
                        "p",
                        null,
                        `You lose access to ${portalData.org.name} and its treasury, and return to the default organization. You can only come back by invite.`,
                    ),
                ],
                confirm: "Leave",
                danger: true,
                submit() {
                    return actions.leaveOrganization() ? true : "";
                },
            };
        },

        disband() {
            const name = String(portalData.org.name || "");
            return {
                title: "Disband the organization?",
                body: [
                    h(
                        "p",
                        null,
                        `This removes ${name} for all ${store.getMembers().length} members and can't be undone.`,
                    ),
                    field(
                        "Type the organization name to confirm",
                        h("input", {
                            id: "org-disband-confirm",
                            type: "text",
                            placeholder: name,
                            onInput: clearError,
                        }),
                    ),
                ],
                confirm: "Disband",
                danger: true,
                submit() {
                    if (value("org-disband-confirm").trim() !== name) {
                        return "The name doesn't match.";
                    }
                    return actions.disbandOrganization() ? true : "";
                },
            };
        },
    };

    OrgPortal.componentFns.ModalLayer = function ModalLayer() {
        const modal = store.getModal();
        const build = modal && DIALOGS[modal.type];
        if (!build) {
            return null;
        }

        const dialog = build(modal.uid);

        function confirm() {
            const result = dialog.submit();
            if (result === true) {
                // Payroll, transfers, credit and invites close on the
                // server's success event; the rest close here.
                if (modal.type === "payroll") {
                    actions.closeModal();
                }
                return;
            }
            if (result) {
                showError(result);
            }
        }

        requestAnimationFrame(() => {
            const first = document.querySelector(
                ".org-modal input, .org-modal select",
            );
            if (first) {
                first.focus();
            }
        });

        return h(
            "div",
            {
                className: "org-scrim",
                onClick: (event) => {
                    if (event.target === event.currentTarget) {
                        actions.closeModal();
                    }
                },
                onKeyDown: (event) => {
                    if (event.key === "Escape") {
                        actions.closeModal();
                    }
                    if (
                        event.key === "Enter" &&
                        event.target.tagName === "INPUT"
                    ) {
                        confirm();
                    }
                },
            },
            h(
                "div",
                {
                    className: "org-modal",
                    role: "dialog",
                    "aria-label": dialog.title,
                },
                h("h3", null, dialog.title),
                ...dialog.body,
                h("div", { className: "org-field-err", id: "org-modal-err" }),
                h(
                    "div",
                    { className: "org-modal-actions" },
                    h(
                        "button",
                        {
                            type: "button",
                            className: "org-btn",
                            onClick: () => actions.closeModal(),
                        },
                        "Cancel",
                    ),
                    h(
                        "button",
                        {
                            type: "button",
                            className:
                                "org-btn " +
                                (dialog.danger ? "is-danger" : "is-primary"),
                            disabled: Boolean(dialog.disabled),
                            onClick: confirm,
                        },
                        dialog.confirm,
                    ),
                ),
            ),
        );
    };

    OrgPortal.componentFns.ToastLayer = function ToastLayer() {
        const notice = store.getTreasuryNotice();
        if (!notice.text) {
            return null;
        }

        return h(
            "div",
            {
                className:
                    "org-toast" + (notice.type === "error" ? " is-error" : ""),
                role: "status",
            },
            notice.text,
        );
    };
})();
