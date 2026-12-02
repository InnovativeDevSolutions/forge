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

    if (_key isNotEqualTo (_display getVariable [QGVAR(menuKey), 15])) exitWith { false };
    _display closeDisplay 2;
    true
}];

private _ctrl = _display displayCtrl 1001;

_ctrl ctrlAddEventHandler ["JSDialog", {
    params ["_control", "_isConfirmDialog", "_message"];

    [_control, _isConfirmDialog, _message] call FUNC(handleUIEvents);
}];

_ctrl ctrlWebBrowserAction ["LoadFile", QPATHTOF2(ui\_site\index.html)];
// _ctrl ctrlWebBrowserAction ["OpenDevConsole"];

true;
