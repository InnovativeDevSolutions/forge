#include "..\script_component.hpp"

#pragma hemtt ignore_variables ["_self"]

/*
 * Author: IDSolutions
 * Initialize phone repository
 *
 * The repository is the only code that reads or writes the phone's
 * profileNamespace variables (notes, calendar events, world clocks, alarms,
 * recent calls, theme and settings). Each change is written with saveProfileNamespace, so
 * it survives a crash or Alt+F4 and not only a normal game exit.
 *
 * Arguments:
 * N/A
 *
 * Return Value:
 * Phone repository object
 *
 * Examples:
 * [] call forge_client_phone_fnc_initRepository
 *
 * Public: Yes
 */

GVAR(PhoneRepository) = createHashMapObject [[
    ["#type", "IPhoneRepository"],
    ["#create", {
        _self set ["uid", getPlayerUID player];
        _self set ["notes", createHashMap];
        _self set ["events", []];
        _self set ["worldClocks", []];
        _self set ["alarms", []];
        _self set ["calls", []];
        _self set ["darkMode", true];
        _self set ["isLoaded", false];
        _self set ["lastSave", time];

        private _settings = createHashMap;
        _settings set ["theme", "light"];
        _settings set ["notifications", true];
        _settings set ["sound", true];
        _settings set ["vibration", true];
        _self set ["settings", _settings];
    }],
    ["init", {
        // Copies, so nothing else holding the profile's arrays can change ours.
        _self set ["notes", +(profileNamespace getVariable ["FORGE_Phone_Notes", createHashMap])];
        _self set ["events", +(profileNamespace getVariable ["FORGE_Phone_Events", []])];
        _self set ["worldClocks", +(profileNamespace getVariable ["FORGE_Phone_WorldClocks", []])];
        _self set ["alarms", +(profileNamespace getVariable ["FORGE_Phone_Alarms", []])];
        _self set ["calls", +(profileNamespace getVariable ["FORGE_Phone_Calls", []])];
        _self set ["darkMode", profileNamespace getVariable ["FORGE_Phone_isDark", true]];

        private _settings = _self get "settings";
        {
            _settings set [_x, _y];
        } forEach (profileNamespace getVariable ["FORGE_Phone_Settings", createHashMap]);

        _self set ["isLoaded", true];

        systemChat format ["Phone loaded for %1", name player];
        diag_log "[FORGE:Client:Phone] Phone Repository Initialized!";
    }],
    ["ensureLoaded", {
        // A change made before init would otherwise save empty data over the profile.
        if !(_self get "isLoaded") then { _self call ["init", []]; };
    }],
    ["_padString", {
        params [["_number", 0, [0]], ["_length", 0, [0]]];

        private _str = str _number;
        while { count _str < _length } do { _str = "0" + _str };
        _str
    }],
    ["save", {
        params [["_sync", true, [false]]];

        _self call ["ensureLoaded", []];

        profileNamespace setVariable ["FORGE_Phone_Notes", _self get "notes"];
        profileNamespace setVariable ["FORGE_Phone_Events", _self get "events"];
        profileNamespace setVariable ["FORGE_Phone_WorldClocks", _self get "worldClocks"];
        profileNamespace setVariable ["FORGE_Phone_Alarms", _self get "alarms"];
        profileNamespace setVariable ["FORGE_Phone_Calls", _self get "calls"];
        profileNamespace setVariable ["FORGE_Phone_isDark", _self get "darkMode"];
        profileNamespace setVariable ["FORGE_Phone_Settings", _self get "settings"];

        if (_sync) then { saveProfileNamespace; };
        _self set ["lastSave", time];
    }],
    ["sync", {
        params [["_data", createHashMap, [createHashMap]]];
        if (_data isEqualTo createHashMap) exitWith { diag_log "[FORGE:Client:Phone] Empty data received for sync, skipping."; };
    }],
    ["_upsertById", {
        // Replaces the entry with the same id in the list, or appends it.
        params [["_key", "", [""]], ["_data", createHashMap, [createHashMap]]];

        private _id = _data getOrDefault ["id", ""];
        if (_id isEqualTo "") exitWith { false };

        _self call ["ensureLoaded", []];
        private _list = _self get _key;
        private _index = _list findIf { (_x getOrDefault ["id", ""]) isEqualTo _id };
        if (_index >= 0) then { _list set [_index, _data]; } else { _list pushBack _data; };

        _self call ["save", []];
        true
    }],
    ["_deleteById", {
        params [["_key", "", [""]], ["_id", "", [""]]];
        if (_id isEqualTo "") exitWith { false };

        _self call ["ensureLoaded", []];
        private _list = _self get _key;
        private _index = _list findIf { (_x getOrDefault ["id", ""]) isEqualTo _id };
        if (_index < 0) exitWith { false };

        _list deleteAt _index;
        _self call ["save", []];
        true
    }],

    // Notes
    ["addNote", {
        params [["_data", createHashMap, [createHashMap]]];

        private _noteId = _data getOrDefault ["id", ""];
        if (_noteId isEqualTo "") exitWith { false };

        _self call ["ensureLoaded", []];
        (_self get "notes") set [_noteId, _data];
        _self call ["save", []];

        diag_log format ["[FORGE:Client:Phone] Saved note [ID: %1]", _noteId];
        true
    }],
    ["updateNote", {
        params [["_data", createHashMap, [createHashMap]]];

        private _noteId = _data getOrDefault ["id", ""];
        _self call ["ensureLoaded", []];
        if (_noteId isEqualTo "" || { !(_noteId in (_self get "notes")) }) exitWith { false };

        _self call ["addNote", [_data]]
    }],
    ["deleteNote", {
        params [["_noteId", "", [""]]];
        if (_noteId isEqualTo "") exitWith { false };

        _self call ["ensureLoaded", []];
        private _notes = _self get "notes";
        if !(_noteId in _notes) exitWith { false };

        _notes deleteAt _noteId;
        _self call ["save", []];

        diag_log format ["[FORGE:Client:Phone] Deleted note [ID: %1]", _noteId];
        true
    }],
    ["getNote", {
        params [["_noteId", "", [""]], ["_default", nil]];

        _self call ["ensureLoaded", []];
        (_self get "notes") getOrDefault [_noteId, _default];
    }],
    ["getAllNotes", {
        _self call ["ensureLoaded", []];
        values (_self get "notes")
    }],

    // Settings
    ["get", {
        params [["_key", "", [""]], ["_default", nil, [[], "", 0, false, createHashMap]]];

        _self call ["getSetting", [_key, _default]]
    }],
    ["setSetting", {
        params [["_key", "", [""]], ["_value", nil]];
        if (_key isEqualTo "") exitWith { false };

        _self call ["ensureLoaded", []];
        (_self get "settings") set [_key, _value];
        _self call ["save", []];
        true
    }],
    ["getSetting", {
        params [["_key", "", [""]], ["_default", nil]];

        _self call ["ensureLoaded", []];
        (_self get "settings") getOrDefault [_key, _default];
    }],
    ["getAllSettings", {
        _self call ["ensureLoaded", []];
        _self get "settings";
    }],

    // Theme
    ["isDark", {
        _self call ["ensureLoaded", []];
        _self get "darkMode"
    }],
    ["setDark", {
        params [["_isDark", true, [false]]];

        _self call ["ensureLoaded", []];
        _self set ["darkMode", _isDark];
        _self call ["save", []];
        // Open screens that follow the phone (such as notifications) change with it.
        call EFUNC(common,refreshUITheme);
        true
    }],

    // Calendar events
    ["addEvent", {
        params [["_eventData", createHashMap, [createHashMap]]];

        private _saved = _self call ["_upsertById", ["events", _eventData]];
        if (_saved) then {
            diag_log format ["[FORGE:Client:Phone] Saved event [ID: %1]. Total events: %2", _eventData get "id", count (_self get "events")];
        };
        _saved
    }],
    ["updateEvent", {
        params [["_eventData", createHashMap, [createHashMap]]];

        private _eventId = _eventData getOrDefault ["id", ""];
        _self call ["ensureLoaded", []];
        if ((_self get "events") findIf { (_x getOrDefault ["id", ""]) isEqualTo _eventId } < 0) exitWith { false };

        _self call ["addEvent", [_eventData]]
    }],
    ["deleteEvent", {
        params [["_eventId", "", [""]]];

        private _deleted = _self call ["_deleteById", ["events", _eventId]];
        diag_log format ["[FORGE:Client:Phone] Delete event [ID: %1]: %2", _eventId, ["not found", "deleted"] select _deleted];
        _deleted
    }],
    ["getEvent", {
        params [["_eventId", "", [""]], ["_default", nil]];

        _self call ["ensureLoaded", []];
        private _events = _self get "events";
        private _index = _events findIf { (_x getOrDefault ["id", ""]) isEqualTo _eventId };
        if (_index >= 0) then { _events select _index } else { _default };
    }],
    ["getAllEvents", {
        _self call ["ensureLoaded", []];
        _self get "events";
    }],
    ["getEventsByDate", {
        params [["_date", "", [""]]];

        _self call ["ensureLoaded", []];
        (_self get "events") select {
            private _eventStartTime = _x getOrDefault ["startTime", ""];
            ((_eventStartTime splitString "T") param [0, ""]) isEqualTo _date
        }
    }],
    ["clearAllEvents", {
        _self call ["ensureLoaded", []];
        _self set ["events", []];
        _self call ["save", []];
        diag_log "[FORGE:Client:Phone] Cleared all events";
        true
    }],
    ["getEventsForToday", {
        private _currentTime = systemTimeUTC;
        private _todayDate = format ["%1-%2-%3",
            _currentTime select 0,
            _self call ["_padString", [(_currentTime select 1), 2]],
            _self call ["_padString", [(_currentTime select 2), 2]]
        ];

        _self call ["getEventsByDate", [_todayDate]]
    }],

    // Recent calls, newest first
    ["getCalls", {
        _self call ["ensureLoaded", []];
        _self get "calls";
    }],
    ["addCall", {
        // _data: uid, phone, type (outgoing, incoming, missed, declined) and
        // duration in seconds. The time is added here, in UTC.
        params [["_data", createHashMap, [createHashMap]]];

        _self call ["ensureLoaded", []];
        (systemTimeUTC apply { _self call ["_padString", [_x, 2]] }) params ["_year", "_month", "_day", "_hour", "_minute", "_second"];
        _data set ["at", format ["%1-%2-%3T%4:%5:%6Z", _year, _month, _day, _hour, _minute, _second]];

        private _calls = [_data] + (_self get "calls");
        _self set ["calls", _calls select [0, 50]];
        _self call ["save", []];
        true
    }],
    ["clearCalls", {
        _self call ["ensureLoaded", []];
        _self set ["calls", []];
        _self call ["save", []];
        true
    }],

    // World clocks
    ["getWorldClocks", {
        _self call ["ensureLoaded", []];
        _self get "worldClocks";
    }],
    ["addWorldClock", {
        params [["_clockData", createHashMap, [createHashMap]]];

        private _clockId = _clockData getOrDefault ["id", ""];
        private _timezone = _clockData getOrDefault ["timezone", ""];
        if (_clockId isEqualTo "") exitWith { false };

        _self call ["ensureLoaded", []];
        private _clocks = _self get "worldClocks";
        private _exists = _clocks findIf {
            (_x getOrDefault ["id", ""]) isEqualTo _clockId || { (_x getOrDefault ["timezone", ""]) isEqualTo _timezone }
        } >= 0;
        if (_exists) exitWith {
            diag_log format ["[FORGE:Client:Phone] World clock already exists: %1 [ID: %2]. Skipping duplicate.", _timezone, _clockId];
            false
        };

        _clocks pushBack _clockData;
        _self call ["save", []];

        diag_log format ["[FORGE:Client:Phone] Added world clock: %1 [ID: %2]. Total clocks: %3", _timezone, _clockId, count _clocks];
        true
    }],
    ["deleteWorldClock", {
        params [["_clockId", "", [""]]];

        private _deleted = _self call ["_deleteById", ["worldClocks", _clockId]];
        diag_log format ["[FORGE:Client:Phone] Delete world clock [ID: %1]: %2", _clockId, ["not found", "deleted"] select _deleted];
        _deleted
    }],

    // Alarms
    ["getAlarms", {
        _self call ["ensureLoaded", []];
        _self get "alarms";
    }],
    ["saveAlarm", {
        params [["_alarmData", createHashMap, [createHashMap]]];

        private _saved = _self call ["_upsertById", ["alarms", _alarmData]];
        if (_saved) then {
            diag_log format ["[FORGE:Client:Phone] Saved alarm %1 at %2 [ID: %3]. Total alarms: %4", _alarmData getOrDefault ["label", ""], _alarmData getOrDefault ["time", ""], _alarmData get "id", count (_self get "alarms")];
        };
        _saved
    }],
    ["deleteAlarm", {
        params [["_alarmId", "", [""]]];

        private _deleted = _self call ["_deleteById", ["alarms", _alarmId]];
        diag_log format ["[FORGE:Client:Phone] Delete alarm [ID: %1]: %2", _alarmId, ["not found", "deleted"] select _deleted];
        _deleted
    }],
    ["toggleAlarm", {
        params [["_alarmId", "", [""]]];

        _self call ["ensureLoaded", []];
        private _alarms = _self get "alarms";
        private _index = _alarms findIf { (_x getOrDefault ["id", ""]) isEqualTo _alarmId };
        if (_index < 0) exitWith { false };

        private _alarm = _alarms select _index;
        private _enabled = !(_alarm getOrDefault ["enabled", false]);
        _alarm set ["enabled", _enabled];
        _self call ["save", []];

        diag_log format ["[FORGE:Client:Phone] Toggled alarm [ID: %1] to %2", _alarmId, _enabled];
        true
    }]
]];

GVAR(PhoneRepository)
