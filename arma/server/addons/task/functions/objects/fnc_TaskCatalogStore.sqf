#include "..\script_component.hpp"

/*
 * Author: IDSolutions
 * Catalog/status/chaining store for task metadata.
 *
 * TaskStore keeps the public facade used by the rest of the task system. This
 * object owns catalog persistence calls, active status, acceptance, and chained
 * task availability.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Task catalog store object <HASHMAP OBJECT>
 *
 * Public: No
 */

#pragma hemtt ignore_variables ["_self"]
GVAR(TaskCatalogStore) = createHashMapObject [[
    ["#type", "TaskCatalogStore"],
    ["#create", compileFinal {
        _self call ["resetRuntimeState", []];
    }],
    ["resetRuntimeState", compileFinal {
        _self set ["completedTaskRegistry", createHashMap];
        _self set ["taskDependencyRegistry", createHashMap];
        _self set ["runtimeCatalogRegistry", createHashMap];
        true
    }],
    ["bindTaskOwnership", compileFinal {
        params [["_taskID", "", [""]], ["_requesterUid", "", [""]]];

        private _result = createHashMapFromArray [
            ["success", false],
            ["requesterUid", _requesterUid],
            ["orgID", "default"],
            ["message", ""]
        ];

        if (_taskID isEqualTo "") exitWith {
            _result set ["message", "Missing task ID."];
            _result
        };

        private _orgID = "default";

        if (_requesterUid isNotEqualTo "") then {
            private _actor = EGVAR(actor,ActorStore) call ["load", [_requesterUid]];

            if (_actor isEqualTo createHashMap) exitWith {
                _result set ["message", format ["Failed to load actor for %1.", _requesterUid]];
                _result
            };

            _orgID = EGVAR(actor,ActorStore) call ["getOrganization", [_requesterUid]];
        };

        private _context = createHashMapFromArray [
            ["requesterUid", _requesterUid],
            ["orgId", _orgID]
        ];
        private _envelope = GVAR(TaskStateGateway) call [
            "callTaskStateEnvelope",
            [
                "task:ownership:bind",
                [_taskID, toJSON _context]
            ]
        ];
        if !(_envelope getOrDefault ["success", false]) exitWith {
            _result set ["message", _envelope getOrDefault ["error", "Failed to bind task ownership."]];
            _result
        };

        private _bindResult = _envelope getOrDefault ["data", createHashMap];
        _result set ["success", true];
        _result set ["message", _bindResult getOrDefault [
            "message",
            ["No requester UID provided. Bound task to default organization.", "Task ownership updated."] select (_requesterUid isNotEqualTo "")
        ]];
        _result set ["orgID", _bindResult getOrDefault ["orgId", _orgID]];
        _result
    }],
    ["releaseTaskOwnership", compileFinal {
        params [["_taskID", "", [""]]];

        if (_taskID isEqualTo "") exitWith { false };

        private _envelope = GVAR(TaskStateGateway) call ["callTaskStateEnvelope", ["task:ownership:release", [_taskID]]];
        _envelope getOrDefault ["success", false]
    }],
    ["normalizePrerequisiteTaskIds", compileFinal {
        params [["_value", [], [[], ""]]];

        if (_value isEqualType "") then { _value = [_value]; };
        if !(_value isEqualType []) exitWith { [] };

        private _taskIDs = [];
        {
            if !(_x isEqualType "") then { continue; };
            if (_x isEqualTo "") then { continue; };
            _taskIDs pushBackUnique _x;
        } forEach _value;

        _taskIDs
    }],
    ["getTaskPrerequisites", compileFinal {
        params [["_taskID", "", [""]]];

        if (_taskID isEqualTo "") exitWith { [] };

        private _dependencyRegistry = _self getOrDefault ["taskDependencyRegistry", createHashMap];
        +(_dependencyRegistry getOrDefault [_taskID, []])
    }],
    ["isTaskCompleted", compileFinal {
        params [["_taskID", "", [""]]];

        if (_taskID isEqualTo "") exitWith { false };

        private _completedRegistry = _self getOrDefault ["completedTaskRegistry", createHashMap];
        if (_completedRegistry getOrDefault [_taskID, false]) exitWith { true };

        (_self call ["getTaskStatus", [_taskID]]) isEqualTo "succeeded"
    }],
    ["isTerminalStatus", compileFinal {
        params [["_status", "", [""]]];

        (toLowerANSI _status) in ["failed", "succeeded"]
    }],
    ["areTaskPrerequisitesSatisfied", compileFinal {
        params [["_taskID", "", [""]], ["_entry", createHashMap, [createHashMap]]];

        private _prerequisites = _self call ["getTaskPrerequisites", [_taskID]];
        if (_prerequisites isEqualTo [] && { _entry isNotEqualTo createHashMap }) then {
            _prerequisites = _self call ["normalizePrerequisiteTaskIds", [_entry getOrDefault ["prerequisiteTaskIds", []]]];
        };
        if (_prerequisites isEqualTo []) exitWith { true };

        private _satisfied = true;
        {
            if !(_self call ["isTaskCompleted", [_x]]) exitWith { _satisfied = false; };
        } forEach _prerequisites;

        _satisfied
    }],
    ["resolveInitialTaskStatus", compileFinal {
        params [["_taskID", "", [""]], ["_entry", createHashMap, [createHashMap]]];

        if (_self call ["areTaskPrerequisitesSatisfied", [_taskID, _entry]]) exitWith { "available" };

        "locked"
    }],
    ["markTaskCompleted", compileFinal {
        params [["_taskID", "", [""]]];

        if (_taskID isEqualTo "") exitWith { false };

        private _completedRegistry = _self getOrDefault ["completedTaskRegistry", createHashMap];
        _completedRegistry set [_taskID, true];
        _self set ["completedTaskRegistry", _completedRegistry];
        true
    }],
    ["unlockDependentTasks", compileFinal {
        params [["_completedTaskID", "", [""]]];

        private _dependencyRegistry = _self getOrDefault ["taskDependencyRegistry", createHashMap];
        {
            private _dependentTaskID = _x;
            private _prerequisites = _y;

            if !(_completedTaskID in _prerequisites) then { continue; };
            if ((_self call ["getTaskStatus", [_dependentTaskID]]) isNotEqualTo "locked") then { continue; };
            if !(_self call ["areTaskPrerequisitesSatisfied", [_dependentTaskID]]) then { continue; };

            _self call ["setTaskStatus", [_dependentTaskID, "available"]];
            ["INFO", format ["Unlocked chained task '%1' after prerequisite '%2' completed.", _dependentTaskID, _completedTaskID]] call EFUNC(common,log);
        } forEach _dependencyRegistry;

        true
    }],
    ["registerTaskCatalogEntry", compileFinal {
        params [["_taskID", "", [""]], ["_entry", createHashMap, [createHashMap]]];

        if (_taskID isEqualTo "" || { _entry isEqualTo createHashMap }) exitWith { false };

        _entry set ["taskID", _taskID];
        _entry set ["taskId", _taskID];

        private _prerequisiteTaskIds = _self call ["normalizePrerequisiteTaskIds", [_entry getOrDefault ["prerequisiteTaskIds", []]]];
        _entry set ["prerequisiteTaskIds", _prerequisiteTaskIds];

        private _dependencyRegistry = _self getOrDefault ["taskDependencyRegistry", createHashMap];
        if (_prerequisiteTaskIds isEqualTo []) then {
            _dependencyRegistry deleteAt _taskID;
        } else {
            _dependencyRegistry set [_taskID, _prerequisiteTaskIds];
        };
        _self set ["taskDependencyRegistry", _dependencyRegistry];

        private _initialStatus = ["available", "locked"] select !(_self call ["areTaskPrerequisitesSatisfied", [_taskID, _entry]]);
        _entry set ["locked", _initialStatus isEqualTo "locked"];
        _entry set ["status", _initialStatus];

        private _envelope = GVAR(TaskStateGateway) call [
            "callTaskStateEnvelope",
            [
                "task:catalog:upsert",
                [_taskID, toJSON _entry]
            ]
        ];
        private _registered = _envelope getOrDefault ["success", false];

        if (_registered) then {
            private _runtimeCatalogRegistry = _self getOrDefault ["runtimeCatalogRegistry", createHashMap];
            _runtimeCatalogRegistry set [_taskID, +_entry];
            _self set ["runtimeCatalogRegistry", _runtimeCatalogRegistry];

            GVAR(TaskLifecycleReporter) call ["recordTaskCreated", [_taskID]];
            GVAR(TaskLifecycleReporter) call ["emitTaskLifecycleEvent", ["task.created", _taskID, "created", createHashMap]];
            _self call ["setTaskStatus", [_taskID, _initialStatus]];
        };

        _registered
    }],
    ["getActiveTaskCatalog", compileFinal {
        private _entries = GVAR(TaskStateGateway) call ["callTaskState", ["task:catalog:active", [], []]];
        if !(_entries isEqualType []) then { _entries = [] };

        private _entryRegistry = createHashMap;
        {
            if !(_x isEqualType createHashMap) then { continue; };
            private _taskID = _x getOrDefault ["taskID", _x getOrDefault ["taskId", ""]];
            if (_taskID isEqualTo "") then { continue; };
            _entryRegistry set [_taskID, +_x];
        } forEach _entries;

        private _runtimeCatalogRegistry = _self getOrDefault ["runtimeCatalogRegistry", createHashMap];
        {
            if (_x in _entryRegistry) then { continue; };
            _entryRegistry set [_x, +_y];
        } forEach _runtimeCatalogRegistry;

        if (_entries isEqualTo [] && { _runtimeCatalogRegistry isNotEqualTo createHashMap }) then {
            ["WARNING", format [
                "Task active catalog backend returned no entries; using %1 runtime catalog entr%2 as fallback.",
                count _runtimeCatalogRegistry,
                ["y", "ies"] select ((count _runtimeCatalogRegistry) isNotEqualTo 1)
            ]] call EFUNC(common,log);
        };

        private _visibleEntries = [];
        {
            private _taskID = _x;
            private _entry = _y;
            if !(_entry isEqualType createHashMap) then { continue; };
            if (_taskID isEqualTo "") then { continue; };

            private _entryStatus = toLowerANSI (_entry getOrDefault ["status", ""]);
            private _status = _self call ["getTaskStatus", [_taskID]];
            if !(_status in ["available", "assigned", "active"]) then {
                if (_entryStatus in ["available", "assigned", "active"]) then {
                    _status = _entryStatus;
                };
            };
            if !(_status in ["available", "assigned", "active"]) then { continue; };
            if !(_self call ["areTaskPrerequisitesSatisfied", [_taskID, _entry]]) then { continue; };

            _entry set ["status", _status];
            _visibleEntries pushBack _entry;
        } forEach _entryRegistry;

        _visibleEntries
    }],
    ["hasTaskCatalogEntry", compileFinal {
        params [["_taskID", "", [""]]];

        if (_taskID isEqualTo "") exitWith { false };

        private _entry = GVAR(TaskStateGateway) call ["callTaskState", ["task:catalog:get", [_taskID], objNull]];
        if (_entry isEqualType createHashMap) exitWith { true };

        private _runtimeCatalogRegistry = _self getOrDefault ["runtimeCatalogRegistry", createHashMap];
        (_runtimeCatalogRegistry getOrDefault [_taskID, createHashMap]) isNotEqualTo createHashMap
    }],
    ["getTaskCatalogEntry", compileFinal {
        params [["_taskID", "", [""]]];

        if (_taskID isEqualTo "") exitWith { createHashMap };

        [(GVAR(TaskStateGateway) call ["callTaskState", ["task:catalog:get", [_taskID], createHashMap]])] params [["_entry", createHashMap, [createHashMap]]];
        if !(_entry isEqualType createHashMap) then { _entry = createHashMap };
        if (_entry isEqualTo createHashMap) then {
            private _runtimeCatalogRegistry = _self getOrDefault ["runtimeCatalogRegistry", createHashMap];
            _entry = +(_runtimeCatalogRegistry getOrDefault [_taskID, createHashMap]);
        };
        if !(_entry isEqualType createHashMap) exitWith { createHashMap };

        _entry
    }],
    ["isTaskAccepted", compileFinal {
        params [["_taskID", "", [""]]];

        if (_taskID isEqualTo "") exitWith { false };

        [(_self call ["getTaskCatalogEntry", [_taskID]])] params [["_entry", createHashMap, [createHashMap]]];
        if (_entry isEqualTo createHashMap) exitWith { false };

        [(_entry getOrDefault ["accepted", false])] params [["_accepted", false, [false]]];
        [(_entry getOrDefault ["requesterUid", ""])] params [["_requesterUid", "", [""]]];

        _accepted || { _requesterUid isNotEqualTo "" }
    }],
    ["acceptTask", compileFinal {
        params [["_taskID", "", [""]], ["_requesterUid", "", [""]]];

        private _result = createHashMapFromArray [
            ["success", false],
            ["message", "Unable to accept task."],
            ["entry", createHashMap]
        ];

        if (_taskID isEqualTo "" || { _requesterUid isEqualTo "" }) exitWith {
            _result set ["message", "Missing task ID or requester UID."];
            _result
        };

        private _actor = EGVAR(actor,ActorStore) call ["load", [_requesterUid]];
        if (_actor isEqualTo createHashMap) exitWith {
            _result set ["message", format ["Failed to load actor for %1.", _requesterUid]];
            _result
        };

        private _orgID = EGVAR(actor,ActorStore) call ["getOrganization", [_requesterUid]];

        private _context = createHashMapFromArray [
            ["requesterUid", _requesterUid],
            ["orgId", _orgID]
        ];
        private _envelope = GVAR(TaskStateGateway) call [
            "callTaskStateEnvelope",
            [
                "task:ownership:accept",
                [_taskID, toJSON _context]
            ]
        ];
        if !(_envelope getOrDefault ["success", false]) exitWith {
            _result set ["message", _envelope getOrDefault ["error", "Unable to accept task."]];
            _result
        };

        private _acceptResult = _envelope getOrDefault ["data", createHashMap];
        private _entry = _acceptResult getOrDefault ["entry", createHashMap];
        if !(_entry isEqualType createHashMap) then { _entry = createHashMap; };

        _result set ["success", true];
        _result set ["message", _acceptResult getOrDefault ["message", "Task accepted."]];
        _result set ["entry", _entry];
        _result
    }],
    ["ensureBisTaskCreated", compileFinal {
        params [["_taskID", "", [""]]];

        if (_taskID isEqualTo "") exitWith { false };
        if ([_taskID] call BFUNC(taskExists)) exitWith { true };

        [(_self call ["getTaskCatalogEntry", [_taskID]])] params [["_entry", createHashMap, [createHashMap]]];
        if (_entry isEqualTo createHashMap) exitWith {
            ["WARNING", format ["Unable to create BIS task for %1 because no task catalog entry exists.", _taskID]] call EFUNC(common,log);
            false
        };

        private _taskType = _entry getOrDefault ["taskType", "task"];
        private _title = _entry getOrDefault ["title", _taskID];
        private _description = _entry getOrDefault ["description", ""];
        private _position = _entry getOrDefault ["position", [0, 0, 0]];
        private _displayType = _entry getOrDefault ["type", _taskType];

        [west, _taskID, [_description, _title, _displayType], _position, "CREATED", 1, true, _displayType] call BFUNC(taskCreate);
        true
    }],
    ["setTaskStatus", compileFinal {
        params [["_taskID", "", [""]], ["_status", "", [""]]];

        if (_taskID isEqualTo "" || { _status isEqualTo "" }) exitWith { false };

        private _normalizedStatus = toLowerANSI _status;
        private _currentStatus = toLowerANSI (_self call ["getTaskStatus", [_taskID]]);
        private _currentIsTerminal = _self call ["isTerminalStatus", [_currentStatus]];
        private _nextIsTerminal = _self call ["isTerminalStatus", [_normalizedStatus]];

        if (_currentIsTerminal && { _currentStatus isNotEqualTo _normalizedStatus }) exitWith {
            ["WARNING", format [
                "Task status transition blocked for %1: terminal status %2 cannot be changed to %3 without clearing task state first.",
                _taskID,
                _currentStatus,
                _normalizedStatus
            ]] call EFUNC(common,log);
            false
        };

        if (_currentIsTerminal && { _nextIsTerminal }) exitWith {
            if (_normalizedStatus isEqualTo "succeeded") then {
                _self call ["markTaskCompleted", [_taskID]];
                _self call ["unlockDependentTasks", [_taskID]];
            };
            true
        };

        private _runtimeCatalogRegistry = _self getOrDefault ["runtimeCatalogRegistry", createHashMap];
        private _runtimeEntry = +(_runtimeCatalogRegistry getOrDefault [_taskID, createHashMap]);
        if (_runtimeEntry isNotEqualTo createHashMap) then {
            _runtimeEntry set ["status", _normalizedStatus];
            _runtimeEntry set ["locked", _normalizedStatus isEqualTo "locked"];
            _runtimeCatalogRegistry set [_taskID, _runtimeEntry];
            _self set ["runtimeCatalogRegistry", _runtimeCatalogRegistry];
        };

        private _envelope = GVAR(TaskStateGateway) call ["callTaskStateEnvelope", ["task:status:set", [_taskID, _status]]];
        private _statusResult = _envelope getOrDefault ["success", false];

        if (_statusResult) then {
            _self call ["applyStatusSideEffects", [_taskID, _normalizedStatus]];
        } else {
            ["WARNING", format [
                "Task status backend update failed for %1 -> %2; runtime status was retained for CAD visibility.",
                _taskID,
                _normalizedStatus
            ]] call EFUNC(common,log);

            if (_normalizedStatus isEqualTo "active") then {
                _self call ["ensureBisTaskCreated", [_taskID]];
            };
        };

        _statusResult
    }],
    ["applyStatusSideEffects", compileFinal {
        params [["_taskID", "", [""]], ["_status", "", [""]]];

        if (_taskID isEqualTo "" || { _status isEqualTo "" }) exitWith { false };

        private _eventName = GVAR(TaskLifecycleReporter) call ["recordTaskStatus", [_taskID, _status]];
        if (_eventName isNotEqualTo "") then {
            GVAR(TaskLifecycleReporter) call ["emitTaskLifecycleEvent", [_eventName, _taskID, _status, createHashMap]];
        };

        if (_status isEqualTo "succeeded") then {
            _self call ["markTaskCompleted", [_taskID]];
            _self call ["unlockDependentTasks", [_taskID]];
        };

        if (_status in ["succeeded", "failed"]) then {
            GVAR(TaskRewardService) call ["applyStandingOutcome", [_taskID, _status isEqualTo "succeeded"]];
        };

        if (_status isEqualTo "active") then {
            _self call ["ensureBisTaskCreated", [_taskID]];
        };

        true
    }],
    ["callGroupTransition", compileFinal {
        params [
            ["_route", "", [""]],
            ["_taskID", "", [""]],
            ["_context", createHashMap, [createHashMap]],
            ["_fallbackMessage", "Task update failed.", [""]]
        ];

        private _result = createHashMapFromArray [
            ["success", false],
            ["message", _fallbackMessage],
            ["entry", createHashMap],
            ["status", ""]
        ];

        if (_taskID isEqualTo "") exitWith {
            _result set ["message", "Missing task ID."];
            _result
        };

        _context set ["timestamp", serverTime];
        private _envelope = GVAR(TaskStateGateway) call ["callTaskStateEnvelope", [_route, [_taskID, toJSON _context]]];
        if !(_envelope getOrDefault ["success", false]) exitWith {
            _result set ["message", _envelope getOrDefault ["error", _fallbackMessage]];
            _result
        };

        private _data = _envelope getOrDefault ["data", createHashMap];
        private _entry = _data getOrDefault ["entry", createHashMap];
        if !(_entry isEqualType createHashMap) then { _entry = createHashMap; };
        private _status = toLowerANSI (_data getOrDefault ["status", ""]);

        // Keep the SQF runtime fallback catalog in step with the backend.
        if (_entry isNotEqualTo createHashMap) then {
            private _runtimeCatalogRegistry = _self getOrDefault ["runtimeCatalogRegistry", createHashMap];
            if (_taskID in _runtimeCatalogRegistry) then {
                _runtimeCatalogRegistry set [_taskID, +_entry];
                _self set ["runtimeCatalogRegistry", _runtimeCatalogRegistry];
            };
        };

        _self call ["applyStatusSideEffects", [_taskID, _status]];

        _result set ["success", true];
        _result set ["message", _data getOrDefault ["message", "Task updated."]];
        _result set ["entry", _entry];
        _result set ["status", _status];
        _result
    }],
    ["assignTaskToGroup", compileFinal {
        params [
            ["_taskID", "", [""]],
            ["_groupID", "", [""]],
            ["_groupCallsign", "", [""]],
            ["_requesterUid", "", [""]],
            ["_requesterName", "", [""]],
            ["_note", "", [""]]
        ];

        _self call ["callGroupTransition", [
            "task:group:assign",
            _taskID,
            createHashMapFromArray [
                ["groupId", _groupID],
                ["groupCallsign", _groupCallsign],
                ["requesterUid", _requesterUid],
                ["requesterName", _requesterName],
                ["note", _note]
            ],
            "Unable to assign task."
        ]]
    }],
    ["acceptTaskForGroup", compileFinal {
        params [
            ["_taskID", "", [""]],
            ["_groupID", "", [""]],
            ["_requesterUid", "", [""]],
            ["_requesterName", "", [""]]
        ];

        private _orgID = "default";
        if (_requesterUid isNotEqualTo "") then {
            private _actor = EGVAR(actor,ActorStore) call ["load", [_requesterUid]];
            if (_actor isNotEqualTo createHashMap) then {
                _orgID = EGVAR(actor,ActorStore) call ["getOrganization", [_requesterUid]];
            };
        };

        _self call ["callGroupTransition", [
            "task:group:accept",
            _taskID,
            createHashMapFromArray [
                ["groupId", _groupID],
                ["requesterUid", _requesterUid],
                ["requesterName", _requesterName],
                ["orgId", _orgID]
            ],
            "Unable to accept task."
        ]]
    }],
    ["declineTaskForGroup", compileFinal {
        params [
            ["_taskID", "", [""]],
            ["_groupID", "", [""]],
            ["_requesterUid", "", [""]],
            ["_requesterName", "", [""]]
        ];

        _self call ["callGroupTransition", [
            "task:group:decline",
            _taskID,
            createHashMapFromArray [
                ["groupId", _groupID],
                ["requesterUid", _requesterUid],
                ["requesterName", _requesterName]
            ],
            "Unable to decline task."
        ]]
    }],
    ["getTaskStatus", compileFinal {
        params [["_taskID", "", [""]]];

        if (_taskID isEqualTo "") exitWith { "" };

        [(GVAR(TaskStateGateway) call ["callTaskState", ["task:status:get", [_taskID], ""]])] params [["_status", "", [""]]];
        if (_status isEqualTo "") then {
            private _runtimeCatalogRegistry = _self getOrDefault ["runtimeCatalogRegistry", createHashMap];
            private _entry = _runtimeCatalogRegistry getOrDefault [_taskID, createHashMap];
            if (_entry isNotEqualTo createHashMap) then {
                _status = _entry getOrDefault ["status", ["available", "locked"] select (_entry getOrDefault ["locked", false])];
            };
        };
        _status
    }],
    ["clearTaskStatus", compileFinal {
        params [["_taskID", "", [""]]];

        if (_taskID isEqualTo "") exitWith { false };

        [(GVAR(TaskStateGateway) call ["callTaskState", ["task:status:clear", [_taskID], false]])] params [["_statusResult", false, [false]]];

        _statusResult
    }],
    ["clearRuntimeTask", compileFinal {
        params [["_taskID", "", [""]]];

        if (_taskID isEqualTo "") exitWith { false };

        private _runtimeCatalogRegistry = _self getOrDefault ["runtimeCatalogRegistry", createHashMap];
        _runtimeCatalogRegistry deleteAt _taskID;
        _self set ["runtimeCatalogRegistry", _runtimeCatalogRegistry];

        private _dependencyRegistry = _self getOrDefault ["taskDependencyRegistry", createHashMap];
        _dependencyRegistry deleteAt _taskID;
        _self set ["taskDependencyRegistry", _dependencyRegistry];

        true
    }]
]];

GVAR(TaskCatalogStore)
