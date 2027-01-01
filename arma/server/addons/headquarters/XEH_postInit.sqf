#include "script_component.hpp"

SERVER_ONLY;

if (isNil QGVAR(HeadquartersService)) then { call FUNC(initHeadquartersService); };
if (isNil QGVAR(OfficeService)) then { call FUNC(initOfficeService); };
GVAR(OfficeService) call ["init", []];
GVAR(HeadquartersService) call ["load", []];

// Somebody inside logs off: their guests' time starts now.
addMissionEventHandler ["HandleDisconnect", {
    params ["", "", "_uid"];

    // No unit: its saved position is still needed.
    GVAR(OfficeService) call ["left", [_uid]];
    false
}];
