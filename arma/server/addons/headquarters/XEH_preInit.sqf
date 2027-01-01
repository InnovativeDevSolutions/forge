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
        ["_floor", 0, [0]],
        ["_credit", -1, [0]]
    ];

    private _player = [_uid] call EFUNC(common,getPlayer);
    if (isNull _player || { isNil QGVAR(HeadquartersService) }) exitWith {};

    private _result = GVAR(HeadquartersService) call ["buy", [_uid, _upgrade, _location, _floor, _credit]];
    [CRPC(org,responseTreasuryAction), [_result], _player] call CFUNC(targetEvent);
}] call CFUNC(addEventHandler);

[QGVAR(requestSale), {
    params [["_uid", "", [""]], ["_credit", -1, [0]]];

    private _player = [_uid] call EFUNC(common,getPlayer);
    if (isNull _player || { isNil QGVAR(HeadquartersService) }) exitWith {};

    private _result = GVAR(HeadquartersService) call ["sell", [_uid, _credit]];
    [CRPC(org,responseTreasuryAction), [_result], _player] call CFUNC(targetEvent);
}] call CFUNC(addEventHandler);

// The player at the entrance: "enter", "visit" (an invitation), "invite"
// (the others at the entrance), "sendOut" (a guest of this player, by UID) or
// "left" (no longer inside).
[QGVAR(requestOffice), {
    params [["_uid", "", [""]], ["_request", "", [""]], ["_guestUid", "", [""]]];

    private _player = [_uid] call EFUNC(common,getPlayer);
    if (isNull _player || { isNil QGVAR(OfficeService) }) exitWith {};

    private _message = switch (_request) do {
        case "enter": { GVAR(OfficeService) call ["enter", [_player]] };
        case "visit": { GVAR(OfficeService) call ["enter", [_player, true]] };
        case "invite": { GVAR(OfficeService) call ["invite", [_player]] };
        case "sendOut": { GVAR(OfficeService) call ["sendOut", [_uid, _guestUid]] };
        case "left": { GVAR(OfficeService) call ["left", [_uid, _player]]; "" };
        default { "" };
    };
    if (_message isNotEqualTo "") then {
        [[_uid], "info", "Headquarters", _message] call EGVAR(org,RequestNotification);
    };
    if (_request in ["enter", "visit"] && { _message isNotEqualTo "" }) then {
        [CRPC(headquarters,officeRefused), [], _player] call CFUNC(targetEvent);
    };
}] call CFUNC(addEventHandler);
