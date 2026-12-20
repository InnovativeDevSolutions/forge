#include "..\script_component.hpp"

/*
 * File: fnc_handleUIEvents.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Handles events from the tablet home screen and bezel keys.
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
 * [_control, false, _message] call forge_client_tablet_fnc_handleUIEvents
 */

params ["_control", "_isConfirmDialog", "_message"];

if (_isConfirmDialog || { isNil QGVAR(Tablet) }) exitWith { true };

private _alert = fromJSON _message;
if !(_alert isEqualType createHashMap) exitWith { false };

private _event = _alert getOrDefault ["event", ""];
private _data = _alert getOrDefault ["data", createHashMap];
if !(_data isEqualType createHashMap) then { _data = createHashMap; };

switch (_event) do {
    case "tablet::ready": { GVAR(Tablet) call ["pushState", []]; };
    case "tablet::launch": { GVAR(Tablet) call ["launch", [_data getOrDefault ["app", ""]]]; };
    case "tablet::home": { GVAR(Tablet) call ["showHome", []]; };
    case "tablet::close": { GVAR(Tablet) call ["close", []]; };
    case "tablet::theme": { [_data getOrDefault ["mode", ""]] call EFUNC(common,setUIThemeMode); };
    default {
        diag_log format ["[FORGE:Client:Tablet] WARNING: Unhandled UI event: %1", _event];
    };
};

true
