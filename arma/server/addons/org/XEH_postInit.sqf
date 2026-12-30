#include "script_component.hpp"

// Only the server runs the server mod, also when a player who joins has it loaded.
if (!isServer) exitWith {};

if (isNil QEGVAR(common,EventBus)) then { call EFUNC(common,eventBus); true };
if (isNil QGVAR(SyncEventTokens)) then {
    private _sendOrgSync = {
        params ["_event"];

        private _patch = _event getOrDefault ["patch", createHashMap];
        private _memberUids = +(_event getOrDefault ["memberUids", []]);

        if (_memberUids isEqualTo []) exitWith {};

        {
            private _player = [_x] call EFUNC(common,getPlayer);
            if (isNull _player) then { continue; };
            [CRPC(org,responseSyncOrg), [_patch], _player] call CFUNC(targetEvent);
        } forEach _memberUids;
    };

    GVAR(SyncEventTokens) = [
        EGVAR(common,EventBus) call ["on", ["org.sync.requested", _sendOrgSync, "org.sync"]]
    ];
};

// Faction standing: kills change it, and a slow loop drifts it and runs
// civilian tips and ambushes.
if (isNil QGVAR(StandingService)) then { call FUNC(initStandingService); };
if (isNil QGVAR(standingKilledHandler)) then {
    GVAR(standingKilledHandler) = addMissionEventHandler ["EntityKilled", {
        params ["_unit", "_killer", "_instigator"];
        GVAR(StandingService) call ["onEntityKilled", [_unit, _killer, _instigator]];
    }];
    [{ GVAR(StandingService) call ["tick", []]; }, 10] call CFUNC(addPerFrameHandler);
};
