#include "..\script_component.hpp"

/*
 * Author: IDSolutions
 * The standing faction of the enemy picked in mission setup: the custom
 * faction it belongs to, else its side.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Faction id <STRING>
 *
 * Example:
 * call forge_server_task_fnc_getEnemyFaction
 *
 * Public: No
 */

private _side = missionNamespace getVariable ["ENEMY_SIDE", east];
if !(_side isEqualType east) then { _side = east; };

private _class = GETMVAR(ENEMY_FACTION_STR,"");
if !(_class isEqualType "") then { _class = ""; };

[_class, _side] call EFUNC(org,factionForClass)
