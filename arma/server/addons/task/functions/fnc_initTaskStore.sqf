#include "..\script_component.hpp"

/*
 * Author: IDSolutions
 * Initializes the task store for task entity tracking, participant
 * contribution tracking, and task outcome application.
 *
 * Task metadata is extension-backed but intentionally transient. The task
 * backend is reset explicitly from task preInit so task/catalog/status state
 * starts clean before mission setup repopulates contracts.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Task store object [HASHMAP OBJECT]
 *
 * Example:
 * call forge_server_task_fnc_initTaskStore
 *
 * Public: No
 */

#pragma hemtt ignore_variables ["_self"]
GVAR(TaskStore) = createHashMapObject [[
    ["#type", "TaskStore"],
    ["#create", compileFinal {}],
    ["resetMissionState", compileFinal {
        GVAR(TaskLifecycleReporter) call ["resetRuntimeState", []];
        GVAR(TaskCatalogStore) call ["resetRuntimeState", []];
        GVAR(TaskEntityRegistry) call ["resetRuntimeState", []];
        GVAR(TaskParticipantTracker) call ["resetRuntimeState", []];

        GVAR(TaskStateGateway) call ["reset", []]
    }],
    ["bindTaskOwnership", compileFinal {
        params [["_taskID", "", [""]], ["_requesterUid", "", [""]]];
        GVAR(TaskCatalogStore) call ["bindTaskOwnership", [_taskID, _requesterUid]]
    }],
    ["releaseTaskOwnership", compileFinal {
        params [["_taskID", "", [""]]];
        GVAR(TaskCatalogStore) call ["releaseTaskOwnership", [_taskID]]
    }],
    ["buildTaskLifecycleEventPayload", compileFinal {
        GVAR(TaskLifecycleReporter) call ["buildTaskLifecycleEventPayload", _this]
    }],
    ["emitTaskLifecycleEvent", compileFinal {
        GVAR(TaskLifecycleReporter) call ["emitTaskLifecycleEvent", _this]
    }],
    ["normalizePrerequisiteTaskIds", compileFinal {
        GVAR(TaskCatalogStore) call ["normalizePrerequisiteTaskIds", _this]
    }],
    ["getTaskPrerequisites", compileFinal {
        GVAR(TaskCatalogStore) call ["getTaskPrerequisites", _this]
    }],
    ["isTaskCompleted", compileFinal {
        GVAR(TaskCatalogStore) call ["isTaskCompleted", _this]
    }],
    ["isTerminalStatus", compileFinal {
        GVAR(TaskCatalogStore) call ["isTerminalStatus", _this]
    }],
    ["areTaskPrerequisitesSatisfied", compileFinal {
        GVAR(TaskCatalogStore) call ["areTaskPrerequisitesSatisfied", _this]
    }],
    ["resolveInitialTaskStatus", compileFinal {
        GVAR(TaskCatalogStore) call ["resolveInitialTaskStatus", _this]
    }],
    ["markTaskCompleted", compileFinal {
        GVAR(TaskCatalogStore) call ["markTaskCompleted", _this]
    }],
    ["unlockDependentTasks", compileFinal {
        GVAR(TaskCatalogStore) call ["unlockDependentTasks", _this]
    }],
    ["registerTaskCatalogEntry", compileFinal {
        GVAR(TaskCatalogStore) call ["registerTaskCatalogEntry", _this]
    }],
    ["getActiveTaskCatalog", compileFinal {
        GVAR(TaskCatalogStore) call ["getActiveTaskCatalog", _this]
    }],
    ["hasTaskCatalogEntry", compileFinal {
        GVAR(TaskCatalogStore) call ["hasTaskCatalogEntry", _this]
    }],
    ["getTaskCatalogEntry", compileFinal {
        GVAR(TaskCatalogStore) call ["getTaskCatalogEntry", _this]
    }],
    ["isTaskAccepted", compileFinal {
        GVAR(TaskCatalogStore) call ["isTaskAccepted", _this]
    }],
    ["acceptTask", compileFinal {
        GVAR(TaskCatalogStore) call ["acceptTask", _this]
    }],
    ["assignTaskToGroup", compileFinal {
        GVAR(TaskCatalogStore) call ["assignTaskToGroup", _this]
    }],
    ["acceptTaskForGroup", compileFinal {
        GVAR(TaskCatalogStore) call ["acceptTaskForGroup", _this]
    }],
    ["declineTaskForGroup", compileFinal {
        GVAR(TaskCatalogStore) call ["declineTaskForGroup", _this]
    }],
    ["ensureBisTaskCreated", compileFinal {
        GVAR(TaskCatalogStore) call ["ensureBisTaskCreated", _this]
    }],
    ["setTaskStatus", compileFinal {
        GVAR(TaskCatalogStore) call ["setTaskStatus", _this]
    }],
    ["getTaskStatus", compileFinal {
        GVAR(TaskCatalogStore) call ["getTaskStatus", _this]
    }],
    ["clearTaskStatus", compileFinal {
        GVAR(TaskCatalogStore) call ["clearTaskStatus", _this]
    }],
    ["registerTaskEntity", compileFinal {
        GVAR(TaskEntityRegistry) call ["registerTaskEntity", _this]
    }],
    ["getTaskEntities", compileFinal {
        GVAR(TaskEntityRegistry) call ["getTaskEntities", _this]
    }],
    ["findTaskEntityOwner", compileFinal {
        GVAR(TaskEntityRegistry) call ["findTaskEntityOwner", _this]
    }],
    ["clearTaskEntities", compileFinal {
        GVAR(TaskEntityRegistry) call ["clearTaskEntities", _this]
    }],
    ["trackParticipants", compileFinal {
        GVAR(TaskParticipantTracker) call ["trackParticipants", _this]
    }],
    ["getTaskParticipants", compileFinal {
        GVAR(TaskParticipantTracker) call ["getTaskParticipants", _this]
    }],
    ["getTaskParticipantUids", compileFinal {
        GVAR(TaskParticipantTracker) call ["getTaskParticipantUids", _this]
    }],
    ["resolveRewardContext", compileFinal {
        GVAR(TaskRewardService) call ["resolveRewardContext", _this]
    }],
    ["incrementDefuseCount", compileFinal {
        params [["_taskID", "", [""]]];

        if (_taskID isEqualTo "") exitWith { 0 };

        [GVAR(TaskStateGateway) call ["callTaskState", ["task:defuse:increment", [_taskID], 0]]] params [["_count", 0, [0]]];
        _count
    }],
    ["getDefuseCount", compileFinal {
        params [["_taskID", "", [""]]];

        if (_taskID isEqualTo "") exitWith { 0 };

        [GVAR(TaskStateGateway) call ["callTaskState", ["task:defuse:get", [_taskID], 0]]] params [["_count", 0, [0]]];
        _count
    }],
    ["notifyParticipants", compileFinal {
        GVAR(TaskParticipantTracker) call ["notifyParticipants", _this]
    }],
    ["clearTask", compileFinal {
        params [["_taskID", "", [""]]];

        if (_taskID isEqualTo "") exitWith { false };

        // Log finished tasks before their participants and ownership are dropped.
        private _finalStatus = toLowerANSI (GVAR(TaskCatalogStore) call ["getTaskStatus", [_taskID]]);
        if (_finalStatus in ["succeeded", "failed"]) then {
            GVAR(TaskLifecycleReporter) call ["logTaskCompletion", [_taskID, _finalStatus]];
        };

        _self call ["emitTaskLifecycleEvent", ["task.cleared", _taskID, "cleared", createHashMap]];

        GVAR(TaskLifecycleReporter) call ["clearTaskLifecycle", [_taskID]];
        GVAR(TaskParticipantTracker) call ["clearTaskParticipants", [_taskID]];
        GVAR(TaskCatalogStore) call ["clearRuntimeTask", [_taskID]];
        GVAR(TaskStateGateway) call ["callTaskState", ["task:clear", [_taskID], false]];
        _self call ["clearTaskEntities", [_taskID]];
        if !(isNil QEGVAR(org,StandingService)) then {
            EGVAR(org,StandingService) call ["forgetContract", [_taskID]];
        };
        true
    }],
    ["applyRatingOutcome", compileFinal {
        GVAR(TaskRewardService) call ["applyRatingOutcome", _this]
    }],
    ["getRequiredReputation", compileFinal {
        params [["_taskID", "", [""]]];

        private _required = (_self call ["getTaskCatalogEntry", [_taskID]]) getOrDefault ["requiredReputation", 0];
        if !(_required isEqualType 0) exitWith { 0 };
        _required
    }],
    ["checkReputation", compileFinal {
        // Whether the org of _uid has the reputation _required asks for.
        // Returns success, required, reputation, orgId and a message to show.
        params [["_uid", "", [""]], ["_required", 0, [0]]];

        private _result = createHashMapFromArray [
            ["success", true],
            ["required", _required],
            ["reputation", 0],
            ["orgId", ""],
            ["message", ""]
        ];
        if (_required <= 0) exitWith { _result };

        private _orgID = EGVAR(actor,ActorStore) call ["getOrganization", [_uid]];
        private _org = EGVAR(org,OrgStore) call ["loadById", [_orgID]];
        private _reputation = _org getOrDefault ["reputation", 0];
        if !(_reputation isEqualType 0) then { _reputation = 0; };

        _result set ["reputation", _reputation];
        _result set ["orgId", _orgID];
        if (_reputation >= _required) exitWith { _result };

        _result set ["success", false];
        _result set ["message", format [
            "This contract needs %1 reputation; your organization has %2.",
            _required,
            _reputation
        ]];
        _result
    }],
    ["checkTaskReputation", compileFinal {
        params [["_taskID", "", [""]], ["_uid", "", [""]]];
        _self call ["checkReputation", [_uid, _self call ["getRequiredReputation", [_taskID]]]]
    }],
    ["checkTaskStanding", compileFinal {
        // Whether the org of _uid stands well enough with the faction that
        // offered the contract. Returns success, issuer, standing, minimum
        // and a message to show.
        params [["_taskID", "", [""]], ["_uid", "", [""]]];

        private _result = createHashMapFromArray [
            ["success", true],
            ["issuer", ""],
            ["standing", 0],
            ["minimum", 0],
            ["message", ""]
        ];
        if (isNil QEGVAR(org,StandingService)) exitWith { _result };

        private _standingService = EGVAR(org,StandingService);
        if !(_standingService call ["isEnabled", []]) exitWith { _result };

        // Starter contracts stay open, so a hated org can earn its way back.
        private _entry = _self call ["getTaskCatalogEntry", [_taskID]];
        if ((_entry getOrDefault ["ignoresStanding", false]) isEqualTo true) exitWith { _result };

        private _issuer = _standingService call ["normalizeFaction", [_entry getOrDefault ["issuer", ""]]];
        if (_issuer isEqualTo "") exitWith { _result };

        private _minimum = _standingService call ["number", ["minContractStanding", -20]];
        private _standing = _standingService call ["get", [_standingService call ["orgIdForUid", [_uid]], _issuer]];
        _result set ["issuer", _issuer];
        _result set ["standing", _standing];
        _result set ["minimum", _minimum];
        if (_standing >= _minimum) exitWith { _result };

        _result set ["success", false];
        _result set ["message", format [
            "%1 won't offer this contract: standing %2 (%3), needs %4.",
            _standingService call ["factionLabel", [_issuer]],
            _standing,
            _standingService call ["tierName", [_standing]],
            _minimum
        ]];
        _result
    }]
]];

GVAR(TaskStore)
