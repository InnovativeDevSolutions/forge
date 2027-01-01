#include "script_component.hpp"

// Not in the main menu background scene: no server to load from there.
if !(IN_MISSION) exitWith {};

if (isNil QGVAR(Interior)) then { call FUNC(initInterior); };
if (isNil QGVAR(Ambience)) then { call FUNC(initAmbience); };
if (isNil QGVAR(Elevator)) then { call FUNC(initElevator); };

// The server let the player in.
[QGVAR(enterOffice), {
    GVAR(Elevator) call ["goUp", _this];
}] call CFUNC(addEventHandler);

// The server did not; it also sent a notification that says why.
[QGVAR(officeRefused), {
    GVAR(Elevator) set ["busy", false];
}] call CFUNC(addEventHandler);

// The server sends the player out: the organization lost the office, or the
// player left the organization.
[QGVAR(leaveOffice), {
    GVAR(Elevator) call ["sendOut", _this];
}] call CFUNC(addEventHandler);

[QGVAR(invited), {
    GVAR(Elevator) call ["onInvited", _this];
}] call CFUNC(addEventHandler);

[{
    !isNil QEGVAR(actor,ActorRepository) && { !isNil "forge_server_headquarters_entrances" }
}, {
    GVAR(Elevator) call ["createMarkers", []];
}] call CFUNC(waitUntilAndExecute);
