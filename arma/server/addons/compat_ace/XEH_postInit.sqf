#include "script_component.hpp"

// Only the server runs the server mod, also when a player who joins has it loaded.
if (!isServer) exitWith {};

// Count ACE defuses towards defuse tasks (ACE removes the device itself).
["ace_explosives_defuse", {
    call EFUNC(task,handleIedDefused);
}] call CFUNC(addEventHandler);

diag_log "[FORGE:Server:CompatACE] ACE compatibility active.";
