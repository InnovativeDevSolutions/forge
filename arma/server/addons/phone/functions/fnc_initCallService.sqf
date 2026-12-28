#include "..\script_component.hpp"

/*
 * Author: IDSolutions
 * Creates the call service (forge_server_phone_CallService). It owns every
 * phone call: who is ringing, who is connected, and the Arma voice channel
 * they talk on. Clients ask it to dial, answer or hang up and are told the
 * result with forge_client_phone_responseCall.
 *
 * Calls live in memory only and are between two players on this server.
 * Its methods must run unscheduled, so two requests can't interleave.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Call service object <HASHMAP OBJECT>
 *
 * Example:
 * [] call forge_server_phone_fnc_initCallService
 *
 * Public: No
 */

// Seconds a call rings before it counts as not answered.
#define RING_TIME 30

#pragma hemtt ignore_variables ["_self"]
GVAR(CallService) = createHashMapObject [[
    ["#type", "ICallService"],
    ["#create", {
        _self set ["calls", createHashMap];
        _self set ["nextId", 1];
        // Voice channels made for earlier calls. Arma has few of them and
        // no way to delete one, so they are used again.
        _self set ["freeChannels", []];
    }],
    ["findCall", {
        // The call a player is in, or an empty hashmap.
        params [["_uid", "", [""]]];

        private _found = createHashMap;
        {
            if (_uid in [_y get "callerUid", _y get "calleeUid"]) exitWith { _found = _y; };
        } forEach (_self get "calls");
        _found
    }],
    ["send", {
        // Tells one player about a call. States: outgoing, incoming, active,
        // ended, and missed (a call that never rang here).
        params [["_unit", objNull, [objNull]], ["_payload", createHashMap, [createHashMap]]];

        if (isNull _unit) exitWith {};
        ["forge_client_phone_responseCall", [_payload], _unit] call CFUNC(targetEvent);
    }],
    ["sendCall", {
        // Tells both players. _states: [caller's state, callee's state].
        params [["_call", createHashMap, [createHashMap]], ["_states", ["", ""], [[]]], ["_reason", "", [""]]];

        private _startedAt = _call get "startedAt";
        private _elapsed = if (_startedAt < 0) then { 0 } else { diag_tickTime - _startedAt };
        {
            _x params ["_own", "_other", "_state"];
            _self call ["send", [_call get (_own + "Unit"), createHashMapFromArray [
                ["id", _call get "id"],
                ["state", _state],
                ["uid", _call get (_other + "Uid")],
                ["phone", _call get (_other + "Phone")],
                ["channel", _call get "channel"],
                ["elapsed", _elapsed],
                ["reason", _reason]
            ]]];
        } forEach [["caller", "callee", _states select 0], ["callee", "caller", _states select 1]];
    }],
    ["refuse", {
        // A dial that never became a call. Id -1 is the client's own dial.
        params [["_unit", objNull, [objNull]], ["_phone", "", [""]], ["_uid", "", [""]], ["_reason", "", [""]]];

        _self call ["send", [_unit, createHashMapFromArray [
            ["id", -1], ["state", "ended"], ["uid", _uid], ["phone", _phone],
            ["channel", 0], ["elapsed", 0], ["reason", _reason]
        ]]];
    }],
    ["dial", {
        params [
            ["_caller", objNull, [objNull]],
            ["_callerPhone", "", [""]],
            ["_calleeUid", "", [""]],
            ["_calleePhone", "", [""]]
        ];

        private _callerUid = getPlayerUID _caller;
        if (_callerUid isEqualTo "") exitWith { false };

        if (_calleeUid isEqualTo "") exitWith {
            _self call ["refuse", [_caller, _calleePhone, "", "unknown"]];
            false
        };
        if (_calleeUid isEqualTo _callerUid) exitWith {
            _self call ["refuse", [_caller, _calleePhone, _calleeUid, "self"]];
            false
        };
        // Someone rang them while they were dialing; that call wins.
        if ((_self call ["findCall", [_callerUid]]) isNotEqualTo createHashMap) exitWith {
            _self call ["refuse", [_caller, _calleePhone, _calleeUid, "busy"]];
            false
        };

        private _callee = [_calleeUid] call EFUNC(common,getPlayer);
        private _isBusy = (_self call ["findCall", [_calleeUid]]) isNotEqualTo createHashMap;
        if (isNull _callee || { !alive _callee } || { _isBusy }) exitWith {
            _self call ["refuse", [_caller, _calleePhone, _calleeUid, ["unavailable", "busy"] select _isBusy]];
            _self call ["send", [_callee, createHashMapFromArray [
                ["id", -1], ["state", "missed"], ["uid", _callerUid], ["phone", _callerPhone],
                ["channel", 0], ["elapsed", 0], ["reason", ""]
            ]]];
            false
        };

        private _id = _self get "nextId";
        _self set ["nextId", _id + 1];
        private _call = createHashMapFromArray [
            ["id", _id],
            ["callerUid", _callerUid],
            ["callerUnit", _caller],
            ["callerPhone", _callerPhone],
            ["calleeUid", _calleeUid],
            ["calleeUnit", _callee],
            ["calleePhone", _calleePhone],
            ["startedAt", -1],
            ["channel", 0]
        ];
        (_self get "calls") set [_id, _call];
        _self call ["sendCall", [_call, ["outgoing", "incoming"]]];

        [{
            params ["_id"];
            private _call = (GVAR(CallService) get "calls") getOrDefault [_id, createHashMap];
            if (_call isEqualTo createHashMap || { (_call get "startedAt") >= 0 }) exitWith {};
            GVAR(CallService) call ["end", [_id, "noAnswer"]];
        }, [_id], RING_TIME] call CFUNC(waitAndExecute);
        true
    }],
    ["answer", {
        params [["_player", objNull, [objNull]], ["_id", -1, [0]]];

        private _uid = getPlayerUID _player;
        private _call = (_self get "calls") getOrDefault [_id, createHashMap];
        if (_uid isEqualTo "" || { _call isEqualTo createHashMap }) exitWith { false };
        if ((_call get "calleeUid") isNotEqualTo _uid || { (_call get "startedAt") >= 0 }) exitWith { false };

        private _channel = _self call ["takeChannel", []];
        if (_channel <= 0) exitWith {
            ["ERROR", "No free voice channel for a phone call. Arma allows a limited number of custom channels, shared with the mission and other mods."] call EFUNC(common,log);
            _self call ["end", [_id, "noLine"]];
            false
        };

        _call set ["channel", _channel];
        _call set ["startedAt", diag_tickTime];
        _channel radioChannelAdd [_call get "callerUnit", _call get "calleeUnit"];
        _self call ["sendCall", [_call, ["active", "active"]]];
        true
    }],
    ["hangUp", {
        // _id -1: a call the player made and cancelled before hearing its id.
        params [["_player", objNull, [objNull]], ["_id", -1, [0]]];

        private _uid = getPlayerUID _player;
        if (_uid isEqualTo "") exitWith { false };
        private _call = _self call ["findCall", [_uid]];
        if (_call isEqualTo createHashMap) exitWith { false };
        if (_id >= 0 && { (_call get "id") isNotEqualTo _id }) exitWith { false };
        if (_id < 0 && { (_call get "callerUid") isNotEqualTo _uid }) exitWith { false };

        private _isDecline = (_call get "startedAt") < 0 && { (_call get "calleeUid") isEqualTo _uid };
        _self call ["end", [_call get "id", ["ended", "declined"] select _isDecline]]
    }],
    ["onDisconnect", {
        params [["_uid", "", [""]]];

        private _call = _self call ["findCall", [_uid]];
        if (_call isEqualTo createHashMap) exitWith { false };
        _self call ["end", [_call get "id", "disconnected"]]
    }],
    ["end", {
        params [["_id", -1, [0]], ["_reason", "ended", [""]]];

        private _call = (_self get "calls") deleteAt _id;
        if (isNil "_call") exitWith { false };

        _self call ["sendCall", [_call, ["ended", "ended"], _reason]];

        private _channel = _call get "channel";
        if (_channel > 0) then {
            private _units = [_call get "callerUnit", _call get "calleeUnit"] select { !isNull _x };
            if (_units isNotEqualTo []) then { _channel radioChannelRemove _units; };
            (_self get "freeChannels") pushBackUnique _channel;
        };
        true
    }],
    ["takeChannel", {
        // A voice channel id with nobody in it, or 0.
        private _free = _self get "freeChannels";
        if (_free isNotEqualTo []) exitWith { _free deleteAt 0 };
        radioChannelCreate [[0.2, 0.78, 0.35, 1], "Phone call", "%UNIT_NAME", []]
    }]
]];

GVAR(CallService)
