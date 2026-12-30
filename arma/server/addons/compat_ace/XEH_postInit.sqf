#include "script_component.hpp"

SERVER_ONLY;

// Count ACE defuses towards defuse tasks (ACE removes the device itself).
["ace_explosives_defuse", {
    call EFUNC(task,handleIedDefused);
}] call CFUNC(addEventHandler);

diag_log "[FORGE:Server:CompatACE] ACE compatibility active.";
