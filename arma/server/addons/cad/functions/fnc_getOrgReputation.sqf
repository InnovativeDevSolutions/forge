#include "..\script_component.hpp"

/*
 * File: fnc_getOrgReputation.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Reads an organization's reputation for the CAD, so it can show which
 * contracts a group's organization can take.
 *
 * Arguments:
 * 0: Organization ID [STRING]
 *
 * Return Value:
 * Reputation, 0 when the org can't be loaded [NUMBER]
 *
 * Example:
 * ["default"] call forge_server_cad_fnc_getOrgReputation
 */

params [["_orgID", "", [""]]];

if (_orgID isEqualTo "" || { isNil QEGVAR(org,OrgStore) }) exitWith { 0 };

private _reputation = (EGVAR(org,OrgStore) call ["loadById", [_orgID]]) getOrDefault ["reputation", 0];
[0, _reputation] select (_reputation isEqualType 0)
