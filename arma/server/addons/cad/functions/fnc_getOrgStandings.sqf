#include "..\script_component.hpp"

/*
 * File: fnc_getOrgStandings.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Reads an organization's faction standings for the CAD, so it can show
 * which contracts a group's organization can take.
 *
 * Arguments:
 * 0: Organization ID [STRING]
 *
 * Return Value:
 * Faction -> standing; empty when standing is unavailable [HASHMAP]
 *
 * Example:
 * ["default"] call forge_server_cad_fnc_getOrgStandings
 */

params [["_orgID", "", [""]]];

if (_orgID isEqualTo "" || { isNil QEGVAR(org,StandingService) }) exitWith { createHashMap };

EGVAR(org,StandingService) call ["getStandings", [_orgID]]
