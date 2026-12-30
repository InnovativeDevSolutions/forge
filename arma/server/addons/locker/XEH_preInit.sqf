#include "script_component.hpp"

// Only the server runs the server mod, also when a player who joins has it loaded.
if (!isServer) exitWith {};

PREP_RECOMPILE_START;
#include "XEH_PREP.hpp"
PREP_RECOMPILE_END;

// private _category = [QUOTE(MOD_NAME), LLSTRING(displayName)];

[QGVAR(requestInitLocker), {
    params [["_uid", "", [""]]];

    if (_uid isEqualTo "") exitWith { diag_log "[FORGE:Server:Locker] Empty/Invalid UID!" };
    // Read from forge-webapi in the background so a slow API cannot stall
    // the server; init then runs from the extension's hot state.
    ["locker", _uid, {
        params ["_uid"];
        GVAR(LockerStore) call ["init", [_uid]];
    }] call EFUNC(extension,preload);
}] call CFUNC(addEventHandler);

[QGVAR(requestSaveLocker), {
    params [["_uid", "", [""]]];

    if (_uid isEqualTo "") exitWith { diag_log "[FORGE:Server:Locker] Empty/Invalid UID!" };

    private _finalData = GVAR(LockerStore) call ["save", [_uid]];
    private _player = [_uid] call EFUNC(common,getPlayer);

    [CRPC(locker,responseSyncLocker), [_finalData], _player] call CFUNC(targetEvent);
}] call CFUNC(addEventHandler);

[QGVAR(requestOverrideLocker), {
    params [["_uid", "", [""]], ["_data", createHashMap, [createHashMap]]];

    if (_uid isEqualTo "") exitWith { diag_log "[FORGE:Server:Locker] Empty/Invalid UID!" };
    private _finalData = GVAR(LockerStore) call ["override", [_uid, _data, false]];

    private _player = [_uid] call EFUNC(common,getPlayer);
    [CRPC(locker,responseSyncLocker), [_finalData], _player] call CFUNC(targetEvent);
}] call CFUNC(addEventHandler);

[QGVAR(requestInitVA), {
    params [["_uid", "", [""]]];

    if (_uid isEqualTo "") exitWith { diag_log "[FORGE:Server:VArsenal] Empty/Invalid UID!" };
    // Read from forge-webapi in the background so a slow API cannot stall
    // the server; init then runs from the extension's hot state.
    ["vlocker", _uid, {
        params ["_uid"];
        GVAR(VAStore) call ["init", [_uid]];
    }] call EFUNC(extension,preload);
}] call CFUNC(addEventHandler);

[QGVAR(requestSaveVA), {
    params [["_uid", "", [""]]];

    if (_uid isEqualTo "") exitWith { diag_log "[FORGE:Server:VArsenal] Empty/Invalid UID!" };

    private _finalData = GVAR(VAStore) call ["save", [_uid]];
    private _player = [_uid] call EFUNC(common,getPlayer);

    [CRPC(locker,responseSyncVA), [_finalData], _player] call CFUNC(targetEvent);
}] call CFUNC(addEventHandler);

