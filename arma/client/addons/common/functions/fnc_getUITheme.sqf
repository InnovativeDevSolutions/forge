#include "..\script_component.hpp"

/*
 * File: fnc_getUITheme.sqf
 * Author: IDSolutions
 * Public: Yes
 *
 * Description:
 * The theme the Forge web screens should use now: the Screen theme setting,
 * or the phone's theme when the setting is "Follow phone".
 *
 * Arguments:
 * None
 *
 * Return Value:
 * "light" or "dark" [STRING]
 *
 * Example:
 * call forge_client_common_fnc_getUITheme
 */

private _mode = missionNamespace getVariable [QGVAR(uiTheme), "phone"];
if (_mode in ["light", "dark"]) exitWith { _mode };

// The phone keeps its own choice in the profile (dark by default).
["light", "dark"] select (profileNamespace getVariable ["FORGE_Phone_isDark", true])
