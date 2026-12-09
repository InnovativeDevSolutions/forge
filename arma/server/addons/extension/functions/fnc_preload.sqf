#include "..\script_component.hpp"

/*
 * File: fnc_preload.sqf
 * Author: IDSolutions
 * Date: 2026-12-08
 * Last Update: 2026-12-08
 * Public: No
 *
 * Description:
 *     Loads a player's saved state for one module into the extension's hot
 *     state in the background, then runs the given code. A store `init` call
 *     made from that code is answered from memory, so a slow forge-webapi no
 *     longer stalls the whole server while a player joins.
 *
 *     Calls for the same module and UID while a load is running share it.
 *     If the load fails, the code is not run and the error is logged; the
 *     store then loads the data on its next use. A load that has not
 *     answered after 60 seconds is started again by the next call.
 *
 * Parameter(s):
 *     0: Module: "actor", "bank", "garage", "vgarage", "locker", "vlocker" or "org" <STRING>
 *     1: Player UID <STRING>
 *     2: Code to run once loaded, called with [uid] <CODE>
 *
 * Returns:
 *     Load was queued (or joined a running one) <BOOL>
 *
 * Example(s):
 *     ["bank", _uid, {
 *         params ["_uid"];
 *         forge_server_bank_BankStore call ["init", [_uid]];
 *     }] call forge_server_extension_fnc_preload;
 */

#define PRELOAD_STALE_AFTER 60

params [["_module", "", [""]], ["_uid", "", [""]], ["_onLoaded", {}, [{}]]];

if (_module isEqualTo "" || { _uid isEqualTo "" }) exitWith {
    ["WARNING", format ["Preload needs a module and a UID (got '%1', '%2')", _module, _uid], nil, nil] call EFUNC(common,log);
    false
};

if (isNil QGVAR(preloads)) then { GVAR(preloads) = createHashMap; };

private _key = format ["%1:%2", _module, _uid];
private _running = GVAR(preloads) getOrDefault [_key, []];
if (_running isNotEqualTo [] && { diag_tickTime - (_running select 0) < PRELOAD_STALE_AFTER }) exitWith {
    (_running select 1) pushBack _onLoaded;
    true
};
if (_running isNotEqualTo []) then {
    ["WARNING", format ["%1 load for %2 never answered; starting it again", _module, _uid], nil, nil] call EFUNC(common,log);
};

GVAR(preloads) set [_key, [diag_tickTime, [_onLoaded]]];

["preload", [_module, _uid]] call FUNC(extCall) params ["_result", "_isSuccess"];
if (!_isSuccess || { _result isNotEqualTo "OK" }) exitWith {
    GVAR(preloads) deleteAt _key;
    ["ERROR", format ["Could not start %1 load for %2: %3", _module, _uid, _result], nil, nil] call EFUNC(common,log);
    false
};

true
