#include "..\script_component.hpp"

/*
 * File: fnc_initContractService.sqf
 * Author: IDSolutions
 * Date: 2026-11-10
 * Public: No
 *
 * Description:
 * Initializes the CAD contract service. Contracts are task catalog entries;
 * this service only checks who may act and delegates the state change to
 * TaskStore, which owns the lifecycle:
 *
 *   available --assign (dispatcher)--> assigned --accept (group leader)--> active
 *                                      assigned --decline (group leader)--> available
 *
 * A contract with a requiredReputation can only go to a group whose leader's
 * organization has at least that much reputation, and whose standing with
 * the contract's issuer is at least minContractStanding (CfgForgeStandings).
 * Both are checked on assign, accept and claim, since either can drop while
 * an offer is open.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * CAD contract service object [HASHMAP OBJECT]
 *
 * Example:
 * call forge_server_cad_fnc_initContractService
 */

#pragma hemtt ignore_variables ["_self"]
GVAR(ContractServiceBaseClass) = compileFinal createHashMapFromArray [
    ["#type", "CadContractServiceBaseClass"],
    ["resolvePlayerName", compileFinal {
        params [["_uid", "", [""]], ["_fallback", "Unknown", [""]]];

        private _player = [_uid] call EFUNC(common,getPlayer);
        if (isNull _player) exitWith { _fallback };
        name _player
    }],
    ["checkReputation", compileFinal {
        // Empty string when the leader's org may take the contract, else why not.
        params [["_taskID", "", [""]], ["_leaderUid", "", [""]], ["_who", "", [""]]];

        private _standing = EGVAR(task,TaskStore) call ["checkTaskStanding", [_taskID, _leaderUid]];
        if !(_standing getOrDefault ["success", true]) exitWith {
            _standing getOrDefault ["message", "The issuing faction won't offer this contract."]
        };

        private _check = EGVAR(task,TaskStore) call ["checkTaskReputation", [_taskID, _leaderUid]];
        if (_check getOrDefault ["success", true]) exitWith { "" };

        format [
            "%1 needs %2 reputation; %3 has %4.",
            (EGVAR(task,TaskStore) call ["getTaskCatalogEntry", [_taskID]]) getOrDefault ["title", "This contract"],
            _check getOrDefault ["required", 0],
            _who,
            _check getOrDefault ["reputation", 0]
        ]
    }],
    ["assign", compileFinal {
        params [
            ["_requesterUid", "", [""]],
            ["_taskID", "", [""]],
            ["_groupID", "", [""]],
            ["_note", "", [""]]
        ];

        private _result = createHashMapFromArray [
            ["success", false],
            ["message", "Unable to assign contract."]
        ];

        if !((_self get "permissionService") call ["canDispatch", [_requesterUid]]) exitWith {
            _result set ["message", "You are not authorized to assign contracts."];
            _result
        };

        private _groupRepository = _self get "groupRepository";
        private _group = _groupRepository call ["findGroup", [_groupID]];
        if !(_groupRepository call ["isTrackedGroup", [_group]]) exitWith {
            _result set ["message", "Selected group is unavailable."];
            _result
        };

        private _leader = _groupRepository call ["resolveLeader", [_group]];
        if (isNull _leader) exitWith {
            _result set ["message", "Selected group has no online leader."];
            _result
        };

        private _callsign = [groupId _group, _groupID] select ((groupId _group) isEqualTo "");
        private _repError = _self call ["checkReputation", [_taskID, getPlayerUID _leader, format ["%1's organization", _callsign]]];
        if (_repError isNotEqualTo "") exitWith {
            _result set ["message", _repError];
            _result
        };

        _result = EGVAR(task,TaskStore) call ["assignTaskToGroup", [
            _taskID,
            _groupID,
            _callsign,
            _requesterUid,
            _self call ["resolvePlayerName", [_requesterUid, "Dispatcher"]],
            _note
        ]];

        _result set ["taskId", _taskID];
        _result set ["groupId", _groupID];
        _result set ["leaderUid", getPlayerUID _leader];
        _result
    }],
    ["claim", compileFinal {
        // A group leader takes an available contract for their own group while
        // no dispatcher is online: assigned and accepted in one step.
        params [["_requesterUid", "", [""]], ["_taskID", "", [""]]];

        private _fail = { createHashMapFromArray [["success", false], ["message", _this]] };

        if ((_self get "permissionService") call ["isDispatcherOnline", []]) exitWith {
            "A dispatcher is on duty - ask dispatch to assign this contract." call _fail
        };

        private _groupRepository = _self get "groupRepository";
        private _groupID = _groupRepository call ["getPlayerGroupId", [_requesterUid]];
        if (_groupID isEqualTo "") exitWith { "You are not in a tracked group." call _fail };
        if !(_groupRepository call ["isGroupLeader", [_requesterUid, _groupID]]) exitWith {
            "Only your group leader can claim contracts." call _fail
        };

        private _busy = (EGVAR(task,TaskStore) call ["getActiveTaskCatalog", []]) findIf {
            (_x getOrDefault ["assignedGroupId", ""]) isEqualTo _groupID
        };
        if (_busy >= 0) exitWith { "Your group already has a contract." call _fail };

        private _repError = _self call ["checkReputation", [_taskID, _requesterUid, "your organization"]];
        if (_repError isNotEqualTo "") exitWith { _repError call _fail };

        private _group = _groupRepository call ["findGroup", [_groupID]];
        private _callsign = [groupId _group, _groupID] select ((groupId _group) isEqualTo "");
        private _name = _self call ["resolvePlayerName", [_requesterUid]];

        private _assign = EGVAR(task,TaskStore) call ["assignTaskToGroup", [
            _taskID, _groupID, _callsign, _requesterUid, _name, "Claimed by the group leader."
        ]];
        if !(_assign getOrDefault ["success", false]) exitWith { _assign };

        private _result = EGVAR(task,TaskStore) call ["acceptTaskForGroup", [_taskID, _groupID, _requesterUid, _name]];
        if !(_result getOrDefault ["success", false]) exitWith {
            // Put the contract back on the board rather than leave it half-claimed.
            EGVAR(task,TaskStore) call ["declineTaskForGroup", [_taskID, _groupID, _requesterUid, _name]];
            _result
        };

        _result set ["message", format ["%1 claimed %2.", _callsign, (_result getOrDefault ["entry", createHashMap]) getOrDefault ["title", _taskID]]];
        _result set ["taskId", _taskID];
        _result set ["groupId", _groupID];
        _result
    }],
    ["resolveAssignedGroup", compileFinal {
        params [["_requesterUid", "", [""]], ["_taskID", "", [""]], ["_action", "update", [""]]];

        private _entry = EGVAR(task,TaskStore) call ["getTaskCatalogEntry", [_taskID]];
        private _groupID = _entry getOrDefault ["assignedGroupId", ""];
        if (_groupID isEqualTo "") exitWith { [_entry, "", "Contract is not assigned to a group."] };

        if !((_self get "groupRepository") call ["isGroupLeader", [_requesterUid, _groupID]]) exitWith {
            [_entry, "", format ["Only the assigned group leader can %1 this contract.", _action]]
        };

        [_entry, _groupID, ""]
    }],
    ["accept", compileFinal {
        params [["_requesterUid", "", [""]], ["_taskID", "", [""]]];

        (_self call ["resolveAssignedGroup", [_requesterUid, _taskID, "accept"]]) params ["_entry", "_groupID", "_error"];
        if (_error isEqualTo "") then {
            _error = _self call ["checkReputation", [_taskID, _requesterUid, "your organization"]];
        };
        if (_error isNotEqualTo "") exitWith {
            createHashMapFromArray [["success", false], ["message", _error]]
        };

        private _result = EGVAR(task,TaskStore) call ["acceptTaskForGroup", [
            _taskID,
            _groupID,
            _requesterUid,
            _self call ["resolvePlayerName", [_requesterUid]]
        ]];

        _result set ["taskId", _taskID];
        _result set ["groupId", _groupID];
        _result set ["dispatcherUid", _entry getOrDefault ["assignedByUid", ""]];
        _result
    }],
    ["decline", compileFinal {
        params [["_requesterUid", "", [""]], ["_taskID", "", [""]]];

        (_self call ["resolveAssignedGroup", [_requesterUid, _taskID, "decline"]]) params ["_entry", "_groupID", "_error"];
        if (_error isNotEqualTo "") exitWith {
            createHashMapFromArray [["success", false], ["message", _error]]
        };

        private _result = EGVAR(task,TaskStore) call ["declineTaskForGroup", [
            _taskID,
            _groupID,
            _requesterUid,
            _self call ["resolvePlayerName", [_requesterUid]]
        ]];

        _result set ["taskId", _taskID];
        _result set ["groupId", _groupID];
        _result set ["dispatcherUid", _entry getOrDefault ["assignedByUid", ""]];
        _result
    }]
];

createHashMapObject [GVAR(ContractServiceBaseClass)]
