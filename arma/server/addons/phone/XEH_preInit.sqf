#include "script_component.hpp"

// Only the server runs the server mod, also when a player who joins has it loaded.
if (!isServer) exitWith {};

PREP_RECOMPILE_START;
#include "XEH_PREP.hpp"
PREP_RECOMPILE_END;

// private _category = [QUOTE(MOD_NAME), LLSTRING(displayName)];

if (isNil QGVAR(PhoneStore)) then { [] call FUNC(initPhoneStore); true };
if (isNil QGVAR(CallService)) then { [] call FUNC(initCallService); true };

// Every phone request reads or writes forge-webapi. The handlers run spawned so
// the store's extension calls (async mode in extCall) wait for the API off the
// game thread instead of freezing the server for the length of the request.

// Contact Management Events
[QGVAR(requestInitPhone), { _this spawn {
    params [["_uid", "", [""]], ["_data", createHashMap, [createHashMap]]];

    if (_uid isEqualTo "") exitWith { diag_log "[FORGE:Server:Phone] Empty UID provided to requestInitPhone"; };

    GVAR(PhoneStore) call ["init", [_uid]];
}; }] call CFUNC(addEventHandler);

[QGVAR(requestAddContact), { _this spawn {
    params [["_uid", "", [""]], ["_contactUid", "", [""]], ["_player", objNull, [objNull]]];

    if (_uid isEqualTo "" || _contactUid isEqualTo "") exitWith { diag_log "[FORGE:Server:Phone] Invalid parameters for requestAddContact"; };

    private _result = GVAR(PhoneStore) call ["addContact", [_uid, _contactUid]];

    if (!isNull _player) then { ["forge_client_phone_responseAddContact", [_result], _player] call CFUNC(targetEvent); };
}; }] call CFUNC(addEventHandler);

[QGVAR(requestAddContactByPhone), { _this spawn {
    params [["_uid", "", [""]], ["_phoneNumber", "", [""]], ["_player", objNull, [objNull]]];

    if (_uid isEqualTo "" || _phoneNumber isEqualTo "") exitWith { diag_log "[FORGE:Server:Phone] Invalid parameters for requestAddContactByPhone"; };

    private _result = GVAR(PhoneStore) call ["addContactByPhone", [_uid, _phoneNumber]];

    if (!isNull _player) then { ["forge_client_phone_responseAddContactByPhone", [_result, _phoneNumber], _player] call CFUNC(targetEvent); };
}; }] call CFUNC(addEventHandler);

[QGVAR(requestAddContactByEmail), { _this spawn {
    params [["_uid", "", [""]], ["_email", "", [""]], ["_player", objNull, [objNull]]];

    if (_uid isEqualTo "" || _email isEqualTo "") exitWith { diag_log "[FORGE:Server:Phone] Invalid parameters for requestAddContactByEmail"; };

    private _result = GVAR(PhoneStore) call ["addContactByEmail", [_uid, _email]];

    if (!isNull _player) then { ["forge_client_phone_responseAddContactByEmail", [_result, _email], _player] call CFUNC(targetEvent); };
}; }] call CFUNC(addEventHandler);

[QGVAR(requestRemoveContact), { _this spawn {
    params [["_uid", "", [""]], ["_contactUid", "", [""]], ["_player", objNull, [objNull]]];

    if (_uid isEqualTo "" || _contactUid isEqualTo "") exitWith { diag_log "[FORGE:Server:Phone] Invalid parameters for requestRemoveContact"; };

    private _result = GVAR(PhoneStore) call ["removeContact", [_uid, _contactUid]];

    if (!isNull _player) then { ["forge_client_phone_responseRemoveContact", [_result, _contactUid], _player] call CFUNC(targetEvent); };
}; }] call CFUNC(addEventHandler);

[QGVAR(requestRefreshContacts), { _this spawn {
    params [["_uid", "", [""]], ["_player", objNull, [objNull]]];

    if (_uid isEqualTo "") exitWith { diag_log "[FORGE:Server:Phone] Empty UID provided to requestRefreshContacts"; };

    private _contacts = GVAR(PhoneStore) call ["refreshContacts", [_uid]];

    if (!isNull _player) then { ["forge_client_phone_responseRefreshContacts", [_contacts], _player] call CFUNC(targetEvent); };
}; }] call CFUNC(addEventHandler);

[QGVAR(requestGetContacts), { _this spawn {
    params [["_uid", "", [""]], ["_player", objNull, [objNull]]];

    if (_uid isEqualTo "") exitWith { diag_log "[FORGE:Server:Phone] Empty UID provided to requestGetContacts"; };

    private _contactUids = GVAR(PhoneStore) call ["getContacts", [_uid]];

    if (!isNull _player) then { ["forge_client_phone_responseGetContacts", [_contactUids], _player] call CFUNC(targetEvent); };
}; }] call CFUNC(addEventHandler);

