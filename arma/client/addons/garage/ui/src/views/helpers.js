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

    function vehicleName(vehicle) {
        return vehicle.displayName || vehicle.classname || "Vehicle";
    }

    function entryId(vehicle) {
        return String(
            (vehicle.entryKind === "stored" ? vehicle.plate : vehicle.netId) ||
                "",
        );
    }

    // Low levels stand out; anything else keeps its own colour.
    function levelTone(percent, normalTone) {
        if (percent < 25) {
            return "danger";
        }

        return percent < 60 ? "warn" : normalTone;
    }

    const PART_SIDES = {
        L: "Left",
        R: "Right",
        LF: "Left front",
        RF: "Right front",
        LM: "Left middle",
        RM: "Right middle",
        LB: "Left back",
        RB: "Right back",
    };

    // Readable name for a hit point: "HitLFWheel" becomes "Left front wheel".
    function partLabel(value) {
        const words = String(value || "")
            .replace(/^#/, "")
            .replace(/^Hit/i, "")
            .replace(/([a-z0-9])([A-Z])/g, "$1 $2")
            .replace(/([A-Z])([A-Z][a-z])/g, "$1 $2")
            .replace(/_/g, " ")
            .trim()
            .split(/\s+/);
        const side = PART_SIDES[words[0]];
        const label = (side ? [side, ...words.slice(1)] : words)
            .join(" ")
            .toLowerCase();

        return label
            ? label.charAt(0).toUpperCase() + label.slice(1)
            : "Other part";
    }

    // Damaged parts, worst first.
    function damagedParts(hitPoints) {
        return (Array.isArray(hitPoints) ? hitPoints : [])
            .map((row) => ({
                label: partLabel(row.name || row.selection),
                percent: pct(row.value),
            }))
            .filter((row) => row.percent > 0)
            .sort((left, right) => right.percent - left.percent);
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
        vehicleName,
        entryId,
        levelTone,
        damagedParts,
        sameEntry,
        selectedEntry,
        visibleVehicles,
    });
})();
