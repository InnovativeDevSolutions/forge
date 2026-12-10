#include "..\script_component.hpp"

/*
 * File: fnc_handleUIEvents.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Handles events from the chat page.
 *
 * Arguments:
 * 0: Control [CONTROL]
 * 1: Is confirm dialog [BOOL]
 * 2: Message, JSON {event, data} [STRING]
 *
 * Return Value:
 * Handled [BOOL]
 *
 * Example:
 * [_control, false, _message] call forge_client_chat_fnc_handleUIEvents
 */

params ["_control", "_isConfirmDialog", "_message"];

if (_isConfirmDialog || { isNil QGVAR(ChatUIBridge) }) exitWith { true };

private _alert = fromJSON _message;
if !(_alert isEqualType createHashMap) exitWith { false };

private _event = _alert getOrDefault ["event", ""];
private _data = _alert getOrDefault ["data", createHashMap];
if !(_data isEqualType createHashMap) then { _data = createHashMap; };

switch (_event) do {
    case "chat::ready": { GVAR(ChatUIBridge) call ["handleReady", [_control, _data]]; };
    case "chat::send": { GVAR(ChatUIBridge) call ["requestSend", [_data]]; };
    case "chat::players": { GVAR(ChatUIBridge) call ["sendPlayers", []]; };
    // The close button goes back to the tablet home screen.
    case "chat::close": { EGVAR(tablet,Tablet) call ["showHome", []]; };
    default {
        diag_log format ["[FORGE:Client:Chat] WARNING: Unhandled UI event: %1", _event];
    };
};

true
