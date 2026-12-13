// Garage view helpers: labels, search matching, and which vehicles and
// selection the page shows. No DOM.
(function () {
    const GarageApp = (window.GarageApp = window.GarageApp || {});
    const { categories } = GarageApp.data;
    const { garage } = GarageApp.data;
    const { nearby } = GarageApp.data;
    const parts = (GarageApp.parts = GarageApp.parts || {});

    function q(query, values) {
        const needle = String(query || "")
            .trim()
            .toLowerCase();
        if (!needle) {
            return true;
        }

        return values.some((value) =>
            String(value || "")
                .toLowerCase()
                .includes(needle),
        );
    }

    function pct(value) {
        return Math.max(0, Math.min(100, Math.round(Number(value || 0) * 100)));
    }

    function categoryLabel(category) {
        const match = categories.find(
            (entry) => entry.id === String(category || "other").toLowerCase(),
        );
        return match ? match.label : "Other";
    }

    function distanceLabel(value) {
        return `${Math.round(Number(value || 0))} m`;
    }

    function plateLabel(value) {
        return String(value || "").trim() || "Untracked";
    }

    function statusLabel(vehicle) {
        if (!vehicle) {
            return "-";
        }

        if (vehicle.entryKind === "stored") {
            return "Stored";
        }

        return vehicle.isEmpty === false ? "Crewed" : "Ready";
    }

    function normalizeHitPointLabel(value) {
        return String(value || "")
            .replace(/^Hit/i, "")
            .replace(/([a-z])([A-Z])/g, "$1 $2")
            .replace(/_/g, " ")
            .trim();
    }

    function sameEntry(left, right) {
        if (!left || !right) {
            return false;
        }

        return (
            String(left.entryKind || "") === String(right.entryKind || "") &&
            String(left.plate || "") === String(right.plate || "") &&
            String(left.netId || "") === String(right.netId || "")
        );
    }

    function selectedEntry(state) {
        if (state.selectedKind === "stored") {
            return (
                (garage.vehicles || []).find(
                    (vehicle) =>
                        String(vehicle.plate || "") === state.selectedId,
                ) || null
            );
        }

        if (state.selectedKind === "nearby") {
            return (
                (nearby.vehicles || []).find(
                    (vehicle) =>
                        String(vehicle.netId || "") === state.selectedId,
                ) || null
            );
        }

        return null;
    }

    function visibleVehicles(vehicles, state) {
        return (vehicles || []).filter((vehicle) => {
            if (
                state.categoryFilter !== "all" &&
                String(vehicle.category || "").toLowerCase() !==
                    state.categoryFilter
            ) {
                return false;
            }

            return q(state.searchQuery, [
                vehicle.displayName,
                vehicle.classname,
                vehicle.plate,
                vehicle.netId,
                vehicle.category,
            ]);
        });
    }

    Object.assign(parts, {
        q,
        pct,
        categoryLabel,
        distanceLabel,
        plateLabel,
        statusLabel,
        normalizeHitPointLabel,
        sameEntry,
        selectedEntry,
        visibleVehicles,
    });
})();
