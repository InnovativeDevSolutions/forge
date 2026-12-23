#include "..\script_component.hpp"

/*
 * Author: IDSolutions
 * Unified task initializer used by both Eden modules and missionManager-generated
 * tasks. Registers entities, creates the BIS task, registers the catalog entry,
 * and dispatches to the task handler.
 *
 * Arguments:
 * 0: Task type <STRING> ("attack"|"defuse"|"destroy"|"delivery"|"hostage"|"hvt"|"defend")
 * 1: Task ID <STRING>
 * 2: Task position <ARRAY>
 * 3: Task title <STRING>
 * 4: Task description <STRING>
 * 5: Task entities <HASHMAP>
 *    Keys: "targets"   <ARRAY> -- attack, destroy
 *          "hostages"  <ARRAY> -- hostage
 *          "shooters"  <ARRAY> -- hostage
 *          "hvts"      <ARRAY> -- hvt
 *          "ieds"      <ARRAY> -- defuse
 *          "protected" <ARRAY> -- defuse
 *          "cargo"     <ARRAY> -- delivery
 * 6: Task parameters <HASHMAP>
 *    Common keys:
 *      "limitFail"     <NUMBER> (default: -1)
 *      "limitSuccess"  <NUMBER> (default: -1)
 *      "prerequisiteTaskIds" <ARRAY|STRING> (default: []) -- task IDs that must succeed before this task is available
 *      "funds"         <NUMBER> (default: 0)
 *      "ratingFail"    <NUMBER> (default: 0)
 *      "ratingSuccess" <NUMBER> (default: 0)
 *      "endSuccess"    <BOOL>   (default: false)
 *      "endFail"       <BOOL>   (default: false)
 *      "timeLimit"     <NUMBER> (default: 0, 0 = no limit)
 *      "issuer"        <STRING> (default: CfgMissions contractIssuer) -- faction offering
 *                      the contract: "WEST"|"EAST"|"GUER"|"CIV" or a CfgForgeFactions class
 *      "target"        <STRING> (default: the enemy faction or its side) -- faction the
 *                      contract is against, named the same way
 *    Reward keys:
 *      "equipment" <ARRAY>, "supplies" <ARRAY>, "weapons" <ARRAY>,
 *      "vehicles"  <ARRAY>, "special"  <ARRAY>
 *    Type-specific keys:
 *      defuse:   "iedTimer"       <NUMBER> -- required IED countdown in seconds (> 0)
 *      delivery: "deliveryZone"   <STRING> -- marker name
 *      hostage:  "extractionZone" <STRING> -- marker name
 *                "cbrn"           <BOOL>   (default: false)
 *                "execution"      <BOOL>   (default: false)
 *                "cbrnZone"       <STRING> (default: "")
 *      hvt:      "extractionZone" <STRING> -- marker name (capture mode only)
 *                "captureHvt"     <BOOL>   (default: true)
 *      defend:   "defenseZone"    <STRING> -- marker name
 *                "defendTime"     <NUMBER> (default: 600)
 *                "waveCount"      <NUMBER> (default: 3)
 *                "waveCooldown"   <NUMBER> (default: 300)
 *                "minBlufor"      <NUMBER> (default: 1)
 *                "enemyTemplates" <ARRAY>  (default: [])
 * 7: Minimum org reputation required <NUMBER> (default: 0) -- stored on the
 *    contract as "requiredReputation"; CAD will not assign, accept or claim it
 *    for an org below it
 * 8: Requester UID <STRING> (default: "")
 * 9: Source tag <STRING> (default: "eden") -- "eden"|"mission_manager"|"script"
 *
 * Return Value:
 * Success <BOOL>
 *
 * Examples:
 * // From a unit init field -- register entity first, then start task from trigger/init.sqf:
 * [this, "compound_attack_01"] call forge_server_task_fnc_makeTarget;
 *
 * // From a trigger or init.sqf (all-in-one):
 * [
 *     "attack", "compound_attack_01", getPosATL leader1,
 *     "Attack: East Compound", "Eliminate all hostile forces.",
 *     createHashMapFromArray [["targets", [unit1, unit2, unit3]]],
 *     createHashMapFromArray [
 *         ["limitFail", 0], ["limitSuccess", 3],
 *         ["funds", 50000], ["ratingFail", -10], ["ratingSuccess", 20],
 *         ["timeLimit", 900]
 *     ]
 * ] call forge_server_task_fnc_startTask;
 *
 * Public: Yes
 */

