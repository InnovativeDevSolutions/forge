#include "script_component.hpp"

SERVER_ONLY;

// The extension keeps loaded data until Arma closes. A player's game can host
// after playing elsewhere, so it starts from the saved data and not from an old
// copy. A dedicated server is the only one to change its data.
if (hasInterface) then {
    private _timeout = missionNamespace getVariable [QGVAR(flushTimeout), 10000];
    ["persistence:reset", [str _timeout]] call EFUNC(extension,extCall) params ["_result", "_isSuccess"];
    if (!_isSuccess || { _result isNotEqualTo "OK" }) then {
        ["WARNING", format ["Data from an earlier game may still be in memory: %1", _result]] call EFUNC(common,log);
    };
};

call FUNC(initStores);
