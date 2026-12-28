#include "..\..\script_component.hpp"

/*
 * File: fnc_orgStoreMembers.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Members: who belongs to which organization, invites, joining and
 * leaving.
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
 * call forge_server_org_fnc_orgStoreMembers
 */

#pragma hemtt ignore_variables ["_self"]
createHashMapFromArray [
    ["resolveOrgIdForUid", compileFinal {
        params [["_uid", "", [""]]];

        if (_uid isEqualTo "") exitWith { "default" };

        EGVAR(actor,ActorStore) call ["getOrganization", [_uid]]
    }],
    ["getSyncUids", compileFinal {
        // Everyone who follows an organization: its members and its owner,
        // who is not on the member list.
        params [["_org", createHashMap, [createHashMap]]];

        private _members = _org getOrDefault ["members", createHashMap];
        private _uids = if (_members isEqualType createHashMap) then { keys _members } else { [] };
        private _ownerUid = _org getOrDefault ["owner", ""];
        if (_ownerUid isNotEqualTo "" && { toLowerANSI _ownerUid isNotEqualTo "server" }) then { _uids pushBackUnique _ownerUid; };
        _uids
    }],
    ["resolveActorName", compileFinal {
        params [["_uid", "", [""]], ["_player", objNull, [objNull]], ["_actor", createHashMap, [createHashMap]]];

        private _memberName = _actor getOrDefault ["name", ""];
        if ((_memberName isEqualTo "" || { toLowerANSI _memberName isEqualTo "unknown" }) && { _player isNotEqualTo objNull }) then {
            _memberName = name _player;
        };
        if (_memberName isEqualTo "") then { _memberName = "Unknown"; };
        _memberName
    }],
    ["applyActorOrganization", compileFinal {
        params [["_uid", "", [""]], ["_orgID", "", [""]], ["_actor", createHashMap, [createHashMap]]];

        if (_uid isEqualTo "" || { _orgID isEqualTo "" }) exitWith { createHashMap };

        private _actorPatch = EGVAR(actor,ActorStore) call ["set", [_uid, "organization", _orgID, true]];
        private _updatedActor = EGVAR(actor,ActorStore) call ["load", [_uid]];
        if (
            !(_updatedActor isEqualType createHashMap)
            || { _updatedActor isEqualTo createHashMap }
            || { (_updatedActor getOrDefault ["organization", ""]) isNotEqualTo _orgID }
        ) then {
            private _forcedActor = +_actor;
            if !(_forcedActor isEqualType createHashMap) then {
                _forcedActor = EGVAR(actor,ActorModel) call ["defaults", []];
                _forcedActor set ["uid", _uid];
            };

            _forcedActor set ["organization", _orgID];
            _updatedActor = EGVAR(actor,ActorStore) call ["override", [_uid, _forcedActor, true]];
            if (_updatedActor isEqualType createHashMap && { _updatedActor isNotEqualTo createHashMap }) then {
                _actorPatch = createHashMapFromArray [["organization", _orgID]];
            };
        };

        if (
            !(_updatedActor isEqualType createHashMap)
            || { _updatedActor isEqualTo createHashMap }
            || { (_updatedActor getOrDefault ["organization", ""]) isNotEqualTo _orgID }
        ) exitWith { createHashMap };

        _actorPatch
    }],
    ["ensureMember", compileFinal {
        params [["_orgID", "", [""]], ["_uid", "", [""]], ["_memberName", "", [""]]];

        if (_orgID isEqualTo "" || { _uid isEqualTo "" }) exitWith { createHashMap };

        private _context = createHashMapFromArray [
            ["orgId", _orgID],
            ["memberUid", _uid],
            ["memberName", _memberName]
        ];

        _self call ["callHotOrg", ["org:hot:ensure_member", [toJSON _context]]]
    }],
    ["listMemberInvites", compileFinal {
        params [["_uid", "", [""]]];

        if (_uid isEqualTo "") exitWith { [] };

        _self call ["callHotOrgArray", ["org:hot:member_invites", [_uid]]]
    }],
    ["inviteMember", compileFinal {
        params [["_requesterUid", "", [""]], ["_targetUid", "", [""]], ["_targetName", "", [""]]];

        private _result = createHashMapFromArray [
            ["success", false],
            ["message", ""],
            ["targetUid", _targetUid],
            ["persisted", false],
            ["persistenceMessage", ""]
        ];

        if (_requesterUid isEqualTo "" || { _targetUid isEqualTo "" }) exitWith {
            _result set ["message", "A valid organization invite target is required."];
            _result
        };

        private _requesterPlayer = [_requesterUid] call EFUNC(common,getPlayer);
        private _requesterActor = EGVAR(actor,ActorStore) call ["load", [_requesterUid]];
        private _requesterOrgID = EGVAR(actor,ActorStore) call ["getOrganization", [_requesterUid]];
        private _requesterName = _self call ["resolveActorName", [_requesterUid, _requesterPlayer, _requesterActor]];
        private _requesterIsDefaultOrgCeo = (
            _requesterPlayer isNotEqualTo objNull
            && { _requesterOrgID isEqualTo "default" }
            && { toLowerANSI (vehicleVarName _requesterPlayer) isEqualTo "ceo" }
        );
        private _targetOrgID = EGVAR(actor,ActorStore) call ["getOrganization", [_targetUid]];

        private _context = createHashMapFromArray [
            ["requesterUid", _requesterUid],
            ["requesterName", _requesterName],
            ["orgId", _requesterOrgID],
            ["requesterIsDefaultOrgCeo", _requesterIsDefaultOrgCeo],
            ["targetUid", _targetUid],
            ["targetName", _targetName],
            ["targetOrgId", _targetOrgID]
        ];

        private _envelope = _self call ["callHotOrgEnvelope", ["org:hot:invite_member", [toJSON _context]]];
        if (_envelope isEqualTo createHashMap) exitWith {
            _result set ["message", "Unable to send organization invite."];
            _result
        };

        _result set ["success", true];
        _result set ["message", _envelope getOrDefault ["message", "Invitation sent."]];
        _result set ["targetUid", _envelope getOrDefault ["targetUid", _targetUid]];
        _self call ["persistMutationResult", [_requesterOrgID, _result, "Organization invite"]]
    }],
    ["acceptInvite", compileFinal {
        params [["_requesterUid", "", [""]], ["_orgID", "", [""]]];

        private _result = createHashMapFromArray [
            ["success", false],
            ["message", ""],
            ["actorPatch", createHashMap],
            ["affectedOrgIds", []]
        ];

        if (_requesterUid isEqualTo "" || { _orgID isEqualTo "" }) exitWith {
            _result set ["message", "A valid invite selection is required."];
            _result
        };

        private _requesterPlayer = [_requesterUid] call EFUNC(common,getPlayer);
        private _requesterActor = EGVAR(actor,ActorStore) call ["load", [_requesterUid]];
        private _requesterName = _self call ["resolveActorName", [_requesterUid, _requesterPlayer, _requesterActor]];
        private _existingOrgID = EGVAR(actor,ActorStore) call ["getOrganization", [_requesterUid]];
        private _context = createHashMapFromArray [
            ["requesterUid", _requesterUid],
            ["requesterName", _requesterName],
            ["orgId", _orgID],
            ["existingOrgId", _existingOrgID]
        ];

        ["org:hot:accept_invite", [toJSON _context]] call EFUNC(extension,extCall) params ["_rawResult", "_isSuccess"];
        if !_isSuccess exitWith {
            _result set ["message", "Organization invite service was unavailable."];
            _result
        };
        if !(_rawResult isEqualType "") exitWith {
            _result set ["message", "Organization invite service returned an invalid response."];
            _result
        };
        if ((_rawResult find "Error:") == 0) exitWith {
            _result set ["message", _rawResult select [7]];
            _result
        };

        private _envelope = fromJSON _rawResult;
        if !(_envelope isEqualType createHashMap) exitWith {
            _result set ["message", "Organization invite service returned malformed data."];
            _result
        };

        private _invitedOrg = _self call ["syncHotOrg", [_envelope getOrDefault ["invitedOrg", createHashMap]]];
        if (_invitedOrg isNotEqualTo createHashMap) then {
            _envelope set ["invitedOrg", _invitedOrg];
        };

        private _previousOrgData = _envelope getOrDefault ["previousOrg", createHashMap];
        if (_previousOrgData isEqualType createHashMap && { _previousOrgData isNotEqualTo createHashMap }) then {
            private _syncedPreviousOrg = _self call ["syncHotOrg", [_previousOrgData]];
            if (_syncedPreviousOrg isNotEqualTo createHashMap) then {
                _envelope set ["previousOrg", _syncedPreviousOrg];
            };
        };

        private _actorOrg = _envelope getOrDefault ["actorOrganization", _orgID];
        private _actorPatch = _self call ["applyActorOrganization", [_requesterUid, _actorOrg, _requesterActor]];
        if (_actorPatch isEqualTo createHashMap) exitWith {
            _result set ["message", "Failed to assign the player to the invited organization."];
            _result
        };

        private _affectedOrgIds = [_actorOrg];
        private _previousOrg = _envelope getOrDefault ["previousOrg", createHashMap];
        if (_previousOrg isEqualType createHashMap && { _previousOrg isNotEqualTo createHashMap }) then {
            private _previousOrgID = _previousOrg getOrDefault ["id", ""];
            if (_previousOrgID isNotEqualTo "") then {
                _affectedOrgIds pushBackUnique _previousOrgID;
            };
        };

        {
            _self call ["saveById", [_x]];
        } forEach _affectedOrgIds;

        _result set ["success", true];
        _result set ["message", _envelope getOrDefault ["message", "Organization invite accepted."]];
        _result set ["actorPatch", _actorPatch];
        _result set ["affectedOrgIds", _affectedOrgIds];
        _result
    }],
    ["declineInvite", compileFinal {
        params [["_requesterUid", "", [""]], ["_orgID", "", [""]]];

        private _result = createHashMapFromArray [
            ["success", false],
            ["message", ""],
            ["affectedOrgIds", []]
        ];

        if (_requesterUid isEqualTo "" || { _orgID isEqualTo "" }) exitWith {
            _result set ["message", "A valid invite selection is required."];
            _result
        };

        private _requesterPlayer = [_requesterUid] call EFUNC(common,getPlayer);
        private _requesterActor = EGVAR(actor,ActorStore) call ["load", [_requesterUid]];
        private _requesterName = _self call ["resolveActorName", [_requesterUid, _requesterPlayer, _requesterActor]];
        private _existingOrgID = EGVAR(actor,ActorStore) call ["getOrganization", [_requesterUid]];
        private _context = createHashMapFromArray [
            ["requesterUid", _requesterUid],
            ["requesterName", _requesterName],
            ["orgId", _orgID],
            ["existingOrgId", _existingOrgID]
        ];

        ["org:hot:decline_invite", [toJSON _context]] call EFUNC(extension,extCall) params ["_rawResult", "_isSuccess"];
        if !_isSuccess exitWith {
            _result set ["message", "Organization invite service was unavailable."];
            _result
        };
        if !(_rawResult isEqualType "") exitWith {
            _result set ["message", "Organization invite service returned an invalid response."];
            _result
        };
        if ((_rawResult find "Error:") == 0) exitWith {
            _result set ["message", _rawResult select [7]];
            _result
        };

        private _envelope = fromJSON _rawResult;
        if !(_envelope isEqualType createHashMap) exitWith {
            _result set ["message", "Organization invite service returned malformed data."];
            _result
        };

        private _invitedOrg = _self call ["syncHotOrg", [_envelope getOrDefault ["invitedOrg", createHashMap]]];
        if (_invitedOrg isNotEqualTo createHashMap) then {
            _envelope set ["invitedOrg", _invitedOrg];
        };

        _self call ["saveById", [_orgID]];

        _result set ["success", true];
        _result set ["message", _envelope getOrDefault ["message", "Organization invite declined."]];
        _result set ["affectedOrgIds", [_orgID]];
        _result
    }],
    ["leave", compileFinal {
        params [["_uid", "", [""]]];

        private _result = createHashMapFromArray [
            ["success", false],
            ["message", ""],
            ["actorPatch", createHashMap],
            ["notification", []]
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

        private _envelope = _self call ["callHotOrgEnvelope", ["org:hot:leave", [toJSON _context]]];
        if (_envelope isEqualTo createHashMap) exitWith {
            _result set ["message", "Unable to leave the organization."];
            _result
        };

        private _actorOrg = _envelope getOrDefault ["actorOrganization", "default"];
        private _actorPatch = _self call ["applyActorOrganization", [_uid, _actorOrg, _actor]];
        if (_actorPatch isEqualTo createHashMap) exitWith {
            _result set ["message", "Failed to restore default organization membership."];
            _result
        };

        _result set ["success", true];
        _result set ["message", _envelope getOrDefault ["message", "You returned to the default organization."]];
        _result set ["actorPatch", _actorPatch];
        _result set ["notification", ["info", "Organization Left", _result get "message", 6000]];
        _result
    }]
]
