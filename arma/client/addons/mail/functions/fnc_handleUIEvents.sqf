#include "..\script_component.hpp"

/*
 * File: fnc_handleUIEvents.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Handles events from the mail page.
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
 * [_control, false, _message] call forge_client_mail_fnc_handleUIEvents
 */

params ["_control", "_isConfirmDialog", "_message"];

if (_isConfirmDialog || { isNil QGVAR(MailUIBridge) }) exitWith { true };

private _alert = fromJSON _message;
if !(_alert isEqualType createHashMap) exitWith { false };

private _event = _alert getOrDefault ["event", ""];
private _data = _alert getOrDefault ["data", createHashMap];
if !(_data isEqualType createHashMap) then { _data = createHashMap; };

switch (_event) do {
    case "mail::ready": { GVAR(MailUIBridge) call ["handleReady", [_control, _data]]; };
    case "mail::send": { GVAR(MailUIBridge) call ["requestSend", [_data]]; };
    case "mail::read": { GVAR(MailUIBridge) call ["requestRead", [_data]]; };
    case "mail::delete": { GVAR(MailUIBridge) call ["requestDelete", [_data]]; };
    // The close button goes back to the tablet home screen.
    case "mail::close": { EGVAR(tablet,Tablet) call ["showHome", []]; };
    default {
        diag_log format ["[FORGE:Client:Mail] WARNING: Unhandled UI event: %1", _event];
    };
};

true
