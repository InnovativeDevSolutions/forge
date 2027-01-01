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

// When the prices changed while the player was deciding.
#define VALUE_CHANGED(OLD,NEW) (abs ((NEW) - (OLD)) > (1 max (0.00001 * (NEW))))
#define NEW_VALUE "The value of your office has changed. Look at it again first."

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
    ["roomTexts", compileFinal {
        // What rooms are called at a location when that differs, from its
        // RoomTexts: room -> title, description and image, those that are set.
        params [["_locationID", "", [""]]];

        private _texts = createHashMap;
        {
            private _room = _x get "id";
            private _own = createHashMap;
            {
                private _text = getText (_self call ["setting", [["Locations", _locationID, "RoomTexts", _room, _x]]]);
                if (_text isNotEqualTo "") then { _own set [_x, _text]; };
            } forEach ["title", "description", "image"];
            if (_own isNotEqualTo createHashMap) then { _texts set [_room, _own]; };
        } forEach (_self get "upgrades");
        _texts
    }],

    ["resaleValue", compileFinal {
        // What an organization gets for its office: credit (office and rooms
        // together), rooms (the rooms' part) and dropped (the rooms it pays
        // out). Without _locationID all rooms are sold; with it, only those
        // the building there doesn't offer, the others move along. Empty
        // when there is nothing to sell, or it isn't allowed.
        params [["_org", createHashMap, [createHashMap]], ["_locationID", "", [""]]];

        private _headquarters = _org getOrDefault ["headquarters", createHashMap];
        private _share = (0 max getNumber (_self call ["setting", [["resalePercent"]]]) min 100) / 100;
        if (_headquarters isEqualTo createHashMap || { _share <= 0 }) exitWith { createHashMap };

        // From the settings, not "find": what was bought can be turned off
        // now, or on another map.
        private _value = { round (_share * (0 max getNumber (_self call ["setting", [_this + ["price"]]]))) };

        private _upgrades = _headquarters getOrDefault ["upgrades", createHashMap];
        private _dropped = (keys _upgrades) select { (_upgrades get _x) > 0 };
        if (_locationID isNotEqualTo "") then {
            private _offered = (getArray (_self call ["setting", [["Locations", _locationID, "rooms"]]])) apply { toLowerANSI _x };
            _dropped = [_dropped select { !(toLowerANSI _x in _offered) }, []] select (_offered isEqualTo []);
        };
        private _rooms = 0;
        { _rooms = _rooms + (["Upgrades", _x] call _value); } forEach _dropped;

        // The office the server gave away is worth nothing: the default
        // organization gets it again at the next start.
        private _site = _headquarters getOrDefault ["site", ""];
        private _isGiven = (_org getOrDefault ["id", ""]) isEqualTo "default"
            && { toLowerANSI getText (_self call ["setting", [["defaultOrgLocation"]]]) isEqualTo toLowerANSI _site };
        private _office = [["Locations", _site] call _value, 0] select _isGiven;

        createHashMapFromArray [
            ["credit", _office + _rooms],
            ["rooms", _rooms],
            ["dropped", _dropped]
        ]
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
        // Sends a purchase or sale to the extension and saves the
        // organization.
        params [["_context", createHashMap, [createHashMap]], ["_command", "org:hot:hq_buy", [""]]];

        private _result = createHashMapFromArray [
            ["success", false],
            ["message", "That did not go through. Nothing was changed."],
            ["memberUids", []]
        ];

        [_command, [toJSON _context]] call EFUNC(extension,extCall) params ["_raw", "_isSuccess"];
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
            ["ERROR", format ["The headquarters of organization %1 changed (%2), but the save failed.", _orgID, _command]] call EFUNC(common,log);
        };
        _result
    }],
    ["buy", compileFinal {
        // _upgrade is a room, or "" for an office at _locationID and _floor.
        // Only names come from the player; the price is looked up here.
        // _credit: what the player was told the current office is worth when
        // it is traded in for this one, -1 when it isn't.
        params [
            ["_uid", "", [""]],
            ["_upgrade", "", [""]],
            ["_locationID", "", [""]],
            ["_floor", 0, [0]],
            ["_credit", -1, [0]]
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
        private _org = EGVAR(org,OrgStore) call ["loadById", [_orgID]];
        private _site = "";
        if !(_isOffice) then {
            _site = (_org getOrDefault ["headquarters", createHashMap]) getOrDefault ["site", ""];
        };
        // Without an office, the extension says what is missing.
        if (_site isNotEqualTo "" && { !(_entry in (_self call ["roomsAt", [_site]])) }) exitWith {
            "Your building does not offer this room." call _refuse
        };

        private _isTrade = _isOffice && { _credit >= 0 };
        private _resale = [createHashMap, _self call ["resaleValue", [_org, _entry get "id"]]] select _isTrade;
        if (_isTrade && { _resale isEqualTo createHashMap }) exitWith { "This office can't be traded in." call _refuse };
        if (_isTrade && { VALUE_CHANGED(_credit,_resale get "credit") }) exitWith { NEW_VALUE call _refuse };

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
            if (_isTrade) then {
                _context set ["tradeIn", createHashMapFromArray [["credit", _resale get "credit"], ["dropped", _resale get "dropped"]]];
            };
        } else {
            _context set ["upgrade", _entry get "id"];
            _context set ["needs", _entry get "needs"];
            _context set ["needsRooms", _entry get "needsRooms"];
        };

        private _result = _self call ["purchase", [_context]];
        if !(_result get "success") exitWith { _result };

        // After a trade, everybody leaves the old office.
        GVAR(OfficeService) call [["refresh", "close"] select _isTrade, [_orgID]];

        private _message = if (_isOffice) then {
            format [["Your organization now has an office: %1, floor %2.", "Your organization moved to %1, floor %2."] select _isTrade, _entry get "title", _floor]
        } else {
            private _texts = (_self call ["roomTexts", [_site]]) getOrDefault [_entry get "id", createHashMap];
            format ["%1 added to your headquarters.", _texts getOrDefault ["title", _entry get "title"]]
        };
        _result set ["message", _message];
        private _memberUids = _result get "memberUids";
        [_memberUids, createHashMap] call EGVAR(org,RequestOrgSync);
        [_memberUids - [_uid], "success", "Headquarters", _message] call EGVAR(org,RequestNotification);
        _result
    }],
    ["sell", compileFinal {
        // Sells the office with all its rooms. _credit is what the player was
        // told it is worth.
        params [["_uid", "", [""]], ["_credit", -1, [0]]];

        private _refuse = {
            createHashMapFromArray [["success", false], ["message", _this]]
        };
        if !(_self get "enabled") exitWith { "Headquarters are turned off on this server." call _refuse };

        private _player = [_uid] call EFUNC(common,getPlayer);
        private _orgID = EGVAR(actor,ActorStore) call ["getOrganization", [_uid]];
        private _resale = _self call ["resaleValue", [EGVAR(org,OrgStore) call ["loadById", [_orgID]]]];
        if (_resale isEqualTo createHashMap) exitWith { "This office can't be sold." call _refuse };
        if (VALUE_CHANGED(_credit,_resale get "credit")) exitWith { NEW_VALUE call _refuse };

        private _result = _self call ["purchase", [createHashMapFromArray [
            ["orgId", _orgID],
            ["requesterUid", _uid],
            ["requesterIsDefaultOrgCeo", !isNull _player && { toLowerANSI vehicleVarName _player isEqualTo "ceo" }],
            ["credit", _resale get "credit"]
        ], "org:hot:hq_sell"]];
        if !(_result get "success") exitWith { _result };

        GVAR(OfficeService) call ["close", [_orgID]];

        private _message = "Your organization sold its office.";
        _result set ["message", _message];
        private _memberUids = _result get "memberUids";
        [_memberUids, createHashMap] call EGVAR(org,RequestOrgSync);
        [_memberUids - [_uid], "info", "Headquarters", _message] call EGVAR(org,RequestNotification);
        _result
    }],
    ["revoke", compileFinal {
        // See fnc_revokeOffice. Returns what happened.
        params [["_orgID", "", [""]]];

        ["org:hot:hq_revoke", [_orgID]] call EFUNC(extension,extCall) params ["_raw", "_isSuccess"];
        if (!_isSuccess || { !(_raw isEqualType "") }) exitWith { "The office could not be taken back." };
        if (_raw find "Error:" == 0) exitWith { _raw select [7] };

        EGVAR(org,OrgStore) call ["saveById", [_orgID]];
        GVAR(OfficeService) call ["prune", []];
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
        // Without _canManage only the office and the rooms it has: nothing
        // that is for sale.
        params [["_org", createHashMap, [createHashMap]], ["_canManage", true, [true]]];

        if !(_self get "enabled") exitWith { createHashMap };

        private _headquarters = _org getOrDefault ["headquarters", createHashMap];
        private _owned = _headquarters getOrDefault ["upgrades", createHashMap];
        private _office = createHashMap;
        private _offered = [];
        if (_headquarters isNotEqualTo createHashMap) then {
            // Not "find": the office can be on another map.
            private _site = _headquarters getOrDefault ["site", ""];
            private _title = getText (_self call ["setting", [["Locations", _site, "title"]]]);
            _office = createHashMapFromArray [
                ["title", [_title, _site] select (_title isEqualTo "")],
                ["image", getText (_self call ["setting", [["Locations", _site, "image"]]])],
                ["floor", _headquarters getOrDefault ["floor", 0]],
                ["entrance", GVAR(OfficeService) call ["entranceGrid", [_site]]],
                ["roomTexts", _self call ["roomTexts", [_site]]]
            ];
            _offered = _self call ["roomsAt", [_site]];
        };

        private _offices = _self call ["offices", []];
        if !(_canManage) exitWith {
            private _rooms = (_self get "upgrades") select { _owned getOrDefault [_x get "id", 0] > 0 };
            createHashMapFromArray [
                ["status", _offices get "status"],
                ["office", _office],
                ["resale", createHashMap],
                ["locations", []],
                ["upgrades", _rooms apply {
                    createHashMapFromArray [
                        ["id", _x get "id"],
                        ["title", _x get "title"],
                        ["description", _x get "description"],
                        ["image", _x get "image"],
                        ["owned", true]
                    ]
                }]
            ]
        };

        private _taken = (_offices get "offices") apply { [_x get "site", _x get "floor"] };
        createHashMapFromArray [
            ["status", _offices get "status"],
            ["office", _office],
            // What selling the office pays; empty when it can't be sold.
            ["resale", _self call ["resaleValue", [_org]]],
            ["locations", (_self get "locations") apply {
                private _id = _x get "id";
                createHashMapFromArray [
                    ["id", _id],
                    ["title", _x get "title"],
                    ["description", _x get "description"],
                    ["image", _x get "image"],
                    ["rooms", _x get "rooms"],
                    ["roomTexts", _self call ["roomTexts", [_id]]],
                    ["price", _x get "price"],
                    ["reputation", _x get "reputation"],
                    // The same when it is traded in for an office here.
                    ["tradeIn", _self call ["resaleValue", [_org, _id]]],
                    ["floors", (_x get "floors") apply {
                        createHashMapFromArray [["floor", _x], ["free", !([_id, _x] in _taken)]]
                    }]
                ]
            }],
            ["upgrades", (_self get "upgrades") apply {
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
                    // In the building of the office, if there is one.
                    ["offered", _x in _offered],
                    ["owned", _owned getOrDefault [_id, 0] > 0]
                ]
            }]
        ]
    }]
]];

GVAR(HeadquartersService)
