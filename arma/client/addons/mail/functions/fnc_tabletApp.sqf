#include "..\script_component.hpp"

/*
 * File: fnc_tabletApp.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Tablet app handler for the mail (see CfgForgeTablet >> Apps >> mail).
 *
 * Arguments:
 * 0: Action: "load", "show", "hide" or "unload" [STRING]
 * 1: Tablet display [DISPLAY]
 *
 * Return Value:
 * Handled [BOOL]
 *
 * Example:
 * ["load", _display] call forge_client_mail_fnc_tabletApp
 */

params [["_action", "", [""]], ["_display", displayNull, [displayNull]]];

switch (_action) do {
    // First launch while the tablet is open: load the mail page. It sends
    // mail::ready when loaded, and the bridge fetches the mailbox from there.
    case "load": {
        if (isNull _display) exitWith { false };

        private _control = _display displayCtrl 1401;
        uiNamespace setVariable [QGVAR(TabletCtrl), _control];

        _control ctrlAddEventHandler ["JSDialog", {
            params ["_control", "_isConfirmDialog", "_message"];
            if ([_message, _control] call EFUNC(common,handleUIMessage)) exitWith {};
            [_control, _isConfirmDialog, _message] call FUNC(handleUIEvents);
        }];

        _control ctrlWebBrowserAction ["LoadFile", QPATHTOF2(ui\_site\index.html)];
        true
    };

    case "show": {
        if (isNil QGVAR(MailUIBridge)) exitWith { false };
        GVAR(MailUIBridge) call ["sendPeople", []]
    };

    // The tablet closed: the page is gone, so the bridge must wait for the
    // next mail::ready before sending to it again.
    case "unload": {
        if !(isNil QGVAR(MailUIBridge)) then {
            GVAR(MailUIBridge) call ["handleClose", []];
        };

        uiNamespace setVariable [QGVAR(TabletCtrl), nil];
        true
    };

    // Nothing to do on hide: the tablet hides the control.
    default { true };
};
