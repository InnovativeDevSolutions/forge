(function () {
    const RegistryApp = (window.RegistryApp = window.RegistryApp || {});
    const OrgPortal = window.OrgPortal;
    const { h } = RegistryApp.runtime;
    const store = RegistryApp.store;
    const ui = OrgPortal.ui;

    const REGISTRATION_FEE = 50000;
    const ORG_TYPES = [
        ["pmc", "Private Military Company"],
        ["infantry", "Infantry / Milsim"],
        ["aviation", "Aviation Wing"],
        ["support", "Logistics & Support"],
    ];

    // What the player typed, kept so a re-render (a failed registration)
    // doesn't clear the form.
    const draft = { orgName: "", type: ORG_TYPES[0][0] };

    RegistryApp.componentFns = RegistryApp.componentFns || {};

    function header() {
        return ui.header([
            h("span", { className: "org-name" }, "Organizations"),
        ]);
    }

    function login() {
        RegistryApp.bridge.requestLogin({});
    }

    function registerCard() {
        return ui.card(
            null,
            h("h2", null, "Start an organization"),
            h(
                "p",
                null,
                "Register a PMC, task force or milsim unit. You become its owner and can invite members, run a shared treasury and manage a fleet.",
            ),
            h(
                "div",
                { className: "org-price" },
                h("strong", null, ui.money(REGISTRATION_FEE)),
                h(
                    "span",
                    { className: "org-muted" },
                    "from your personal funds",
                ),
            ),
            h(
                "div",
                null,
                h(
                    "button",
                    {
                        type: "button",
                        className: "org-btn is-primary",
                        onClick: () => store.setView("create"),
                    },
                    "Register organization",
                ),
            ),
        );
    }

    function registrationForm() {
        const isCreating = store.getIsCreating();
        const createError = store.getCreateError();

        function submit() {
            const nameInput = document.getElementById("org-create-name");
            const orgName = String((nameInput && nameInput.value) || "").trim();
            const typeInput = document.getElementById("org-create-type");

            if (orgName.length < 3) {
                store.failCreate("Enter a name of at least 3 characters.");
                return;
            }

            RegistryApp.bridge.requestCreateOrg({
                orgName,
                type: String((typeInput && typeInput.value) || ""),
            });
        }

        return h(
            "div",
            { className: "org-hub is-single" },
            ui.card(
                null,
                h("h2", null, "Register an organization"),
                h(
                    "label",
                    { className: "org-field" },
                    "Organization name",
                    h("input", {
                        id: "org-create-name",
                        value: draft.orgName,
                        onInput: (event) => {
                            draft.orgName = event.target.value;
                        },
                        type: "text",
                        maxLength: 40,
                        placeholder: "e.g. Task Force 141",
                        onKeyDown: (event) => {
                            if (event.key === "Enter") {
                                submit();
                            }
                        },
                    }),
                ),
                h(
                    "label",
                    { className: "org-field" },
                    "Type",
                    h(
                        "select",
                        {
                            id: "org-create-type",
                            value: draft.type,
                            onChange: (event) => {
                                draft.type = event.target.value;
                            },
                        },
                        ...ORG_TYPES.map(([value, label]) =>
                            h("option", { value }, label),
                        ),
                    ),
                ),
                h(
                    "div",
                    { className: "org-summary" },
                    h("span", null, "Registration fee"),
                    h("strong", null, ui.money(REGISTRATION_FEE)),
                ),
                createError
                    ? h("div", { className: "org-note is-error" }, createError)
                    : null,
                h(
                    "div",
                    { className: "org-modal-actions" },
                    h(
                        "button",
                        {
                            type: "button",
                            className: "org-btn",
                            disabled: isCreating,
                            onClick: () => {
                                store.setCreateError("");
                                store.setView(
                                    OrgPortal.data.session.actorUid
                                        ? "portal"
                                        : "home",
                                );
                            },
                        },
                        "Cancel",
                    ),
                    h(
                        "button",
                        {
                            type: "button",
                            className: "org-btn is-primary",
                            disabled: isCreating,
                            onClick: submit,
                        },
                        isCreating ? "Registering..." : "Pay and register",
                    ),
                ),
            ),
        );
    }

    // Before the portal data arrives: connecting, or the login failed.
    function connectBody() {
        const loginError = store.getLoginError();

        if (!loginError) {
            return h(
                "div",
                { className: "org-hub is-single" },
                ui.card(
                    null,
                    h("h2", null, "Connecting"),
                    h("p", null, "Loading your organization..."),
                ),
            );
        }

        return h(
            "div",
            { className: "org-hub" },
            registerCard(),
            ui.card(
                null,
                h("h2", null, "Your organization"),
                h("div", { className: "org-note is-error" }, loginError),
                h(
                    "div",
                    null,
                    h(
                        "button",
                        {
                            type: "button",
                            className: "org-btn is-primary",
                            disabled: store.getIsAuthenticating(),
                            onClick: login,
                        },
                        store.getIsAuthenticating()
                            ? "Connecting..."
                            : "Try again",
                    ),
                ),
            ),
        );
    }

    // Logged in, but only to the default organization.
    function noOrgBody() {
        return h(
            "div",
            { className: "org-hub" },
            registerCard(),
            OrgPortal.componentFns.InvitationsCard(
                OrgPortal.store.getPendingInvites(),
            ),
        );
    }

    RegistryApp.componentFns.HubView = function HubView() {
        const view = store.getView();
        const body =
            view === "create"
                ? registrationForm()
                : view === "portal"
                  ? noOrgBody()
                  : connectBody();

        return h("div", { className: "org-app" }, header(), body);
    };
})();
