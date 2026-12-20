#include "..\script_component.hpp"

/*
 * File: fnc_handleUIMessage.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Runs first in every web UI JSDialog handler. When a page reports it is
 * ready (any "...::ready" event), sends it the theme; the page's own handler
 * still gets the event. Performance reports (ui::perf) are logged and need
 * nothing else.
 *
 * Arguments:
 * 0: JSDialog message [STRING]
 * 1: Browser control (optional) [CONTROL]
 *
 * Return Value:
 * Fully handled; the caller should stop [BOOL]
 *
 * Example:
 * if ([_message, _control] call forge_client_common_fnc_handleUIMessage) exitWith {};
 */

params [["_message", "", [""]], ["_control", controlNull, [controlNull]]];

if ((_message find "::ready""") >= 0) then {
    [_control] call FUNC(applyUITheme);
};

[_message] call FUNC(handleUIPerf)
