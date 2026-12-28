#include "..\script_component.hpp"

/*
 * Author: IDSolutions
 * Creates the voice side of phone calls using Arma's own voice chat. Each
 * call has a custom radio channel only its two players are in; this selects
 * it for the length of the call, and they talk with their normal push to
 * talk key. The player can still switch to another channel and back.
 *
 * Another voice system can take its place by offering the same methods:
 * connect [channel], disconnect [], setMuted [bool] and update [].
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Call voice object <HASHMAP OBJECT>
 *
 * Example:
 * [] call forge_client_phone_fnc_initCallVoice
 *
 * Public: No
 */

#pragma hemtt ignore_variables ["_self"]
GVAR(CallVoice) = createHashMapObject [[
    ["#type", "IArmaCallVoice"],
    ["#create", {
        _self set ["channel", -1];
        _self set ["previous", -1];
        _self set ["selectUntil", -1];
        _self set ["muted", false];
        _self set ["micOff", false];
    }],
    ["connect", {
        // radioChannelCreate counts from 1; the channel numbers used by the
        // commands below are 6-15 and 26-65.
        params [["_channelId", 0, [0]]];

        if (_channelId <= 0) exitWith {};
        private _channel = _channelId + ([5, 15] select (_channelId > 10));

        _self set ["previous", currentChannel];
        _self set ["channel", _channel];
        _self set ["muted", false];
        _self set ["micOff", false];
        _channel enableChannel [true, true];
        // The server's change of members takes a moment to arrive.
        _self set ["selectUntil", diag_tickTime + 5];
        _self call ["update", []];
    }],
    ["update", {
        private _channel = _self get "channel";
        if (_channel < 0) exitWith {};

        if (diag_tickTime < (_self get "selectUntil")) then {
            if (currentChannel isEqualTo _channel || { setCurrentChannel _channel }) then {
                // Selected once; from here the player may change channel.
                if (currentChannel isEqualTo _channel) then { _self set ["selectUntil", -1]; };
            };
        };

        private _micOff = (_self get "muted")
            || { player getVariable ["ACE_isUnconscious", false] }
            || { lifeState player isEqualTo "INCAPACITATED" };
        if (_micOff isNotEqualTo (_self get "micOff")) then {
            _self set ["micOff", _micOff];
            _channel enableChannel [true, !_micOff];
        };
    }],
    ["setMuted", {
        params [["_muted", false, [false]]];

        _self set ["muted", _muted];
        _self call ["update", []];
    }],
    ["disconnect", {
        private _channel = _self get "channel";
        if (_channel < 0) exitWith {};

        // Another call can be given this channel later.
        _channel enableChannel [true, true];
        if (currentChannel isEqualTo _channel) then {
            private _previous = _self get "previous";
            if (_previous < 0 || { !(setCurrentChannel _previous) }) then { setCurrentChannel 5; };
        };
        _self set ["channel", -1];
        _self set ["selectUntil", -1];
    }]
]];

GVAR(CallVoice)
