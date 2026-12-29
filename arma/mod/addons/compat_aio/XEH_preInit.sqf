/*
 * Author: IDSolutions
 * Makes AIO - Arma Inventory Overhaul treat plain items as items when their
 * config has the binocular weapon type (type = 4096). ATAK's phones, cables,
 * batteries and antennas do. AIO goes by the type alone, looks for them among
 * a container's weapons, finds nothing, and no move of them works.
 *
 * What gives them away is simulation = "ItemMineDetector", which mods use for
 * items that go in no slot. Real binoculars and night vision have their own.
 *
 * Runs on clients and the server: AIO takes an item out on the machine that
 * owns the container, which for a crate is the server.
 */

if (isNil "aio_items_fnc_getFacts") exitWith {
    diag_log text "[FORGE] (compat_aio) WARNING: aio_items_fnc_getFacts is missing. This version of AIO may not move ATAK items.";
};

// Config does not change while the game runs, so it is searched once.
private _classes = uiNamespace getVariable "forge_mod_compat_aio_classes";
if (isNil "_classes") then {
    _classes = (toString {
        getNumber (_x >> "type") == 4096
        && {getText (_x >> "simulation") == "ItemMineDetector"}
    } configClasses (configFile >> "CfgWeapons")) apply { configName _x };
    uiNamespace setVariable ["forge_mod_compat_aio_classes", _classes];
};

// AIO's facts about a class are kept by reference in its own cache, so
// changing them here is what AIO reads from now on.
private _info = missionNamespace getVariable ["aio_items_info", createHashMap];
private _fixed = 0;
{
    private _facts = [_x] call aio_items_fnc_getFacts;
    if ((_facts getOrDefault ["kind", ""]) isEqualTo "binocular") then {
        _facts set ["kind", "item"];
        // From worn gear (1) to miscellaneous (0). Medical items stay medical.
        if ((_facts getOrDefault ["category", 0]) isEqualTo 1) then { _facts set ["category", 0]; };
        _fixed = _fixed + 1;
    };
    // Worked out from the old facts, if it was asked for already.
    _info deleteAt toLowerANSI _x;
} forEach _classes;

// Facts last until the game closes, so later missions find nothing to change.
if (_fixed > 0) then {
    diag_log text format ["[FORGE] (compat_aio) INFO: %1 items with the binocular type are now plain items in AIO.", _fixed];
};
