#include "..\script_component.hpp"

/*
 * File: fnc_handleUIEvents.sqf
 * Author: IDSolutions
 * Date: 2026-01-28
 * Last Update: 2026-12-01
 * Public: No
 *
 * Description:
 * Handles the UI events.
 *
 * Arguments:
 * 0: [CONTROL] - The control that triggered the event
 * 1: [BOOL] - Whether the event is from a confirm dialog
 * 2: [STRING] - The message containing the event data
 *
 * Return Value:
 * UI events handled [BOOL]
 *
 * Example:
 * call forge_client_actor_fnc_handleUIEvents;
 */

params ["_control", "_isConfirmDialog", "_message"];

private _alert = fromJSON _message;
private _event = _alert get "event";
private _data = _alert get "data";

diag_log format ["[FORGE:Client:Actor] Handling UI event: %1 with data: %2", _event, _data];

switch (_event) do {
    case "actor::get::actions": {
        // This page's "ready" event: send it the theme too.
        [_control] call EFUNC(common,applyUITheme);
        GVAR(ActorRepository) call ["getNearbyActions", [_control]];
    };
    case "actor::close::menu": {};
    case "actor::open::atm": { [true] spawn EFUNC(bank,openUI); };
    case "actor::open::bank": { [] spawn EFUNC(bank,openUI); };
    case "actor::open::tablet": { [] spawn EFUNC(tablet,openUI); };
    case "actor::open::device": { hint "Device interaction is not yet implemented."; };
    case "actor::open::missionSetup": {
        diag_log "[FORGE:Client:Actor] Requesting framework mission setup UI.";
        [SRPC(task,requestOpenMissionSetup), [player]] call CFUNC(serverEvent);
    };
    case "actor::open::garage": {
        private _garageObject = objNull;
        if (_data isEqualType createHashMap) then {
            private _netId = _data getOrDefault ["netId", ""];
            if (_netId isNotEqualTo "") then { _garageObject = objectFromNetId _netId; };
        };
        [_garageObject] spawn EFUNC(garage,openUI);
    };
    case "actor::open::vgarage": {
        private _garageObject = objNull;
        if (_data isEqualType createHashMap) then {
            private _netId = _data getOrDefault ["netId", ""];
            if (_netId isNotEqualTo "") then { _garageObject = objectFromNetId _netId; };
        };
        [_garageObject] spawn EFUNC(garage,openVG);
    };
    case "actor::open::vlocker": { EGVAR(locker,ArsenalProvider) call ["open", [FORGE_Locker_Box, player]] };
    case "actor::open::phone": { [] spawn EFUNC(phone,openUI); };
    case "actor::open::iplayer": { hint "Player interaction is not yet implemented." };
    case "actor::open::store": { [] spawn EFUNC(store,openUI); };
    case "actor::open::headquarters": {
        if (_data isEqualType createHashMap) then {
            EGVAR(headquarters,Elevator) call ["handleAction", [_data getOrDefault ["request", ""]]];
        };
    };
    case "actor::request::transport": {
        if !(_data isEqualType createHashMap) exitWith {
            hint "Invalid transport request.";
        };

        private _destination = _data getOrDefault ["destination", createHashMap];
        if !(_destination isEqualType createHashMap) exitWith {
            hint "Invalid transport destination.";
        };

        private _fromNode = objectFromNetId (_data getOrDefault ["netId", ""]);
        private _toNode = objectFromNetId (_destination getOrDefault ["netId", ""]);

        if (isNull _fromNode || { isNull _toNode }) exitWith {
            hint "Transport destination is no longer available.";
        };

        private _transportSetting = {
            params [["_name", "", [""]], ["_default", 0, [0]]];

            private _configDefault = _default;
            private _serviceConfig = missionConfigFile >> "CfgServicePricing";
            if !(isClass _serviceConfig) then { _serviceConfig = configFile >> "CfgServicePricing"; };
            if (isNumber (_serviceConfig >> _name)) then {
                _configDefault = getNumber (_serviceConfig >> _name);
            };

            private _paramValue = [_name, _configDefault] call BIS_fnc_getParamValue;
            private _value = missionNamespace getVariable [_name, _paramValue];
            if (_value isEqualType "") exitWith { (parseNumber _value) max 0 };
            if (_value isEqualType 0) exitWith { _value max 0 };
            _configDefault
        };

        private _options = createHashMapFromArray [
            ["label", _data getOrDefault ["label", "Transport"]],
            ["nodePrefix", _data getOrDefault ["nodePrefix", "transport"]],
            ["vehiclePrefix", _data getOrDefault ["vehiclePrefix", "transport_vehicle"]],
            ["arrivalPrefix", _data getOrDefault ["arrivalPrefix", "transport_arrival"]],
            ["maxIndexedNodes", _data getOrDefault ["maxIndexedNodes", 10]],
            ["baseFare", _data getOrDefault ["baseFare", ["transportBaseFare", 100] call _transportSetting]],
            ["pricePerKm", _data getOrDefault ["pricePerKm", ["transportPricePerKm", 50] call _transportSetting]],
            ["cargoRadius", _data getOrDefault ["cargoRadius", 25]],
            ["includeCargo", _data getOrDefault ["includeCargo", true]]
        ];

        [SRPC(transport,requestTransport), [player, _fromNode, _toNode, _options]] call CFUNC(serverEvent);
    };
    default { hint format ["Unhandled UI event: %1", _event]; };
};

// Close only our own menu; closeDialog would close whatever dialog is on top.
if (_event isNotEqualTo "actor::get::actions") then {
    (uiNamespace getVariable ["RscActorMenu", displayNull]) closeDisplay 1;
};

true;
