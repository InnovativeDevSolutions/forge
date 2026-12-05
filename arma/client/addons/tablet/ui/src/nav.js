(function () {
    function send(event, data) {
        if (typeof A3API === "undefined") {
            return false;
        }

        A3API.SendAlert(JSON.stringify({ event: event, data: data || {} }));
        return true;
    }

    const homeKey = document.getElementById("keyF1");

    // F1 is lit while the home screen is showing.
    function render(state) {
        homeKey.classList.toggle("is-active", !state.activeApp);
    }

    homeKey.addEventListener("click", () => send("tablet::home"));
    document
        .getElementById("keyPower")
        .addEventListener("click", () => send("tablet::close"));

    window.ForgeTablet = {
        receive(state) {
            render(state || {});
        },
    };

    render({});
    send("tablet::ready");
})();