params [
    ["_taskType", "", [""]],
    ["_taskID", "", [""]],
    ["_position", [0, 0, 0], [[]]],
    ["_title", "", [""]],
    ["_description", "", [""]],
    ["_entities", createHashMap, [createHashMap]],
    ["_taskParams", createHashMap, [createHashMap]],
    ["_minRating", 0, [0]],
    ["_requesterUid", "", [""]],
    ["_source", "eden", [""]]
];

if (_taskType isEqualTo "" || { _taskID isEqualTo "" }) exitWith {
    ["ERROR", "startTask: missing task type or task ID."] call EFUNC(common,log);
    false
};

// --- 1. Register task entities ---

private _iedTimer = _taskParams getOrDefault ["iedTimer", 0];

{
    private _role = _x;
    private _objects = _entities getOrDefault [_role, []];
    {
        if !(_x isEqualType objNull) then {
            ["WARNING", format ["startTask: skipping non-object entity for role '%1' in task '%2': %3", _role, _taskID, _x]] call EFUNC(common,log);
            continue;
        };
        if (isNull _x) then { continue; };
        switch (_role) do {
            case "targets": { [_x, _taskID] call FUNC(makeTarget); };
            case "hostages": { [_x, _taskID] call FUNC(makeHostage); };
            case "shooters": { [_x, _taskID] call FUNC(makeShooter); };
            case "hvts": { [_x, _taskID] call FUNC(makeHVT); };
            case "ieds": { [_x, _taskID, _iedTimer] call FUNC(makeIED); };
            case "protected": { [_x, _taskID] call FUNC(makeObject); };
            case "cargo": { [_x, _taskID] call FUNC(makeCargo); };
        };
    } forEach _objects;
} forEach ["targets", "hostages", "shooters", "hvts", "ieds", "protected", "cargo"];

private _prerequisiteTaskIds = _taskParams getOrDefault [
    "prerequisiteTaskIds",
    _taskParams getOrDefault [
        "prerequisiteTaskIDs",
        _taskParams getOrDefault ["requiresTaskIds", []]
    ]
];
private _displayType = _taskParams getOrDefault ["displayType", _taskType];

// Who offered the contract and who it is against, for faction standing.
private _issuer = _taskParams getOrDefault ["issuer", ""];
if (_issuer isEqualTo "") then {
    private _missionConfig = missionConfigFile >> "CfgMissions";
    if !(isText (_missionConfig >> "contractIssuer")) then { _missionConfig = configFile >> "CfgMissions"; };
    _issuer = [getText (_missionConfig >> "contractIssuer"), "WEST"] select !(isText (_missionConfig >> "contractIssuer"));
};
private _issuerId = [_issuer] call EFUNC(org,resolveFaction);
if (_issuerId isEqualTo "") then {
    ["WARNING", format ["startTask: unknown issuer '%1' for task '%2'; it has no effect on standing.", _issuer, _taskID]] call EFUNC(common,log);
    _issuerId = toUpperANSI _issuer;
};
(call EFUNC(org,getFactions)) params ["", "_factions"];
private _issuerLabel = (_factions getOrDefault [_issuerId, createHashMap]) getOrDefault ["title", _issuer];

private _target = [_taskParams getOrDefault ["target", ""]] call EFUNC(org,resolveFaction);
if (_target isEqualTo "") then { _target = call FUNC(getEnemyFaction); };

// --- 2. Register catalog entry ---

GVAR(TaskStore) call ["registerTaskCatalogEntry", [_taskID, createHashMapFromArray [
    ["taskID", _taskID],
    ["taskId", _taskID],
    ["type", _displayType],
    ["taskType", _taskType],
    ["title", _title],
    ["description", _description],
    ["position", _position],
    ["accepted", false],
    ["requesterUid", _requesterUid],
    ["orgID", "default"],
    ["source", _source],
    ["prerequisiteTaskIds", _prerequisiteTaskIds],
    ["requiredReputation", 0 max _minRating],
    ["issuer", _issuerId],
    ["issuerLabel", _issuerLabel],
    ["ignoresStanding", (_taskParams getOrDefault ["ignoresStanding", false]) isEqualTo true],
    ["target", _target]
]]];

