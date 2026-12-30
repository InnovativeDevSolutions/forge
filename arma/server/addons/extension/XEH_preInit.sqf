#include "script_component.hpp"

// Only the server runs the server mod, also when a player who joins has it loaded.
if (!isServer) exitWith {};

PREP_RECOMPILE_START;
#include "XEH_PREP.hpp"
PREP_RECOMPILE_END;

// private _category = [QUOTE(MOD_NAME), LLSTRING(displayName)];

// Handlers registered with FUNC(setHandler), keyed by callback name. Other
// callbacks (icom, preload) are handled in forge_server_main, so skip names
// with no handler here.
addMissionEventHandler ["ExtensionCallback", {
    params ["_name", "_function", "_data"];
    if (isNil QGVAR(handlers)) exitWith {};
    private _entry = GVAR(handlers) get _name;
    if (isNil "_entry") exitWith {};
    _entry params ["_handler", "_arguments"];
    [_function, (fromJSON _data), _arguments] call _handler;
}];
