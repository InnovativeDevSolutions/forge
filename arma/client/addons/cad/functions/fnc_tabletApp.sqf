#include "..\script_component.hpp"

/*
 * File: fnc_tabletApp.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Tablet app handler for the CAD (see CfgForgeTablet >> Apps >> cad).
 *
 * Arguments:
 * 0: Action: "load", "show", "hide" or "unload" [STRING]
 * 1: Tablet display [DISPLAY]
 *
 * Return Value:
 * Handled [BOOL]
 *
 * Example:
 * ["load", _display] call forge_client_cad_fnc_tabletApp
 */

params [["_action", "", [""]], ["_display", displayNull, [displayNull]]];

switch (_action) do {
    // First launch while the tablet is open: wire and load the CAD pages.
    case "load": {
        if (isNull _display) exitWith { false };

        private _mapCtrl = _display displayCtrl 1001;
        private _topBarCtrl = _display displayCtrl 1002;
        private _bottomBarCtrl = _display displayCtrl 1003;
        private _sidePanelCtrl = _display displayCtrl 1005;
        private _dispatcherCtrl = _display displayCtrl 1006;

        uiNamespace setVariable [QGVAR(Display), _display];
        uiNamespace setVariable [QGVAR(MapCtrl), _mapCtrl];
        uiNamespace setVariable [QGVAR(TopBarCtrl), _topBarCtrl];
        uiNamespace setVariable [QGVAR(BottomBarCtrl), _bottomBarCtrl];
        uiNamespace setVariable [QGVAR(SidePanelCtrl), _sidePanelCtrl];
        uiNamespace setVariable [QGVAR(DispatcherCtrl), _dispatcherCtrl];

        {
            _x ctrlAddEventHandler ["JSDialog", {
                params ["_control", "_isConfirmDialog", "_message"];
                if ([_message, _control] call EFUNC(common,handleUIMessage)) exitWith {};
                [_control, _isConfirmDialog, _message] call FUNC(handleUIEvents);
            }];
        } forEach [_topBarCtrl, _bottomBarCtrl, _sidePanelCtrl, _dispatcherCtrl];

        _topBarCtrl ctrlWebBrowserAction ["LoadFile", QPATHTOF2(ui\_site\topbar.html)];
        _bottomBarCtrl ctrlWebBrowserAction ["LoadFile", QPATHTOF2(ui\_site\bottombar.html)];
        _sidePanelCtrl ctrlWebBrowserAction ["LoadFile", QPATHTOF2(ui\_site\sidepanel.html)];
        _dispatcherCtrl ctrlWebBrowserAction ["LoadFile", QPATHTOF2(ui\_site\dispatcher.html)];

        private _center = if (isNull player) then {
            [worldSize / 2, worldSize / 2, 0]
        } else {
            getPosATL player
        };

        _mapCtrl ctrlMapAnimAdd [0, 0.2, _center];
        ctrlMapAnimCommit _mapCtrl;

        if !(isNil QGVAR(CADRepository)) then {
            GVAR(CADRepository) call ["setOpen", [true]];
        };

        diag_log "[FORGE:Client:CAD] CAD app loaded.";
        true
    };

    // The tablet shows every CAD control; this hides the ones the current
    // mode (operations, dispatch board or dispatch map) does not use.
    case "show": {
        if (isNil QGVAR(CADUIBridge)) exitWith { false };
        GVAR(CADUIBridge) call ["setVisible", [true]]
    };

    // The tablet hides the CAD controls after this.
    case "hide": {
        if (isNil QGVAR(CADUIBridge)) exitWith { false };
        GVAR(CADUIBridge) call ["setVisible", [false]]
    };

    // The tablet closed.
    case "unload": {
        if !(isNil QGVAR(CADUIBridge)) then {
            GVAR(CADUIBridge) call ["setVisible", [false]];
            GVAR(CADUIBridge) call ["handleClose", []];
        };

        if !(isNil QGVAR(CADRepository)) then {
            GVAR(CADRepository) call ["setOpen", [false]];
        };

        {
            uiNamespace setVariable [_x, nil];
        } forEach [QGVAR(Display), QGVAR(MapCtrl), QGVAR(TopBarCtrl), QGVAR(BottomBarCtrl), QGVAR(SidePanelCtrl), QGVAR(DispatcherCtrl)];
        true
    };

    default { false };
};
