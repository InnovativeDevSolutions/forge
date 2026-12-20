#include "..\script_component.hpp"

/*
 * File: fnc_initTablet.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Creates the tablet controller (forge_client_tablet_Tablet). It opens the
 * RscTablet display, shows the home screen and switches between apps.
 *
 * Apps are read from configFile >> "CfgForgeTablet" >> "Apps". Each entry:
 *   title, description  - shown on the home screen
 *   icon                - icon name for the home screen ("dispatch", "org", "chat", "mail")
 *   order               - position on the home screen and keys
 *   controls[]          - idcs the app added to RscTablet
 *   handler             - function called as [action, display] with action
 *                         "load" (first launch while the tablet is open),
 *                         "show", "hide" or "unload" (tablet closed)
 *   condition           - optional SQF; the app is listed only when true
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Tablet controller [HASHMAP]
 *
 * Example:
 * call forge_client_tablet_fnc_initTablet
 */

#pragma hemtt ignore_variables ["_self"]
GVAR(Tablet) = createHashMapObject [[
    ["#type", "TabletController"],
    ["#create", compileFinal {
        _self set ["pendingApp", ""];
        _self set ["badges", createHashMap];
        _self call ["resetSession", []];
    }],
    ["resetSession", compileFinal {
        _self set ["activeApp", ""];
        _self set ["loadedApps", []];
        _self set ["hiddenSince", createHashMap];
        _self set ["apps", []];
        _self set ["clockHandle", -1];
        true
    }],
    ["getDisplay", compileFinal {
        uiNamespace getVariable [QGVAR(Display), displayNull]
    }],
    ["isOpen", compileFinal {
        !(isNull (_self call ["getDisplay", []]))
    }],
    ["getActiveApp", compileFinal {
        _self getOrDefault ["activeApp", ""]
    }],
    ["readApps", compileFinal {
        private _apps = [];

        {
            private _condition = getText (_x >> "condition");
            private _available = _condition isEqualTo "" || { [] call compile _condition };

            _apps pushBack createHashMapFromArray [
                ["id", toLowerANSI configName _x],
                ["title", getText (_x >> "title")],
                ["description", getText (_x >> "description")],
                ["icon", getText (_x >> "icon")],
                ["order", getNumber (_x >> "order")],
                ["controls", getArray (_x >> "controls")],
                ["handler", getText (_x >> "handler")],
                ["keepLoaded", getNumber (_x >> "keepLoaded") > 0],
                ["available", _available isEqualTo true]
            ];
        } forEach ("true" configClasses (configFile >> "CfgForgeTablet" >> "Apps"));

        _apps = [_apps, [], { _x get "order" }, "ASCEND"] call BFUNC(sortBy);
        _self set ["apps", _apps];
        _apps
    }],
    ["getApp", compileFinal {
        params [["_appId", "", [""]]];

        private _id = toLowerANSI _appId;
        private _apps = _self getOrDefault ["apps", []];
        private _index = _apps findIf { (_x get "id") isEqualTo _id };
        if (_index < 0) exitWith { createHashMap };

        _apps select _index
    }],
    ["callHandler", compileFinal {
        params ["_app", "_action", "_display"];

        private _handler = missionNamespace getVariable (_app getOrDefault ["handler", ""]);
        if (isNil "_handler" || { !(_handler isEqualType {}) }) exitWith {
            diag_log format ["[FORGE:Client:Tablet] WARNING: App '%1' has no handler function.", _app get "id"];
            false
        };

        [_action, _display] call _handler;
        true
    }],
    ["setAppControlsShown", compileFinal {
        params ["_app", "_display", ["_shown", false, [false]]];

        {
            private _control = _display displayCtrl _x;
            if !(isNull _control) then { _control ctrlShow _shown; };
        } forEach (_app getOrDefault ["controls", []]);
        true
    }],
    ["open", compileFinal {
        params [["_appId", "", [""]]];

        if (_self call ["isOpen", []]) exitWith {
            if (_appId isEqualTo "") then {
                _self call ["showHome", []]
            } else {
                _self call ["launch", [_appId]]
            };
        };

        private _display = createDialog ["RscTablet", true];
        if (isNull _display) exitWith {
            diag_log "[FORGE:Client:Tablet] ERROR: Failed to create the tablet dialog.";
            false
        };

        _self call ["start", [_display, _appId]]
    }],
    ["start", compileFinal {
        params [["_display", displayNull, [displayNull]], ["_appId", "", [""]]];

        if (isNull _display) exitWith { false };

        _self call ["resetSession", []];
        private _apps = _self call ["readApps", []];

        // Every app's controls start hidden; launch shows them.
        { _self call ["setAppControlsShown", [_x, _display, false]]; } forEach _apps;

        private _homeCtrl = _display displayCtrl IDC_TABLET_HOME;
        private _navCtrl = _display displayCtrl IDC_TABLET_NAV;

        {
            _x ctrlAddEventHandler ["JSDialog", {
                params ["_control", "_isConfirmDialog", "_message"];
                if ([_message, _control] call EFUNC(common,handleUIMessage)) exitWith {};
                [_control, _isConfirmDialog, _message] call FUNC(handleUIEvents);
            }];
        } forEach [_homeCtrl, _navCtrl];

        (_display displayCtrl IDC_TABLET_FRAME) ctrlWebBrowserAction ["LoadFile", QPATHTOF2(ui\_site\frame.html)];
        _homeCtrl ctrlWebBrowserAction ["LoadFile", QPATHTOF2(ui\_site\home.html)];
        _navCtrl ctrlWebBrowserAction ["LoadFile", QPATHTOF2(ui\_site\nav.html)];

        if (_appId isEqualTo "" || { !(_self call ["launch", [_appId]]) }) then {
            _self call ["showHome", []];
        };

        // Keep the home screen clock current while the tablet is open.
        _self set ["clockHandle", [{
            if (isNil QGVAR(Tablet)) exitWith {};
            GVAR(Tablet) call ["pushState", []];
            GVAR(Tablet) call ["unloadIdleApps", []];
        }, 15] call CFUNC(addPerFrameHandler)];

        true
    }],
    ["launch", compileFinal {
        params [["_appId", "", [""]]];

        private _display = _self call ["getDisplay", []];
        if (isNull _display) exitWith { false };

        private _app = _self call ["getApp", [_appId]];
        if (count _app == 0 || { !(_app get "available") }) exitWith {
            diag_log format ["[FORGE:Client:Tablet] WARNING: App '%1' is not available.", _appId];
            false
        };

        private _id = _app get "id";
        if ((_self call ["getActiveApp", []]) isEqualTo _id) exitWith { true };

        _self call ["hideActive", [_display]];
        (_display displayCtrl IDC_TABLET_HOME) ctrlShow false;

        // Show everything, then let the app hide what it does not need.
        _self call ["setAppControlsShown", [_app, _display, true]];

        private _loadedApps = _self get "loadedApps";
        if !(_id in _loadedApps) then {
            _self call ["callHandler", [_app, "load", _display]];
            _loadedApps pushBack _id;
        };

        (_self get "hiddenSince") deleteAt _id;
        _self set ["activeApp", _id];
        _self call ["unloadExtraApps", [_display]];
        _self call ["callHandler", [_app, "show", _display]];
        _self call ["pushState", []];
        true
    }],
    ["hideActive", compileFinal {
        params [["_display", displayNull, [displayNull]]];

        private _activeApp = _self call ["getActiveApp", []];
        if (_activeApp isEqualTo "") exitWith { false };

        _self set ["activeApp", ""];

        private _app = _self call ["getApp", [_activeApp]];
        if (count _app == 0) exitWith { false };

        _self call ["callHandler", [_app, "hide", _display]];
        (_self get "hiddenSince") set [_activeApp, diag_tickTime];
        _self call ["setAppControlsShown", [_app, _display, false]];
        true
    }],
    // Unloads a hidden app: its handler releases its bridge ("unload", as
    // when the tablet closes), and its browsers drop their page and page
    // handlers. Launching it again loads it from scratch.
    ["unloadApp", compileFinal {
        params [["_appId", "", [""]], ["_display", displayNull, [displayNull]]];

        if (isNull _display || { (_self call ["getActiveApp", []]) isEqualTo _appId }) exitWith { false };

        private _loadedApps = _self get "loadedApps";
        private _index = _loadedApps find _appId;
        if (_index < 0) exitWith { false };

        private _app = _self call ["getApp", [_appId]];
        if (count _app == 0) exitWith { false };

        _self call ["callHandler", [_app, "unload", _display]];

        {
            private _control = _display displayCtrl _x;
            if (!(isNull _control) && { ctrlType _control == 106 }) then {
                _control ctrlRemoveAllEventHandlers "JSDialog";
                _control ctrlWebBrowserAction ["LoadFile", QPATHTOF2(ui\_site\blank.html)];
            };
        } forEach (_app getOrDefault ["controls", []]);

        _loadedApps deleteAt _index;
        (_self get "hiddenSince") deleteAt _appId;
        diag_log format ["[FORGE:Client:Tablet] Unloaded hidden app '%1'.", _appId];
        true
    }],
    // Hidden apps that may be unloaded, least recently used first.
    ["getUnloadableApps", compileFinal {
        private _active = _self call ["getActiveApp", []];
        private _hiddenSince = _self get "hiddenSince";
        private _candidates = (_self get "loadedApps") select {
            _x isNotEqualTo _active
            && { _x in _hiddenSince }
            && { !((_self call ["getApp", [_x]]) getOrDefault ["keepLoaded", false]) }
        };

        [_candidates, [_hiddenSince], { _input0 get _x }, "ASCEND"] call BFUNC(sortBy)
    }],
    ["unloadIdleApps", compileFinal {
        private _display = _self call ["getDisplay", []];
        private _idleSeconds = getNumber (configFile >> "CfgForgeTablet" >> "idleUnloadSeconds");
        if (isNull _display || { _idleSeconds <= 0 }) exitWith { 0 };

        private _hiddenSince = _self get "hiddenSince";
        private _unloaded = 0;
        {
            if (diag_tickTime - (_hiddenSince get _x) >= _idleSeconds) then {
                if (_self call ["unloadApp", [_x, _display]]) then { _unloaded = _unloaded + 1; };
            };
        } forEach (_self call ["getUnloadableApps", []]);

        _unloaded
    }],
    ["unloadExtraApps", compileFinal {
        params [["_display", displayNull, [displayNull]]];

        private _maxLoaded = getNumber (configFile >> "CfgForgeTablet" >> "maxLoadedApps");
        if (_maxLoaded <= 0) exitWith { 0 };

        private _extra = count (_self get "loadedApps") - _maxLoaded;
        if (_extra <= 0) exitWith { 0 };

        private _unloaded = 0;
        {
            if (_unloaded >= _extra) exitWith {};
            if (_self call ["unloadApp", [_x, _display]]) then { _unloaded = _unloaded + 1; };
        } forEach (_self call ["getUnloadableApps", []]);

        _unloaded
    }],
    ["showHome", compileFinal {
        private _display = _self call ["getDisplay", []];
        if (isNull _display) exitWith { false };

        _self call ["hideActive", [_display]];
        (_display displayCtrl IDC_TABLET_HOME) ctrlShow true;
        _self call ["pushState", []];
        true
    }],
    ["close", compileFinal {
        private _display = _self call ["getDisplay", []];
        if (isNull _display) exitWith { false };

        _display closeDisplay 1;
        true
    }],
    ["handleUnload", compileFinal {
        params [["_display", displayNull, [displayNull]]];

        private _clockHandle = _self getOrDefault ["clockHandle", -1];
        if (_clockHandle >= 0) then { [_clockHandle] call CFUNC(removePerFrameHandler); };

        {
            private _app = _self call ["getApp", [_x]];
            if (count _app > 0) then {
                _self call ["callHandler", [_app, "unload", _display]];
            };
        } forEach (_self getOrDefault ["loadedApps", []]);

        _self call ["resetSession", []];
        true
    }],
    // Number on an app's home screen tile, such as unread messages; 0 removes
    // it. Kept while the tablet is closed.
    ["setBadge", compileFinal {
        params [["_appId", "", [""]], ["_count", 0, [0]]];

        (_self get "badges") set [toLowerANSI _appId, _count];
        _self call ["pushState", []];
        true
    }],
    ["buildState", compileFinal {
        private _badges = _self get "badges";
        private _apps = ((_self getOrDefault ["apps", []]) select { _x get "available" }) apply {
            createHashMapFromArray [
                ["id", _x get "id"],
                ["title", _x get "title"],
                ["description", _x get "description"],
                ["icon", _x get "icon"],
                ["badge", _badges getOrDefault [_x get "id", 0]]
            ]
        };

        createHashMapFromArray [
            ["apps", _apps],
            ["activeApp", _self call ["getActiveApp", []]],
            ["player", if (isNull player) then { "" } else { name player }],
            ["time", [dayTime, "HH:MM"] call BFUNC(timeToString)],
            ["date", date select [0, 3]],
            // Screen theme setting ("phone", "light" or "dark") and the theme in use.
            ["themeMode", missionNamespace getVariable [QEGVAR(common,uiTheme), "phone"]],
            ["theme", call EFUNC(common,getUITheme)]
        ]
    }],
    ["pushState", compileFinal {
        private _display = _self call ["getDisplay", []];
        if (isNull _display) exitWith { false };

        // The same shared bridge event the other Forge pages receive.
        private _payload = createHashMapFromArray [
            ["event", "tablet::state"],
            ["data", _self call ["buildState", []]]
        ];
        private _statement = "window.ForgeBridge && ForgeBridge.receive(" + toJSON _payload + ");";

        {
            private _control = _display displayCtrl _x;
            if !(isNull _control) then { _control ctrlWebBrowserAction ["ExecJS", _statement]; };
        } forEach [IDC_TABLET_HOME, IDC_TABLET_NAV];
        true
    }]
]];

GVAR(Tablet)
