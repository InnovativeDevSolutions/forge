#include "..\script_component.hpp"

/*
 * File: fnc_tabletApp.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Tablet app handler for online banking (see CfgForgeTablet >> Apps >> bank).
 * It loads the bank page in "online" mode: no cash deposit or withdraw.
 *
 * Arguments:
 * 0: Action: "load", "show", "hide" or "unload" [STRING]
 * 1: Tablet display [DISPLAY]
 *
 * Return Value:
 * Handled [BOOL]
 *
 * Example:
 * ["load", _display] call forge_client_bank_fnc_tabletApp
 */

params [["_action", "", [""]], ["_display", displayNull, [displayNull]]];

switch (_action) do {
    // First launch while the tablet is open. The page sends bank::ready when
    // loaded, and the bridge asks the server for the account from there.
    case "load": {
        if (isNull _display) exitWith { false };

        private _control = _display displayCtrl 1501;
        uiNamespace setVariable [QGVAR(TabletCtrl), _control];

        _control ctrlAddEventHandler ["JSDialog", {
            params ["_control", "_isConfirmDialog", "_message"];
            if ([_message, _control] call EFUNC(common,handleUIMessage)) exitWith {};
            [_control, _isConfirmDialog, _message] call FUNC(handleUIEvents);
        }];

        if !(isNil QGVAR(BankUIBridge)) then {
            GVAR(BankUIBridge) call ["setMode", ["online"]];
        };

        _control ctrlWebBrowserAction ["LoadFile", QPATHTOF2(ui\_site\index.html)];
        true
    };

    // Back in front: refresh balances, which may have changed meanwhile.
    case "show": {
        if (isNil QGVAR(BankUIBridge)) exitWith { false };
        if !(GVAR(BankUIBridge) call ["isOnline", []]) exitWith { false };
        GVAR(BankUIBridge) call ["refreshSession", []]
    };

    // The tablet closed or unloaded the app: the page is gone.
    case "unload": {
        if !(isNil QGVAR(BankUIBridge)) then {
            if (GVAR(BankUIBridge) call ["isOnline", []]) then {
                GVAR(BankUIBridge) call ["handleClose", []];
            };
        };

        uiNamespace setVariable [QGVAR(TabletCtrl), nil];
        true
    };

    default { true };
};
