#include "..\script_component.hpp"

/*
 * File: fnc_onPreload.sqf
 * Author: IDSolutions
 * Date: 2026-12-08
 * Last Update: 2026-12-13
 * Public: No
 *
 * Description:
 *     Receives the extension's callback when a background load started by
 *     forge_server_extension_fnc_preload finishes, and runs the code that
 *     was waiting for it. Called from the ExtensionCallback handler in
 *     forge_server_main with the parsed JSON array as arguments.
 *
 *     The waiting code runs in a spawned script, in the order it was queued,
 *     so a store init can make its forge-webapi calls (a new player's create,
 *     for example) without holding the game thread.
 *
 * Parameter(s):
 *     0: Module <STRING>
 *     1: Player UID <STRING>
 *     2: Load succeeded <BOOL>
 *     3: Error message when it failed <STRING>
 *
 * Returns:
 *     Nothing
 *
 * Example(s):
 *     ["bank", "76561198000000000", true, ""] call forge_server_extension_fnc_onPreload;
 */

params [["_module", "", [""]], ["_uid", "", [""]], ["_isSuccess", false, [false]], ["_error", "", [""]]];

if (isNil QGVAR(preloads)) exitWith {};

private _entry = GVAR(preloads) deleteAt (format ["%1:%2", _module, _uid]);
if (isNil "_entry") exitWith {};

if (!_isSuccess) exitWith {
    ["ERROR", format ["Loading %1 for %2 failed: %3. It will be loaded on its next use.", _module, _uid, _error], nil, nil] call EFUNC(common,log);
};

[_uid, _entry select 1] spawn {
    params ["_uid", "_callbacks"];
    {
        [_uid] call _x;
    } forEach _callbacks;
};
