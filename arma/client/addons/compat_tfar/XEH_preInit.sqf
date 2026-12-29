#include "script_component.hpp"

// TFAR links a microDAGR to every player just after they spawn, unless its
// "give microDAGR" setting is off. It goes in the watch slot and replaces the
// watch Forge has just restored. While Forge manages gear, players keep what
// they had, so TFAR's handout is turned off.
GVAR(stopMicroDagr) = {
    if (missionNamespace getVariable [QEGVAR(actor,enableGear), true]) then {
        missionNamespace setVariable ["TFAR_giveMicroDagrToSoldier", false];
    };
};

// All settings are in by now, and TFAR waits for this event before its first
// handout.
["CBA_settingsInitialized", {
    call GVAR(stopMicroDagr);
}] call CFUNC(addEventHandler);

// CBA writes the setting's own value back whenever it is refreshed.
["CBA_SettingChanged", {
    params ["_setting"];
    if (_setting == "TFAR_giveMicroDagrToSoldier") then { call GVAR(stopMicroDagr); };
}] call CFUNC(addEventHandler);
