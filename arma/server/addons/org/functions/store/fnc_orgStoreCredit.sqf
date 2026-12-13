#include "..\..\script_component.hpp"

/*
 * File: fnc_orgStoreCredit.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Credit lines: giving members credit and taking repayments.
 *
 * One module of the organization store (forge_server_org_OrgStore); fnc_initOrgStore.sqf joins the
 * modules with forge_server_common_fnc_defineStore.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Store methods <HASHMAP>
 *
 * Example:
 * call forge_server_org_fnc_orgStoreCredit
 */

#pragma hemtt ignore_variables ["_self"]
createHashMapFromArray [
    ["assignCreditLine", compileFinal {
        params [["_requesterUid", "", [""]], ["_memberUid", "", [""]], ["_memberName", "", [""]], ["_amount", 0, [0]]];

        private _result = createHashMapFromArray [
            ["success", false],
            ["message", ""],
            ["patch", createHashMap],
            ["memberUids", []],
            ["persisted", false],
            ["persistenceMessage", ""]
        ];

        if (_requesterUid isEqualTo "" || { _memberUid isEqualTo "" } || { _amount <= 0 }) exitWith {
            _result set ["message", "A valid requester, member, and credit amount are required."];
            _result
        };

        private _orgID = EGVAR(actor,ActorStore) call ["getOrganization", [_requesterUid]];
        private _requesterPlayer = [_requesterUid] call EFUNC(common,getPlayer);
        private _requesterIsDefaultOrgCeo = (
            _requesterPlayer isNotEqualTo objNull
            && { _orgID isEqualTo "default" }
            && { toLowerANSI (vehicleVarName _requesterPlayer) isEqualTo "ceo" }
        );

        private _context = createHashMapFromArray [
            ["requesterUid", _requesterUid],
            ["orgId", _orgID],
            ["requesterIsDefaultOrgCeo", _requesterIsDefaultOrgCeo],
            ["memberUid", _memberUid],
            ["memberName", _memberName],
            ["amount", _amount]
        ];

        private _envelope = _self call ["callHotOrgEnvelope", ["org:hot:assign_credit_line", [toJSON _context]]];
        if (_envelope isEqualTo createHashMap) exitWith {
            _result set ["message", "Unable to assign credit line."];
            _result
        };

        _result set ["success", true];
        _result set ["message", _envelope getOrDefault ["message", "Credit line assigned."]];
        _result set ["patch", _envelope getOrDefault ["patch", createHashMap]];
        _result set ["memberUids", _envelope getOrDefault ["memberUids", []]];
        _self call ["persistMutationResult", [_orgID, _result, "Credit line assignment"]]
    }],
    ["repayCreditLine", compileFinal {
        params [["_requesterUid", "", [""]], ["_amount", 0, [0]]];

        private _result = createHashMapFromArray [
            ["success", false],
            ["message", ""],
            ["patch", createHashMap],
            ["memberUids", []],
            ["persisted", false],
            ["persistenceMessage", ""]
        ];

        if (_requesterUid isEqualTo "" || { _amount <= 0 }) exitWith {
            _result set ["message", "A valid repayment amount is required."];
            _result
        };

        private _orgID = EGVAR(actor,ActorStore) call ["getOrganization", [_requesterUid]];
        private _context = createHashMapFromArray [
            ["requesterUid", _requesterUid],
            ["orgId", _orgID],
            ["amount", _amount]
        ];

        private _envelope = _self call ["callHotOrgEnvelope", ["org:hot:repay_credit_line", [toJSON _context]]];
        if (_envelope isEqualTo createHashMap) exitWith {
            _result set ["message", "Unable to apply credit repayment."];
            _result
        };

        _result set ["success", true];
        _result set ["message", _envelope getOrDefault ["message", "Credit repayment posted."]];
        _result set ["patch", _envelope getOrDefault ["patch", createHashMap]];
        _result set ["memberUids", _envelope getOrDefault ["memberUids", []]];
        _self call ["persistMutationResult", [_orgID, _result, "Credit repayment"]]
    }]
]
