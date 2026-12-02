#include "..\script_component.hpp"

/*
 * File: fnc_initPermissionService.sqf
 * Author: IDSolutions
 * Date: 2026-03-30
 * Public: No
 *
 * Description:
 * Initializes the CAD permission service for dispatcher authorization checks.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * CAD permission service object [HASHMAP OBJECT]
 *
 * Example:
 * call forge_server_cad_fnc_initPermissionService
 */

#pragma hemtt ignore_variables ["_self"]
GVAR(PermissionServiceBaseClass) = compileFinal createHashMapFromArray [
    ["#type", "CadPermissionServiceBaseClass"],
    ["canDispatch", compileFinal {
        params [["_uid", "", [""]]];

        if (_uid isEqualTo "") exitWith { false };

        private _orgID = EGVAR(actor,ActorStore) call ["getOrganization", [_uid]];

        // Default-org CEO and dispatcher slots ("ceo" / "dispatch" in mission.sqm).
        // Checked before loading the org record: the default org may have no
        // stored record, which used to refuse these slots before they were seen.
        private _isDispatchSlot = false;
        if (_orgID isEqualTo "default") then {
            private _player = [_uid] call EFUNC(common,getPlayer);
            if (_player isNotEqualTo objNull) then {
                _isDispatchSlot = (toLowerANSI (vehicleVarName _player)) in ["ceo", "dispatch"];
            };
        };
        if (_isDispatchSlot) exitWith { true };

        // The owner (CEO) of the player's own organisation.
        private _org = EGVAR(org,OrgStore) call ["loadById", [_orgID]];
        if (_org isEqualTo createHashMap) exitWith { false };

        (_org getOrDefault ["owner", ""]) isEqualTo _uid
    }],
    ["isDispatcherOnline", compileFinal {
        // True when any connected player can dispatch. While none is, group
        // leaders may claim contracts themselves (see ContractService.claim).
        (allPlayers findIf {
            private _uid = getPlayerUID _x;
            _uid isNotEqualTo "" && { _self call ["canDispatch", [_uid]] }
        }) >= 0
    }]
];

createHashMapObject [GVAR(PermissionServiceBaseClass)]
