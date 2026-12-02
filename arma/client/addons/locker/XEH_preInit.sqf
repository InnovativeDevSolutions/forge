#include "script_component.hpp"

PREP_RECOMPILE_START;
#include "XEH_PREP.hpp"
PREP_RECOMPILE_END;

// Virtual arsenal calls go through this provider so ACE stays optional. This
// one uses the vanilla arsenal; forge_client_compat_ace replaces it with ACE
// arsenal calls when ACE is loaded.
#pragma hemtt ignore_variables ["_self"]
GVAR(ArsenalProvider) = createHashMapObject [[
    ["#type", "VanillaArsenalProvider"],
    ["addVirtualCargo", compileFinal {
        params [["_box", objNull, [objNull]], ["_category", "", [""]], ["_classes", [], [[]]]];

        if (isNull _box || { _classes isEqualTo [] }) exitWith { false };

        switch (_category) do {
            case "weapons": { [_box, _classes, false] call BFUNC(addVirtualWeaponCargo); };
            case "magazines": { [_box, _classes, false] call BFUNC(addVirtualMagazineCargo); };
            case "backpacks": { [_box, _classes, false] call BFUNC(addVirtualBackpackCargo); };
            default { [_box, _classes, false] call BFUNC(addVirtualItemCargo); };
        };
        true
    }],
    ["open", compileFinal {
        params [["_box", objNull, [objNull]], ["_unit", objNull, [objNull]]];

        if (isNull _box || { isNull _unit }) exitWith { false };

        ["Open", [false, _box, _unit]] call BFUNC(arsenal);
        true
    }]
]];

// private _category = [QUOTE(MOD_NAME), LLSTRING(displayName)];

// #include "initSettings.inc.sqf"
// #include "initKeybinds.inc.sqf"
