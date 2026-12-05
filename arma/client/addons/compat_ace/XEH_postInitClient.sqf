#include "script_component.hpp"

// The virtual locker uses the ACE arsenal: hide its save/load/export controls
// and block its keyboard shortcuts, so unlocks are only changed by Forge.
["ace_arsenal_displayOpened", {
    disableSerialization;
    params ["_display"];
    _display displayAddEventHandler ["KeyDown", "_this select 3"];
    { (_display displayCtrl _x) ctrlShow false } forEach [1002, 1003, 1004, 1005, 1006];
}] call CFUNC(addEventHandler);

diag_log "[FORGE:Client:CompatACE] ACE compatibility active.";
