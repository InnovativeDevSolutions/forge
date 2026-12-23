#include "..\script_component.hpp"

/*
 * File: fnc_getFactions.sqf
 * Author: IDSolutions
 * Public: Yes
 *
 * Description:
 * The factions organizations have standing with: WEST, EAST, GUER and CIV,
 * then the classes in CfgForgeFactions (the mission's, then addons'). Read
 * from config once, on the first call.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * [ids in order, id -> faction, name -> id] [ARRAY]
 * A faction has id, title, side, members, rivals, contracts and custom.
 * Ids, members and contracts are upper case.
 *
 * Example:
 * (call forge_server_org_fnc_getFactions) params ["_order", "_factions", "_names"];
 */

if !(isNil QGVAR(Factions)) exitWith { GVAR(Factions) };

private _order = [];
private _factions = createHashMap;
private _names = createHashMapFromArray [
    ["BLUFOR", "WEST"],
    ["OPFOR", "EAST"],
    ["INDEP", "GUER"],
    ["INDEPENDENT", "GUER"],
    ["RESISTANCE", "GUER"],
    ["CIVILIAN", "CIV"],
    ["CIVILIANS", "CIV"]
];

{
    _x params ["_id", "_title"];
    _order pushBack _id;
    _names set [_id, _id];
    _factions set [_id, createHashMapFromArray [
        ["id", _id],
        ["title", _title],
        ["side", _id],
        ["members", []],
        ["rivals", []],
        ["contracts", []],
        ["custom", false]
    ]];
} forEach [["WEST", "BLUFOR"], ["EAST", "OPFOR"], ["GUER", "Independent"], ["CIV", "Civilians"]];

private _sides = +_order;
private _seen = [];

{
    {
        private _className = configName _x;
        private _id = toUpperANSI _className;
        _id = _names getOrDefault [_id, _id];
        // The mission's classes are read first and win.
        if (_id in _seen) then { continue; };

        private _custom = !(_id in _sides);
        private _side = _id;
        if (_custom) then {
            _side = toUpperANSI getText (_x >> "side");
            _side = _names getOrDefault [_side, _side];
        };
        if !(_side in _sides) then {
            ["ERROR", format ["CfgForgeFactions >> %1 is ignored: side must be WEST, EAST, GUER or CIV.", _className]] call EFUNC(common,log);
            continue;
        };

        _seen pushBack _id;
        if (_custom) then {
            _order pushBack _id;
            _names set [_id, _id];
        };

        private _title = getText (_x >> "title");
        if (_title isEqualTo "") then {
            _title = [(_factions getOrDefault [_id, createHashMap]) getOrDefault ["title", _className], _className] select _custom;
        };

        _factions set [_id, createHashMapFromArray [
            ["id", _id],
            ["title", _title],
            ["side", _side],
            ["members", getArray (_x >> "members") apply { toUpperANSI _x }],
            ["rivals", getArray (_x >> "rivals")],
            ["contracts", getArray (_x >> "contracts") apply { toUpperANSI _x }],
            ["custom", _custom]
        ]];
    } forEach ("true" configClasses (_x >> "CfgForgeFactions"));
} forEach [missionConfigFile, configFile];

// Rivals can name a faction defined later, so they are resolved last.
{
    private _faction = _factions get _x;
    private _id = _x;
    private _rivals = [];
    {
        private _rival = _names getOrDefault [toUpperANSI _x, ""];
        if (_rival isEqualTo "") then {
            ["WARNING", format ["CfgForgeFactions >> %1: unknown rival '%2'.", _id, _x]] call EFUNC(common,log);
            continue;
        };
        if (_rival isNotEqualTo _id) then { _rivals pushBackUnique _rival; };
    } forEach (_faction get "rivals");
    _faction set ["rivals", _rivals];
} forEach _order;

GVAR(Factions) = [_order, _factions, _names];
GVAR(Factions)
