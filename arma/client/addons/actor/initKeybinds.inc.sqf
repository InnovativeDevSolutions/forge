#include "\forge\forge_client\addons\main\data\hpp\defineDIKCodes.hpp"

/*
 * The menu opens on key RELEASE, not key press.
 *
 * CBA tracks held keys through display 46. Opening a dialog on key-down makes the
 * dialog swallow the matching key-up, so CBA thinks the key is still held and
 * ignores the next press as auto-repeat (the "press TAB twice" bug).
 * Arming on down and opening on up lets display 46 see both events first.
 */
[
    _category, QGVAR(ForgeIMenu),
    [LSTRING(iMenu), LSTRING(iMenuTooltip)], {
        GVAR(menuKeyArmed) = isNull (uiNamespace getVariable ["RscActorMenu", displayNull]);
        false
    }, {
        if !(missionNamespace getVariable [QGVAR(menuKeyArmed), false]) exitWith { false };
        GVAR(menuKeyArmed) = false;
        call FUNC(openUI);
        false
    }, [DIK_TAB, false, false, false] // Default keybind
] call CBA_fnc_addKeybind;
