// Small garage widgets: icon, vehicle picture and meter bar.
(function () {
    const GarageApp = (window.GarageApp = window.GarageApp || {});
    const { h } = GarageApp.runtime;
    const media = GarageApp.media;
    const parts = (GarageApp.parts = GarageApp.parts || {});

    function icon(...paths) {
        return h(
            "svg",
            {
                className: "garage-icon",
                viewBox: "0 0 24 24",
                "aria-hidden": "true",
            },
            paths.map((d) => h("path", { d })),
        );
    }

    function vehiclePicture(vehicle) {
        const source = media.getPicture(vehicle.picture);
        // Editor previews are photos; the older .paa pictures are cut-outs.
        const isPhoto = /\.jpe?g$/i.test(String(vehicle.picture || ""));

        return h(
            "span",
            {
                className: isPhoto
                    ? "garage-picture is-photo"
                    : "garage-picture",
            },
            source
                ? h("img", { key: "picture", src: source, alt: "" })
                : h(
                      "span",
                      { key: "placeholder", className: "garage-picture-none" },
                      icon(
                          "M3 16V7h11v9",
                          "M14 10h4l3 3v3",
                          "M3 16h2M9 16h6M19 16h2",
                          "M7 14.5a2 2 0 1 0 0 4a2 2 0 0 0 0-4",
                          "M17 14.5a2 2 0 1 0 0 4a2 2 0 0 0 0-4",
                      ),
                  ),
        );
    }

    function meter(label, percent, tone) {
        return h(
            "span",
            { className: `garage-meter is-${tone}` },
            h("span", { className: "garage-meter-label" }, label),
            h(
                "span",
                { className: "garage-meter-track" },
                h("span", {
                    className: "garage-meter-fill",
                    style: { width: `${percent}%` },
                }),
            ),
            h("span", { className: "garage-meter-value" }, `${percent}%`),
        );
    }

    // Condition and fuel, coloured when they need attention.
    function vehicleMeters(vehicle) {
        const health = parts.pct(vehicle.health);
        const fuel = parts.pct(vehicle.fuel);

        return h(
            "span",
            { className: "garage-meters" },
            meter("Condition", health, parts.levelTone(health, "ok")),
            meter("Fuel", fuel, parts.levelTone(fuel, "fuel")),
        );
    }

    Object.assign(parts, { icon, vehiclePicture, meter, vehicleMeters });
})();
