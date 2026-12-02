#include "..\script_component.hpp"

/*
 * Author: IDSolutions
 * Counts one defused IED towards its defuse task.
 *
 * Called from the vanilla defuse hold action (forge_server_task_iedDefused)
 * and, with ACE, from ace_explosives_defuse (forge_server_compat_ace).
 *
 * Arguments:
 * Event arguments <ARRAY>; the first object in it is the explosive.
 *
 * Return Value:
 * None
 *
 * Public: No
 */

private _taskID = "";
private _explosive = objNull;
{
    if (_x isEqualType objNull && { !isNull _x }) then {
        if (isNull _explosive) then { _explosive = _x; };
        _taskID = _x getVariable ["assignedTask", ""];
        if (_taskID isNotEqualTo "") exitWith {};
    };
} forEach _this;

if (_taskID isEqualTo "" && { !isNull _explosive }) then {
    _taskID = GVAR(TaskStore) call ["findTaskEntityOwner", ["ieds", _explosive]];
};

if (_taskID isEqualTo "") exitWith {
    ["WARNING", format [
        "IED defuse ignored: No assignedTask found. Explosive=%1, Type=%2, NetID=%3",
        _explosive,
        typeOf _explosive,
        netId _explosive
    ]] call EFUNC(common,log);
};

GVAR(TaskStore) call ["incrementDefuseCount", [_taskID]];
