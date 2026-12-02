#include "script_component.hpp"

PREP_RECOMPILE_START;
#include "XEH_PREP.hpp"
PREP_RECOMPILE_END;

private _category = [QUOTE(MOD_NAME), LLSTRING(displayName)];

#include "initSettings.inc.sqf"
#include "initKeybinds.inc.sqf"

// Weapon handling goes through this provider so ACE stays optional.
// forge_client_compat_ace replaces it with ACE weapon select when ACE is loaded.
// (Fuel billing needs ACE refuel events; compat_ace registers those too.)
GVAR(WeaponProvider) = createHashMapObject [[
    ["#type", "VanillaWeaponProvider"],
    ["holster", compileFinal {
        params [["_unit", objNull, [objNull]]];

        if (isNull _unit) exitWith { false };

        _unit action ["SwitchWeapon", _unit, _unit, 100];
        true
    }]
]];
