#include "..\script_component.hpp"

/*
 * File: fnc_initElevator.sqf
 * Author: IDSolutions
 * Date: 2027-01-01
 * Public: No
 *
 * Description:
 * Initializes the elevator: the headquarters entries in the interaction
 * menu, going up and down, and hiding the building while the player is
 * inside. The server decides whether the player may go up.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Elevator [HASHMAP OBJECT]
 *
 * Example:
 * call forge_client_headquarters_fnc_initElevator
 */

// How close to an elevator door its menu entries show, in m.
#define DOOR_RADIUS 5
// How long to wait for the server or for the office to load, in s.
#define WAIT_TIME 15
// How often lamps, sounds and rooms follow changes, in s.
#define TICK_INTERVAL 0.25

#pragma hemtt ignore_variables ["_self"]
GVAR(Elevator) = createHashMapObject [[
    ["#type", "Elevator"],
    ["#create", compileFinal {
        _self set ["busy", false]; // waiting for the server, or on the way
        _self set ["entrance", []]; // street side of the office the player is in
        _self set ["building", objNull]; // hidden while the player is inside
        _self set ["handlers", []]; // running while the player is inside
        _self set ["invite", ["", 0]]; // organization, valid until
    }],

    // --- Interaction menu --------------------------------------------------

    ["isInside", compileFinal { !isNull (GVAR(Interior) get "shell") }],
    ["createMarkers", compileFinal {
        {
            _x params ["_title", "_entrance"];
            private _marker = createMarkerLocal [format [QGVAR(entrance_%1), _forEachIndex], _entrance select [0, 2]];
            _marker setMarkerTypeLocal "loc_Tourism";
            _marker setMarkerColorLocal "ColorBlack";
            _marker setMarkerTextLocal _title;
        } forEach GETMVAR(forge_server_headquarters_entrances,[]);
    }],
    ["getActions", compileFinal {
        // Entries for the interaction menu: [request, title, description].
        if ((_self get "busy") || { !alive player } || { !isNull objectParent player }) exitWith { [] };

        private _actions = [];
        private _position = getPosASL player;
        if (_self call ["isInside", []]) exitWith {
            if (_position distance (_self call ["arrival", []]) < DOOR_RADIUS) then {
                _actions pushBack ["leave", "Elevator", "Take the elevator down to the street"];
            };
            if (GVAR(Interior) call ["isAtBlinds", []]) then {
                _actions pushBack ["blinds", "Blinds", "Lower or raise the blinds"];
            };
            // Guests can be sent out from anywhere in the office.
            {
                _x params ["_guestUid", "_name", "_hostUid"];
                if (_hostUid isEqualTo getPlayerUID player) then {
                    _actions pushBack ["sendOut:" + _guestUid, format ["Send %1 out", _name], "Your guest goes back to the street"];
                };
            } forEach ((GVAR(Interior) get "shell") getVariable ["forge_server_headquarters_guests", []]);
            _actions
        };

        private _index = GETMVAR(forge_server_headquarters_entrances,[]) findIf { _position distance ((_x select 1) select [0, 3]) < DOOR_RADIUS };
        if (_index < 0) exitWith { _actions };
        _actions pushBack ["enter", "Headquarters", "Take the elevator to your organization's office"];
        (_self get "invite") params ["_organization", "_until"];
        if (_organization isNotEqualTo "" && { time < _until }) then {
            _actions pushBack ["visit", "Visit", format ["Visit the office of %1", _organization]];
        };
        if (allPlayers findIf { _x isNotEqualTo player && { _x distance player < DOOR_RADIUS } } >= 0) then {
            _actions pushBack ["invite", "Bring visitors", "Invite everybody here to your office"];
        };
        _actions
    }],
    ["handleAction", compileFinal {
        params [["_request", "", [""]]];

        switch (_request) do {
            case "enter";
            case "visit": { _self call ["request", [_request]]; };
            case "invite": { [SRPC(headquarters,requestOffice), [getPlayerUID player, "invite"]] call CFUNC(serverEvent); };
            case "leave": {
                if (!(_self get "busy") && { _self call ["isInside", []] }) then { [] spawn { GVAR(Elevator) call ["goDown", []]; }; };
            };
            case "blinds": { GVAR(Interior) call ["toggleBlinds", []]; };
            default {
                if ((_request select [0, 8]) isEqualTo "sendOut:") then {
                    [SRPC(headquarters,requestOffice), [getPlayerUID player, "sendOut", _request select [8]]] call CFUNC(serverEvent);
                };
            };
        };
    }],
    ["request", compileFinal {
        params ["_request"];

        if (_self get "busy") exitWith {};
        private _isMissing = GETMVAR(forge_server_headquarters_entrances,[]) findIf {
            (getPosASL player) distance ((_x select 1) select [0, 3]) < DOOR_RADIUS
            && { !isClass (configFile >> "CfgForgeInteriors" >> (_x select 2)) }
        } >= 0;
        if (_isMissing) exitWith {
            _self call ["notify", ["warning", "Load the Forge Headquarters mod to go inside."]];
        };

        _self set ["busy", true];
        _self set ["requestedAt", diag_tickTime];
        [SRPC(headquarters,requestOffice), [getPlayerUID player, _request]] call CFUNC(serverEvent);
        // In case no answer comes.
        [{
            params ["_requestedAt"];
            if ((GVAR(Elevator) get "requestedAt") isEqualTo _requestedAt && { !(GVAR(Elevator) call ["isInside", []]) } && { !(GVAR(Elevator) getOrDefault ["isRiding", false]) }) then {
                GVAR(Elevator) set ["busy", false];
            };
        }, [_self get "requestedAt"], WAIT_TIME] call CFUNC(waitAndExecute);
    }],
    ["notify", compileFinal {
        params ["_type", "_message"];
        EGVAR(notifications,NotificationService) call ["create", [_type, "Headquarters", _message, 6000]];
    }],
    ["onInvited", compileFinal {
        params [["_organization", "", [""]], ["_seconds", 0, [0]]];

        _self set ["invite", [_organization, time + _seconds]];
        _self call ["notify", ["info", format ["%1 invites you to their office. Choose Visit in the interaction menu at the entrance.", _organization]]];
    }],

    // --- Riding ------------------------------------------------------------

    ["arrival", compileFinal {
        // Where the elevator opens in the office, as an ASL position.
        GVAR(Interior) call ["toWorld", [(getArray ((GVAR(Interior) get "config") >> "arrival")) select [0, 3]]]
    }],
    ["goUp", compileFinal {
        // The server let the player in.
        if ((_self getOrDefault ["isRiding", false]) || { _self call ["isInside", []] }) exitWith {};
        _self set ["busy", true];
        _self set ["isRiding", true];
        _this spawn {
            params ["_shellID", "_entrance", "_buildingPosition", "_buildingClass"];

            cutText ["", "BLACK OUT", 0.7];
            uiSleep 0.9;
            // The server may have built the office just now.
            private _until = diag_tickTime + WAIT_TIME;
            waitUntil {
                uiSleep 0.05;
                private _shell = objectFromNetId _shellID;
                (!isNull _shell && { !isNil { _shell getVariable "forge_server_headquarters_state" } }) || { diag_tickTime > _until } || { !alive player }
            };

            private _shell = objectFromNetId _shellID;
            if (isNull _shell || { !alive player }) exitWith {
                [SRPC(headquarters,requestOffice), [getPlayerUID player, "left"]] call CFUNC(serverEvent);
                GVAR(Elevator) set ["isRiding", false];
                GVAR(Elevator) set ["busy", false];
                cutText ["", "BLACK IN", 0.9];
                if (alive player) then { GVAR(Elevator) call ["notify", ["warning", "The elevator is not working right now. Try again."]]; };
            };

            isNil { GVAR(Elevator) call ["arrive", [_shell, _entrance, _buildingPosition, _buildingClass]]; };
            uiSleep 0.8;
            cutText ["", "BLACK IN", 0.9];
            uiSleep 0.5;
            GVAR(Elevator) set ["isRiding", false];
            GVAR(Elevator) set ["busy", false];
        };
    }],
    ["arrive", compileFinal {
        params ["_shell", "_entrance", "_buildingPosition", "_buildingClass"];

        GVAR(Interior) call ["build", [_shell]];
        GVAR(Ambience) call ["start", []];
        _self set ["entrance", _entrance];
        _self set ["invite", ["", 0]];

        // The building would stop bullets inside and block the view. It is
        // only gone on this computer.
        private _building = (nearestObjects [ASLToAGL _buildingPosition, [_buildingClass], 50]) param [0, objNull];
        _building hideObject true;
        _self set ["building", _building];

        private _config = GVAR(Interior) get "config";
        getArray (_config >> "arrival") params ["", "", "", "_angle"];
        player setVelocity [0, 0, 0];
        player setPosASL (_self call ["arrival", []]);
        player setVectorDir (GVAR(Interior) call ["toDirection", [_angle]]);
        private _sound = getText (_config >> "arrivalSound");
        if (_sound isNotEqualTo "") then { playSoundUI [_sound, 0.8, 1]; };

        _self set ["handlers", [
            [{ GVAR(Elevator) call ["tick", []]; }, TICK_INTERVAL] call CFUNC(addPerFrameHandler),
            [{ GVAR(Ambience) call ["updateMirror", []]; }, 0] call CFUNC(addPerFrameHandler)
        ]];
    }],
    ["goDown", compileFinal {
        // Scheduled: waits for the picture to fade.
        _self set ["busy", true];
        cutText ["", "BLACK OUT", 0.7];
        uiSleep 0.9;
        isNil { _self call ["putOnStreet", [_self get "entrance"]]; };
        uiSleep 0.6;
        cutText ["", "BLACK IN", 0.9];
        _self set ["busy", false];
    }],
    ["sendOut", compileFinal {
        // The server sends the player out. At once: the office disappears.
        params [["_entrance", [], [[]]], ["_message", "", [""]]];

        // Still on the way up: wait for the arrival.
        if (_self getOrDefault ["isRiding", false]) exitWith {
            [{ !(GVAR(Elevator) get "isRiding") }, { GVAR(Elevator) call ["sendOut", _this]; }, _this] call CFUNC(waitUntilAndExecute);
        };
        if !(_self call ["isInside", []]) exitWith {};
        cutText ["", "BLACK FADED", 0.5];
        _self call ["putOnStreet", [_entrance]];
        cutText ["", "BLACK IN", 1.5];
        if (_message isNotEqualTo "") then { _self call ["notify", ["warning", _message]]; };
    }],
    ["putOnStreet", compileFinal {
        params ["_entrance"];

        player setVelocity [0, 0, 0];
        player setPosASL (_entrance select [0, 3]);
        player setDir (_entrance select 3);
        _self call ["finish", []];
    }],
    ["finish", compileFinal {
        // The player is no longer in the office.
        { [_x] call CFUNC(removePerFrameHandler); } forEach (_self get "handlers");
        _self set ["handlers", []];
        GVAR(Ambience) call ["stop", []];
        GVAR(Interior) call ["clear", []];
        (_self get "building") hideObject false;
        _self set ["building", objNull];
        _self set ["entrance", []];
        [SRPC(headquarters,requestOffice), [getPlayerUID player, "left"]] call CFUNC(serverEvent);
    }],
    ["tick", compileFinal {
        // Somebody else moved the player (respawn, medical evacuation, an
        // admin), or the office is gone.
        if (isNull (GVAR(Interior) get "shell")) exitWith { _self call ["putOnStreet", [_self get "entrance"]]; };
        if (alive player && { !(GVAR(Interior) call ["isInside", [getPosASL player, 2]]) }) exitWith { _self call ["finish", []]; };

        GVAR(Interior) call ["update", []];
        {
            _x params ["_personID", "_pose"];
            private _person = objectFromNetId _personID;
            if (!isNull _person && { animationState _person != _pose }) then { _person switchMove _pose; };
        } forEach ((GVAR(Interior) get "shell") getVariable ["forge_server_headquarters_people", []]);
        GVAR(Ambience) call ["tick", []];
    }]
]];

GVAR(Elevator)
