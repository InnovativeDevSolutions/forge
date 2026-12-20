#include "..\script_component.hpp"

/*
 * File: fnc_standingPrice.sqf
 * Author: IDSolutions
 * Public: Yes
 *
 * Description:
 * Adjusts a price by a player's organization standing with the faction that
 * sells it: cheaper with good standing, dearer with bad. See pricePerPoint
 * in CfgForgeStandings.
 *
 * Arguments:
 * 0: Player or player UID [OBJECT, STRING]
 * 1: Base price [NUMBER]
 * 2: Selling faction, "" for CfgForgeStandings serviceFaction [STRING, SIDE] (default: "")
 *
 * Return Value:
 * Adjusted price, rounded [NUMBER]
 *
 * Example:
 * [player, 500] call forge_server_org_fnc_standingPrice
 */

params [["_player", "", ["", objNull]], ["_price", 0, [0]], ["_faction", "", ["", west]]];

if (_price <= 0 || { isNil QGVAR(StandingService) }) exitWith { _price };

private _uid = if (_player isEqualType objNull) then { getPlayerUID _player } else { _player };
if (_uid isEqualTo "") exitWith { _price };

if (_faction isEqualTo "") then {
    _faction = GVAR(StandingService) call ["text", ["serviceFaction", "CIV"]];
};

round (_price * (GVAR(StandingService) call ["priceMultiplier", [_uid, _faction]]))
