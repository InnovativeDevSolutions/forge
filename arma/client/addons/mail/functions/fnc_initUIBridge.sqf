#include "..\script_component.hpp"

/*
 * File: fnc_initUIBridge.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Creates the mail UI bridge (forge_client_mail_MailUIBridge): it keeps a copy
 * of the player's mailbox, passes it to the mail page, and counts the unread
 * mail for the badge on the tablet tile. The mailbox itself is the phone's,
 * stored by the server phone addon.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Mail UI bridge [HASHMAP]
 *
 * Example:
 * call forge_client_mail_fnc_initUIBridge
 */

#pragma hemtt ignore_variables ["_self"]
private _webUIDeclarations = call EFUNC(common,initWebUIBridge);
private _webUIBridgeDeclaration = _webUIDeclarations get "bridgeDeclaration";

GVAR(MailUIBridgeBaseClass) = compileFinal ([
    _webUIBridgeDeclaration,
    createHashMapFromArray [
    ["#type", "MailUIBridgeBaseClass"],
    ["#create", compileFinal {
        _self set ["screen", createHashMapObject [EGVAR(common,WebUIScreenDeclaration), []]];
        _self set ["emails", []];
        _self set ["contacts", []];
        _self set ["names", createHashMap];
        _self set ["requested", false];
        true
    }],
    // The shared ready handler, called from this bridge's own handleReady.
    ["baseHandleReady", _webUIBridgeDeclaration get "handleReady"],
    ["getActiveBrowserControl", compileFinal {
        // Null once the tablet closes (see fnc_tabletApp).
        uiNamespace getVariable [QGVAR(TabletCtrl), controlNull]
    }],
    ["hasOpenScreen", compileFinal {
        private _screen = _self call ["getScreen", []];
        private _control = _self call ["getActiveBrowserControl", []];

        !(isNull _control) && { _screen call ["isReady", []] }
    }],
    // Joined rather than formatted: a full mailbox is longer than `format`
    // is meant for.
    ["deliverPayload", compileFinal {
        params [["_control", controlNull, [controlNull]], ["_payload", createHashMap, [createHashMap]]];

        if (isNull _control) exitWith { false };

        _control ctrlWebBrowserAction ["ExecJS", "ForgeBridge.receive(" + toJSON _payload + ")"];
        true
    }],
    // Nothing is queued while no page is open: the page gets the whole
    // mailbox when it loads.
    ["sendToPage", compileFinal {
        params [["_event", "", [""]], ["_data", createHashMap, [createHashMap]]];

        if !(_self call ["hasOpenScreen", []]) exitWith { false };
        _self call ["sendEvent", [_event, _data]]
    }],
    ["handleReady", compileFinal {
        params [["_control", controlNull, [controlNull]], ["_data", createHashMap, [createHashMap]]];

        _self call ["baseHandleReady", [_control, _data]];
        _self call ["sendPeople", []];
        _self call ["requestEmails", []];
        [SRPC(phone,requestRefreshContacts), [getPlayerUID player, player]] call CFUNC(serverEvent);
        true
    }],

    // --- Requests to the server -----------------------------------------

    ["requestEmails", compileFinal {
        _self set ["requested", true];
        [SRPC(phone,requestGetEmails), [getPlayerUID player, player]] call CFUNC(serverEvent);
        true
    }],
    ["requestSend", compileFinal {
        params [["_data", createHashMap, [createHashMap]]];

        private _to = _data getOrDefault ["to", ""];
        private _subject = _data getOrDefault ["subject", ""];
        private _body = _data getOrDefault ["body", ""];
        if !(_to isEqualType "" && { _subject isEqualType "" } && { _body isEqualType "" }) exitWith { false };

        [SRPC(phone,requestSendEmail), [getPlayerUID player, _to, _subject, _body, player]] call CFUNC(serverEvent);
        true
    }],
    ["requestRead", compileFinal {
        params [["_data", createHashMap, [createHashMap]]];

        private _id = _data getOrDefault ["id", ""];
        if (!(_id isEqualType "") || { _id isEqualTo "" }) exitWith { false };

        _self call ["handleRead", [_id]];
        [SRPC(phone,requestMarkEmailRead), [getPlayerUID player, _id, player]] call CFUNC(serverEvent);
        true
    }],
    ["requestDelete", compileFinal {
        params [["_data", createHashMap, [createHashMap]]];

        private _id = _data getOrDefault ["id", ""];
        if (!(_id isEqualType "") || { _id isEqualTo "" }) exitWith { false };

        [SRPC(phone,requestDeleteEmail), [getPlayerUID player, _id, player]] call CFUNC(serverEvent);
        true
    }],

    // --- Mailbox --------------------------------------------------------

    ["handleEmails", compileFinal {
        params [["_emails", [], [[]]]];

        _self set ["emails", +_emails];
        _self call ["sendToPage", ["mail::mailbox", createHashMapFromArray [
            ["uid", getPlayerUID player],
            ["emails", _emails]
        ]]];
        _self call ["requestNames", []];
        _self call ["updateBadge", []]
    }],
    ["handleEmail", compileFinal {
        params [["_email", createHashMap, [createHashMap]]];

        private _id = _email getOrDefault ["id", ""];
        private _emails = _self get "emails";
        if (_id isEqualTo "" || { (_emails findIf { (_x get "id") isEqualTo _id }) >= 0 }) exitWith { false };

        _emails pushBack _email;
        _self call ["sendToPage", ["mail::email", _email]];
        _self call ["requestNames", []];
        _self call ["updateBadge", []]
    }],
    ["handleRead", compileFinal {
        params [["_id", "", [""]]];

        private _emails = _self get "emails";
        private _index = _emails findIf { (_x get "id") isEqualTo _id };
        if (_index >= 0) then { (_emails select _index) set ["read", true]; };
        _self call ["sendToPage", ["mail::read", createHashMapFromArray [["id", _id]]]];
        _self call ["updateBadge", []]
    }],
    ["handleDeleted", compileFinal {
        params [["_id", "", [""]]];

        _self set ["emails", (_self get "emails") select { (_x get "id") isNotEqualTo _id }];
        _self call ["sendToPage", ["mail::deleted", createHashMapFromArray [["id", _id]]]];
        _self call ["updateBadge", []]
    }],
    ["updateBadge", compileFinal {
        if (isNil QEGVAR(tablet,Tablet)) exitWith { false };

        private _uid = getPlayerUID player;
        private _unread = {
            (_x getOrDefault ["to", ""]) isEqualTo _uid && { !(_x getOrDefault ["read", false]) }
        } count (_self get "emails");
        EGVAR(tablet,Tablet) call ["setBadge", ["mail", _unread]]
    }],

    // --- People ---------------------------------------------------------

    ["handleContacts", compileFinal {
        params [["_contacts", [], [[]]]];

        _self set ["contacts", _contacts];
        _self call ["sendPeople", []];
        if !(_self get "requested") then { _self call ["requestEmails", []]; };
        true
    }],
    ["handleNames", compileFinal {
        params [["_names", createHashMap, [createHashMap]]];

        (_self get "names") merge [_names, true];
        _self call ["sendPeople", []]
    }],
    // Everyone whose name is known, by uid: contacts, players online (who can
    // be mailed too), and names the server looked up.
    ["buildPeople", compileFinal {
        private _people = createHashMap;

        {
            _people set [_x, createHashMapFromArray [
                ["uid", _x], ["name", _y], ["email", ""], ["online", false], ["canEmail", false]
            ]];
        } forEach (_self get "names");

        {
            private _uid = getPlayerUID _x;
            if (_uid isNotEqualTo "" && { !(_x isKindOf "HeadlessClient_F") }) then {
                _people set [_uid, createHashMapFromArray [
                    ["uid", _uid], ["name", name _x], ["email", ""], ["online", true], ["canEmail", true]
                ]];
            };
        } forEach allPlayers;

        {
            private _uid = _x getOrDefault ["uid", ""];
            if (_uid isNotEqualTo "") then {
                // A contact's own online flag is as old as the list is.
                private _online = (_people getOrDefault [_uid, createHashMap]) getOrDefault ["online", false];
                _people set [_uid, createHashMapFromArray [
                    ["uid", _uid],
                    ["name", _x getOrDefault ["fullName", _x getOrDefault ["name", ""]]],
                    ["email", _x getOrDefault ["email", ""]],
                    ["online", _online],
                    ["canEmail", _x getOrDefault ["canEmail", true]]
                ]];
            };
        } forEach (_self get "contacts");

        _people
    }],
    ["sendPeople", compileFinal {
        if !(_self call ["hasOpenScreen", []]) exitWith { false };

        _self call ["sendToPage", ["mail::people", createHashMapFromArray [
            ["uid", getPlayerUID player],
            ["people", values (_self call ["buildPeople", []])]
        ]]]
    }],
    // Asks the server for the names of correspondents that are neither
    // contacts nor online. Each uid is asked for once.
    ["requestNames", compileFinal {
        private _people = _self call ["buildPeople", []];
        private _unknown = [];

        {
            {
                if (
                    _x isNotEqualTo ""
                    && { !(_x in _people) }
                    && { _x isNotEqualTo "field_commander" }
                    && { (_x select [0, 7]) isNotEqualTo "system:" }
                ) then {
                    _unknown pushBackUnique _x;
                };
            } forEach [_x getOrDefault ["from", ""], _x getOrDefault ["to", ""]];
        } forEach (_self get "emails");

        if (_unknown isEqualTo []) exitWith { false };

        _unknown = _unknown select [0, 25];
        private _names = _self get "names";
        { _names set [_x, "Unknown player"]; } forEach _unknown;
        [SRPC(phone,requestPlayerNames), [_unknown, player]] call CFUNC(serverEvent);
        true
    }]
]] call {
    params ["_base", "_child"];

    private _merged = +_base;
    { _merged set [_x, _y]; } forEach _child;
    _merged
});

GVAR(MailUIBridge) = createHashMapObject [GVAR(MailUIBridgeBaseClass), []];
GVAR(MailUIBridge)
