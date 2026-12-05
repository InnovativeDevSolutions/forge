#include "..\script_component.hpp"

/*
 * File: fnc_openUI.sqf
 * Author: IDSolutions
 * Public: Yes
 *
 * Description:
 * Opens the tablet, or switches app when it is already open.
 *
 * Arguments:
 * 0: App id, "" for the home screen [STRING] (default: "")
 *
 * Return Value:
 * Opened [BOOL]
 *
 * Example:
 * ["cad"] call forge_client_tablet_fnc_openUI
 */

params [["_appId", "", [""]]];

if (isNil QGVAR(Tablet)) exitWith {
    diag_log "[FORGE:Client:Tablet] ERROR: Tablet is not initialized.";
    false
};

GVAR(Tablet) call ["open", [_appId]]
