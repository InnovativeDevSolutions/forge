#include "..\script_component.hpp"

/*
 * File: fnc_initActionService.sqf
 * Author: IDSolutions
 * Date: 2026-03-27
 * Last Update: 2026-04-18
 * Public: No
 *
 * Description:
 * Initializes the garage action service: asks the server to retrieve, store,
 * refuel, rearm and repair vehicles, and shows how it went.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Garage action service object [HASHMAP OBJECT]
 *
 * Example:
 * call forge_client_garage_fnc_initActionService;
 */

#pragma hemtt ignore_variables ["_self"]
GVAR(GarageActionServiceBaseClass) = compileFinal createHashMapFromArray [
    ["#type", "GarageActionServiceBaseClass"],
    ["sendServiceResult", compileFinal {
        params [["_action", "", [""]], ["_success", false, [false]], ["_message", "", [""]]];

        private _event = ["garage::service::failure", "garage::service::success"] select _success;
        GVAR(GarageUIBridge) call ["sendEvent", [_event, createHashMapFromArray [["action", _action], ["message", _message]]]];
    }],
    ["refreshAfterService", compileFinal {
        [] spawn {
            sleep 0.75;
            if !(isNil QGVAR(GarageUIBridge)) then {
                GVAR(GarageUIBridge) call ["refreshGarage", []];
            };
        };
    }],
    ["resolveServiceVehicle", compileFinal {
        params [["_data", createHashMap, [createHashMap]], ["_action", "service", [""]]];

        private _netId = _data getOrDefault ["netId", ""];
        if (_netId isEqualTo "") exitWith {
            _self call ["sendServiceResult", [_action, false, "Select a nearby vehicle first."]];
            objNull
        };

        private _vehicle = objectFromNetId _netId;
        if (isNull _vehicle) exitWith {
            _self call ["sendServiceResult", [_action, false, "The selected vehicle is no longer available."]];
            objNull
        };

        if !(_vehicle isKindOf "Car" || { _vehicle isKindOf "Tank" } || { _vehicle isKindOf "Air" } || { _vehicle isKindOf "Ship" }) exitWith {
            _self call ["sendServiceResult", [_action, false, "Selected object is not a serviceable vehicle."]];
            objNull
        };

        _vehicle
    }],
    ["vehicleNeedsRepair", compileFinal {
        params [["_vehicle", objNull, [objNull]]];

        if (isNull _vehicle) exitWith { false };
        if ((damage _vehicle) > 0.001) exitWith { true };

        private _rawHitPoints = getAllHitPointsDamage _vehicle;
        private _hitPointValues = if (_rawHitPoints isEqualType [] && { count _rawHitPoints >= 3 }) then { _rawHitPoints param [2, []] } else { [] };
        ({ _x > 0.001 } count _hitPointValues) > 0
    }],
    // Retrieving and storing happen on the server; this only asks for it.
    ["getGarage", compileFinal {
        private _context = GVAR(GarageContextService) call ["getContext", []];
        _context getOrDefault ["sourceObject", objNull]
    }],
    ["handleRetrieveRequest", compileFinal {
        params [["_data", createHashMap, [createHashMap]]];

        private _plate = _data getOrDefault ["plate", ""];
        if (_plate isEqualTo "") exitWith {
            GVAR(GarageUIBridge) call ["sendEvent", ["garage::retrieve::failure", createHashMapFromArray [["message", "Select a stored vehicle to retrieve."]]]];
        };

        [SRPC(garage,requestRetrieveVehicle), [getPlayerUID player, _plate, _self call ["getGarage", []]]] call CFUNC(serverEvent);
    }],
    ["handleStoreRequest", compileFinal {
        params [["_data", createHashMap, [createHashMap]]];

        private _netId = _data getOrDefault ["netId", ""];
        if (_netId isEqualTo "") exitWith {
            GVAR(GarageUIBridge) call ["sendEvent", ["garage::store::failure", createHashMapFromArray [["message", "Select a nearby vehicle to store."]]]];
        };

        [SRPC(garage,requestStoreVehicle), [getPlayerUID player, _netId, _self call ["getGarage", []]]] call CFUNC(serverEvent);
    }],
    ["handleRefuelRequest", compileFinal {
        params [["_data", createHashMap, [createHashMap]]];

        private _vehicle = _self call ["resolveServiceVehicle", [_data, "refuel"]];
        if (isNull _vehicle) exitWith { false };

        if ((fuel _vehicle) >= 0.999) exitWith {
            _self call ["sendServiceResult", ["refuel", false, "Vehicle fuel tank is already full."]];
            false
        };

        [SRPC(economy,RefuelService), [_vehicle, player]] call CFUNC(serverEvent);
        _self call ["sendServiceResult", ["refuel", true, "Refuel request sent. Billing result will appear as a notification."]];
        _self call ["refreshAfterService", []];
        true
    }],
    ["handleRepairRequest", compileFinal {
        params [["_data", createHashMap, [createHashMap]]];

        private _vehicle = _self call ["resolveServiceVehicle", [_data, "repair"]];
        if (isNull _vehicle) exitWith { false };

        if !(_self call ["vehicleNeedsRepair", [_vehicle]]) exitWith {
            _self call ["sendServiceResult", ["repair", false, "Vehicle has no reported damage."]];
            false
        };

        [SRPC(economy,RepairService), [_vehicle, player, -1]] call CFUNC(serverEvent);
        _self call ["sendServiceResult", ["repair", true, "Repair request sent. Billing result will appear as a notification."]];
        _self call ["refreshAfterService", []];
        true
    }],
    ["handleRearmRequest", compileFinal {
        params [["_data", createHashMap, [createHashMap]]];

        private _vehicle = _self call ["resolveServiceVehicle", [_data, "rearm"]];
        if (isNull _vehicle) exitWith { false };

        [SRPC(economy,RearmService), [_vehicle, player, -1]] call CFUNC(serverEvent);
        _self call ["sendServiceResult", ["rearm", true, "Rearm request sent. Billing result will appear as a notification."]];
        _self call ["refreshAfterService", []];
        true
    }],
    ["handleActionResponse", compileFinal {
        params [["_payload", createHashMap, [createHashMap]]];

        private _action = _payload getOrDefault ["action", ""];
        private _success = _payload getOrDefault ["success", false];
        private _message = _payload getOrDefault ["message", "Garage action failed."];

        if (_action in ["retrieve", "store"]) then {
            private _event = format ["garage::%1::%2", _action, ["failure", "success"] select _success];
            GVAR(GarageUIBridge) call ["sendEvent", [_event, createHashMapFromArray [["message", _message]]]];
        };

        [] spawn {
            sleep 0.05;
            if !(isNil QGVAR(GarageUIBridge)) then {
                GVAR(GarageUIBridge) call ["refreshGarage", []];
            };
        };
    }]
];

GVAR(GarageActionService) = createHashMapObject [GVAR(GarageActionServiceBaseClass)];
GVAR(GarageActionService)
