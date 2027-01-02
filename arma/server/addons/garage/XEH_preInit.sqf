#include "script_component.hpp"

SERVER_ONLY;

PREP_RECOMPILE_START;
#include "XEH_PREP.hpp"
PREP_RECOMPILE_END;

// private _category = [QUOTE(MOD_NAME), LLSTRING(displayName)];

[QGVAR(requestInitGarage), {
    params [["_uid", "", [""]]];

    if (_uid isEqualTo "") exitWith { diag_log "[FORGE:Server:Garage] Empty/Invalid UID!" };
    // Read from forge-webapi in the background so a slow API cannot stall
    // the server; init then runs from the extension's hot state.
    ["garage", _uid, {
        params ["_uid"];
        GVAR(GarageStore) call ["init", [_uid]];
    }] call EFUNC(extension,preload);
}] call CFUNC(addEventHandler);

[QGVAR(requestSaveGarage), {
    params [["_uid", "", [""]]];

    if (_uid isEqualTo "") exitWith { diag_log "[FORGE:Server:Garage] Empty/Invalid UID!" };

    private _finalData = GVAR(GarageStore) call ["save", [_uid]];
    private _player = [_uid] call EFUNC(common,getPlayer);

    [CRPC(garage,responseSyncGarage), [_finalData], _player] call CFUNC(targetEvent);
}] call CFUNC(addEventHandler);

[QGVAR(requestStoreVehicle), {
    params [["_uid", "", [""]], ["_netId", "", [""]], ["_garage", objNull, [objNull]]];

    ["store", _uid, GVAR(VehicleService) call ["store", [_uid, _netId, _garage]]] call FUNC(sendActionResult);
}] call CFUNC(addEventHandler);

[QGVAR(requestRetrieveVehicle), {
    params [["_uid", "", [""]], ["_plate", "", [""]], ["_garage", objNull, [objNull]]];

    ["retrieve", _uid, GVAR(VehicleService) call ["retrieve", [_uid, _plate, _garage]]] call FUNC(sendActionResult);
}] call CFUNC(addEventHandler);

[QGVAR(requestSpawnUnlocked), {
    params [["_uid", "", [""]], ["_className", "", [""]], ["_garage", objNull, [objNull]], ["_look", [], [[]]]];

    (GVAR(VehicleService) call ["spawnUnlocked", [_uid, _className, _garage, _look]]) params ["_success", "_message"];
    if (_success) exitWith {};

    private _player = [_uid] call EFUNC(common,getPlayer);
    if (isNull _player) exitWith {};
    [CRPC(garage,responseSpawnUnlocked), [_message], _player] call CFUNC(targetEvent);
}] call CFUNC(addEventHandler);

[QGVAR(requestInitVG), {
    params [["_uid", "", [""]]];

    if (_uid isEqualTo "") exitWith { diag_log "[FORGE:Server:VGarage] Empty/Invalid UID!" };
    // Read from forge-webapi in the background so a slow API cannot stall
    // the server; init then runs from the extension's hot state.
    ["vgarage", _uid, {
        params ["_uid"];
        GVAR(VGarageStore) call ["init", [_uid]];
    }] call EFUNC(extension,preload);
}] call CFUNC(addEventHandler);

[QGVAR(requestSaveVG), {
    params [["_uid", "", [""]]];

    if (_uid isEqualTo "") exitWith { diag_log "[FORGE:Server:VGarage] Empty/Invalid UID!" };

    private _finalData = GVAR(VGarageStore) call ["save", [_uid]];
    private _player = [_uid] call EFUNC(common,getPlayer);

    [CRPC(garage,responseSyncVG), [_finalData], _player] call CFUNC(targetEvent);
}] call CFUNC(addEventHandler);

