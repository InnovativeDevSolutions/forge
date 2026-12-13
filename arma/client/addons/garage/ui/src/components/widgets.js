// Small garage widgets: a stat tile and a meter bar.
(function () {
    const GarageApp = (window.GarageApp = window.GarageApp || {});
    const { h } = GarageApp.runtime;
    const parts = (GarageApp.parts = GarageApp.parts || {});

    function stat(label, value, tone = "") {
        return h(
            "div",
            {
                className: tone
                    ? `garage-stat-card is-${tone}`
                    : "garage-stat-card",
            },
            h("span", { className: "garage-stat-label" }, label),
            h("span", { className: "garage-stat-value" }, value),
        );
    }

    function meter(label, percent, tone) {
        return h(
            "div",
            { className: "garage-meter" },
            h(
                "div",
                { className: "garage-meter-label-row" },
                h("span", { className: "garage-meter-label" }, label),
                h("span", { className: "garage-meter-value" }, `${percent}%`),
            ),
            h(
                "div",
                { className: "garage-meter-track" },
                h("span", {
                    className: `garage-meter-fill is-${tone}`,
                    style: { width: `${percent}%` },
                }),
            ),
        );
    }

    Object.assign(parts, { stat, meter });
})();
