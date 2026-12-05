#include "..\script_component.hpp"

/*
 * Author: IDSolutions
 * Task lifecycle timestamp tracking and event reporting.
 *
 * Owns task lifecycle timestamps and emits task lifecycle events through the
 * common event bus. TaskStore remains the public facade.
 *
 * Also writes the task completion log: one record per finished task
 * (succeeded, failed or aborted) sent to forge-webapi through the extension
 * (`task:completion:log`, written in the background).
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Task lifecycle reporter object <HASHMAP OBJECT>
 *
 * Public: No
 */

#pragma hemtt ignore_variables ["_self"]
GVAR(TaskLifecycleReporter) = createHashMapObject [[
    ["#type", "TaskLifecycleReporter"],
    ["#create", compileFinal {
        _self call ["resetRuntimeState", []];
    }],
    ["resetRuntimeState", compileFinal {
        _self set ["taskLifecycleRegistry", createHashMap];
        _self set ["taskRewardResults", createHashMap];
        _self set ["taskCompletionsLogged", createHashMap];
        true
    }],
    ["recordTaskCreated", compileFinal {
        params [["_taskID", "", [""]]];

        if (_taskID isEqualTo "") exitWith { false };

        private _lifecycleRegistry = _self getOrDefault ["taskLifecycleRegistry", createHashMap];
        private _lifecycle = +(_lifecycleRegistry getOrDefault [_taskID, createHashMap]);
        _lifecycle set ["createdAt", serverTime];
        _lifecycleRegistry set [_taskID, _lifecycle];
        _self set ["taskLifecycleRegistry", _lifecycleRegistry];
        true
    }],
    ["recordTaskStatus", compileFinal {
        params [["_taskID", "", [""]], ["_status", "", [""]]];

        if (_taskID isEqualTo "" || { _status isEqualTo "" }) exitWith { "" };

        private _normalizedStatus = toLowerANSI _status;
        private _lifecycleRegistry = _self getOrDefault ["taskLifecycleRegistry", createHashMap];
        private _lifecycle = +(_lifecycleRegistry getOrDefault [_taskID, createHashMap]);
        private _eventName = "";

        switch (_normalizedStatus) do {
            case "active": {
                _lifecycle set ["startedAt", serverTime];
                _eventName = "task.started";
            };
            case "succeeded": {
                _lifecycle set ["finishedAt", serverTime];
                _eventName = "task.completed";
            };
            case "failed": {
                _lifecycle set ["finishedAt", serverTime];
                _eventName = "task.failed";
            };
        };

        _lifecycleRegistry set [_taskID, _lifecycle];
        _self set ["taskLifecycleRegistry", _lifecycleRegistry];

        _eventName
    }],
    ["clearTaskLifecycle", compileFinal {
        params [["_taskID", "", [""]]];

        if (_taskID isEqualTo "") exitWith { false };

        private _lifecycleRegistry = _self getOrDefault ["taskLifecycleRegistry", createHashMap];
        _lifecycleRegistry deleteAt _taskID;
        _self set ["taskLifecycleRegistry", _lifecycleRegistry];

        private _rewardResults = _self getOrDefault ["taskRewardResults", createHashMap];
        _rewardResults deleteAt _taskID;
        true
    }],
    ["recordRewardResult", compileFinal {
        params [["_taskID", "", [""]], ["_applied", false, [false]], ["_failures", [], [[]]]];

        if (_taskID isEqualTo "") exitWith { false };

        private _rewardResults = _self getOrDefault ["taskRewardResults", createHashMap];
        _rewardResults set [_taskID, createHashMapFromArray [
            ["applied", _applied],
            ["failures", +_failures]
        ]];
        _self set ["taskRewardResults", _rewardResults];
        true
    }],
    ["buildTaskCompletionRecord", compileFinal {
        params [["_taskID", "", [""]], ["_outcome", "", [""]]];

        // Read everything before the task is cleared: participants, ownership
        // and lifecycle timestamps are dropped by TaskStore.clearTask.
        private _instance = (GETMVAR(GVAR(ObjectTaskInstances),createHashMap)) getOrDefault [_taskID, createHashMap];
        private _rewardData = _instance getOrDefault ["rewardData", createHashMap];
        private _event = _self call ["buildTaskLifecycleEventPayload", [_taskID, _outcome, createHashMap]];
        private _rewardContext = GVAR(TaskRewardService) call ["resolveRewardContext", [_taskID]];

        private _orgID = _rewardContext getOrDefault ["orgID", ""];
        if (_orgID isEqualTo "") then { _orgID = _event getOrDefault ["orgID", ""]; };
        private _requesterUid = _rewardContext getOrDefault ["requesterUid", ""];
        if (_requesterUid isEqualTo "") then { _requesterUid = _event getOrDefault ["requesterUid", ""]; };

        private _participants = (_event getOrDefault ["participants", []]) apply {
            private _player = [_x] call EFUNC(common,getPlayer);
            createHashMapFromArray [
                ["uid", _x],
                ["name", if (isNull _player) then { "" } else { name _player }]
            ]
        };

        // Lifecycle timestamps come from the task store; aborted tasks may
        // only have them on the instance.
        private _startedAt = _event getOrDefault ["startedAt", -1];
        if (_startedAt < 0) then { _startedAt = _instance getOrDefault ["startedAt", -1]; };
        private _finishedAt = _event getOrDefault ["finishedAt", -1];
        if (_finishedAt < 0) then { _finishedAt = _instance getOrDefault ["finishedAt", -1]; };
        if (_finishedAt < 0) then { _finishedAt = serverTime; };

        private _succeeded = _outcome isEqualTo "succeeded";
        private _reputation = switch (_outcome) do {
            case "succeeded": { _rewardData getOrDefault ["ratingSuccess", 0] };
            case "failed": { _rewardData getOrDefault ["ratingFail", 0] };
            default { 0 };
        };
        private _payout = createHashMapFromArray [
            ["funds", [0, _rewardData getOrDefault ["funds", 0]] select _succeeded],
            ["reputation", _reputation]
        ];
        {
            _payout set [_x, [[], +(_rewardData getOrDefault [_x, []])] select _succeeded];
        } forEach ["equipment", "supplies", "weapons", "vehicles", "special"];

        private _record = createHashMapFromArray [
            ["taskId", _taskID],
            ["taskType", _event getOrDefault ["taskType", _instance getOrDefault ["taskType", ""]]],
            ["title", _event getOrDefault ["title", _taskID]],
            ["outcome", _outcome],
            ["reason", _instance getOrDefault ["failureReason", ""]],
            ["orgId", _orgID],
            ["requesterUid", _requesterUid],
            ["participants", _participants],
            ["payout", _payout],
            ["rewardFailures", []],
            ["serverId", serverName],
            ["missionName", missionName],
            ["worldName", worldName]
        ];

        if (_startedAt >= 0) then {
            _record set ["durationSeconds", (_finishedAt - _startedAt) max 0];
        };

        private _rewardResult = (_self getOrDefault ["taskRewardResults", createHashMap]) getOrDefault [_taskID, createHashMap];
        if (_succeeded && { _rewardResult isNotEqualTo createHashMap }) then {
            _record set ["rewardApplied", _rewardResult getOrDefault ["applied", false]];
            _record set ["rewardFailures", +(_rewardResult getOrDefault ["failures", []])];
        };

        _record
    }],
    ["logTaskCompletion", compileFinal {
        params [["_taskID", "", [""]], ["_outcome", "", [""]]];

        private _normalizedOutcome = toLowerANSI _outcome;
        if (_taskID isEqualTo "" || { !(_normalizedOutcome in ["succeeded", "failed", "aborted"]) }) exitWith { false };

        // One record per task: a task can be cleared more than once, and an
        // aborted instance may end after the store already finished it.
        private _logged = _self getOrDefault ["taskCompletionsLogged", createHashMap];
        if (_taskID in _logged) exitWith { false };
        _logged set [_taskID, true];
        _self set ["taskCompletionsLogged", _logged];

        private _record = _self call ["buildTaskCompletionRecord", [_taskID, _normalizedOutcome]];
        private _envelope = GVAR(TaskStateGateway) call ["callTaskStateEnvelope", [
            "task:completion:log",
            [toJSON _record]
        ]];

        private _queued = _envelope getOrDefault ["success", false];
        if !(_queued) then {
            ["WARNING", format [
                "Task completion log for %1 (%2) was not queued: %3",
                _taskID,
                _normalizedOutcome,
                _envelope getOrDefault ["error", "unknown error"]
            ]] call EFUNC(common,log);
        };

        _queued
    }],
    ["buildTaskLifecycleEventPayload", compileFinal {
        params [["_taskID", "", [""]], ["_status", "", [""]], ["_extra", createHashMap]];

        if !(_extra isEqualType createHashMap) then {
            _extra = createHashMap;
        };

        private _catalogEntry = GVAR(TaskCatalogStore) call ["getTaskCatalogEntry", [_taskID]];
        private _lifecycleRegistry = _self getOrDefault ["taskLifecycleRegistry", createHashMap];
        private _lifecycle = +(_lifecycleRegistry getOrDefault [_taskID, createHashMap]);
        private _startedAt = _lifecycle getOrDefault ["startedAt", -1];
        private _finishedAt = _lifecycle getOrDefault ["finishedAt", -1];

        createHashMapFromArray [
            ["taskID", _taskID],
            ["taskType", _catalogEntry getOrDefault ["type", ""]],
            ["title", _catalogEntry getOrDefault ["title", _taskID]],
            ["description", _catalogEntry getOrDefault ["description", ""]],
            ["position", +(_catalogEntry getOrDefault ["position", []])],
            ["status", _status],
            ["source", _catalogEntry getOrDefault ["source", "task"]],
            ["requesterUid", _catalogEntry getOrDefault ["requesterUid", ""]],
            ["orgID", _catalogEntry getOrDefault ["orgID", "default"]],
            ["startedAt", _startedAt],
            ["finishedAt", _finishedAt],
            ["duration", if (_startedAt >= 0 && { _finishedAt >= 0 }) then { _finishedAt - _startedAt } else { -1 }],
            ["failureReason", _extra getOrDefault ["failureReason", ""]],
            ["participants", GVAR(TaskParticipantTracker) call ["getTaskParticipantUids", [_taskID]]],
            ["rewardData", +(_extra getOrDefault ["rewardData", createHashMap])],
            ["resultSnapshot", +(_extra getOrDefault ["resultSnapshot", createHashMap])],
            ["catalogEntry", +_catalogEntry]
        ]
    }],
    ["emitTaskLifecycleEvent", compileFinal {
        params [["_eventName", "", [""]], ["_taskID", "", [""]], ["_status", "", [""]], ["_extra", createHashMap]];

        if (_eventName isEqualTo "" || { _taskID isEqualTo "" }) exitWith { createHashMap };
        if (isNil QEGVAR(common,EventBus)) exitWith { createHashMap };

        EGVAR(common,EventBus) call ["emit", [
            _eventName,
            _self call ["buildTaskLifecycleEventPayload", [_taskID, _status, _extra]],
            createHashMapFromArray [["source", "task"]]
        ]]
    }],
    ["registerEventLogListeners", compileFinal {
        if !(isNil QGVAR(TaskLifecycleEventLogTokens)) exitWith { GVAR(TaskLifecycleEventLogTokens) };

        private _logTaskLifecycleEvent = {
            params ["_event"];

            if !(GETGVAR(enableEventLogs,false)) exitWith {};

            ["INFO", format [
                "Task lifecycle event: %1 taskID=%2 taskType=%3 status=%4 participants=%5",
                _event getOrDefault ["event", ""],
                _event getOrDefault ["taskID", ""],
                _event getOrDefault ["taskType", ""],
                _event getOrDefault ["status", ""],
                _event getOrDefault ["participants", []]
            ]] call EFUNC(common,log);
        };

        private _logTaskRewardEvent = {
            params ["_event"];

            if !(GETGVAR(enableEventLogs,false)) exitWith {};

            ["INFO", format [
                "Task reward event: %1 taskID=%2 success=%3 message=%4",
                _event getOrDefault ["event", ""],
                _event getOrDefault ["taskID", ""],
                !((_event getOrDefault ["event", ""]) in ["task.reward.failed", "task.rating.failed"]),
                _event getOrDefault ["message", ""]
            ]] call EFUNC(common,log);
        };

        GVAR(TaskLifecycleEventLogTokens) = [
            EGVAR(common,EventBus) call ["on", ["task.created", _logTaskLifecycleEvent, "task.lifecycle.log"]],
            EGVAR(common,EventBus) call ["on", ["task.started", _logTaskLifecycleEvent, "task.lifecycle.log"]],
            EGVAR(common,EventBus) call ["on", ["task.completed", _logTaskLifecycleEvent, "task.lifecycle.log"]],
            EGVAR(common,EventBus) call ["on", ["task.failed", _logTaskLifecycleEvent, "task.lifecycle.log"]],
            EGVAR(common,EventBus) call ["on", ["task.cleared", _logTaskLifecycleEvent, "task.lifecycle.log"]],
            EGVAR(common,EventBus) call ["on", ["task.reward.requested", _logTaskRewardEvent, "task.reward.log"]],
            EGVAR(common,EventBus) call ["on", ["task.reward.applied", _logTaskRewardEvent, "task.reward.log"]],
            EGVAR(common,EventBus) call ["on", ["task.reward.failed", _logTaskRewardEvent, "task.reward.log"]],
            EGVAR(common,EventBus) call ["on", ["task.rating.applied", _logTaskRewardEvent, "task.reward.log"]],
            EGVAR(common,EventBus) call ["on", ["task.rating.failed", _logTaskRewardEvent, "task.reward.log"]]
        ];

        GVAR(TaskLifecycleEventLogTokens)
    }]
]];

GVAR(TaskLifecycleReporter)
