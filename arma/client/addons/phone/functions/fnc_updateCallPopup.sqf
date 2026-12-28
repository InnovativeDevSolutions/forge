#include "..\script_component.hpp"

/*
 * Author: IDSolutions
 * Shows the current call at the top of the screen while the phone is put
 * away, with the keys to answer, hang up and mute. Hides it when there is
 * no call or the phone is open.
 *
 * Arguments:
 * 0: Call, empty when there is none <HASHMAP>
 *
 * Return Value:
 * None
 *
 * Example:
 * [_call] call forge_client_phone_fnc_updateCallPopup
 *
 * Public: No
 */

params [["_call", createHashMap, [createHashMap]]];

private _display = uiNamespace getVariable ["RscPhoneCall", displayNull];
private _isPhoneOpen = !isNull (uiNamespace getVariable ["RscPhone", displayNull]);

if (_call isEqualTo createHashMap || _isPhoneOpen) exitWith {
    if (!isNull _display) then { QGVAR(callLayer) cutFadeOut 0; };
};

if (isNull _display) then {
    QGVAR(callLayer) cutRsc ["RscPhoneCall", "PLAIN", -1, false];
    _display = uiNamespace getVariable ["RscPhoneCall", displayNull];
};
if (isNull _display) exitWith {};

// "Shift+P" for one of our keybinds, "" when it is not bound.
private _keyText = {
    params ["_action"];

    private _bind = [QUOTE(MOD_NAME), _action] call CFUNC(getKeybind);
    if (isNil "_bind") exitWith { "" };
    private _key = _bind param [5, []];
    if ((_key param [0, 0]) <= 0) exitWith { "" };
    _key call CFUNC(localizeKey)
};
private _hint = {
    params ["_action", "_label"];

    private _key = [_action] call _keyText;
    if (_key isEqualTo "") exitWith { "" };
    format ["<t color='#71717a'>%1</t> %2", _key, _label]
};

private _state = _call get "state";
private _isMuted = _call getOrDefault ["muted", false];
private _status = switch (_state) do {
    case "incoming": { "Incoming call" };
    case "active": {
        private _seconds = floor (diag_tickTime - (_call get "startedAt"));
        private _text = [_seconds, "MM:SS"] call BFUNC(secondsToString);
        if (_isMuted) then { _text + " - Muted" } else { _text }
    };
    default { "Calling..." };
};
private _hints = switch (_state) do {
    case "incoming": { [[QGVAR(AnswerCall), "Answer"], [QGVAR(HangUpCall), "Decline"]] };
    case "active": { [[QGVAR(MuteCall), ["Mute", "Unmute"] select _isMuted], [QGVAR(HangUpCall), "Hang up"]] };
    default { [[QGVAR(HangUpCall), "Cancel"]] };
};
_hints = (_hints apply { _x call _hint }) select { _x isNotEqualTo "" };

// Names can hold characters that mean something in structured text.
private _name = ((_call get "name") splitString "<>&") joinString " ";

(_display displayCtrl 1101) ctrlSetStructuredText parseText format [
    "<t align='center' size='0.8' color='#34c759'>%1</t><br/><t align='center' size='1.2'>%2</t><br/><t align='center' size='0.75' color='#d4d4d8'>%3</t>",
    _status,
    _name,
    _hints joinString "     "
];
