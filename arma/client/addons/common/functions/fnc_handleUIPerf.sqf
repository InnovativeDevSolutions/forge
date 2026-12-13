#include "..\script_component.hpp"

/*
 * File: fnc_handleUIPerf.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * TEMPORARY. Writes render timing sent by a page (ForgeWebUI.perf, see
 * common\ui\src\perf.js) to the RPT. Every browser control's JSDialog
 * handler calls this first; it returns true when the message was a timing
 * report, so the addon's own handler skips it. Remove with perf.js.
 *
 * Arguments:
 * 0: JSDialog message <STRING>
 *
 * Return Value:
 * True if the message was a timing report <BOOL>
 *
 * Example:
 * if ([_message] call forge_client_common_fnc_handleUIPerf) exitWith {};
 */

params [["_message", "", [""]]];

if ((_message find """event"":""ui::perf""") < 0) exitWith { false };

private _alert = fromJSON _message;
private _data = _alert getOrDefault ["data", createHashMap];

{
    diag_log format [
        "[FORGE:UI:Perf] %1 %2 %3",
        _data getOrDefault ["page", "?"],
        _data getOrDefault ["kind", "?"],
        toJSON _x
    ];
} forEach (_data getOrDefault ["sections", []]);

true