// --- 3. Assemble type-specific handler args ---

private _limitFail = _taskParams getOrDefault ["limitFail", -1];
private _limitSuccess = _taskParams getOrDefault ["limitSuccess", -1];
private _funds = _taskParams getOrDefault ["funds", 0];
private _ratingFail = _taskParams getOrDefault ["ratingFail", 0];
private _ratingSuccess = _taskParams getOrDefault ["ratingSuccess", 0];
private _endSuccess = _taskParams getOrDefault ["endSuccess", false];
private _endFail = _taskParams getOrDefault ["endFail", false];
private _timeLimit = _taskParams getOrDefault ["timeLimit", 0];
private _equipRewards = _taskParams getOrDefault ["equipment", []];
private _supplyRewards = _taskParams getOrDefault ["supplies", []];
private _weaponRewards = _taskParams getOrDefault ["weapons", []];
private _vehicleRewards = _taskParams getOrDefault ["vehicles", []];
private _specialRewards = _taskParams getOrDefault ["special", []];

private _rewardTail = [_equipRewards, _supplyRewards, _weaponRewards, _vehicleRewards, _specialRewards];

private _handlerArgs = switch (_taskType) do {
    case "attack";
    case "destroy": {
        private _args = [_taskID, _limitFail, _limitSuccess, _funds, _ratingFail, _ratingSuccess, _endSuccess, _endFail, _timeLimit];
        _args + _rewardTail
    };
    case "defuse": {
        [_taskID, _limitFail, _limitSuccess, _funds, _ratingFail, _ratingSuccess, _endSuccess, _endFail] + _rewardTail
    };
    case "delivery": {
        private _deliveryZone = _taskParams getOrDefault ["deliveryZone", ""];
        private _args = [_taskID, _limitFail, _limitSuccess, _deliveryZone, _funds, _ratingFail, _ratingSuccess, _endSuccess, _endFail, _timeLimit];
        _args + _rewardTail
    };
    case "hostage": {
        private _extZone = _taskParams getOrDefault ["extractionZone", ""];
        private _cbrn = _taskParams getOrDefault ["cbrn", false];
        private _execution = _taskParams getOrDefault ["execution", false];
        private _cbrnZone = _taskParams getOrDefault ["cbrnZone", ""];
        private _args = [_taskID, _limitFail, _limitSuccess, _extZone, _funds, _ratingFail, _ratingSuccess, [_cbrn, _execution], _endSuccess, _endFail, _timeLimit];
        _args pushBack _cbrnZone;
        _args + _rewardTail
    };
    case "hvt": {
        private _extZone = _taskParams getOrDefault ["extractionZone", ""];
        private _captureHvt = _taskParams getOrDefault ["captureHvt", true];
        private _args = [_taskID, _limitFail, _limitSuccess, _extZone, _funds, _ratingFail, _ratingSuccess, [_captureHvt, !_captureHvt], _endSuccess, _endFail, _timeLimit];
        _args + _rewardTail
    };
    case "defend": {
        private _defenseZone = _taskParams getOrDefault ["defenseZone", ""];
        private _defendTime = _taskParams getOrDefault ["defendTime", 600];
        private _waveCount = _taskParams getOrDefault ["waveCount", 3];
        private _waveCooldown = _taskParams getOrDefault ["waveCooldown", 300];
        private _minBlufor = _taskParams getOrDefault ["minBlufor", 1];
        private _enemyTemplates = _taskParams getOrDefault ["enemyTemplates", []];
        [_taskID, _defenseZone, _defendTime, _funds, _ratingFail, _ratingSuccess, _endSuccess, _endFail, _waveCount, _waveCooldown, _minBlufor, _enemyTemplates] + _rewardTail
    };
    default {
        ["ERROR", format ["startTask: unknown task type '%1'.", _taskType]] call EFUNC(common,log);
        []
    };
};

if (_handlerArgs isEqualTo []) exitWith { false };

// --- 4. Dispatch handler ---

[_taskType, _handlerArgs, _minRating, _requesterUid] spawn FUNC(handler);

true
