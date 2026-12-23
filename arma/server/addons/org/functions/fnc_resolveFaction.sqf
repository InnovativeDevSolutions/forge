#include "..\script_component.hpp"

/*
 * File: fnc_resolveFaction.sqf
 * Author: IDSolutions
 * Public: Yes
 *
 * Description:
 * Turns a side, a side name or a CfgForgeFactions class name, in any case,
 * into the faction id standings are kept under.
 *
 * Arguments:
 * 0: Side or faction name [SIDE, STRING]
 *
 * Return Value:
 * Faction id, "" when unknown [STRING]
 *
 * Example:
 * ["HarborAuthority"] call forge_server_org_fnc_resolveFaction // "HARBORAUTHORITY"
 */

params [["_value", "", ["", west]]];

if (_value isEqualType west) then { _value = str _value; };
(call FUNC(getFactions)) params ["", "", "_names"];
_names getOrDefault [toUpperANSI _value, ""]
