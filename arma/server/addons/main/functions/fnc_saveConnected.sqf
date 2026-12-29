#include "..\script_component.hpp"

/*
 * File: fnc_saveConnected.sqf
 * Author: IDSolutions
 * Date: 2026-12-28
 * Public: No
 *
 * Description:
 * Saves every connected player whose data has loaded. Anyone who left was
 * saved on disconnect.
 *
 * Arguments:
 * 0: What asked for the save, for the log <STRING>
 *
 * Return Value:
 * Number of players saved <NUMBER>
 *
 * Example:
 * ["Autosave"] call forge_server_main_fnc_saveConnected
 */

params [["_reason", "Save", [""]]];

// While a player is still loading in, their gear has been taken off and not yet
// put back. Saving now would replace their saved loadout with nothing.
private _loaded = allPlayers select { _x getVariable ["FORGE_isLoaded", true] };
private _uids = (_loaded apply { getPlayerUID _x }) select { _x isNotEqualTo "" };
if (_uids isEqualTo []) exitWith { 0 };

{ [_x] call FUNC(saveHotState); } forEach _uids;
["INFO", format ["%1: hot state written for %2 player(s).", _reason, count _uids]] call EFUNC(common,log);

count _uids
