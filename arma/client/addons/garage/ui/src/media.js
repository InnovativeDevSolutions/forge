// Vehicle pictures: asks the game for each one once, then redraws.
(function () {
    const GarageApp = (window.GarageApp = window.GarageApp || {});
    const [getVersion, setVersion] = GarageApp.runtime.createSignal(0);
    const TEXTURE_SIZE = 512;
    const sources = Object.create(null);

    function normalizePath(path) {
        const trimmed = String(path || "")
            .trim()
            .replace(/^[\\/]+/, "");
        if (!trimmed || /\.[A-Za-z0-9]+$/.test(trimmed)) {
            return trimmed;
        }

        return `${trimmed}.paa`;
    }

    function request(path) {
        sources[path] = "";
        if (
            typeof A3API === "undefined" ||
            typeof A3API.RequestTexture !== "function"
        ) {
            return;
        }

        Promise.resolve(A3API.RequestTexture(path, TEXTURE_SIZE))
            .then((result) => {
                const source = String(result || "").trim();
                if (/^(data:image\/|blob:|https?:)/i.test(source)) {
                    sources[path] = source;
                    setVersion((version) => version + 1);
                }
            })
            .catch((error) => {
                console.warn(
                    "[Garage UI] Failed to load picture.",
                    path,
                    error,
                );
            });
    }

    // The picture's source, or "" until it has loaded.
    function getPicture(rawPath) {
        getVersion();
        const path = normalizePath(rawPath);
        if (!path) {
            return "";
        }

        if (sources[path] === undefined) {
            request(path);
        }

        return sources[path];
    }

    GarageApp.media = { getPicture };
})();
