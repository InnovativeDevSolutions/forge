#include "..\script_component.hpp"

/*
 * Author: IDSolutions
 * Finds a setting of a mission type. A mission's own CfgMissions replaces
 * this addon's, so one written before a setting existed lacks it; the
 * addon's entry for the same type is used then.
 *
 * Arguments:
 * 0: Mission type config <CONFIG>
 * 1: Setting name <STRING>
 *
 * Return Value:
 * Config entry, configNull when neither has it <CONFIG>
 *
 * Example:
 * [_attackConfig, "requiredReputation"] call forge_server_task_fnc_getMissionTypeEntry
 *
 * Public: No
 */

params [["_config", configNull, [configNull]], ["_name", "", [""]]];

private _entry = _config >> _name;
if !(isNull _entry) exitWith { _entry };

configFile >> "CfgMissions" >> "MissionTypes" >> configName _config >> _name
