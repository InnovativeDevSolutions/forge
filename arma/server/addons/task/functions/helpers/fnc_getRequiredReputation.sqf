#include "..\script_component.hpp"

/*
 * Author: IDSolutions
 * Works out the org reputation a generated contract asks for. The mission
 * type's requiredReputation[] range is spread over its money range, so the
 * better-paid rolls of a type need more reputation.
 *
 * Returns 0 when CfgMissions >> reputationGating is 0 or the type has no
 * requiredReputation[] range.
 *
 * Arguments:
 * 0: Mission type config <CONFIG>
 * 1: Rolled funds reward <NUMBER>
 * 2: Money [min, max] range the funds were rolled from <ARRAY>
 *
 * Return Value:
 * Required reputation <NUMBER>
 *
 * Example:
 * [_attackConfig, _fundsReward, _rewardRange] call forge_server_task_fnc_getRequiredReputation
 *
 * Public: No
 */

params [
    ["_config", configNull, [configNull]],
    ["_funds", 0, [0]],
    ["_moneyRange", [0, 0], [[]]]
];

// The type config is <root> >> MissionTypes >> <Type>; gating is a root setting.
private _parents = configHierarchy _config;
private _root = _parents param [(count _parents) - 3, configNull, [configNull]];
private _gating = _root >> "reputationGating";
if !(isNumber _gating) then { _gating = configFile >> "CfgMissions" >> "reputationGating"; };
if (isNumber _gating && { (getNumber _gating) isEqualTo 0 }) exitWith { 0 };

private _range = getArray ([_config, "requiredReputation"] call FUNC(getMissionTypeEntry));
if (_range isEqualTo []) exitWith { 0 };

private _repMin = _range param [0, 0, [0]];
private _repMax = _range param [1, _repMin, [0]];
if (_repMax < _repMin) then {
    private _swap = _repMin;
    _repMin = _repMax;
    _repMax = _swap;
};

_moneyRange params [["_moneyMin", 0, [0]], ["_moneyMax", 0, [0]]];
private _fraction = if (_moneyMax > _moneyMin) then {
    0 max ((_funds - _moneyMin) / (_moneyMax - _moneyMin)) min 1
} else {
    0
};

// Round to the nearest 5 so the CAD shows tidy numbers.
0 max (5 * round ((_repMin + (_repMax - _repMin) * _fraction) / 5))
