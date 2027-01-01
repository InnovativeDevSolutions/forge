#include "script_component.hpp"

SERVER_ONLY;

PREP_RECOMPILE_START;
#include "XEH_PREP.hpp"
PREP_RECOMPILE_END;

[QGVAR(requestPurchase), {
    params [
        ["_uid", "", [""]],
        ["_upgrade", "", [""]],
        ["_location", "", [""]],
        ["_floor", 0, [0]]
    ];

    private _player = [_uid] call EFUNC(common,getPlayer);
    if (isNull _player || { isNil QGVAR(HeadquartersService) }) exitWith {};

    private _result = GVAR(HeadquartersService) call ["buy", [_uid, _upgrade, _location, _floor]];
    [CRPC(org,responseTreasuryAction), [_result], _player] call CFUNC(targetEvent);
}] call CFUNC(addEventHandler);
