#include "..\..\script_component.hpp"

/*
 * File: fnc_orgStoreLifecycle.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Lifecycle: registering, loading a player's organization on join,
 * disbanding and deleting organizations, and the registration fee.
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
 * call forge_server_org_fnc_orgStoreLifecycle
 */

#pragma hemtt ignore_variables ["_self"]
createHashMapFromArray [
    ["init", compileFinal {
        params [["_uid", "", [""]]];

        private _player = [_uid] call EFUNC(common,getPlayer);
        private _actor = EGVAR(actor,ActorStore) call ["load", [_uid]];
        private _orgID = EGVAR(actor,ActorStore) call ["getOrganization", [_uid]];
        private _finalOrg = _self call ["loadById", [_orgID]];
        if (_finalOrg isEqualTo createHashMap) then {
            ["WARNING", format ["No existing org found for %1, using default org.", _uid]] call EFUNC(common,log);
            _finalOrg = _self call ["loadById", ["default"]];
            _orgID = "default";
        };

        private _verifiedOrg = _self call ["ensureMember", [_orgID, _uid, _self call ["resolveActorName", [_uid, _player, _actor]]]];
        if (_verifiedOrg isNotEqualTo createHashMap) then {
            _finalOrg = _verifiedOrg;
        };

        [CRPC(org,responseInitOrg), [_finalOrg], _player] call CFUNC(targetEvent);

        _finalOrg
    }],
    ["register", compileFinal {
        params [["_uid", "", [""]], ["_orgName", "", [""]]];

        private _result = createHashMapFromArray [
            ["success", false],
            ["message", ""],
            ["org", createHashMap],
            ["actorPatch", createHashMap]
        ];

        if (_uid isEqualTo "" || { _orgName isEqualTo "" }) exitWith {
            _result set ["message", "A valid player and organization name are required."];
            _result
        };

        private _actor = EGVAR(actor,ActorStore) call ["load", [_uid]];
        private _existingOrgID = EGVAR(actor,ActorStore) call ["getOrganization", [_uid, ""]];
        private _orgID = EGVAR(actor,ActorStore) call ["getPhoneNumber", [_uid]];
        if (_orgID isEqualTo "") exitWith {
            _result set ["message", "Player phone number was not available for organization registration."];
            _result
        };

        private _context = createHashMapFromArray [
            ["requesterUid", _uid],
            ["requesterName", _self call ["resolveActorName", [_uid, [_uid] call EFUNC(common,getPlayer), _actor]]],
            ["orgId", _orgID],
            ["orgName", _orgName],
            ["existingOrgId", _existingOrgID]
        ];

        private _registrationFee = 50000;
        private _feeCharge = _self call ["chargeRegistrationFee", [_uid, _registrationFee]];
        if !(_feeCharge getOrDefault ["success", false]) exitWith {
            _result set ["message", _feeCharge getOrDefault ["message", "Organization registration fee could not be charged."]];
            _result
        };
        private _refundPatch = _feeCharge getOrDefault ["refundPatch", createHashMap];

        ["org:hot:register", [toJSON _context]] call EFUNC(extension,extCall) params ["_rawResult", "_isSuccess"];
        if !_isSuccess exitWith {
            _self call ["refundRegistrationFee", [_uid, _refundPatch]];
            _result set ["message", "Organization service was unavailable during registration."];
            _result
        };

        if !(_rawResult isEqualType "") exitWith {
            _self call ["refundRegistrationFee", [_uid, _refundPatch]];
            _result set ["message", "Organization service returned an invalid registration response."];
            _result
        };

        if ((_rawResult find "Error:") == 0) exitWith {
            _self call ["refundRegistrationFee", [_uid, _refundPatch]];
            _result set ["message", _rawResult select [7]];
            _result
        };

        private _envelope = fromJSON _rawResult;
        if !(_envelope isEqualType createHashMap) exitWith {
            _self call ["refundRegistrationFee", [_uid, _refundPatch]];
            _result set ["message", "Organization service returned malformed registration data."];
            _result
        };

        if ("org" in _envelope) then {
            private _syncedOrg = _self call ["syncHotOrg", [_envelope getOrDefault ["org", createHashMap]]];
            if (_syncedOrg isNotEqualTo createHashMap) then {
                _envelope set ["org", _syncedOrg];
            };
        };

        private _actorPatch = _self call ["applyActorOrganization", [_uid, _envelope getOrDefault ["actorOrganization", _orgID], _actor]];
        if (_actorPatch isEqualTo createHashMap) exitWith {
            _self call ["refundRegistrationFee", [_uid, _refundPatch]];
            _result set ["message", "Failed to assign the player to the new organization."];
            _result
        };

        // Current balances, not the ones from when the fee was charged: the
        // player may have spent or earned while registration ran.
        private _account = EGVAR(bank,BankStore) call ["get", [_uid, ""]];
        private _bankPatch = if (_account isEqualTo createHashMap) then {
            _feeCharge getOrDefault ["patch", createHashMap]
        } else {
            createHashMapFromArray [["bank", _account getOrDefault ["bank", 0]], ["cash", _account getOrDefault ["cash", 0]]]
        };
        _self call ["syncBankPatch", [_uid, _bankPatch]];
        _result set ["success", true];
        _result set ["message", _envelope getOrDefault ["message", ""]];
        _result set ["org", _envelope getOrDefault ["org", createHashMap]];
        _result set ["actorPatch", _actorPatch];
        _result
    }],
    ["chargeRegistrationFee", compileFinal {
        params [["_uid", "", [""]], ["_amount", 50000, [0]]];

        private _result = createHashMapFromArray [
            ["success", false],
            ["message", "Unable to charge the organization registration fee."],
            ["patch", createHashMap],
            ["refundPatch", createHashMap]
        ];

        if (_uid isEqualTo "" || { _amount <= 0 }) exitWith { _result };
        if (isNil QEGVAR(bank,BankStore)) exitWith {
            _result set ["message", "Bank service is unavailable for organization registration."];
            _result
        };

        private _account = EGVAR(bank,BankStore) call ["get", [_uid, ""]];
        if (_account isEqualTo createHashMap) then {
            _account = EGVAR(bank,BankStore) call ["init", [_uid]];
        };
        if (_account isEqualTo createHashMap) exitWith {
            _result set ["message", "Bank account could not be loaded for organization registration."];
            _result
        };

        private _currentBank = _account getOrDefault ["bank", 0];
        private _currentCash = _account getOrDefault ["cash", 0];
        if ((_currentBank + _currentCash) < _amount) exitWith {
            _result set ["message", format ["You need at least $%1 in personal funds to create an organization.", [_amount] call EFUNC(common,formatNumber)]];
            _result
        };

        private _bankCharge = _amount min _currentBank;
        private _cashCharge = _amount - _bankCharge;
        private _patch = createHashMapFromArray [
            ["bank", _currentBank - _bankCharge],
            ["cash", _currentCash - _cashCharge]
        ];
        // What was taken, not the old balances: registration waits on
        // forge-webapi, and the player may spend or earn in the meantime.
        private _refundPatch = createHashMapFromArray [
            ["bank", _bankCharge],
            ["cash", _cashCharge]
        ];

        private _appliedPatch = EGVAR(bank,BankStore) call ["mset", [_uid, _patch, true]];
        if (_appliedPatch isEqualTo createHashMap) exitWith {
            _result set ["message", "Organization registration fee could not be charged."];
            _result
        };

        _result set ["success", true];
        _result set ["message", ""];
        _result set ["patch", _appliedPatch];
        _result set ["refundPatch", _refundPatch];
        _result
    }],
    ["refundRegistrationFee", compileFinal {
        params [["_uid", "", [""]], ["_refundPatch", createHashMap, [createHashMap]]];

        if (_uid isEqualTo "" || { _refundPatch isEqualTo createHashMap } || { isNil QEGVAR(bank,BankStore) }) exitWith { false };

        // _refundPatch holds the amounts charged; add them back to the
        // current balances.
        private _account = EGVAR(bank,BankStore) call ["get", [_uid, ""]];
        if (_account isEqualTo createHashMap) exitWith {
            ["ERROR", format ["Could not refund the organization fee to %1: bank account not loaded.", _uid]] call EFUNC(common,log);
            false
        };
        private _patch = EGVAR(bank,BankStore) call ["mset", [_uid, createHashMapFromArray [
            ["bank", (_account getOrDefault ["bank", 0]) + (_refundPatch getOrDefault ["bank", 0])],
            ["cash", (_account getOrDefault ["cash", 0]) + (_refundPatch getOrDefault ["cash", 0])]
        ], true]];
        if (_patch isEqualTo createHashMap) exitWith { false };

        _self call ["syncBankPatch", [_uid, _patch]]
    }],
    ["disband", compileFinal {
        params [["_uid", "", [""]]];

        private _result = createHashMapFromArray [
            ["success", false],
            ["message", ""],
            ["members", []]
        ];

        if (_uid isEqualTo "") exitWith {
            _result set ["message", "A valid player UID is required."];
            _result
        };

        private _player = [_uid] call EFUNC(common,getPlayer);
        private _actor = EGVAR(actor,ActorStore) call ["load", [_uid]];
        private _orgID = EGVAR(actor,ActorStore) call ["getOrganization", [_uid]];
        private _memberName = _self call ["resolveActorName", [_uid, _player, _actor]];
        private _context = createHashMapFromArray [
            ["requesterUid", _uid],
            ["requesterName", _memberName],
            ["orgId", _orgID]
        ];

        private _envelope = _self call ["callHotOrgEnvelope", ["org:hot:disband", [toJSON _context]]];
        if (_envelope isEqualTo createHashMap) exitWith {
            _result set ["message", "Failed to disband organization."];
            _result
        };

        private _memberResults = [];
        {
            private _memberUid = _x getOrDefault ["uid", ""];
            if (_memberUid isEqualTo "") then { continue; };

            private _memberActor = EGVAR(actor,ActorStore) call ["load", [_memberUid]];
            private _actorPatch = _self call ["applyActorOrganization", [_memberUid, _x getOrDefault ["actorOrganization", "default"], _memberActor]];
            if (_actorPatch isEqualTo createHashMap) then {
                ["WARNING", format ["Failed to restore actor organization for %1 after org disband.", _memberUid]] call EFUNC(common,log);
            };

            private _responseMessage = _x getOrDefault ["message", _envelope getOrDefault ["message", "Organization disbanded."]];
            private _notificationParams = [
                ["warning", "Organization Disbanded", _responseMessage, 6000],
                ["success", "Organization Disbanded", _responseMessage, 6000]
            ] select (_x getOrDefault ["requester", false]);

            _memberResults pushBack (createHashMapFromArray [
                ["uid", _memberUid],
                ["requester", _x getOrDefault ["requester", false]],
                ["message", _responseMessage],
                ["notification", _notificationParams],
                ["actorPatch", _actorPatch]
            ]);
        } forEach (_envelope getOrDefault ["members", []]);

        _result set ["success", true];
        _result set ["message", _envelope getOrDefault ["message", "Organization disbanded."]];
        _result set ["members", _memberResults];
        _result
    }],
    ["delete", compileFinal {
        params [["_orgID", "", [""]]];

        private _result = createHashMapFromArray [
            ["success", false],
            ["message", ""]
        ];

        if (_orgID isEqualTo "" || { toLower _orgID isEqualTo "default" }) exitWith {
            _result set ["message", "Invalid organization ID."];
            _result
        };

        ["org:delete", [_orgID]] call EFUNC(extension,extCall) params ["_deleteResult", "_deleteSuccess"];
        if (!_deleteSuccess || { _deleteResult isNotEqualTo "OK" }) exitWith {
            _result set ["message", format ["Failed to delete organization: %1", _deleteResult]];
            _result
        };

        ["org:hot:remove", [_orgID]] call EFUNC(extension,extCall);
        _result set ["success", true];
        _result
    }]
]
