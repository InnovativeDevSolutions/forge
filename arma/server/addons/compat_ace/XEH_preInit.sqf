#include "script_component.hpp"

SERVER_ONLY;

// Runs after the task preInit (a required addon): IEDs use ACE's defuse
// interaction, so the vanilla hold action is not added.
EGVAR(task,vanillaDefuse) = false;
