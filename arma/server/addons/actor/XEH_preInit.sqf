#include "script_component.hpp"

// Only the server runs the server mod, also when a player who joins has it loaded.
if (!isServer) exitWith {};

PREP_RECOMPILE_START;
#include "XEH_PREP.hpp"
PREP_RECOMPILE_END;

[QGVAR(requestInitActor), {
    params [["_uid", "", [""]]];

    if (_uid isEqualTo "") exitWith { diag_log "[FORGE:Server:Actor] Empty/Invalid UID!" };
    // Read from forge-webapi in the background so a slow API cannot stall
    // the server; init then runs from the extension's hot state.
    ["actor", _uid, {
        params ["_uid"];
        GVAR(ActorStore) call ["init", [_uid]];
    }] call EFUNC(extension,preload);
}] call CFUNC(addEventHandler);

[QGVAR(requestSaveActor), {
    params [["_uid", "", [""]]];

    if (_uid isEqualTo "") exitWith { diag_log "[FORGE:Server:Actor] Empty/Invalid UID!" };

    GVAR(ActorStore) call ["snapshot", [_uid]];
    private _finalData = GVAR(ActorStore) call ["save", [_uid]];
    private _player = [_uid] call EFUNC(common,getPlayer);

    [CRPC(actor,responseSyncActor), [_finalData], _player] call CFUNC(targetEvent);
}] call CFUNC(addEventHandler);
