#include "..\script_component.hpp"

/*
 * File: fnc_initOfficeService.sqf
 * Author: IDSolutions
 * Date: 2027-01-01
 * Public: No
 *
 * Description:
 * Initializes the office service: who may enter which office, the empty
 * offices everybody stands in, and who is inside. The server owns an office's
 * floors, walls and doors; every player's game adds the furniture itself.
 * Interiors come from CfgForgeInteriors in the optional Forge Headquarters mod.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Office service [HASHMAP OBJECT]
 *
 * Example:
 * call forge_server_headquarters_fnc_initOfficeService
 */

// How far from the entrance a player can still enter or bring visitors, in m.
#define ENTRANCE_RADIUS 8
// How far a building may be from the position in the settings, in m.
#define BUILDING_RADIUS 20
// How long an invitation is valid, in s.
#define INVITE_TIME 60
// How long guests may stay without the player who invited them, in s.
#define GUEST_TIME 60
// How often to check the offices and who is inside, in s.
#define CHECK_INTERVAL 10

#pragma hemtt ignore_variables ["_self"]
GVAR(OfficeService) = createHashMapObject [[
    ["#type", "OfficeService"],
    ["#create", compileFinal {
        _self set ["sites", createHashMap]; // location ID -> where it is
        _self set ["offices", createHashMap]; // organization ID -> office
        _self set ["inside", createHashMap]; // UID -> [organization ID of the office, UID of the host; "" for a member]
        _self set ["invites", createHashMap]; // UID -> [organization ID, valid until, UID of the host]
        _self set ["alone", createHashMap]; // UID of a guest without their host -> has to leave at
    }],

    ["init", compileFinal {
        // Finds the buildings. Offices whose building or interior is missing
        // can still be bought, but not entered.
        if !(GVAR(HeadquartersService) call ["isEnabled", []]) exitWith {};

        private _entrances = [];
        {
            private _site = _self call ["readSite", [_x]];
            if (_site isNotEqualTo createHashMap) then {
                (_self get "sites") set [_x get "id", _site];
                _entrances pushBack [
                    _x get "title",
                    _site get "entrance",
                    _site get "interior",
                    typeOf (_site get "building"),
                    getPosWorld (_site get "building")
                ];
            };
        } forEach (GVAR(HeadquartersService) get "locations");

        GVAR(entrances) = _entrances;
        publicVariable QGVAR(entrances);
        [{ GVAR(OfficeService) call ["check", []]; }, CHECK_INTERVAL] call CFUNC(addPerFrameHandler);
    }],
    ["readSite", compileFinal {
        params [["_location", createHashMap, [createHashMap]]];

        private _id = _location get "id";
        private _read = { GVAR(HeadquartersService) call ["setting", [["Locations", _id, _this]]] };
        private _fail = {
            ["WARNING", format ["Offices at '%1' can't be entered: %2", _id, _this]] call EFUNC(common,log);
            createHashMap
        };

        private _interior = getText ("interior" call _read);
        if (_interior isEqualTo "") exitWith { "the location has no interior." call _fail };
        if !(isClass (configFile >> "CfgForgeInteriors" >> _interior)) exitWith {
            format ["the interior '%1' is missing. Load the Forge Headquarters mod on the server and every client.", _interior] call _fail
        };

        private _class = getText ("building" call _read);
        private _position = getArray ("position" call _read);
        private _building = (nearestObjects [[_position param [0, 0], _position param [1, 0], 0], [_class], BUILDING_RADIUS, true]) param [0, objNull];
        if (isNull _building) exitWith { format ["there is no '%1' near %2.", _class, _position] call _fail };

        private _floors = getArray ("floors" call _read);
        private _heights = getArray ("floorHeights" call _read);
        if (count _floors isNotEqualTo count _heights) exitWith { "floors[] and floorHeights[] must be equally long." call _fail };

        // Down to the street: the building's own position can be off a bit.
        (getArray ("entrance" call _read)) params [["_x", 0], ["_y", 0], ["_z", 0], ["_direction", 0]];
        private _entrance = _building modelToWorldWorld [_x, _y, _z];
        private _surfaces = lineIntersectsSurfaces [_entrance vectorAdd [0, 0, 3], _entrance vectorAdd [0, 0, -3], objNull, objNull, true, 1, "ROADWAY"];
        private _ground = getTerrainHeightASL _entrance;
        if (_surfaces isNotEqualTo []) then { _ground = _ground max (_surfaces select 0 select 0 select 2); };
        _entrance set [2, _ground];

        _building allowDamage false; // people can be inside
        createHashMapFromArray [
            ["building", _building],
            ["interior", _interior],
            ["entranceImage", getText ("entranceImage" call _read)],
            ["origin", getArray ("origin" call _read)],
            ["direction", getNumber ("direction" call _read)],
            ["heights", _floors createHashMapFromArray _heights],
            ["entrance", _entrance + [getDir _building + _direction]]
        ]
    }],

    ["entranceGrid", compileFinal {
        // Map grid of the entrance, or "" when the office can't be entered.
        params [["_siteID", "", [""]]];

        private _site = (_self get "sites") getOrDefault [_siteID, createHashMap];
        if (_site isEqualTo createHashMap) exitWith { "" };
        mapGridPosition (_site get "entrance" select [0, 2])
    }],

    // --- Offices -----------------------------------------------------------

    ["open", compileFinal {
        // The organization's office; the empty rooms are built on the first
        // visit. Empty when there is none, or it can't be entered.
        params [["_orgID", "", [""]], ["_org", createHashMap, [createHashMap]]];

        private _headquarters = _org getOrDefault ["headquarters", createHashMap];
        private _site = (_self get "sites") getOrDefault [_headquarters getOrDefault ["site", ""], createHashMap];
        private _floor = _headquarters getOrDefault ["floor", 0];
        private _height = (_site getOrDefault ["heights", createHashMap]) get _floor;
        if (isNil "_height") exitWith { createHashMap };

        _self call ["prune", []]; // the floor can have had another owner
        private _offices = _self get "offices";
        private _office = _offices getOrDefault [_orgID, createHashMap];
        if (isNull (_office getOrDefault ["shell", objNull])) then {
            private _building = _site get "building";
            private _direction = _site get "direction";
            private _config = configFile >> "CfgForgeInteriors" >> (_site get "interior");

            private _shell = createVehicle [getText (_config >> "shell"), [0, 0, 0], [], 0, "CAN_COLLIDE"];
            _shell allowDamage false;
            _shell setVectorDirAndUp [_building vectorModelToWorld [sin _direction, cos _direction, 0], [0, 0, 1]];
            _shell setPosWorld (_building modelToWorldWorld ((_site get "origin") vectorAdd [0, 0, _height]));

            _office = createHashMapFromArray [["shell", _shell], ["site", _site], ["floor", _floor], ["people", createHashMap]];
            _offices set [_orgID, _office];
        };
        _self call ["update", [_office, _org]];
        _office
    }],
    ["update", compileFinal {
        // Name and rooms of an office. Clients furnish it from this.
        params [["_office", createHashMap, [createHashMap]], ["_org", createHashMap, [createHashMap]]];

        private _shell = _office get "shell";
        private _config = configFile >> "CfgForgeInteriors" >> (_office get "site" get "interior");
        private _upgrades = (_org getOrDefault ["headquarters", createHashMap]) getOrDefault ["upgrades", createHashMap];
        private _rooms = (keys _upgrades) select { (_upgrades get _x) > 0 };
        _rooms sort true;

        private _state = [_office get "site" get "interior", _org getOrDefault ["name", ""], _office get "floor", _rooms, _office get "site" get "entranceImage"];
        if (_state isEqualTo (_shell getVariable [QGVAR(state), []])) exitWith {};

        {
            private _isLocked = !(toLowerANSI getText (_x >> "room") in _rooms);
            private _number = (configName _x) select [5];
            _shell setVariable [format ["forge_headquarters_locked_%1", _number], _isLocked, true];
            if (_isLocked) then { _shell animateSource [format ["door_%1_source", _number], 0]; };
        } forEach ("true" configClasses (_config >> "Doors"));

        private _people = _office get "people";
        {
            private _place = getArray (_x >> "quartermaster");
            private _room = toLowerANSI configName _x;
            if (_place isNotEqualTo [] && { _room in _rooms } && { !(_room in _people) }) then {
                _people set [_room, _self call ["createQuartermaster", [_shell, _place]]];
            };
        } forEach ("true" configClasses (_config >> "Rooms"));

        // Clients set the pose themselves: switchMove only shows here.
        _shell setVariable [QGVAR(people), (values _people) apply { [netId _x, "InBaseMoves_HandsBehindBack2"] }, true];
        _shell setVariable [QGVAR(state), _state, true];
    }],
    ["createQuartermaster", compileFinal {
        params ["_shell", "_place"];
        _place params ["_x", "_y", "_z", "_direction"];

        private _man = createAgent ["B_RangeMaster_F", [0, 0, 0], [], 0, "CAN_COLLIDE"];
        removeAllWeapons _man;
        _man allowDamage false;
        _man setCaptive true;
        { _man disableAI _x; } forEach ["ANIM", "MOVE", "FSM", "TARGET", "AUTOTARGET"];
        _man setVariable ["BIS_noCoreConversations", true, true];
        _man setPosASL (_shell modelToWorldWorld [_x, _y, _z]);
        _man setVectorDir (_shell vectorModelToWorld [sin _direction, cos _direction, 0]);
        _man switchMove "InBaseMoves_HandsBehindBack2";
        _man addEventHandler ["AnimDone", { (_this select 0) switchMove "InBaseMoves_HandsBehindBack2"; }];
        _man
    }],
    ["close", compileFinal {
        // The organization no longer has this office: everybody out.
        params [["_orgID", "", [""]]];

        private _offices = _self get "offices";
        if !(_orgID in _offices) exitWith {};
        private _office = _offices deleteAt _orgID;

        private _inside = _self get "inside";
        private _uids = (keys _inside) select { ((_inside get _x) select 0) isEqualTo _orgID };
        { _self call ["remove", [_x, _office get "site", "This office no longer belongs to the organization."]]; } forEach _uids;

        // After everybody had time to leave.
        [{
            params ["_office"];
            deleteVehicle ((values (_office get "people")) + [_office get "shell"]);
        }, [_office], 15] call CFUNC(waitAndExecute);
    }],

    // --- Coming and going --------------------------------------------------

    ["orgOf", compileFinal {
        // ID and data of the player's organization.
        params [["_uid", "", [""]]];

        private _orgID = EGVAR(actor,ActorStore) call ["getOrganization", [_uid]];
        private _org = EGVAR(org,OrgStore) call ["loadById", [_orgID]];
        [_orgID, [createHashMap, _org] select (_org isEqualType createHashMap)]
    }],
    ["isAt", compileFinal {
        params ["_player", "_site"];
        alive _player && { isNull objectParent _player } && { (getPosASL _player) distance ((_site get "entrance") select [0, 3]) < ENTRANCE_RADIUS }
    }],
    ["enter", compileFinal {
        // The player's own office, or with _isVisit the one they were invited
        // to. Returns why not, or "".
        params [["_player", objNull, [objNull]], ["_isVisit", false, [false]]];

        private _uid = getPlayerUID _player;
        private _orgID = "";
        private _org = createHashMap;
        private _hostUid = "";
        if (_isVisit) then {
            ((_self get "invites") getOrDefault [_uid, ["", 0, ""]]) params ["_invitedTo", "_until", "_invitedBy"];
            if (serverTime <= _until) then {
                _orgID = _invitedTo;
                _hostUid = _invitedBy;
                _org = EGVAR(org,OrgStore) call ["loadById", [_orgID]];
            };
        } else {
            (_self call ["orgOf", [_uid]]) params ["_ownID", "_own"];
            _orgID = _ownID;
            _org = _own;
        };
        if (_isVisit && { _orgID isEqualTo "" }) exitWith { "The invitation is no longer valid." };

        private _siteID = (_org getOrDefault ["headquarters", createHashMap]) getOrDefault ["site", ""];
        if (_siteID isEqualTo "") exitWith { "Your organization has no office. The leader can buy one in the organization app." };
        private _site = (_self get "sites") getOrDefault [_siteID, createHashMap];
        if (_site isEqualTo createHashMap) exitWith { "Your office can't be entered on this server." };
        if !(_self call ["isAt", [_player, _site]]) exitWith { "Your organization's office is in another building." };

        private _office = _self call ["open", [_orgID, _org]];
        if (_office isEqualTo createHashMap) exitWith { "Your office can't be entered on this server." };

        (_self get "invites") deleteAt _uid;
        (_self get "inside") set [_uid, [_orgID, _hostUid]];
        // Someone who logs off inside comes back at the entrance.
        _player setVariable [QEGVAR(actor,savedPosition), (_site get "entrance") select [0, 3]];
        [CRPC(headquarters,enterOffice), [netId (_office get "shell"), _site get "entrance", getPosWorld (_site get "building"), typeOf (_site get "building")], _player] call CFUNC(targetEvent);
        _self call ["updateGuests", []];
        ""
    }],
    ["invite", compileFinal {
        // Invites everybody else at the entrance. Returns what happened.
        params [["_player", objNull, [objNull]]];

        private _uid = getPlayerUID _player;
        (_self call ["orgOf", [_uid]]) params ["_orgID", "_org"];
        private _site = (_self get "sites") getOrDefault [(_org getOrDefault ["headquarters", createHashMap]) getOrDefault ["site", ""], createHashMap];
        if (_site isEqualTo createHashMap || { !(_self call ["isAt", [_player, _site]]) }) exitWith { "Your organization has no office in this building." };

        private _guests = (allPlayers - [_player]) select {
            _self call ["isAt", [_x, _site]] && { (EGVAR(actor,ActorStore) call ["getOrganization", [getPlayerUID _x]]) isNotEqualTo _orgID }
        };
        if (_guests isEqualTo []) exitWith { "There is nobody here to invite." };

        private _name = _org getOrDefault ["name", ""];
        {
            (_self get "invites") set [getPlayerUID _x, [_orgID, serverTime + INVITE_TIME, _uid]];
            [CRPC(headquarters,invited), [_name, INVITE_TIME], _x] call CFUNC(targetEvent);
        } forEach _guests;
        format ["Invited: %1.", (_guests apply { name _x }) joinString ", "]
    }],
    ["left", compileFinal {
        // The player is no longer inside.
        params [["_uid", "", [""]], ["_player", objNull, [objNull]]];

        (_self get "inside") deleteAt _uid;
        _self call ["updateGuests", []];
        if (!isNull _player) then { _player setVariable [QEGVAR(actor,savedPosition), nil]; };
    }],
    ["sendOut", compileFinal {
        // The host sends a guest away. Returns what happened.
        params [["_hostUid", "", [""]], ["_guestUid", "", [""]]];

        ((_self get "inside") getOrDefault [_guestUid, ["", ""]]) params ["_orgID", "_invitedBy"];
        if (_hostUid isEqualTo "" || { _invitedBy isNotEqualTo _hostUid }) exitWith { "This player is not your guest." };

        private _name = name ([_guestUid] call EFUNC(common,getPlayer));
        _self call ["remove", [_guestUid, (_self get "offices") get _orgID get "site", "Your host has asked you to leave."]];
        format ["%1 was sent out.", _name]
    }],
    ["updateGuests", compileFinal {
        // Tells the hosts' computers who their guests are. Guests whose host
        // is not in the office have to leave after a while.
        private _inside = _self get "inside";
        private _alone = _self get "alone";
        { _alone deleteAt _x; } forEach ((keys _alone) - (keys _inside));

        private _guests = createHashMap; // organization ID -> [guest's UID, name, host's UID]
        {
            _y params ["_orgID", "_hostUid"];
            if (_hostUid isEqualTo "") then { continue; };

            private _guest = [_x] call EFUNC(common,getPlayer);
            (_guests getOrDefault [_orgID, [], true]) pushBack [_x, name _guest, _hostUid];

            private _isHostInside = ((_inside getOrDefault [_hostUid, [""]]) select 0) isEqualTo _orgID;
            if (_isHostInside) then {
                if (_x in _alone) then {
                    _alone deleteAt _x;
                    [[_x], "info", "Headquarters", "Your host is here. You can stay."] call EGVAR(org,RequestNotification);
                };
                continue;
            };
            if (_x in _alone) then { continue; };

            private _until = serverTime + GUEST_TIME;
            _alone set [_x, _until];
            [[_x], "warning", "Headquarters", format ["Your host is not here. You have to leave in %1 seconds.", GUEST_TIME]] call EGVAR(org,RequestNotification);
            [{
                params ["_uid", "_until"];
                // Unless the host came back, or the guest left.
                if (((GVAR(OfficeService) get "alone") getOrDefault [_uid, -1]) isNotEqualTo _until) exitWith {};
                private _orgID = (GVAR(OfficeService) get "inside") get _uid select 0;
                private _office = (GVAR(OfficeService) get "offices") get _orgID;
                GVAR(OfficeService) call ["remove", [_uid, _office get "site", "Your host has left the office."]];
            }, [_x, _until], GUEST_TIME] call CFUNC(waitAndExecute);
        } forEach _inside;

        {
            private _shell = _y get "shell";
            private _list = _guests getOrDefault [_x, []];
            if (_list isNotEqualTo (_shell getVariable [QGVAR(guests), []])) then {
                _shell setVariable [QGVAR(guests), _list, true];
            };
        } forEach (_self get "offices");
    }],
    ["remove", compileFinal {
        // Sends a player back to the street.
        params [["_uid", "", [""]], ["_site", createHashMap, [createHashMap]], ["_message", "", [""]]];

        private _player = [_uid] call EFUNC(common,getPlayer);
        _self call ["left", [_uid, _player]];
        if (isNull _player) exitWith {};
        [CRPC(headquarters,leaveOffice), [_site get "entrance", _message], _player] call CFUNC(targetEvent);
    }],
    ["check", compileFinal {
        // Keeps the offices up to date, and sends away members who left the
        // organization. Guests may stay while their host is inside.
        if (count (_self get "offices") isEqualTo 0) exitWith {};

        _self call ["prune", []];
        private _inside = _self get "inside";
        {
            // Sending one player out can send out others.
            (_inside getOrDefault [_x, ["", ""]]) params ["_orgID", "_hostUid"];
            if (_orgID isEqualTo "") then { continue; };
            if (isNull ([_x] call EFUNC(common,getPlayer))) then {
                _self call ["left", [_x]]; // logged off
                continue;
            };
            if (_hostUid isNotEqualTo "" || { (EGVAR(actor,ActorStore) call ["getOrganization", [_x]]) isEqualTo _orgID }) then { continue; };
            private _office = (_self get "offices") get _orgID;
            _self call ["remove", [_x, _office get "site", "You are no longer in this organization."]];
        } forEach (keys _inside);

        private _orgIDs = (values _inside) apply { _x select 0 };
        { _self call ["refresh", [_x]]; } forEach (_orgIDs arrayIntersect _orgIDs);
    }],
    ["prune", compileFinal {
        // Closes offices that were taken back, or whose organization is gone.
        private _taken = GVAR(HeadquartersService) call ["offices", []];
        if ((_taken get "status") isNotEqualTo "ready") exitWith {};

        private _orgIDs = (_taken get "offices") apply { _x get "orgId" };
        { _self call ["close", [_x]]; } forEach ((keys (_self get "offices")) - _orgIDs);
    }],
    ["refresh", compileFinal {
        // After a purchase or a new name.
        params [["_orgID", "", [""]]];

        private _office = (_self get "offices") getOrDefault [_orgID, createHashMap];
        if (_office isEqualTo createHashMap) exitWith {};
        private _org = EGVAR(org,OrgStore) call ["loadById", [_orgID]];
        if !(_org isEqualType createHashMap) exitWith {};
        if ("headquarters" in _org) then { _self call ["update", [_office, _org]]; };
    }]
]];

GVAR(OfficeService)
