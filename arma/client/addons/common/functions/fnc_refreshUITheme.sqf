#include "..\script_component.hpp"

/*
 * File: fnc_refreshUITheme.sqf
 * Author: IDSolutions
 * Public: Yes
 *
 * Description:
 * Sends the current theme to every open web UI page that has had one, for
 * example after the Screen theme setting changed.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Pages updated [NUMBER]
 *
 * Example:
 * call forge_client_common_fnc_refreshUITheme
 */

if (isNil QGVAR(themedControls)) exitWith { 0 };

private _controls = GVAR(themedControls) select { !isNull _x };
{ [_x] call FUNC(applyUITheme); } forEach _controls;

if !(isNil QEGVAR(tablet,Tablet)) then {
    EGVAR(tablet,Tablet) call ["pushState", []];
};

count _controls
