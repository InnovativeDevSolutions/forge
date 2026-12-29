#include "..\script_component.hpp"

/*
 * Author: IDSolutions
 * Creates the player's side of phone calls (forge_client_phone_CallService).
 * It asks the server to dial, answer and hang up, follows the call state the
 * server sends back, and runs what goes with it: ringing, voice, the popup
 * shown while the phone is put away, the phone's call screen, and the list
 * of recent calls.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Call service object <HASHMAP OBJECT>
 *
 * Example:
 * [] call forge_client_phone_fnc_initCallService
 *
 * Public: No
 */

if (isNil QGVAR(CallVoice)) then { [] call FUNC(initCallVoice); };

#pragma hemtt ignore_variables ["_self"]
GVAR(CallService) = createHashMapObject [[
    ["#type", "ICallService"],
    ["#create", {
        // The current call, empty when there is none. State is dialing (not
        // confirmed by the server yet), outgoing, incoming or active.
        _self set ["call", createHashMap];
        _self set ["ticker", -1];
        _self set ["tone", ""];
        _self set ["toneId", -1];
        _self set ["toneNext", 0];
    }],

    // --- What the player does ----------------------------------------------

    ["dial", {
        params [["_phone", "", [""]]];

        // Digits only; numbers can arrive formatted.
        _phone = toString ((toArray _phone) select { _x >= 48 && { _x <= 57 } });
        if (_phone isEqualTo "" || { (_self get "call") isNotEqualTo createHashMap }) exitWith { false };
        if (!alive player) exitWith { false };

        _self call ["start", [createHashMapFromArray [
            ["id", -1], ["state", "dialing"], ["uid", ""], ["phone", _phone]
        ]]];
        ["forge_server_phone_requestCall", [player, _phone]] call CFUNC(serverEvent);
        true
    }],
    ["answer", {
        private _call = _self get "call";
        if ((_call getOrDefault ["state", ""]) isNotEqualTo "incoming") exitWith { false };

        ["forge_server_phone_requestAnswerCall", [player, _call get "id"]] call CFUNC(serverEvent);
        true
    }],
    ["hangUp", {
        private _call = _self get "call";
        if (_call isEqualTo createHashMap) exitWith { false };

        ["forge_server_phone_requestHangUpCall", [player, _call get "id"]] call CFUNC(serverEvent);
        // Ends here at once. The server's own message finds no call and is ignored.
        private _reason = ["ended", "declined"] select ((_call get "state") isEqualTo "incoming");
        _self call ["finish", [_reason, true]];
        true
    }],
    ["toggleMute", {
        private _call = _self get "call";
        if ((_call getOrDefault ["state", ""]) isNotEqualTo "active") exitWith { false };

        private _muted = !(_call get "muted");
        _call set ["muted", _muted];
        GVAR(CallVoice) call ["setMuted", [_muted]];
        _self call ["push", []];
        [_call] call FUNC(updateCallPopup);
        true
    }],

    // --- What the server says ----------------------------------------------

    ["onServerState", {
        params [["_payload", createHashMap, [createHashMap]]];

        private _call = _self get "call";
        private _id = _payload getOrDefault ["id", -1];
        // A refused dial has id -1, as has our dial until the server answers.
        private _isCurrent = _call isNotEqualTo createHashMap
            && { (_call get "id") isEqualTo _id }
            && { _id >= 0 || { (_payload getOrDefault ["phone", ""]) isEqualTo (_call get "phone") } };

        switch (_payload getOrDefault ["state", ""]) do {
            case "outgoing": {
                if (
                    (_call getOrDefault ["state", ""]) isEqualTo "dialing"
                    && { (_call get "phone") isEqualTo (_payload getOrDefault ["phone", ""]) }
                ) then {
                    _call set ["id", _id];
                    _call set ["state", "outgoing"];
                    _call set ["uid", _payload get "uid"];
                    _call set ["name", _self call ["nameFor", [_payload get "uid", _payload get "phone"]]];
                    _self call ["setTone", [QGVAR(ringback), 4]];
                    _self call ["push", []];
                } else {
                    // Cancelled before the server had made the call.
                    ["forge_server_phone_requestHangUpCall", [player, _id]] call CFUNC(serverEvent);
                };
            };
            case "incoming": {
                // Replaces a dial of our own the server hasn't got to yet.
                _self call ["start", [createHashMapFromArray [
                    ["id", _id], ["state", "incoming"], ["uid", _payload get "uid"], ["phone", _payload get "phone"]
                ]]];
                _self call ["setTone", [QGVAR(ring), 3]];
            };
            case "active": {
                if (!_isCurrent) exitWith {};
                _call set ["state", "active"];
                _call set ["startedAt", diag_tickTime - (_payload getOrDefault ["elapsed", 0])];
                _self call ["setTone", [""]];
                if (_self call ["hasSound", []]) then { playSoundUI [QGVAR(connected), 1]; };
                GVAR(CallVoice) call ["connect", [_payload getOrDefault ["channel", 0]]];
                _self call ["push", []];
                [_call] call FUNC(updateCallPopup);
            };
            case "ended": {
                if (_isCurrent) then { _self call ["finish", [_payload getOrDefault ["reason", "ended"], false]]; };
            };
            case "missed": {
                _self call ["missed", [_payload get "uid", _payload get "phone"]];
            };
        };
    }],

    // --- The call itself ---------------------------------------------------

    ["start", {
        params [["_call", createHashMap, [createHashMap]]];

        _call set ["name", _self call ["nameFor", [_call get "uid", _call get "phone"]]];
        _call set ["muted", false];
        _call set ["unit", player];
        _call set ["startedAt", -1];
        _call set ["wasOutgoing", (_call get "state") isNotEqualTo "incoming"];
        _self set ["call", _call];
        _self call ["push", []];
        [_call] call FUNC(updateCallPopup);

        if ((_self get "ticker") < 0) then {
            _self set ["ticker", [{ GVAR(CallService) call ["tick", []]; }, 0.25] call CFUNC(addPerFrameHandler)];
        };
    }],
    ["finish", {
        // _isOwn: we ended it, so there is nothing to tell the player.
        params [["_reason", "ended", [""]], ["_isOwn", false, [false]]];

        private _call = _self get "call";
        if (_call isEqualTo createHashMap) exitWith {};

        _self set ["call", createHashMap];
        _self call ["setTone", [""]];
        GVAR(CallVoice) call ["disconnect", []];
        [(_self get "ticker")] call CFUNC(removePerFrameHandler);
        _self set ["ticker", -1];
        [createHashMap] call FUNC(updateCallPopup);
        [false] call FUNC(updateFocus);

        private _state = _call get "state";
        private _duration = if (_state isEqualTo "active") then { round (diag_tickTime - (_call get "startedAt")) } else { 0 };

        if (_state isEqualTo "incoming" && !_isOwn) then {
            _self call ["missed", [_call get "uid", _call get "phone"]];
        } else {
            private _type = ["incoming", "outgoing"] select (_call get "wasOutgoing");
            if (_state isEqualTo "incoming") then { _type = "declined"; };
            _self call ["remember", [_call get "uid", _call get "phone", _type, _duration]];
        };

        if (_state isNotEqualTo "incoming" && { _self call ["hasSound", []] }) then { playSoundUI [QGVAR(ended), 1]; };

        private _text = _self call ["reasonText", [_reason]];
        _self call ["execJS", [format ["window.endCall && window.endCall(%1)", toJSON _text]]];
        if (!_isOwn && { _state isNotEqualTo "incoming" } && { isNull (uiNamespace getVariable ["RscPhone", displayNull]) }) then {
            _self call ["notify", [_call get "name", _text]];
        };
    }],
    ["missed", {
        params [["_uid", "", [""]], ["_phone", "", [""]]];

        _self call ["remember", [_uid, _phone, "missed", 0]];
        _self call ["notify", ["Missed Call", format ["From %1", _self call ["nameFor", [_uid, _phone]]]]];
    }],
    ["remember", {
        params [["_uid", "", [""]], ["_phone", "", [""]], ["_type", "", [""]], ["_duration", 0, [0]]];

        GVAR(PhoneRepository) call ["addCall", [createHashMapFromArray [
            ["uid", _uid], ["phone", _phone], ["type", _type], ["duration", _duration]
        ]]];
        _self call ["pushRecents", []];
    }],
    ["tick", {
        // Only runs during a call.
        private _call = _self get "call";
        if (_call isEqualTo createHashMap) exitWith {};
        // Dying ends the call. A quick respawn shows only as a new unit,
        // which is no longer in the voice channel.
        if (!alive player || { player isNotEqualTo (_call get "unit") }) exitWith { _self call ["hangUp", []]; };

        private _tone = _self get "tone";
        if (_tone isNotEqualTo "" && { diag_tickTime >= (_self get "toneNext") }) then {
            _self set ["toneId", playSoundUI [_tone, 1]];
            _self set ["toneNext", diag_tickTime + (_self get "toneLength")];
        };

        GVAR(CallVoice) call ["update", []];
        [_call] call FUNC(updateCallPopup);
        if ((_call get "state") isEqualTo "active") then { [true] call FUNC(updateFocus); };
    }],
    ["setTone", {
        // Repeats a sound every _length seconds until changed. "" stops it.
        params [["_tone", "", [""]], ["_length", 3, [0]]];

        private _playing = _self get "toneId";
        if (_playing >= 0) then { stopSound _playing; };
        if !(_self call ["hasSound", []]) then { _tone = ""; };
        _self set ["tone", _tone];
        _self set ["toneId", -1];
        _self set ["toneLength", _length];
        _self set ["toneNext", 0];
    }],

    ["updateFocus", {
        [((_self get "call") getOrDefault ["state", ""]) isEqualTo "active"] call FUNC(updateFocus);
    }],

    // --- Helpers -----------------------------------------------------------

    ["notify", {
        params [["_title", "", [""]], ["_text", "", [""]]];

        // Not there until the player's data has loaded.
        if (isNil QEGVAR(notifications,NotificationService)) exitWith {};
        EGVAR(notifications,NotificationService) call ["create", ["info", _title, _text, 5000]];
    }],
    ["hasSound", {
        (GVAR(PhoneRepository) call ["getSetting", ["sound", true]]) isEqualTo true
    }],
    ["nameFor", {
        // A contact's name, else the phone number.
        params [["_uid", "", [""]], ["_phone", "", [""]]];

        private _contacts = player getVariable ["FORGE_Contacts", []];
        private _index = _contacts findIf {
            private _contactUid = _x getOrDefault ["uid", ""];
            (_uid isNotEqualTo "" && { _contactUid isEqualTo _uid })
                || { _phone isNotEqualTo "" && { (_x getOrDefault ["phone", ""]) isEqualTo _phone } }
        };
        if (_index >= 0) exitWith { (_contacts select _index) getOrDefault ["name", _phone] };
        if (_phone isEqualTo "") exitWith { "Unknown number" };
        _phone
    }],
    ["reasonText", {
        params [["_reason", "", [""]]];

        switch (_reason) do {
            case "declined": { "Call declined" };
            case "noAnswer": { "No answer" };
            case "busy": { "Line is busy" };
            case "unavailable": { "Not available right now" };
            case "unknown": { "Number not in service" };
            case "self": { "That is your own number" };
            case "noLine": { "No free line. Try again later" };
            case "disconnected": { "Connection lost" };
            default { "Call ended" };
        }
    }],
    ["execJS", {
        params [["_script", "", [""]]];

        private _control = (uiNamespace getVariable ["RscPhone", displayNull]) displayCtrl 1001;
        if (!isNull _control) then { _control ctrlWebBrowserAction ["ExecJS", _script]; };
    }],
    ["push", {
        // Sends the current call to the phone's page. An ended call goes
        // through endCall instead, with the reason.
        private _call = _self get "call";
        if (_call isEqualTo createHashMap) exitWith {};

        private _startedAt = _call get "startedAt";
        _self call ["execJS", [format ["window.updateCall && window.updateCall(%1)", toJSON createHashMapFromArray [
            ["id", _call get "id"],
            ["state", _call get "state"],
            ["uid", _call get "uid"],
            ["phone", _call get "phone"],
            ["name", _call get "name"],
            ["muted", _call get "muted"],
            ["elapsed", if (_startedAt < 0) then { 0 } else { diag_tickTime - _startedAt }]
        ]]]];
    }],
    ["pushRecents", {
        // Joined, not formatted: format cuts off long text.
        _self call ["execJS", ["window.loadRecentCalls && window.loadRecentCalls("
            + toJSON (GVAR(PhoneRepository) call ["getCalls", []]) + ")"]];
    }]
]];

GVAR(CallService)
