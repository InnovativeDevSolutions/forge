#include "..\script_component.hpp"

/*
 * File: fnc_onAsync.sqf
 * Author: IDSolutions
 * Date: 2026-12-13
 * Last Update: 2026-12-13
 * Public: No
 *
 * Description:
 *     Receives the result of a command started with
 *     forge_server_extension_fnc_extCall in async mode and hands it to the
 *     script waiting for it. Called from the ExtensionCallback handler in
 *     forge_server_main with the parsed JSON array as arguments.
 *
 *     A result nobody waits for any more (the wait timed out) is dropped,
 *     and a large one's stored chunks are cleared.
 *
 * Parameter(s):
 *     0: Ticket <STRING>
 *     1: Result, as transport:invoke would return it <STRING>
 *
 * Returns:
 *     Nothing
 *
 * Example(s):
 *     ["async_1", "[]"] call forge_server_extension_fnc_onAsync;
 */

params [["_ticket", "", [""]], ["_result", "", [""]]];

if (isNil QGVAR(asyncPending)) exitWith {};

private _started = GVAR(asyncPending) deleteAt _ticket;
if (isNil "_started") exitWith {
    private _chunkPrefix = "FORGE_TRANSPORT_CHUNK:";
    if ((_result find _chunkPrefix) != 0) exitWith {};

    private _envelope = fromJSON (_result select [count _chunkPrefix]);
    if !(_envelope isEqualType createHashMap) exitWith {};
    "forge_server" callExtension ["transport:response:clear", [_envelope getOrDefault ["transferId", ""]]];
};

GVAR(asyncResults) set [_ticket, _result];
