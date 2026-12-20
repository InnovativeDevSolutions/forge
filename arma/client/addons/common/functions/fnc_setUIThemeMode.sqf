#include "..\script_component.hpp"

/*
 * File: fnc_setUIThemeMode.sqf
 * Author: IDSolutions
 * Public: Yes
 *
 * Description:
 * Changes the Screen theme setting for this player ("phone", "light" or
 * "dark"). CBA saves it in the profile and refreshes the open pages.
 *
 * Arguments:
 * 0: Mode [STRING]
 *
 * Return Value:
 * Setting changed [BOOL]
 *
 * Example:
 * ["dark"] call forge_client_common_fnc_setUIThemeMode
 */

params [["_mode", "", [""]]];

if !(_mode in ["phone", "light", "dark"]) exitWith { false };

// Client source, stored: CBA writes it to the profile and saves it.
[QGVAR(uiTheme), _mode, 0, "client", true] call CBA_settings_fnc_set
