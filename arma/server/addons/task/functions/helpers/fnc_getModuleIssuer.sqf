#include "..\script_component.hpp"

/*
 * Author: IDSolutions
 * The faction a placed task module's contract is from: its Custom Issuer
 * (a CfgForgeFactions class name), else its Issuer choice.
 *
 * Arguments:
 * 0: Task module <OBJECT>
 *
 * Return Value:
 * Faction, "" for the mission default <STRING>
 *
 * Example:
 * [_logic] call forge_server_task_fnc_getModuleIssuer
 *
 * Public: No
 */

params [["_logic", objNull, [objNull]]];

private _custom = trim (_logic getVariable ["CustomIssuer", ""]);
if (_custom isNotEqualTo "") exitWith { _custom };
_logic getVariable ["Issuer", ""]
