#include "..\script_component.hpp"

/*
 * File: fnc_initVehicleService.sqf
 * Author: IDSolutions
 * Date: 2027-01-01
 * Public: No
 *
 * Description:
 * Brings vehicles out of a garage and puts them away. The player's game only
 * asks: the garage, the spawn spot, the owner and the state of the vehicle
 * are all checked and read here.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Vehicle service object [HASHMAP OBJECT]
 *
 * Example:
 * call forge_server_garage_fnc_initVehicleService
 */

// How far a player may be from the garage, and a vehicle or marker from it.
#define PLAYER_RANGE 15
#define VEHICLE_RANGE 30
#define MARKER_RANGE 25
#define SPOT_RADIUS 6
#define VEHICLE_TYPES ["Car", "Tank", "Air", "Ship"]

#pragma hemtt ignore_variables ["_self"]
GVAR(VehicleServiceBaseClass) = compileFinal createHashMapFromArray [
    ["#type", "GarageVehicleService"],
    ["isAtGarage", compileFinal {
        params [["_player", objNull, [objNull]], ["_garage", objNull, [objNull]]];

        !isNull _player
            && { _garage getVariable ["isGarage", false] }
            && { (_player distance _garage) <= PLAYER_RANGE }
    }],
    ["getCategory", compileFinal {
        params [["_className", "", [""]]];

        private _config = configFile >> "CfgVehicles";
        switch (true) do {
            case (_className isKindOf ["Car", _config]): { "cars" };
            case (_className isKindOf ["Tank", _config]): { "armor" };
            case (_className isKindOf ["Helicopter", _config]): { "helis" };
            case (_className isKindOf ["Plane", _config]): { "planes" };
            case (_className isKindOf ["Ship", _config]): { "naval" };
            default { "other" };
        }
    }],
    // Where this garage puts vehicles of a category: [position, direction],
    // or [] when it does not take them. The spots are markers with "garage"
    // and the category in their name. One with the garage's own name in it
    // goes before the others, then the nearest.
    ["getSpot", compileFinal {
        params [["_garage", objNull, [objNull]], ["_category", "", [""]]];

        private _garageName = toLowerANSI (vehicleVarName _garage);
        private _spots = [];
        {
            private _marker = toLowerANSI _x;
            if !("garage" in _marker) then { continue };
            private _found = ["cars", "armor", "helis", "planes", "naval", "other"] select { _x in _marker };
            if ((_found param [0, ""]) isNotEqualTo _category) then { continue };
            private _distance = _garage distance2D (markerPos _x);
            if (_distance > MARKER_RANGE) then { continue };
            private _isOwn = _garageName isNotEqualTo "" && { _garageName in _marker };
            _spots pushBack [[1, 0] select _isOwn, _distance, _x];
        } forEach allMapMarkers;

        if (_spots isEqualTo []) exitWith { [] };
        _spots sort true;
        private _marker = _spots select 0 select 2;
        [markerPos _marker, markerDir _marker]
    }],
    ["isSpotFree", compileFinal {
        params [["_position", [], [[]]]];

        (_position nearEntities [VEHICLE_TYPES, SPOT_RADIUS]) isEqualTo []
            && { (nearestObjects [_position, VEHICLE_TYPES, SPOT_RADIUS]) isEqualTo [] }
    }],
    // A free spot for this kind of vehicle: [message, position, direction].
    // The message is empty when there is one.
    ["reserveSpot", compileFinal {
        params [["_player", objNull, [objNull]], ["_garage", objNull, [objNull]], ["_className", "", [""]]];

        if !(_self call ["isAtGarage", [_player, _garage]]) exitWith { ["You are too far from the garage."] };
        if !(isClass (configFile >> "CfgVehicles" >> _className)) exitWith { ["This server does not have that vehicle."] };

        private _category = _self call ["getCategory", [_className]];
        private _spot = _self call ["getSpot", [_garage, _category]];
        if (_spot isEqualTo []) exitWith {
            private _label = createHashMapFromArray [
                ["cars", "cars"],
                ["armor", "armored vehicles"],
                ["helis", "helicopters"],
                ["planes", "planes"],
                ["naval", "naval vehicles"]
            ] getOrDefault [_category, "other vehicles"];
            [format ["This garage does not support spawning %1.", _label]]
        };
        if !(_self call ["isSpotFree", [_spot select 0]]) exitWith { ["The garage spawn area is blocked."] };

        ["", _spot select 0, _spot select 1]
    }],
    ["createAt", compileFinal {
        params [["_className", "", [""]], ["_position", [], [[]]], ["_direction", 0, [0]], ["_uid", "", [""]]];

        private _vehicle = createVehicle [_className, _position, [], 0, "CAN_COLLIDE"];
        if (isNull _vehicle) exitWith { objNull };
        _vehicle setDir _direction;
        SETPVAR(_vehicle,forge_garage_owner_uid,_uid);
        _vehicle
    }],
    // The paint and parts of a vehicle, to save with it.
    ["getLook", compileFinal {
        params [["_vehicle", objNull, [objNull]]];

        // Only the parts the virtual garage can change: [name, phase, ...]
        private _parts = ([_vehicle] call BFUNC(getVehicleCustomization)) param [1, []];
        private _components = createHashMap;
        for "_i" from 0 to (count _parts - 2) step 2 do { _components set [_parts select _i, _parts select (_i + 1)] };

        createHashMapFromArray [
            ["textures", getObjectTextures _vehicle],
            ["materials", getObjectMaterials _vehicle],
            ["components", _components]
        ]
    }],
    ["applyLook", compileFinal {
        params [["_vehicle", objNull, [objNull]], ["_look", createHashMap, [createHashMap]]];

        private _textures = _look getOrDefault ["textures", []];
        private _materials = _look getOrDefault ["materials", []];
        private _parts = [];
        { _parts append [_x, _y] } forEach (_look getOrDefault ["components", createHashMap]);
        // Stored before looks were saved: keep what the game gave it.
        if (_textures isEqualTo [] && { _parts isEqualTo [] }) exitWith {};

        // An empty list would pick random parts; false leaves them alone.
        [_vehicle, false, [_parts, false] select (_parts isEqualTo [])] call BFUNC(initVehicle);

        private _current = getObjectTextures _vehicle;
        {
            if (_x isNotEqualTo (_current param [_forEachIndex, ""])) then { _vehicle setObjectTextureGlobal [_forEachIndex, _x] };
        } forEach _textures;
        _current = getObjectMaterials _vehicle;
        {
            if (_x isNotEqualTo (_current param [_forEachIndex, ""])) then { _vehicle setObjectMaterialGlobal [_forEachIndex, _x] };
        } forEach _materials;
    }],
    // Brings a stored vehicle out. Returns [success, message, garage].
    ["retrieve", compileFinal {
        params [["_uid", "", [""]], ["_plate", "", [""]], ["_garageObject", objNull, [objNull]]];

        private _record = (GVAR(GarageStore) call ["loadHotGarage", [_uid]]) getOrDefault [_plate, createHashMap];
        if (_record isEqualTo createHashMap) exitWith { [false, "Stored vehicle record could not be found."] };

        private _player = [_uid] call EFUNC(common,getPlayer);
        private _className = _record getOrDefault ["classname", ""];
        (_self call ["reserveSpot", [_player, _garageObject, _className]]) params ["_message", ["_position", []], ["_direction", 0]];
        if (_message isNotEqualTo "") exitWith { [false, _message] };

        // Off the list first, so a vehicle can never be out and stored.
        private _garage = GVAR(GarageStore) call ["retrieveVehicle", [_uid, toJSON (createHashMapFromArray [["plate", _plate]])]];
        if !(GVAR(GarageStore) call ["didLastCallSucceed", []]) exitWith { [false, _self call ["getStoreError", ["Failed to retrieve vehicle."]]] };

        private _vehicle = _self call ["createAt", [_className, _position, _direction, _uid]];
        if (isNull _vehicle) exitWith {
            _garage = GVAR(GarageStore) call ["storeVehicle", [_uid, toJSON _record]];
            ["ERROR", format ["Garage could not create %1 for %2.", _className, _uid]] call EFUNC(common,log);
            [false, "The vehicle could not be brought out.", _garage]
        };

        SETPVAR(_vehicle,forge_garage_plate,_plate);
        _vehicle setFuel (_record getOrDefault ["fuel", 0]);
        _vehicle setDamage (_record getOrDefault ["damage", 0]);
        private _hitPoints = _record getOrDefault ["hit_points", createHashMap];
        private _values = _hitPoints getOrDefault ["values", []];
        {
            _vehicle setHitPointDamage [_x, _values param [_forEachIndex, 0]];
        } forEach (_hitPoints getOrDefault ["names", []]);
        _self call ["applyLook", [_vehicle, _record getOrDefault ["look", createHashMap]]];

        [true, "Vehicle retrieved from garage.", _garage]
    }],
    // Puts a vehicle away. Returns [success, message, garage].
    ["store", compileFinal {
        params [["_uid", "", [""]], ["_netId", "", [""]], ["_garageObject", objNull, [objNull]]];

        private _player = [_uid] call EFUNC(common,getPlayer);
        if !(_self call ["isAtGarage", [_player, _garageObject]]) exitWith { [false, "You are too far from the garage."] };

        private _vehicle = if (_netId isEqualTo "") then { objNull } else { objectFromNetId _netId };
        if (isNull _vehicle) exitWith { [false, "The selected vehicle is no longer available."] };
        if (VEHICLE_TYPES findIf { _vehicle isKindOf _x } < 0) exitWith { [false, "This can't be stored in a garage."] };
        if ((_vehicle distance2D _garageObject) > VEHICLE_RANGE && { (_vehicle distance2D _player) > VEHICLE_RANGE }) exitWith { [false, "The vehicle is too far from the garage."] };
        if !((_vehicle getVariable ["forge_garage_owner_uid", ""]) in ["", _uid]) exitWith { [false, "This vehicle belongs to another player."] };
        if (crew _vehicle isNotEqualTo []) exitWith { [false, "All crew must exit the vehicle before storing it."] };

        private _hitPoints = getAllHitPointsDamage _vehicle;
        private _record = createHashMapFromArray [
            ["classname", typeOf _vehicle],
            ["fuel", fuel _vehicle],
            ["damage", damage _vehicle],
            ["hit_points", createHashMapFromArray [
                ["names", _hitPoints param [0, []]],
                ["selections", _hitPoints param [1, []]],
                ["values", _hitPoints param [2, []]]
            ]],
            ["look", _self call ["getLook", [_vehicle]]]
        ];
        private _garage = GVAR(GarageStore) call ["storeVehicle", [_uid, toJSON _record]];
        if !(GVAR(GarageStore) call ["didLastCallSucceed", []]) exitWith { [false, _self call ["getStoreError", ["Failed to store vehicle."]]] };

        deleteVehicle _vehicle;
        [true, "Vehicle stored in garage.", _garage]
    }],
    // Brings out a vehicle the player has unlocked, with the look chosen in
    // the virtual garage. Returns [success, message].
    ["spawnUnlocked", compileFinal {
        params [["_uid", "", [""]], ["_className", "", [""]], ["_garageObject", objNull, [objNull]], ["_look", [], [[]]]];

        private _unlocks = GVAR(VGarageStore) call ["loadHotVGarage", [_uid]];
        private _key = toLowerANSI _className;
        if ((values _unlocks) findIf { _x isEqualType [] && { (_x findIf { _x isEqualType "" && { toLowerANSI _x isEqualTo _key } }) >= 0 } } < 0) exitWith {
            [false, "You have not unlocked this vehicle."]
        };

        private _player = [_uid] call EFUNC(common,getPlayer);
        (_self call ["reserveSpot", [_player, _garageObject, _className]]) params ["_message", ["_position", []], ["_direction", 0]];
        if (_message isNotEqualTo "") exitWith { [false, _message] };

        private _vehicle = _self call ["createAt", [_className, _position, _direction, _uid]];
        if (isNull _vehicle) exitWith { [false, "The vehicle could not be brought out."] };

        _look params [["_texture", [], [[]]], ["_components", [], [[]]]];
        // An empty list would pick a random look; false leaves it alone.
        if (_texture isEqualTo []) then { _texture = false };
        if (_components isEqualTo []) then { _components = false };
        [_vehicle, _texture, _components] call BFUNC(initVehicle);
        [true, ""]
    }],
    ["getStoreError", compileFinal {
        params [["_default", "", [""]]];

        private _message = GVAR(GarageStore) call ["getLastError", []];
        if (_message find "Error: " == 0) then { _message = _message select [7] };
        [_message, _default] select (_message isEqualTo "")
    }]
];

GVAR(VehicleService) = createHashMapObject [GVAR(VehicleServiceBaseClass)];
GVAR(VehicleService)
