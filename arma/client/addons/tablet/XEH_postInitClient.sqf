#include "script_component.hpp"

// Not in the main menu background scene: no server to load from there.
if !(IN_MISSION) exitWith {};

if (isNil QGVAR(Tablet)) then { call FUNC(initTablet); true };

// Opens the tablet; pass an app id ("cad", "org") to open straight into it.
[QGVAR(open), {
    params [["_appId", "", [""]]];

    [_appId] call FUNC(openUI);
}] call CFUNC(addEventHandler);
