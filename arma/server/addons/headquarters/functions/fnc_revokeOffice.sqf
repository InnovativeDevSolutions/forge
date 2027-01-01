#include "..\script_component.hpp"

/*
 * File: fnc_revokeOffice.sqf
 * Author: IDSolutions
 * Date: 2026-12-31
 * Public: Yes
 *
 * Description:
 * Takes an organization's office and all its rooms away, and puts the floor
 * back on sale. No money is returned. For server owners, when an
 * organization no longer plays; run it on the server.
 *
 * Arguments:
 * 0: Organization ID or name <STRING>
 *
 * Return Value:
 * What happened <STRING>
 *
 * Example:
 * ["Blackfin Logistics"] call forge_server_headquarters_fnc_revokeOffice
 */

params [["_org", "", [""]]];

if (!isServer || { isNil QGVAR(HeadquartersService) }) exitWith { "Run this on the server." };

private _matches = ((GVAR(HeadquartersService) call ["offices", []]) get "offices") select {
    (_x get "orgId") isEqualTo _org || { toLowerANSI (_x get "name") isEqualTo toLowerANSI _org }
};
if (_matches isEqualTo []) exitWith { format ["No organization with an office is called '%1'.", _org] };
if (count _matches > 1) exitWith {
    format ["More than one organization is called '%1'. Use the ID: %2.", _org, (_matches apply { _x get "orgId" }) joinString ", "]
};

GVAR(HeadquartersService) call ["revoke", [(_matches select 0) get "orgId"]]
