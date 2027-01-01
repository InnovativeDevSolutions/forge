#include "..\script_component.hpp"

/*
 * File: fnc_initHeadquartersService.sqf
 * Author: IDSolutions
 * Date: 2026-12-31
 * Public: No
 *
 * Description:
 * Initializes the headquarters service: settings, the offices on sale, and
 * buying an office or a room. Prices and requirements come from
 * CfgForgeHeadquarters; the extension checks them against the organization
 * and takes the money and adds the purchase in one step.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Headquarters service [HASHMAP OBJECT]
 *
 * Example:
 * call forge_server_headquarters_fnc_initHeadquartersService
 */

// Seconds before reading the taken floors again when forge-webapi failed.
#define LOAD_RETRY 30

#pragma hemtt ignore_variables ["_self"]
GVAR(HeadquartersService) = createHashMapObject [[
    ["#type", "HeadquartersService"],
    ["#create", compileFinal {
        _self set ["enabled", getNumber (_self call ["setting", [["enabled"]]]) > 0];
        _self set ["locations", (_self call ["readClasses", ["Locations"]]) select {
            private _worlds = (_x get "worlds") apply { toLowerANSI _x };
            _worlds isEqualTo [] || { toLowerANSI worldName in _worlds }
        }];
        _self set ["upgrades", _self call ["readClasses", ["Upgrades"]]];
    }],

    // --- Settings ----------------------------------------------------------

    ["setting", compileFinal {
        // The mission's value, or the default. _path is the class names and
        // the entry inside CfgForgeHeadquarters.
        params [["_path", [], [[]]]];

        private _resolve = {
            private _entry = _this >> "CfgForgeHeadquarters";
            { _entry = _entry >> _x; } forEach _path;
            _entry
        };
        private _entry = missionConfigFile call _resolve;
        if (isNull _entry) then { _entry = configFile call _resolve; };
        _entry
    }],
    ["readClasses", compileFinal {
        // The enabled classes of Locations or Upgrades, as hashmaps, with the
        // mission's own ones last.
        params [["_group", "", [""]]];

        private _ids = [];
        {
            { _ids pushBackUnique toLowerANSI configName _x; } forEach ("true" configClasses (_x >> "CfgForgeHeadquarters" >> _group));
        } forEach [configFile, missionConfigFile];

        private _entries = _ids apply {
            private _id = _x;
            private _read = { _self call ["setting", [[_group, _id, _this]]] };
            private _enabled = "enabled" call _read;
            createHashMapFromArray [
                ["id", _id],
                ["enabled", !(isNumber _enabled) || { getNumber _enabled > 0 }],
                ["title", getText ("title" call _read)],
                ["description", getText ("description" call _read)],
                ["price", 0 max getNumber ("price" call _read)],
                ["reputation", getNumber ("reputation" call _read)],
                ["image", getText ("image" call _read)],
                ["rooms", (getArray ("rooms" call _read)) apply { toLowerANSI _x }],
                ["worlds", getArray ("worlds" call _read)],
                ["floors", getArray ("floors" call _read)],
                ["needs", (getArray ("needs" call _read)) apply { toLowerANSI _x }],
                ["needsRooms", getNumber ("needsRooms" call _read)]
            ]
        };
        _entries select { _x get "enabled" }
    }],
    ["isEnabled", compileFinal { _self get "enabled" }],
    ["find", compileFinal {
        params [["_group", "", [""]], ["_id", "", [""]]];

        private _entries = _self get _group;
        private _index = _entries findIf { (_x get "id") isEqualTo toLowerANSI _id };
        if (_index < 0) exitWith { createHashMap };
        _entries select _index
    }],

    ["roomsAt", compileFinal {
        // The rooms on offer at a location: its rooms[], or all of them.
        params [["_locationID", "", [""]]];

        private _rooms = (getArray (_self call ["setting", [["Locations", _locationID, "rooms"]]])) apply { toLowerANSI _x };
        if (_rooms isEqualTo []) exitWith { _self get "upgrades" };
        (_self get "upgrades") select { (_x get "id") in _rooms }
    }],

    // --- Taken floors ------------------------------------------------------

    ["load", compileFinal {
        // Reads the taken floors in the background, and tries again later
        // when that fails. Nothing can be bought until then.
        if !(_self get "enabled") exitWith {};

        ["headquarters", "all", {
            GVAR(HeadquartersService) call ["onLoaded", []];
        }] call EFUNC(extension,preload);

        [{
            if (((GVAR(HeadquartersService) call ["offices", []]) get "status") isEqualTo "loading") then {
                GVAR(HeadquartersService) call ["load", []];
            };
        }, [], LOAD_RETRY] call CFUNC(waitAndExecute);
    }],
    ["onLoaded", compileFinal {
        private _offices = _self call ["offices", []];
        if ((_offices get "status") isEqualTo "unsupported") exitWith {
            ["WARNING", "Headquarters are turned on, but forge-webapi is too old to save them. Update forge-webapi (or Forge Host); nothing can be bought until then."] call EFUNC(common,log);
        };

        ["INFO", format ["Headquarters ready: %1 office(s) in use.", count (_offices get "offices")]] call EFUNC(common,log);
        _self call ["giveDefaultOffice", []];
    }],
    ["offices", compileFinal {
        // status: "loading", "ready" or "unsupported" (forge-webapi too old).
        private _none = createHashMapFromArray [["status", "loading"], ["offices", []]];

        ["org:hot:hq_offices", []] call EFUNC(extension,extCall) params ["_result", "_isSuccess"];
        if (!_isSuccess || { !(_result isEqualType "") } || { _result find "Error:" == 0 }) exitWith { _none };

        private _data = fromJSON _result;
        [_none, _data] select (_data isEqualType createHashMap)
    }],
    ["giveDefaultOffice", compileFinal {
        private _location = toLowerANSI getText (_self call ["setting", [["defaultOrgLocation"]]]);
        if (_location isEqualTo "") exitWith {};

        private _org = EGVAR(org,OrgStore) call ["loadById", ["default"]];
        if ("headquarters" in _org) exitWith {};

        private _result = _self call ["purchase", [createHashMapFromArray [
            ["orgId", "default"],
            ["granted", true],
            ["site", _location],
            ["floor", getNumber (_self call ["setting", [["defaultOrgFloor"]]])],
            ["price", 0]
        ]]];
        if !(_result get "success") then {
            ["WARNING", format ["The default organization did not get its office: %1", _result get "message"]] call EFUNC(common,log);
        };
    }],

    // --- Changing ----------------------------------------------------------

    ["purchase", compileFinal {
        // Sends a purchase to the extension and saves the organization.
        params [["_context", createHashMap, [createHashMap]]];

        private _result = createHashMapFromArray [
            ["success", false],
            ["message", "The purchase did not go through. Nothing was charged."],
            ["memberUids", []]
        ];

        ["org:hot:hq_buy", [toJSON _context]] call EFUNC(extension,extCall) params ["_raw", "_isSuccess"];
        if (!_isSuccess || { !(_raw isEqualType "") }) exitWith { _result };
        if (_raw find "Error:" == 0) exitWith {
            _result set ["message", _raw select [7]];
            _result
        };

        private _envelope = fromJSON _raw;
        if !(_envelope isEqualType createHashMap) exitWith { _result };

        _result set ["success", true];
        _result set ["message", ""];
        _result set ["memberUids", _envelope getOrDefault ["memberUids", []]];

        private _orgID = _context get "orgId";
        if ((EGVAR(org,OrgStore) call ["saveById", [_orgID]]) isEqualTo createHashMap) then {
            ["ERROR", format ["Organization %1 bought '%2', but the save failed.", _orgID, _context getOrDefault ["upgrade", ""]]] call EFUNC(common,log);
        };
        _result
    }],
    ["buy", compileFinal {
        // _upgrade is a room, or "" for an office at _locationID and _floor.
        // Only names come from the player; the price is looked up here.
        params [
            ["_uid", "", [""]],
            ["_upgrade", "", [""]],
            ["_locationID", "", [""]],
            ["_floor", 0, [0]]
        ];

        private _refuse = {
            createHashMapFromArray [["success", false], ["message", _this]]
        };
        if !(_self get "enabled") exitWith { "Headquarters are turned off on this server." call _refuse };

        private _isOffice = _upgrade isEqualTo "";
        private _entry = _self call ["find", [["upgrades", "locations"] select _isOffice, [_upgrade, _locationID] select _isOffice]];
        if (_entry isEqualTo createHashMap) exitWith { "That is not for sale." call _refuse };
        if (_isOffice && { !(_floor in (_entry get "floors")) }) exitWith { "That floor is not for sale." call _refuse };

        private _player = [_uid] call EFUNC(common,getPlayer);
        private _orgID = EGVAR(actor,ActorStore) call ["getOrganization", [_uid]];
        private _site = "";
        if !(_isOffice) then {
            private _org = EGVAR(org,OrgStore) call ["loadById", [_orgID]];
            _site = (_org getOrDefault ["headquarters", createHashMap]) getOrDefault ["site", ""];
        };
        // Without an office, the extension says what is missing.
        if (_site isNotEqualTo "" && { !(_entry in (_self call ["roomsAt", [_site]])) }) exitWith {
            "Your building does not offer this room." call _refuse
        };

        private _context = createHashMapFromArray [
            ["orgId", _orgID],
            ["requesterUid", _uid],
            ["requesterIsDefaultOrgCeo", !isNull _player && { toLowerANSI vehicleVarName _player isEqualTo "ceo" }],
            ["price", _entry get "price"],
            ["reputation", _entry get "reputation"]
        ];
        if (_isOffice) then {
            _context set ["site", _entry get "id"];
            _context set ["floor", _floor];
        } else {
            _context set ["upgrade", _entry get "id"];
            _context set ["needs", _entry get "needs"];
            _context set ["needsRooms", _entry get "needsRooms"];
        };

        private _result = _self call ["purchase", [_context]];
        if !(_result get "success") exitWith { _result };

        private _message = if (_isOffice) then {
            format ["Your organization now has an office: %1, floor %2.", _entry get "title", _floor]
        } else {
            format ["%1 added to your headquarters.", _entry get "title"]
        };
        _result set ["message", _message];
        private _memberUids = _result get "memberUids";
        [_memberUids, createHashMap] call EGVAR(org,RequestOrgSync);
        [_memberUids - [_uid], "success", "Headquarters", _message] call EGVAR(org,RequestNotification);
        _result
    }],
    ["revoke", compileFinal {
        // See fnc_revokeOffice. Returns what happened.
        params [["_orgID", "", [""]]];

        ["org:hot:hq_revoke", [_orgID]] call EFUNC(extension,extCall) params ["_raw", "_isSuccess"];
        if (!_isSuccess || { !(_raw isEqualType "") }) exitWith { "The office could not be taken back." };
        if (_raw find "Error:" == 0) exitWith { _raw select [7] };

        EGVAR(org,OrgStore) call ["saveById", [_orgID]];
        private _envelope = fromJSON _raw;
        private _memberUids = _envelope getOrDefault ["memberUids", []];
        [_memberUids, createHashMap] call EGVAR(org,RequestOrgSync);
        [_memberUids, "warning", "Headquarters", "The server took back your organization's office."] call EGVAR(org,RequestNotification);

        private _message = format ["The office of %1 is back on sale.", (_envelope get "org") get "name"];
        ["INFO", _message] call EFUNC(common,log);
        _message
    }],

    // --- Organization app --------------------------------------------------

    ["buildPayload", compileFinal {
        // What the organization app shows for _org. Empty when turned off.
        params [["_org", createHashMap, [createHashMap]]];

        if !(_self get "enabled") exitWith { createHashMap };

        private _headquarters = _org getOrDefault ["headquarters", createHashMap];
        private _owned = _headquarters getOrDefault ["upgrades", createHashMap];
        private _office = createHashMap;
        private _rooms = _self get "upgrades";
        if (_headquarters isNotEqualTo createHashMap) then {
            // Not "find": the office can be on another map.
            private _site = _headquarters getOrDefault ["site", ""];
            private _title = getText (_self call ["setting", [["Locations", _site, "title"]]]);
            _office = createHashMapFromArray [
                ["title", [_title, _site] select (_title isEqualTo "")],
                ["image", getText (_self call ["setting", [["Locations", _site, "image"]]])],
                ["floor", _headquarters getOrDefault ["floor", 0]]
            ];
            // Rooms bought before the list changed stay visible.
            private _offered = _self call ["roomsAt", [_site]];
            _rooms = _rooms select { _x in _offered || { (_owned getOrDefault [_x get "id", 0]) > 0 } };
        };

        private _offices = _self call ["offices", []];
        private _taken = (_offices get "offices") apply { [_x get "site", _x get "floor"] };
        createHashMapFromArray [
            ["status", _offices get "status"],
            ["office", _office],
            ["locations", (_self get "locations") apply {
                private _id = _x get "id";
                createHashMapFromArray [
                    ["id", _id],
                    ["title", _x get "title"],
                    ["description", _x get "description"],
                    ["image", _x get "image"],
                    ["rooms", _x get "rooms"],
                    ["price", _x get "price"],
                    ["reputation", _x get "reputation"],
                    ["floors", (_x get "floors") apply {
                        createHashMapFromArray [["floor", _x], ["free", !([_id, _x] in _taken)]]
                    }]
                ]
            }],
            ["upgrades", _rooms apply {
                private _id = _x get "id";
                createHashMapFromArray [
                    ["id", _id],
                    ["title", _x get "title"],
                    ["description", _x get "description"],
                    ["image", _x get "image"],
                    ["price", _x get "price"],
                    ["reputation", _x get "reputation"],
                    ["needs", _x get "needs"],
                    ["needsRooms", _x get "needsRooms"],
                    ["owned", _owned getOrDefault [_id, 0] > 0]
                ]
            }]
        ]
    }]
]];

GVAR(HeadquartersService)
