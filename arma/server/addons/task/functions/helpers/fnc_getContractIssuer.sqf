#include "..\script_component.hpp"

/*
 * Author: IDSolutions
 * The faction offering a generated contract. The first one set wins:
 * 1. the mission's own CfgMissions type issuer
 * 2. a random CfgForgeFactions faction listing the type in contracts[],
 *    leaving out the one the enemy belongs to
 * 3. the mission's contractIssuer
 * 4. this addon's type issuer
 *
 * Arguments:
 * 0: Mission type config <CONFIG>
 *
 * Return Value:
 * Faction, or "" to use the default contractIssuer <STRING>
 *
 * Example:
 * [_deliveryConfig] call forge_server_task_fnc_getContractIssuer
 *
 * Public: No
 */

params [["_config", configNull, [configNull]]];

private _type = configName _config;
private _missionRoot = missionConfigFile >> "CfgMissions";
private _typeIssuer = _missionRoot >> "MissionTypes" >> _type >> "issuer";
if (isText _typeIssuer) exitWith { getText _typeIssuer };

(call EFUNC(org,getFactions)) params ["_order", "_factions"];
private _enemy = call FUNC(getEnemyFaction);
private _offering = _order select {
    _x isNotEqualTo _enemy && { (toUpperANSI _type) in ((_factions get _x) get "contracts") }
};
if (_offering isNotEqualTo []) exitWith { selectRandom _offering };

if (isText (_missionRoot >> "contractIssuer")) exitWith { getText (_missionRoot >> "contractIssuer") };

getText ([_config, "issuer"] call FUNC(getMissionTypeEntry))
