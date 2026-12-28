#include "..\..\script_component.hpp"

/*
 * File: fnc_orgStoreTreasury.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Treasury: organization funds, payroll, payments to members, and
 * paying store checkouts from the treasury.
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
 * call forge_server_org_fnc_orgStoreTreasury
 */

#pragma hemtt ignore_variables ["_self"]
createHashMapFromArray [
    ["updateOrgTreasuryFunds", compileFinal {
        params [["_orgID", "", [""]], ["_funds", 0, [0]]];

        if (_orgID isEqualTo "") exitWith { createHashMap };

        private _org = _self call ["loadById", [_orgID]];
        if (_org isEqualTo createHashMap) exitWith { createHashMap };

        private _nextOrg = +_org;
        _nextOrg set ["funds", _funds];

        private _updatedOrg = _self call ["callHotOrg", ["org:hot:override", [_orgID, toJSON _nextOrg]]];
        if (_updatedOrg isEqualTo createHashMap) exitWith { createHashMap };

        _self call ["saveById", [_orgID]]
    }],
    ["runPayroll", compileFinal {
        params [["_requesterUid", "", [""]], ["_amountPerMember", 0, [0]]];

        private _result = createHashMapFromArray [
            ["success", false],
            ["message", ""],
            ["memberUids", []]
        ];

        if (_requesterUid isEqualTo "" || { _amountPerMember <= 0 }) exitWith {
            _result set ["message", "A valid payroll amount is required."];
            _result
        };

        private _orgID = EGVAR(actor,ActorStore) call ["getOrganization", [_requesterUid]];
        private _requesterPlayer = [_requesterUid] call EFUNC(common,getPlayer);
        private _requesterIsDefaultOrgCeo = (
            _requesterPlayer isNotEqualTo objNull
            && { _orgID isEqualTo "default" }
            && { toLowerANSI (vehicleVarName _requesterPlayer) isEqualTo "ceo" }
        );

        private _org = _self call ["loadById", [_orgID]];
        if (_org isEqualTo createHashMap) exitWith {
            _result set ["message", "Organization data could not be loaded."];
            _result
        };

        private _ownerUid = _org getOrDefault ["owner", ""];
        private _canManageTreasury = (
            _requesterUid isEqualTo _ownerUid
            || { _orgID isEqualTo "default" && { _requesterIsDefaultOrgCeo } }
        );
        if !(_canManageTreasury) exitWith {
            _result set ["message", "Only the organization leader or CEO can manage treasury actions."];
            _result
        };

        private _membersRaw = _org getOrDefault ["members", createHashMap];
        private _memberUids = [];
        {
            private _memberUid = _y getOrDefault ["uid", ""];
            if (_memberUid isNotEqualTo "") then {
                _memberUids pushBackUnique _memberUid;
            };
        } forEach _membersRaw;

        // The owner is separate from members but still gets payroll.
        if (_ownerUid isNotEqualTo "" && { toLowerANSI _ownerUid isNotEqualTo "server" }) then {
            _memberUids pushBackUnique _ownerUid;
        };

        if (_memberUids isEqualTo []) exitWith {
            _result set ["message", "No members available for payroll."];
            _result
        };

        private _total = _amountPerMember * count _memberUids;
        private _funds = _org getOrDefault ["funds", 0];
        if (_total > _funds) exitWith {
            _result set ["message", "Insufficient org funds for payroll."];
            _result
        };

        {
            private _memberData = _membersRaw getOrDefault [_x, createHashMap];
            private _memberName = _memberData getOrDefault ["name", "a member"];
            private _ok = _self call ["creditMemberBank", [_x, _amountPerMember, format ["Received payroll of $%1 from %2.", [_amountPerMember] call EFUNC(common,formatNumber), _org getOrDefault ["name", "the organization"]]]];
            if !(_ok) exitWith {
                _result set ["message", format ["Failed to credit payroll for %1.", _memberName]];
                _result set ["success", false];
            };
        } forEach _memberUids;
        if (_result getOrDefault ["message", ""] isNotEqualTo "") exitWith { _result };

        private _savedOrg = _self call ["updateOrgTreasuryFunds", [_orgID, _funds - _total]];
        if (_savedOrg isEqualTo createHashMap) exitWith {
            _result set ["message", "Payroll was credited, but organization funds could not be updated."];
            _result
        };

        _result set ["success", true];
        _result set ["message", format ["Payroll sent to %1 members for $%2.", count _memberUids, [_total] call EFUNC(common,formatNumber)]];
        _result set ["memberUids", _memberUids];
        _result
    }],
    ["transferFunds", compileFinal {
        params [["_requesterUid", "", [""]], ["_memberUid", "", [""]], ["_memberName", "", [""]], ["_amount", 0, [0]]];

        private _result = createHashMapFromArray [
            ["success", false],
            ["message", ""],
            ["memberUids", []]
        ];

        if (_requesterUid isEqualTo "" || { _memberUid isEqualTo "" } || { _amount <= 0 }) exitWith {
            _result set ["message", "A valid member and transfer amount are required."];
            _result
        };

        private _orgID = EGVAR(actor,ActorStore) call ["getOrganization", [_requesterUid]];
        private _requesterPlayer = [_requesterUid] call EFUNC(common,getPlayer);
        private _requesterIsDefaultOrgCeo = (
            _requesterPlayer isNotEqualTo objNull
            && { _orgID isEqualTo "default" }
            && { toLowerANSI (vehicleVarName _requesterPlayer) isEqualTo "ceo" }
        );

        private _org = _self call ["loadById", [_orgID]];
        if (_org isEqualTo createHashMap) exitWith {
            _result set ["message", "Organization data could not be loaded."];
            _result
        };

        private _ownerUid = _org getOrDefault ["owner", ""];
        private _canManageTreasury = (
            _requesterUid isEqualTo _ownerUid
            || { _orgID isEqualTo "default" && { _requesterIsDefaultOrgCeo } }
        );
        if !(_canManageTreasury) exitWith {
            _result set ["message", "Only the organization leader or CEO can manage treasury actions."];
            _result
        };

        private _membersRaw = _org getOrDefault ["members", createHashMap];
        private _memberData = _membersRaw getOrDefault [_memberUid, createHashMap];
        // The owner is separate from members but can still receive funds.
        if (_memberData isEqualTo createHashMap && { _memberUid isEqualTo _ownerUid }) then {
            _memberData = createHashMapFromArray [["uid", _memberUid], ["name", _memberName]];
        };
        if (_memberData isEqualTo createHashMap) exitWith {
            _result set ["message", "Selected member was not found in the organization roster."];
            _result
        };

        private _funds = _org getOrDefault ["funds", 0];
        if (_amount > _funds) exitWith {
            _result set ["message", "Insufficient org funds for this transfer."];
            _result
        };

        private _resolvedMemberName = _memberData getOrDefault ["name", _memberName];
        private _ok = _self call ["creditMemberBank", [_memberUid, _amount, format ["Received treasury transfer of $%1 from %2.", [_amount] call EFUNC(common,formatNumber), _org getOrDefault ["name", "the organization"]]]];
        if !(_ok) exitWith {
            _result set ["message", format ["Failed to transfer funds to %1.", _resolvedMemberName]];
            _result
        };

        private _savedOrg = _self call ["updateOrgTreasuryFunds", [_orgID, _funds - _amount]];
        if (_savedOrg isEqualTo createHashMap) exitWith {
            _result set ["message", "Transfer was credited, but organization funds could not be updated."];
            _result
        };

        _result set ["success", true];
        _result set ["message", format ["$%1 sent to %2.", [_amount] call EFUNC(common,formatNumber), _resolvedMemberName]];
        _result set ["memberUids", [_memberUid]];
        _result
    }],
    ["creditMemberBank", compileFinal {
        params [["_memberUid", "", [""]], ["_amount", 0, [0]], ["_message", "", [""]]];

        if (_memberUid isEqualTo "" || { _amount <= 0 }) exitWith { false };

        private _account = EGVAR(bank,BankStore) call ["get", [_memberUid, ""]];
        if (_account isEqualTo createHashMap) then {
            _account = EGVAR(bank,BankStore) call ["init", [_memberUid]];
        };
        if (_account isEqualTo createHashMap) exitWith { false };

        private _currentBank = _account getOrDefault ["bank", 0];
        private _patch = EGVAR(bank,BankStore) call ["mset", [_memberUid, createHashMapFromArray [["bank", _currentBank + _amount]], true]];
        if (_patch isEqualTo createHashMap) exitWith { false };
        if (isNil QEGVAR(common,EventBus)) then {
            EGVAR(bank,BankMessenger) call ["sendAccountSync", [_memberUid, _patch]];
        } else {
            EGVAR(common,EventBus) call ["emit", [
                "bank.account.sync.requested",
                createHashMapFromArray [
                    ["uid", _memberUid],
                    ["account", +_patch]
                ],
                createHashMapFromArray [["source", "org"]]
            ]];
        };

        if (_message isNotEqualTo "") then {
            if (isNil QEGVAR(common,EventBus)) then {
                EGVAR(bank,BankMessenger) call ["sendNotification", [_memberUid, "info", "Treasury", _message]];
            } else {
                EGVAR(common,EventBus) call ["emit", [
                    "notification.requested",
                    createHashMapFromArray [
                        ["uids", [_memberUid]],
                        ["notificationType", "info"],
                        ["title", "Treasury"],
                        ["message", _message]
                    ],
                    createHashMapFromArray [["source", "org"]]
                ]];
            };
        };

        true
    }],
    ["syncBankPatch", compileFinal {
        params [["_uid", "", [""]], ["_patch", createHashMap, [createHashMap]]];

        if (_uid isEqualTo "" || { _patch isEqualTo createHashMap }) exitWith { false };

        if (isNil QEGVAR(common,EventBus)) then {
            EGVAR(bank,BankMessenger) call ["sendAccountSync", [_uid, _patch]];
        } else {
            EGVAR(common,EventBus) call ["emit", [
                "bank.account.sync.requested",
                createHashMapFromArray [
                    ["uid", _uid],
                    ["account", +_patch]
                ],
                createHashMapFromArray [["source", "org"]]
            ]];
        };

        true
    }],
    ["chargeCheckout", compileFinal {
        params [
            ["_requesterUid", "", [""]],
            ["_requesterPlayer", objNull, [objNull]],
            ["_source", "org_funds", [""]],
            ["_amount", 0, [0]],
            ["_commit", false, [false]],
            ["_allowMemberCharge", false, [false]],
            ["_recordMemberDebt", false, [false]]
        ];

        private _result = createHashMapFromArray [
            ["success", false],
            ["message", "Unable to process organization payment."],
            ["patch", createHashMap],
            ["memberUids", []],
            ["persisted", false],
            ["persistenceMessage", ""]
        ];

        private _orgID = EGVAR(actor,ActorStore) call ["getOrganization", [_requesterUid]];
        private _requesterIsDefaultOrgCeo = (
            _requesterPlayer isNotEqualTo objNull
            && { _orgID isEqualTo "default" }
            && { toLowerANSI (vehicleVarName _requesterPlayer) isEqualTo "ceo" }
        );

        // The debt is recorded under this name for the owner, who is not on
        // the member list.
        private _requesterName = _self call ["resolveActorName", [_requesterUid, _requesterPlayer, EGVAR(actor,ActorStore) call ["load", [_requesterUid]]]];

        private _context = createHashMapFromArray [
            ["requesterUid", _requesterUid],
            ["requesterName", _requesterName],
            ["orgId", _orgID],
            ["requesterIsDefaultOrgCeo", _requesterIsDefaultOrgCeo],
            ["allowMemberCharge", _allowMemberCharge],
            ["recordMemberDebt", _recordMemberDebt],
            ["source", _source],
            ["amount", _amount],
            ["commit", _commit]
        ];

        private _envelope = _self call ["callHotOrgEnvelope", ["org:hot:charge_checkout", [toJSON _context]]];
        if (_envelope isEqualTo createHashMap) exitWith { _result };

        _result set ["success", true];
        _result set ["message", _envelope getOrDefault ["message", ""]];
        _result set ["patch", _envelope getOrDefault ["patch", createHashMap]];
        _result set ["memberUids", _envelope getOrDefault ["memberUids", []]];
        _self call ["persistMutationResult", [_orgID, _result, "Organization checkout charge"]]
    }]
]
