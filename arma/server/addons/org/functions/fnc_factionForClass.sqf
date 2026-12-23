#include "..\script_component.hpp"

/*
 * File: fnc_factionForClass.sqf
 * Author: IDSolutions
 * Public: Yes
 *
 * Description:
 * The faction units of a CfgFactionClasses class belong to while fighting
 * on a side: the first custom faction of that side with the class in its
 * members[], else the side itself.
 *
 * Arguments:
 * 0: CfgFactionClasses class name [STRING]
 * 1: Side the units are on [SIDE, STRING]
 *
 * Return Value:
 * Faction id, "" when the side is not WEST, EAST, GUER or CIV [STRING]
 *
 * Example:
 * [faction _unit, side group _unit] call forge_server_org_fnc_factionForClass
 */

params [["_class", "", [""]], ["_side", "", ["", west]]];

_side = [_side] call FUNC(resolveFaction);
if (_side isEqualTo "" || { _class isEqualTo "" }) exitWith { _side };

(call FUNC(getFactions)) params ["_order", "_factions"];
_class = toUpperANSI _class;

private _index = _order findIf {
    private _faction = _factions get _x;
    (_faction get "custom") && { (_faction get "side") isEqualTo _side } && { _class in (_faction get "members") }
};
if (_index < 0) exitWith { _side };
_order select _index
