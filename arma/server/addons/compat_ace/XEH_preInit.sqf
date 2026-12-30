#include "script_component.hpp"

// Only the server runs the server mod, also when a player who joins has it loaded.
if (!isServer) exitWith {};

// Runs after the task preInit (a required addon): IEDs use ACE's defuse
// interaction, so the vanilla hold action is not added.
EGVAR(task,vanillaDefuse) = false;
