#include "script_component.hpp"

// Only the server runs the server mod, also when a player who joins has it loaded.
if (!isServer) exitWith {};

if !(isNil QGVAR(MEconomyStore)) then {
    GVAR(MEconomyStore) call ["init", []];
};
