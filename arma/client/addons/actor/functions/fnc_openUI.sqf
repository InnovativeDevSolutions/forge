#include "..\script_component.hpp"

/*
 * File: fnc_openUI.sqf
 * Author: IDSolutions
 * Date: 2026-01-28
 * Last Update: 2026-12-01
 * Public: No
 *
 * Description:
 * Opens the player interaction (radial) menu. Pressing the interaction key again
 * while the menu is open closes it.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * UI opened [BOOL]
 *
 * Example:
 * call forge_client_actor_fnc_openUI;
 */

if (!isNull (uiNamespace getVariable ["RscActorMenu", displayNull])) exitWith { false };
if (!alive player || { !isNull curatorCamera } || { visibleMap }) exitWith { false };

private _display = createDialog ["RscActorMenu", true];
if (isNull _display) exitWith { false };

// Resolve the key the player bound to the menu so the same key toggles it closed.
private _menuKey = 15; // DIK_TAB
private _keybind = [QUOTE(MOD_NAME), QGVAR(ForgeIMenu)] call CBA_fnc_getKeybind;
if (!isNil "_keybind") then {
    private _binding = _keybind param [5, []];
    if (_binding isEqualType [] && { _binding isNotEqualTo [] }) then {
        _menuKey = _binding param [0, 15];
    };
};
_display setVariable [QGVAR(menuKey), _menuKey];

_display displayAddEventHandler ["KeyDown", {
    params ["_display", "_key"];

    if (_key isEqualTo (_display getVariable [QGVAR(menuKey), 15])) exitWith {
        _display closeDisplay 2;
        true
    };

    // The browser control doesn't get keyboard focus, so the page never sees
    // these keys on its own: forward them (number row, numpad, arrows,
    // Enter, Backspace) to the menu's key handler.
    private _jsKey = switch (_key) do {
        case 2: { "1" }; case 3: { "2" }; case 4: { "3" };
        case 5: { "4" }; case 6: { "5" }; case 7: { "6" };
        case 8: { "7" }; case 9: { "8" }; case 10: { "9" };
        case 79: { "1" }; case 80: { "2" }; case 81: { "3" };
        case 75: { "4" }; case 76: { "5" }; case 77: { "6" };
        case 71: { "7" }; case 72: { "8" }; case 73: { "9" };
        case 200: { "ArrowUp" }; case 208: { "ArrowDown" };
        case 203: { "ArrowLeft" }; case 205: { "ArrowRight" };
        case 28; case 156: { "Enter" };
        case 14: { "Backspace" };
        default { "" };
    };
    if (_jsKey isEqualTo "") exitWith { false };

    (_display displayCtrl 1001) ctrlWebBrowserAction ["ExecJS", format ["window.menuKey && window.menuKey(%1)", toJSON _jsKey]];
    true
}];

private _ctrl = _display displayCtrl 1001;

_ctrl ctrlAddEventHandler ["JSDialog", {
    params ["_control", "_isConfirmDialog", "_message"];

    if ([_message, _control] call EFUNC(common,handleUIMessage)) exitWith {};

    [_control, _isConfirmDialog, _message] call FUNC(handleUIEvents);
}];

_ctrl ctrlWebBrowserAction ["LoadFile", QPATHTOF2(ui\_site\index.html)];
// _ctrl ctrlWebBrowserAction ["OpenDevConsole"];

true;
