#include "script_component.hpp"

// Not in the main menu background scene: no server to load from there.
if !(IN_MISSION) exitWith {};

if (isNil QGVAR(GarageHelperService)) then { call FUNC(initHelperService); true };
if (isNil QGVAR(GarageRepository)) then { call FUNC(initRepository); true };
if (isNil QGVAR(GarageContextService)) then { call FUNC(initContextService); true };
if (isNil QGVAR(GaragePayloadService)) then { call FUNC(initPayloadService); true };
if (isNil QGVAR(GarageActionService)) then { call FUNC(initActionService); true };
if (isNil QGVAR(GarageUIBridge)) then { call FUNC(initUIBridge); true };
if (isNil QGVAR(VGRepository)) then { call FUNC(initVGRepository); true };

[QGVAR(initGarage), {
    GVAR(GarageRepository) call ["init", []];
}] call CFUNC(addEventHandler);

[QGVAR(responseInitGarage), {
    params [["_data", createHashMap, [createHashMap]]];

    GVAR(GarageRepository) call ["sync", [_data]];
    if !(isNil QGVAR(GarageUIBridge)) then {
        GVAR(GarageUIBridge) call ["refreshGarage", []];
    };
}] call CFUNC(addEventHandler);

[QGVAR(responseSyncGarage), {
    params [["_data", createHashMap, [createHashMap, []]]];

    GVAR(GarageRepository) call ["sync", [_data]];
    if !(isNil QGVAR(GarageUIBridge)) then {
        GVAR(GarageUIBridge) call ["refreshGarage", []];
    };
}] call CFUNC(addEventHandler);

[QGVAR(responseGarageAction), {
    params [["_payload", createHashMap, [createHashMap]]];

    if !(isNil QGVAR(GarageActionService)) then {
        GVAR(GarageActionService) call ["handleActionResponse", [_payload]];
    };
}] call CFUNC(addEventHandler);

[QGVAR(responseSpawnUnlocked), {
    params [["_message", "", [""]]];

    EGVAR(notifications,NotificationService) call ["create", ["warning", "Virtual Garage", _message, 4000]];
}] call CFUNC(addEventHandler);

[QGVAR(initVG), {
    GVAR(VGRepository) call ["init", []];
}] call CFUNC(addEventHandler);

[QGVAR(responseInitVG), {
    params [["_data", createHashMap, [createHashMap]]];

    GVAR(VGRepository) call ["sync", [_data]];
}] call CFUNC(addEventHandler);

[QGVAR(responseSyncVG), {
    params [["_data", createHashMap, [createHashMap, []]]];

    GVAR(VGRepository) call ["sync", [_data]];
}] call CFUNC(addEventHandler);

[{
    EGVAR(actor,ActorRepository) get "isLoaded";
}, {
    [QGVAR(initGarage), []] call CFUNC(localEvent);
}] call CFUNC(waitUntilAndExecute);

[{
    GVAR(GarageRepository) get "isLoaded";
}, {
    [QGVAR(initVG), []] call CFUNC(localEvent);
}] call CFUNC(waitUntilAndExecute);
