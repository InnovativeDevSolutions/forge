#include "..\script_component.hpp"

/*
 * Author: IDSolutions
 * Initializes the delivery task module.
 * Reads parameters from the logic object, collects cargo from the synced
 * FORGE_Module_Cargo grouping module, and delegates to fnc_startTask.
 *
 * Eden layout:
 *   [FORGE_Module_Delivery] --sync--> [FORGE_Module_Cargo] --sync--> cargo_obj1, cargo_obj2
 *
 * Arguments:
 * 0: Logic <OBJECT>
 * 1: Units <ARRAY>
 * 2: Activated <BOOL>
 *
 * Return Value:
 * None
 *
 * Public: No
 */

params [["_logic", objNull, [objNull]], ["_units", [], [[]]], ["_activated", true, [true]]];

if !(_activated) exitWith {};

private _taskID = _logic getVariable ["TaskID", ""];
if (_taskID isEqualTo "") exitWith {
    ["ERROR", "Delivery module: no task ID configured."] call EFUNC(common,log);
};

private _syncedModules = synchronizedObjects _logic;
private _cargoModule = (_syncedModules select { typeOf _x isEqualTo "FORGE_Module_Cargo" }) param [0, objNull];
private _cargoEntities = if (!isNull _cargoModule) then { synchronizedObjects _cargoModule } else { [] };

["INFO", format [
    "Delivery Module Parameters: TaskID: %1, DeliveryZone: %2, Cargo count: %3",
    _taskID,
    _logic getVariable ["DeliveryZone", ""],
    count _cargoEntities
]] call EFUNC(common,log);

private _taskPos = if (_cargoEntities isNotEqualTo []) then {
    getPosATL (_cargoEntities select 0)
} else {
    getPosATL _logic
};

private _equipmentRewards = [_logic getVariable ["EquipmentRewards", "[]"], _taskID, "equipment"] call FUNC(parseRewards);
private _supplyRewards = [_logic getVariable ["SupplyRewards", "[]"], _taskID, "supplies"] call FUNC(parseRewards);
private _weaponRewards = [_logic getVariable ["WeaponRewards", "[]"], _taskID, "weapons"] call FUNC(parseRewards);
private _vehicleRewards = [_logic getVariable ["VehicleRewards", "[]"], _taskID, "vehicles"] call FUNC(parseRewards);
private _specialRewards = [_logic getVariable ["SpecialRewards", "[]"], _taskID, "special"] call FUNC(parseRewards);
private _taskChainParams = [_logic] call FUNC(parseTaskChainAttributes);
private _taskTitle = _logic getVariable ["TaskTitle", ""];
if (_taskTitle isEqualTo "") then { _taskTitle = format ["Delivery: %1", _taskID]; };
private _taskDescription = _logic getVariable ["TaskDescription", ""];
if (_taskDescription isEqualTo "") then { _taskDescription = "Transport all cargo to the designated delivery zone."; };
private _taskIcon = _logic getVariable ["TaskIcon", "truck"];
private _display = [
    _taskID,
    _taskTitle,
    _taskDescription
] call FUNC(resolveTaskDisplay);

[
    "delivery",
    _taskID,
    _taskPos,
    _display select 0,
    _display select 1,
    createHashMapFromArray [
        ["cargo", _cargoEntities]
    ],
    createHashMapFromArray ([
        ["limitFail", _logic getVariable ["LimitFail", -1]],
        ["limitSuccess", _logic getVariable ["LimitSuccess", -1]],
        ["funds", _logic getVariable ["CompanyFunds", 0]],
        ["ratingFail", _logic getVariable ["RatingFail", 0]],
        ["ratingSuccess", _logic getVariable ["RatingSuccess", 0]],
        ["issuer", [_logic] call FUNC(getModuleIssuer)],
        ["endSuccess", _logic getVariable ["EndSuccess", false]],
        ["endFail", _logic getVariable ["EndFail", false]],
        ["timeLimit", _logic getVariable ["TimeLimit", 0]],
        ["deliveryZone", _logic getVariable ["DeliveryZone", ""]],
        ["displayType", _taskIcon],
        ["equipment", _equipmentRewards],
        ["supplies", _supplyRewards],
        ["weapons", _weaponRewards],
        ["vehicles", _vehicleRewards],
        ["special", _specialRewards]
    ] + _taskChainParams),
    _logic getVariable ["RequiredReputation", 0]
] call FUNC(startTask);

deleteVehicle _logic;
