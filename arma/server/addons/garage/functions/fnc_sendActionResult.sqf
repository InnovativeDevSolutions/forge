#include "..\script_component.hpp"

/*
 * File: fnc_sendActionResult.sqf
 * Author: IDSolutions
 * Date: 2027-01-01
 * Public: No
 *
 * Description:
 * Tells a player how storing or retrieving a vehicle went, with their new
 * list of stored vehicles when it changed.
 *
 * Arguments:
 * 0: Action, "store" or "retrieve" <STRING>
 * 1: Player UID <STRING>
 * 2: Result of the vehicle service: [success, message, garage] <ARRAY>
 *
 * Return Value:
 * None
 *
 * Example:
 * ["store", _uid, [true, "Vehicle stored in garage.", _garage]] call forge_server_garage_fnc_sendActionResult
 */

params [["_action", "", [""]], ["_uid", "", [""]], ["_result", [], [[]]]];
_result params [["_success", false, [false]], ["_message", "", [""]], "_garage"];

private _player = [_uid] call EFUNC(common,getPlayer);
if (isNull _player) exitWith {};

if !(isNil "_garage") then {
    [CRPC(garage,responseSyncGarage), [_garage], _player] call CFUNC(targetEvent);
};
[CRPC(garage,responseGarageAction), [createHashMapFromArray [
    ["action", _action],
    ["success", _success],
    ["message", _message]
]], _player] call CFUNC(targetEvent);
