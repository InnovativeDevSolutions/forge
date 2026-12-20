#include "script_component.hpp"

// Not in the main menu background scene: no server to load from there.
if !(IN_MISSION) exitWith {};

if (isNil QGVAR(BankRepository)) then { call FUNC(initRepository); true };
if (isNil QGVAR(BankUIBridge)) then { call FUNC(initUIBridge); true };

GVAR(sendPhoneBankEvent) = {
    params [["_functionName", "", [""]], ["_arguments", [], [[]]]];

    private _display = uiNamespace getVariable ["RscPhone", displayNull];
    if (isNull _display || { _functionName isEqualTo "" }) exitWith { false };

    private _control = _display displayCtrl 1001;
    if (isNull _control) exitWith { false };

    private _serializedArguments = _arguments apply { toJSON _x };
    private _script = format [
        "window.%1 && window.%1(%2)",
        _functionName,
        _serializedArguments joinString ", "
    ];

    _control ctrlWebBrowserAction ["ExecJS", _script];
    true
};

// Timesheet: the bank's `earnings` field is the player's unpaid pay, and
// their engine rating mirrors it. Engine kill rating is cancelled here and
// sent to the server, which adds it to earnings and syncs the account
// back; the mirror then sets the rating. Kept above -2000 so a player can
// never turn renegade. See the server bank addon's CfgForgeTimesheet.
GVAR(timesheetEarnings) = 0;
GVAR(applyingRating) = false;

GVAR(applyTimesheetRating) = {
    private _unit = player;
    if (isNull _unit || { !alive _unit }) exitWith {};

    private _target = round (GVAR(timesheetEarnings) max -1999);
    private _change = _target - rating _unit;
    if (_change isEqualTo 0) exitWith {};

    GVAR(applyingRating) = true;
    _unit addRating _change;
    GVAR(applyingRating) = false;
};

GVAR(updateTimesheet) = {
    params [["_data", createHashMap, [createHashMap]]];

    private _earnings = _data getOrDefault ["earnings", nil];
    if (isNil "_earnings" || { !(_earnings isEqualType 0) }) exitWith {};

    GVAR(timesheetEarnings) = _earnings;
    call GVAR(applyTimesheetRating);
};

GVAR(attachTimesheetHandler) = {
    params [["_unit", objNull, [objNull]]];

    if (isNull _unit) exitWith {};
    if (_unit getVariable [QGVAR(ratingHandler), -1] < 0) then {
        _unit setVariable [QGVAR(ratingHandler), _unit addEventHandler ["HandleRating", {
            params ["_unit", "_rating"];

            // Our own mirror update: let it through unchanged.
            if (GVAR(applyingRating)) exitWith {};

            if (_rating isNotEqualTo 0 && { _unit isEqualTo player }) then {
                [SRPC(bank,requestAddRating), [getPlayerUID player, _rating]] call CFUNC(serverEvent);
            };
            0
        }]];
    };
    call GVAR(applyTimesheetRating);
};

["unit", {
    params ["_newUnit"];
    [_newUnit] call GVAR(attachTimesheetHandler);
}, true] call CFUNC(addPlayerEventHandler);

[QGVAR(initBank), {
    GVAR(BankRepository) call ["init", []];
}] call CFUNC(addEventHandler);

[QGVAR(responseInitBank), {
    params [["_data", createHashMap, [createHashMap]]];

    GVAR(BankRepository) call ["markLoaded", []];
    [_data] call GVAR(updateTimesheet);
    if !(isNil QGVAR(BankUIBridge)) then {
        GVAR(BankUIBridge) call ["handleAccountSyncResponse", [_data]];
    };
    ["updateMobileBankAccount", [_data]] call GVAR(sendPhoneBankEvent);
}] call CFUNC(addEventHandler);

[QGVAR(responseSyncBank), {
    params [["_data", createHashMap, [createHashMap]], ["_jip", false, [false]]];

    GVAR(BankRepository) call ["markLoaded", []];
    [_data] call GVAR(updateTimesheet);
    if !(isNil QGVAR(BankUIBridge)) then {
        GVAR(BankUIBridge) call ["handleAccountSyncResponse", [_data]];
    };
    ["updateMobileBankAccount", [_data]] call GVAR(sendPhoneBankEvent);
}] call CFUNC(addEventHandler);

[QGVAR(responseHydrateBank), {
    params [["_data", createHashMap, [createHashMap]]];

    if !(isNil QGVAR(BankUIBridge)) then {
        GVAR(BankUIBridge) call ["handleHydrateResponse", [_data, "bank::hydrate"]];
    };
    ["updateMobileBank", [_data]] call GVAR(sendPhoneBankEvent);
}] call CFUNC(addEventHandler);

[QGVAR(responseBankNotice), {
    params [["_type", "error", [""]], ["_message", "", [""]]];

    if !(isNil QGVAR(BankUIBridge)) then {
        GVAR(BankUIBridge) call ["handleNoticeResponse", [_type, _message]];
    };
    ["showMobileBankNotice", [_type, _message]] call GVAR(sendPhoneBankEvent);
}] call CFUNC(addEventHandler);

[{
    EGVAR(actor,ActorRepository) get "isLoaded";
}, {
    [QGVAR(initBank), []] call CFUNC(localEvent);
}] call CFUNC(waitUntilAndExecute);
