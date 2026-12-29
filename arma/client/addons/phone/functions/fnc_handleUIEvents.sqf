#include "..\script_component.hpp"

/*
 * Author: IDSolutions
 * Handles UI events.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * None
 *
 * Example:
 * [] call forge_client_phone_fnc_handleUIEvents;
 *
 * Public: No
 */

params ["_control", "_isConfirmDialog", "_message"];

private _alert = fromJSON _message;
private _event = _alert get "event";
private _data = _alert get "data";

// diag_log format ["[FORGE:Client:Phone] Handling UI event: %1 with data: %2", _event, _data];

switch (_event) do {
    case "phone::get::player": {
        private _uid = getPlayerUID player;
        _control ctrlWebBrowserAction ["ExecJS", format ["setPlayerUid(%1)", (toJSON _uid)]];
    };
    case "phone::get::theme": {
        private _theme = ["light", "dark"] select (GVAR(PhoneRepository) call ["isDark", []]);

        _control ctrlWebBrowserAction ["ExecJS", format ["setTheme(%1)", (toJSON _theme)]];
    };
    case "phone::get::contacts": {
        private _contacts = player getVariable ["FORGE_Contacts", []];

        _control ctrlWebBrowserAction ["ExecJS", format ["loadContacts(%1)", (toJSON _contacts)]];
        ["forge_server_phone_requestRefreshContacts", [getPlayerUID player, player]] call CFUNC(serverEvent);
    };
    case "phone::set::theme": {
        GVAR(PhoneRepository) call ["setDark", [_data getOrDefault ["isDark", true]]];
    };
    case "phone::add::contact": {
        private _contactPhone = _data get "phone";

        if (_contactPhone isNotEqualTo "") then {
            ["forge_server_phone_requestAddContactByPhone", [getPlayerUID player, _contactPhone, player]] call CFUNC(serverEvent);
        } else {
            diag_log "[FORGE:Client:Phone] No phone number provided for contact addition";
        };
    };
    case "phone::add::contact::by::phone": {
        private _phoneNumber = _data get "phone";

        if (_phoneNumber isNotEqualTo "") then {
            ["forge_server_phone_requestAddContactByPhone", [getPlayerUID player, _phoneNumber, player]] call CFUNC(serverEvent);
        } else {
            diag_log "[FORGE:Client:Phone] No phone number provided";
        };
    };
    case "phone::add::contact::by::email": {
        private _email = _data get "email";

        if (_email isNotEqualTo "") then {
            ["forge_server_phone_requestAddContactByEmail", [getPlayerUID player, _email, player]] call CFUNC(serverEvent);
        } else {
            diag_log "[FORGE:Client:Phone] No email provided";
        };
    };
    case "phone::remove::contact": {
        private _contactUid = _data get "uid";

        if (_contactUid isNotEqualTo "") then {
            ["forge_server_phone_requestRemoveContact", [getPlayerUID player, _contactUid, player]] call CFUNC(serverEvent);
        } else {
            diag_log "[FORGE:Client:Phone] No contact UID provided for removal";
        };
    };
    case "phone::refresh::contacts": {
        ["forge_server_phone_requestRefreshContacts", [getPlayerUID player, player]] call CFUNC(serverEvent);
    };
    case "phone::send::message": {
        private _contactName = _data get "contactName";
        private _messageData = _data get "message";
        private _messageText = _messageData get "text";
        private _toUid = _data get "toUid";

        if (_toUid isNotEqualTo "") then {
            ["forge_server_phone_requestSendMessage", [getPlayerUID player, _toUid, _messageText, player]] call CFUNC(serverEvent);
        } else {
            diag_log format ["[FORGE:Client:Phone] No recipient UID provided for message to %1", _contactName];
        };
    };
    case "phone::get::messages": {
        ["forge_server_phone_requestGetMessages", [getPlayerUID player, player]] call CFUNC(serverEvent);
    };
    case "phone::get::message::thread": {
        private _otherUid = _data get "otherUid";

        if (_otherUid isNotEqualTo "") then {
            ["forge_server_phone_requestGetMessageThread", [getPlayerUID player, _otherUid, player]] call CFUNC(serverEvent);
        } else {
            diag_log "[FORGE:Client:Phone] No other UID provided for message thread";
        };
    };
    case "phone::mark::message::read": {
        private _messageId = _data get "messageId";

        if (_messageId isNotEqualTo "") then {
            ["forge_server_phone_requestMarkMessageRead", [getPlayerUID player, _messageId, player]] call CFUNC(serverEvent);
        } else {
            diag_log "[FORGE:Client:Phone] No message ID provided for mark read";
        };
    };
    case "phone::delete::message": {
        private _messageId = _data get "messageId";

        if (_messageId isNotEqualTo "") then {
            ["forge_server_phone_requestDeleteMessage", [getPlayerUID player, _messageId, player]] call CFUNC(serverEvent);
        } else {
            diag_log "[FORGE:Client:Phone] No message ID provided for delete";
        };
    };
    case "phone::send::email": {
        private _toUid = _data get "toUid";
        private _subject = _data get "subject";
        private _body = _data get "body";
        if (_subject isEqualTo "") then { _subject = "No subject"; };

        if (_toUid isNotEqualTo "" && _body isNotEqualTo "") then {
            diag_log format ["[FORGE:Client:Phone] Sending email to %1 subject length %2 body length %3", _toUid, count _subject, count _body];
            ["forge_server_phone_requestSendEmail", [getPlayerUID player, _toUid, _subject, _body, player]] call CFUNC(serverEvent);
        } else {
            diag_log "[FORGE:Client:Phone] Missing required email parameters";
        };
    };
    case "phone::get::emails": {
        ["forge_server_phone_requestGetEmails", [getPlayerUID player, player]] call CFUNC(serverEvent);
    };
    case "phone::mark::email::read": {
        private _emailId = _data get "emailId";

        if (_emailId isNotEqualTo "") then {
            ["forge_server_phone_requestMarkEmailRead", [getPlayerUID player, _emailId, player]] call CFUNC(serverEvent);
        } else {
            diag_log "[FORGE:Client:Phone] No email ID provided for mark read";
        };
    };
    case "phone::delete::email": {
        private _emailId = _data get "emailId";

        if (_emailId isNotEqualTo "") then {
            ["forge_server_phone_requestDeleteEmail", [getPlayerUID player, _emailId, player]] call CFUNC(serverEvent);
        } else {
            diag_log "[FORGE:Client:Phone] No email ID provided for delete";
        };
    };
    case "phone::get::notes": {
        private _notes = GVAR(PhoneRepository) call ["getAllNotes", []];

        _control ctrlWebBrowserAction ["ExecJS", format ["loadNotes(%1)", (toJSON _notes)]];
    };
    case "phone::save::note": {
        GVAR(PhoneRepository) call ["addNote", [_data]];
    };
    case "phone::delete::note": {
        GVAR(PhoneRepository) call ["deleteNote", [_data getOrDefault ["id", ""]]];
    };
    case "phone::get::events": {
        private _events = GVAR(PhoneRepository) call ["getAllEvents", []];

        _control ctrlWebBrowserAction ["ExecJS", format ["loadCalendarEvents(%1)", (toJSON _events)]];
    };
    case "phone::save::event": {
        GVAR(PhoneRepository) call ["addEvent", [_data]];
    };
    case "phone::delete::event": {
        GVAR(PhoneRepository) call ["deleteEvent", [_data getOrDefault ["id", ""]]];
    };
    case "phone::get::clocks": {
        private _worldClocks = GVAR(PhoneRepository) call ["getWorldClocks", []];

        _control ctrlWebBrowserAction ["ExecJS", format ["loadWorldClocks(%1)", (toJSON _worldClocks)]];
    };
    case "phone::save::clock": {
        GVAR(PhoneRepository) call ["addWorldClock", [_data]];
    };
    case "phone::delete::clock": {
        GVAR(PhoneRepository) call ["deleteWorldClock", [_data getOrDefault ["id", ""]]];
    };
    case "phone::get::alarms": {
        private _alarms = GVAR(PhoneRepository) call ["getAlarms", []];

        _control ctrlWebBrowserAction ["ExecJS", format ["loadAlarms(%1)", (toJSON _alarms)]];
    };
    case "phone::save::alarm": {
        GVAR(PhoneRepository) call ["saveAlarm", [_data]];
    };
    case "phone::delete::alarm": {
        GVAR(PhoneRepository) call ["deleteAlarm", [_data getOrDefault ["id", ""]]];
    };
    case "phone::toggle::alarm": {
        GVAR(PhoneRepository) call ["toggleAlarm", [_data getOrDefault ["id", ""]]];
    };
    case "phone::get::calls": {
        // The page has just loaded: recent calls, and any call in progress.
        GVAR(CallService) call ["pushRecents", []];
        GVAR(CallService) call ["push", []];
    };
    case "phone::call::dial": {
        GVAR(CallService) call ["dial", [_data getOrDefault ["phone", ""]]];
    };
    case "phone::call::answer": {
        GVAR(CallService) call ["answer", []];
    };
    case "phone::call::hangup": {
        GVAR(CallService) call ["hangUp", []];
    };
    case "phone::call::mute": {
        GVAR(CallService) call ["toggleMute", []];
    };
    case "phone::typing": {
        // A text field was entered or left.
        GVAR(isTyping) = _data getOrDefault ["active", false];
        GVAR(CallService) call ["updateFocus", []];
    };
    case "phone::clear::calls": {
        GVAR(PhoneRepository) call ["clearCalls", []];
        GVAR(CallService) call ["pushRecents", []];
    };
    case "phone::bank::refresh": {
        ["forge_server_bank_requestHydrateBank", [getPlayerUID player, "bank", false]] call CFUNC(serverEvent);
    };
    case "phone::bank::transfer::request": {
        private _amount = floor (_data getOrDefault ["amount", 0]);
        private _target = _data getOrDefault ["target", ""];
        private _from = toLowerANSI (_data getOrDefault ["from", "bank"]);

        if (_target isNotEqualTo "" && { _amount > 0 }) then {
            ["forge_server_bank_requestTransfer", [getPlayerUID player, _target, _from, _amount]] call CFUNC(serverEvent);
        } else {
            private _display = uiNamespace getVariable ["RscPhone", displayNull];
            if !(isNull _display) then {
                private _control = _display displayCtrl 1001;
                if !(isNull _control) then {
                    _control ctrlWebBrowserAction ["ExecJS", "window.showMobileBankNotice && window.showMobileBankNotice('error', 'Choose a recipient and valid amount.')"];
                };
            };
        };
    };
    case "phone::bank::depositEarnings::request": {
        private _amount = floor (_data getOrDefault ["amount", 0]);

        if (_amount > 0) then {
            ["forge_server_bank_requestDepositEarnings", [getPlayerUID player, _amount]] call CFUNC(serverEvent);
        } else {
            private _display = uiNamespace getVariable ["RscPhone", displayNull];
            if !(isNull _display) then {
                private _control = _display displayCtrl 1001;
                if !(isNull _control) then {
                    _control ctrlWebBrowserAction ["ExecJS", "window.showMobileBankNotice && window.showMobileBankNotice('error', 'Enter a valid earnings amount.')"];
                };
            };
        };
    };
    case "phone::bank::repayCreditLine::request": {
        private _amount = floor (_data getOrDefault ["amount", 0]);

        if (_amount > 0) then {
            ["forge_server_bank_requestRepayCreditLine", [getPlayerUID player, _amount]] call CFUNC(serverEvent);
        } else {
            private _display = uiNamespace getVariable ["RscPhone", displayNull];
            if !(isNull _display) then {
                private _control = _display displayCtrl 1001;
                if !(isNull _control) then {
                    _control ctrlWebBrowserAction ["ExecJS", "window.showMobileBankNotice && window.showMobileBankNotice('error', 'Enter a valid payment amount.')"];
                };
            };
        };
    };
    default { hint format ["Unhandled phone event: %1", _event]; };
};

true;
