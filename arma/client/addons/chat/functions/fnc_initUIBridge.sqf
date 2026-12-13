#include "..\script_component.hpp"

/*
 * File: fnc_initUIBridge.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Creates the chat UI bridge (forge_client_chat_ChatUIBridge): it passes
 * messages between the chat page and the server, and counts the messages that
 * arrive while the chat is not on screen for the badge on its tablet tile.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Chat UI bridge [HASHMAP]
 *
 * Example:
 * call forge_client_chat_fnc_initUIBridge
 */

#pragma hemtt ignore_variables ["_self"]
private _webUIDeclarations = call EFUNC(common,initWebUIBridge);
private _webUIBridgeDeclaration = _webUIDeclarations get "bridgeDeclaration";

GVAR(ChatUIBridgeBaseClass) = compileFinal ([
    _webUIBridgeDeclaration,
    createHashMapFromArray [
    ["#type", "ChatUIBridgeBaseClass"],
    ["#create", compileFinal {
        _self set ["screen", createHashMapObject [EGVAR(common,WebUIScreenDeclaration), []]];
        _self set ["unread", 0];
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
    // Joined rather than formatted: a full history is longer than `format`
    // is meant for.
    ["deliverPayload", compileFinal {
        params [["_control", controlNull, [controlNull]], ["_payload", createHashMap, [createHashMap]]];

        if (isNull _control) exitWith { false };

        _control ctrlWebBrowserAction ["ExecJS", "ForgeBridge.receive(" + toJSON _payload + ")"];
        true
    }],
    // Messages that arrive with no page open are not kept here: the page
    // asks the server for the history when it loads.
    ["sendToPage", compileFinal {
        params [["_event", "", [""]], ["_data", createHashMap, [createHashMap]]];

        if !(_self call ["hasOpenScreen", []]) exitWith { false };
        _self call ["sendEvent", [_event, _data]]
    }],
    ["handleReady", compileFinal {
        params [["_control", controlNull, [controlNull]], ["_data", createHashMap, [createHashMap]]];

        _self call ["baseHandleReady", [_control, _data]];
        _self call ["sendPlayers", []];
        [SRPC(chat,requestHistory), [getPlayerUID player]] call CFUNC(serverEvent);
        true
    }],
    ["requestSend", compileFinal {
        params [["_data", createHashMap, [createHashMap]]];

        private _text = _data getOrDefault ["text", ""];
        private _nonce = _data getOrDefault ["nonce", ""];
        if !(_text isEqualType "" && { _nonce isEqualType "" }) exitWith { false };

        [SRPC(chat,requestSend), [getPlayerUID player, _text, _nonce]] call CFUNC(serverEvent);
        true
    }],
    ["handleHistory", compileFinal {
        params [["_messages", [], [[]]]];

        _self call ["sendToPage", ["chat::history", createHashMapFromArray [
            ["uid", getPlayerUID player],
            ["messages", _messages]
        ]]]
    }],
    ["handleMessage", compileFinal {
        params [["_message", createHashMap, [createHashMap]]];

        _self call ["sendToPage", ["chat::message", _message]];

        if (_self call ["isOnScreen", []]) exitWith { true };
        if ((_message getOrDefault ["uid", ""]) isEqualTo getPlayerUID player) exitWith { true };

        _self call ["setUnread", [(_self get "unread") + 1]]
    }],
    ["handleSendFailed", compileFinal {
        params [["_nonce", "", [""]], ["_error", "", [""]]];

        _self call ["sendToPage", ["chat::send::failure", createHashMapFromArray [
            ["nonce", _nonce],
            ["message", _error]
        ]]]
    }],
    ["sendPlayers", compileFinal {
        private _players = (allPlayers select { !(_x isKindOf "HeadlessClient_F") }) apply {
            createHashMapFromArray [["uid", getPlayerUID _x], ["name", name _x]]
        };

        _self call ["sendToPage", ["chat::players", createHashMapFromArray [
            ["uid", getPlayerUID player],
            ["players", _players]
        ]]]
    }],
    ["isOnScreen", compileFinal {
        !(isNil QEGVAR(tablet,Tablet)) && { (EGVAR(tablet,Tablet) call ["getActiveApp", []]) isEqualTo "chat" }
    }],
    ["markRead", compileFinal {
        _self call ["setUnread", [0]]
    }],
    ["setUnread", compileFinal {
        params [["_unread", 0, [0]]];

        _self set ["unread", _unread];
        if (isNil QEGVAR(tablet,Tablet)) exitWith { false };
        EGVAR(tablet,Tablet) call ["setBadge", ["chat", _unread]]
    }]
]] call {
    params ["_base", "_child"];

    private _merged = +_base;
    { _merged set [_x, _y]; } forEach _child;
    _merged
});

GVAR(ChatUIBridge) = createHashMapObject [GVAR(ChatUIBridgeBaseClass), []];
GVAR(ChatUIBridge)