// Messaging Events
[QGVAR(requestSendMessage), { _this spawn {
    params [["_fromUid", "", [""]], ["_toUid", "", [""]], ["_message", "", [""]], ["_player", objNull, [objNull]]];

    if (_fromUid isEqualTo "" || _toUid isEqualTo "" || _message isEqualTo "") exitWith {
        diag_log "[FORGE:Server:Phone] Invalid parameters for requestSendMessage";
    };

    private _messageObj = GVAR(PhoneStore) call ["sendMessage", [_fromUid, _toUid, _message]];
    private _success = _messageObj isEqualType createHashMap && { _messageObj isNotEqualTo createHashMap };

    if (!isNull _player) then {
        ["forge_client_phone_responseSendMessage", [_success], _player] call CFUNC(targetEvent);
        if (_success) then {
            ["forge_client_phone_responseMessageSent", [_messageObj], _player] call CFUNC(targetEvent);
        };
    };

    private _recipient = [_toUid] call EFUNC(common,getPlayer);
    if (_success && { _toUid isNotEqualTo _fromUid } && { !isNull _recipient }) then {
        ["forge_client_phone_responseMessageReceived", [_messageObj], _recipient] call CFUNC(targetEvent);
    };
}; }] call CFUNC(addEventHandler);

[QGVAR(requestGetMessages), { _this spawn {
    params [["_uid", "", [""]], ["_player", objNull, [objNull]]];

    if (_uid isEqualTo "") exitWith { diag_log "[FORGE:Server:Phone] Empty UID provided to requestGetMessages"; };

    private _messages = GVAR(PhoneStore) call ["getMessages", [_uid]];

    if (!isNull _player) then { ["forge_client_phone_responseGetMessages", [_messages], _player] call CFUNC(targetEvent); };
}; }] call CFUNC(addEventHandler);

[QGVAR(requestGetMessageThread), { _this spawn {
    params [["_uid", "", [""]], ["_otherUid", "", [""]], ["_player", objNull, [objNull]]];

    if (_uid isEqualTo "" || _otherUid isEqualTo "") exitWith {
        diag_log "[FORGE:Server:Phone] Invalid parameters for requestGetMessageThread";
    };

    private _messages = GVAR(PhoneStore) call ["getMessageThread", [_uid, _otherUid]];

    if (!isNull _player) then { ["forge_client_phone_responseGetMessageThread", [_messages, _otherUid], _player] call CFUNC(targetEvent); };
}; }] call CFUNC(addEventHandler);

[QGVAR(requestMarkMessageRead), { _this spawn {
    params [["_uid", "", [""]], ["_messageId", "", [""]], ["_player", objNull, [objNull]]];

    if (_uid isEqualTo "" || _messageId isEqualTo "") exitWith {
        diag_log "[FORGE:Server:Phone] Invalid parameters for requestMarkMessageRead";
    };

    private _result = GVAR(PhoneStore) call ["markMessageRead", [_uid, _messageId]];

    if (!isNull _player) then { ["forge_client_phone_responseMarkMessageRead", [_result, _messageId], _player] call CFUNC(targetEvent); };
}; }] call CFUNC(addEventHandler);

[QGVAR(requestDeleteMessage), { _this spawn {
    params [["_uid", "", [""]], ["_messageId", "", [""]], ["_player", objNull, [objNull]]];

    if (_uid isEqualTo "" || _messageId isEqualTo "") exitWith {
        diag_log "[FORGE:Server:Phone] Invalid parameters for requestDeleteMessage";
    };

    private _result = GVAR(PhoneStore) call ["deleteMessage", [_uid, _messageId]];

    if (!isNull _player) then { ["forge_client_phone_responseDeleteMessage", [_result, _messageId], _player] call CFUNC(targetEvent); };
}; }] call CFUNC(addEventHandler);

// Email Events
[QGVAR(requestSendEmail), { _this spawn {
    params [["_fromUid", "", [""]], ["_toUid", "", [""]], ["_subject", "", [""]], ["_body", "", [""]], ["_player", objNull, [objNull]]];
    if (_subject isEqualTo "") then { _subject = "No subject"; };

    if (_fromUid isEqualTo "" || _toUid isEqualTo "" || _body isEqualTo "") exitWith {
        diag_log "[FORGE:Server:Phone] Invalid parameters for requestSendEmail";
        if (!isNull _player) then { ["forge_client_phone_responseSendEmail", [false], _player] call CFUNC(targetEvent); };
    };

    // Players send as themselves only, never as "system:..." or another uid.
    if (isNull _player || { getPlayerUID _player isNotEqualTo _fromUid }) exitWith {
        ["WARNING", format ["Email from %1 refused: the sender does not match the player.", _fromUid]] call EFUNC(common,log);
        if (!isNull _player) then { ["forge_client_phone_responseSendEmail", [false], _player] call CFUNC(targetEvent); };
    };

    private _emailObj = GVAR(PhoneStore) call ["sendEmail", [_fromUid, _toUid, _subject, _body]];
    private _success = _emailObj isEqualType createHashMap && { _emailObj isNotEqualTo createHashMap };

    if (!isNull _player) then {
        ["forge_client_phone_responseSendEmail", [_success], _player] call CFUNC(targetEvent);
        if (_success) then {
            ["forge_client_phone_responseEmailSent", [_emailObj], _player] call CFUNC(targetEvent);
        };
    };

    private _recipient = [_toUid] call EFUNC(common,getPlayer);
    if (_success && { _toUid isNotEqualTo _fromUid } && { !isNull _recipient }) then {
        ["forge_client_phone_responseEmailReceived", [_emailObj], _recipient] call CFUNC(targetEvent);
    };
}; }] call CFUNC(addEventHandler);

