#include "..\script_component.hpp"

/*
 * File: fnc_applyUITheme.sqf
 * Author: IDSolutions
 * Public: Yes
 *
 * Description:
 * Sends the current theme to a web UI page (ForgeWebUI.setTheme sets
 * data-theme on its <html>) and remembers the control, so a later change of
 * the setting reaches it too.
 *
 * Arguments:
 * 0: Browser control [CONTROL]
 *
 * Return Value:
 * Theme sent [BOOL]
 *
 * Example:
 * [_control] call forge_client_common_fnc_applyUITheme
 */

params [["_control", controlNull, [controlNull]]];

if (isNull _control) exitWith { false };

if (isNil QGVAR(themedControls)) then { GVAR(themedControls) = []; };
GVAR(themedControls) = GVAR(themedControls) select { !isNull _x };
GVAR(themedControls) pushBackUnique _control;

private _theme = call FUNC(getUITheme);
_control ctrlWebBrowserAction ["ExecJS", format [
    "window.ForgeWebUI && ForgeWebUI.setTheme && ForgeWebUI.setTheme(%1)", toJSON _theme
]];
true
