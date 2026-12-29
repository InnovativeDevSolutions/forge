#include "..\script_component.hpp"

/*
 * Author: IDSolutions
 * Open phone interface.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * None
 *
 * Example:
 * [] call forge_client_phone_fnc_openUI;
 *
 * Public: No
 */

private _display = (findDisplay 46) createDisplay "RscPhone";
private _ctrl = (_display displayCtrl 1001);

// Holds the keyboard during a call, see fnc_updateFocus. Too small to see.
private _holder = _display ctrlCreate ["RscButton", 1002];
_holder ctrlSetPosition [safeZoneX, safeZoneY, 0.001, 0.001];
_holder ctrlCommit 0;
GVAR(isTyping) = false;
ctrlSetFocus _ctrl;

_ctrl ctrlAddEventHandler ["JSDialog", {
    params ["_control", "_isConfirmDialog", "_message"];

    if ([_message] call EFUNC(common,handleUIPerf)) exitWith {};

    [_control, _isConfirmDialog, _message] call FUNC(handleUIEvents);
}];

_ctrl ctrlWebBrowserAction ["LoadFile", QUOTE(PATHTOF(ui\_site\index.html))];
// _ctrl ctrlWebBrowserAction ["OpenDevConsole"];

true;