[QGVAR(requestGetEmails), { _this spawn {
    params [["_uid", "", [""]], ["_player", objNull, [objNull]]];

    if (_uid isEqualTo "") exitWith { diag_log "[FORGE:Server:Phone] Empty UID provided to requestGetEmails"; };

    private _emails = GVAR(PhoneStore) call ["getEmails", [_uid]];

    if (!isNull _player) then { ["forge_client_phone_responseGetEmails", [_emails], _player] call CFUNC(targetEvent); };
}; }] call CFUNC(addEventHandler);

// Names for senders and recipients the client does not know: not a contact and
// not online.
[QGVAR(requestPlayerNames), { _this spawn {
    params [["_uids", [], [[]]], ["_player", objNull, [objNull]]];

    if (isNull _player) exitWith {};

    private _names = createHashMap;
    {
        if !(_x isEqualType "") then { continue; };
        private _name = EGVAR(actor,ActorStore) call ["getName", [_x]];
        if (_name isNotEqualTo "") then { _names set [_x, _name]; };
    } forEach (_uids select [0, 25]);

    ["forge_client_phone_responsePlayerNames", [_names], _player] call CFUNC(targetEvent);
}; }] call CFUNC(addEventHandler);

[QGVAR(requestMarkEmailRead), { _this spawn {
    params [["_uid", "", [""]], ["_emailId", "", [""]], ["_player", objNull, [objNull]]];

    if (_uid isEqualTo "" || _emailId isEqualTo "") exitWith {
        diag_log "[FORGE:Server:Phone] Invalid parameters for requestMarkEmailRead";
    };

    private _result = GVAR(PhoneStore) call ["markEmailRead", [_uid, _emailId]];

    if (!isNull _player) then { ["forge_client_phone_responseMarkEmailRead", [_result, _emailId], _player] call CFUNC(targetEvent); };
}; }] call CFUNC(addEventHandler);

[QGVAR(requestDeleteEmail), { _this spawn {
    params [["_uid", "", [""]], ["_emailId", "", [""]], ["_player", objNull, [objNull]]];

    if (_uid isEqualTo "" || _emailId isEqualTo "") exitWith {
        diag_log "[FORGE:Server:Phone] Invalid parameters for requestDeleteEmail";
    };

    private _result = GVAR(PhoneStore) call ["deleteEmail", [_uid, _emailId]];

    if (!isNull _player) then { ["forge_client_phone_responseDeleteEmail", [_result, _emailId], _player] call CFUNC(targetEvent); };
}; }] call CFUNC(addEventHandler);

// Call Events
[QGVAR(requestCall), { _this spawn {
    params [["_player", objNull, [objNull]], ["_phone", "", [""]]];

    private _uid = getPlayerUID _player;
    if (_uid isEqualTo "" || { _phone isEqualTo "" }) exitWith { diag_log "[FORGE:Server:Phone] Invalid parameters for requestCall"; };

    // Looking up numbers can wait on the extension; the call itself is
    // made unscheduled.
    private _callerPhone = EGVAR(actor,ActorStore) call ["getFieldOrDefault", [_uid, "phone_number", ""]];
    private _calleeUid = GVAR(ContactStore) call ["resolveUidByActorField", ["phone_number", _phone, _uid]];
    if !(_callerPhone isEqualType "") then { _callerPhone = ""; };
    isNil { GVAR(CallService) call ["dial", [_player, _callerPhone, _calleeUid, _phone]]; };
}; }] call CFUNC(addEventHandler);

[QGVAR(requestAnswerCall), {
    params [["_player", objNull, [objNull]], ["_id", -1, [0]]];
    GVAR(CallService) call ["answer", [_player, _id]];
}] call CFUNC(addEventHandler);

[QGVAR(requestHangUpCall), {
    params [["_player", objNull, [objNull]], ["_id", -1, [0]]];
    GVAR(CallService) call ["hangUp", [_player, _id]];
}] call CFUNC(addEventHandler);

addMissionEventHandler ["PlayerDisconnected", {
    params ["", "_uid"];
    GVAR(CallService) call ["onDisconnect", [_uid]];
}];

// Cleanup Event
[QGVAR(requestRemovePhone), { _this spawn {
    params [["_uid", "", [""]], ["_player", objNull, [objNull]]];

    if (_uid isEqualTo "") exitWith { diag_log "[FORGE:Server:Phone] Empty UID provided to requestRemovePhone"; };

    private _result = GVAR(PhoneStore) call ["remove", [_uid]];

    if (!isNull _player) then { ["forge_client_phone_responseRemovePhone", [_result], _player] call CFUNC(targetEvent); };
}; }] call CFUNC(addEventHandler);
