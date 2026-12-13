#include "..\script_component.hpp"

/*
 * File: fnc_extCall.sqf
 * Author: IDSolutions
 * Date: 2026-01-03
 * Last Update: 2026-12-13
 * Public: No
 *
 * Description:
 *     Call Forge Server extension.
 *
 *     With Async set and a script that can suspend (spawned, not an event
 *     handler), the command runs on the extension's runtime instead of the
 *     game thread (transport:invoke_async) and this script waits for the
 *     result. Use it for commands that talk to forge-webapi, which otherwise
 *     freeze the whole server for the length of the HTTP request. Where the
 *     script cannot suspend, the call is made directly as before.
 *
 *     Commands that always go to forge-webapi (creating, checking for and
 *     deleting records; see _apiCommands) run async whenever the script can
 *     suspend, without the flag.
 *
 * Parameter(s):
 *     0: Function name to call <STRING>
 *     1: Arguments to pass to function <ARRAY>
 *     2: Async: run off the game thread when the script can suspend <BOOL> (default: false)
 *
 * Returns:
 *     Extension result <ARRAY>
 *     Success <BOOL>
 *
 * Example(s):
 *     ["icom:connect", ["127.0.0.1:9090", "server_1"]] call forge_x_component_fnc_extCall params ["_result", "_isSuccess"];
 *     [] spawn { ["phone:emails:list", [_uid], true] call forge_server_extension_fnc_extCall };
 */

params [["_function", "", [""]], ["_arguments", [], [[]]], ["_async", false, [false]]];

private _quietFunctionLogs = [
    "task:defuse:get",
    "task:catalog:get",
    "task:status:get"
];
private _functionLower = toLower _function;
if !(_functionLower in _quietFunctionLogs) then {
    ["INFO", format ["Calling function: %1", _function], nil, nil] call EFUNC(common,log);
};

private _chunkPrefix = "FORGE_TRANSPORT_CHUNK:";
private _chunkPrefixLength = count toArray _chunkPrefix;
private _unsupportedRoutePrefix = "Error: Unsupported transport route";
private _requestChunkSize = 12000;
// Longer than the extension's HTTP timeout (10 s by default), so a slow API
// still answers before the wait gives up.
private _asyncTimeout = 30;
// Keep bootstrap create/update calls on the direct extension path by default.
// Actor/bank initialization payloads are small enough for normal callExtension
// usage, and their correctness depends on preserving the native argument shape
// of [uid, json]. Transport remains available automatically for genuinely large
// requests through the chunked-request path below.
private _transportResponseFunctions = [
    "actor:get",
    "actor:hot:init",
    "actor:hot:get",
    "actor:hot:keys",
    "actor:hot:save",
    "bank:get",
    "bank:hot:init",
    "bank:hot:get",
    "bank:hot:save",
    "dispatch:requests:list",
    "dispatch:activity:recent",
    "phone:init",
    "phone:contacts:list",
    "phone:messages:list",
    "phone:messages:thread",
    "phone:emails:list",
    "org:members:get",
    "org:assets:get",
    "org:fleet:get"
];
private _callExtensionCommand = {
    params [["_command", "", [""]], ["_commandArguments", [], [[]]]];

    ("forge_server" callExtension [_command, _commandArguments]) params [
        "_response",
        "_responseExtCode",
        "_responseArmaCode"
    ];

    private _responseSuccess = true;

    if (_responseArmaCode != 0 && _responseArmaCode != 301) then {
        _responseSuccess = false;

        private _armaCodeMessage = createHashMapFromArray [
            [101, "SYNTAX_ERROR_WRONG_PARAMS_SIZE"],
            [102, "SYNTAX_ERROR_WRONG_PARAMS_TYPE"],
            [201, "PARAMS_ERROR_TOO_MANY_ARGS"],
            [400, "EXTENSION_LOAD_FAILED"],
            [403, "EXTENSION_BLOCKED_BY_BATTLEYE"],
            [404, "EXTENSION_NOT_FOUND"]
        ] getOrDefault [_responseArmaCode, format ["UNKNOWN_%1", _responseArmaCode]];

        ["WARNING", format ["Arma error: %1", _armaCodeMessage], nil, nil] call EFUNC(common,log);
    };

    if (_responseExtCode != 0) then {
        _responseSuccess = false;

        if (_responseExtCode == -1) exitWith {
            ["WARNING", "Extension not available", nil, nil] call EFUNC(common,log);
            [_response, false]
        };

        if (_responseExtCode == 9) exitWith {
            ["WARNING", format ["Extension error: %1", _response], nil, nil] call EFUNC(common,log);
            [_response, false]
        };

        ["WARNING", format ["Extension error: %1", _responseExtCode], nil, nil] call EFUNC(common,log);
    };

    [_response, _responseSuccess]
};

private _buildTransportArgumentsJson = {
    private _rawArguments = _this;
    if !(_rawArguments isEqualType []) then {
        _rawArguments = [_rawArguments];
    };

    // Every argument as a string, as a direct callExtension would pass it.
    // No exitWith here: inside apply it ends the whole loop, which kept only
    // the first argument.
    private _stringArguments = _rawArguments apply {
        switch (true) do {
            case (_x isEqualType ""): { _x };
            case (_x isEqualType true): { ["false", "true"] select _x };
            default { str _x };
        }
    };

    toJSON _stringArguments
};

if (_functionLower in ["status", "version"]) exitWith {
    [_function, _arguments] call _callExtensionCommand
};

private _argumentsJson = _arguments call _buildTransportArgumentsJson;
private _usesTransportResponse = _functionLower in _transportResponseFunctions;
private _usesChunkedRequest = (count toArray _argumentsJson) > _requestChunkSize;
// Commands that always make an HTTP request to forge-webapi. Hot-state reads
// and writes are answered from memory (saves are queued), so they stay direct.
private _apiCommands = [
    "actor:exists", "actor:create",
    "bank:exists", "bank:create",
    "org:exists", "org:create", "org:delete",
    "org:hot:register", "org:hot:disband",
    "owned:garage:exists", "owned:garage:hot:init",
    "owned:locker:exists", "owned:locker:hot:init"
];
private _isAsync = (_async || { _functionLower in _apiCommands }) && { canSuspend };

// Most calls should stay direct unless they run async, need chunked response
// assembly, or the request body is large enough to require staging.
if !(_isAsync || { _usesTransportResponse } || { _usesChunkedRequest }) exitWith {
    [_function, _arguments] call _callExtensionCommand
};

private _transportCommand = "transport:invoke";
private _transportArguments = [_function, _argumentsJson];

if (_usesChunkedRequest) then {
    ["stage", _function, _argumentsJson, _requestChunkSize, _callExtensionCommand] call FUNC(transport) params [
        "_stagedTransportCommand",
        "_stagedTransportArguments",
        "_stageSuccess"
    ];

    if (!_stageSuccess) exitWith {
        ["Error: Failed to stage chunked extension request", false]
    };

    _transportCommand = _stagedTransportCommand;
    _transportArguments = _stagedTransportArguments;
};

private _ticket = "";
if (_isAsync) then {
    // Taken in one unscheduled step, so two waiting scripts never share a ticket.
    isNil {
        if (isNil QGVAR(asyncPending)) then { GVAR(asyncPending) = createHashMap; };
        if (isNil QGVAR(asyncResults)) then { GVAR(asyncResults) = createHashMap; };
        GVAR(asyncTicket) = (missionNamespace getVariable [QGVAR(asyncTicket), 0]) + 1;
        _ticket = format ["async_%1", GVAR(asyncTicket)];
        GVAR(asyncPending) set [_ticket, diag_tickTime];
    };
    _transportCommand = _transportCommand + "_async";
    _transportArguments = [_ticket] + _transportArguments;
};

[_transportCommand, _transportArguments] call _callExtensionCommand params ["_result", "_success"];

// An extension without the async commands (or a rejected call): run it the
// normal way instead.
if (_isAsync && { !_success || { _result isNotEqualTo "OK" } }) exitWith {
    GVAR(asyncPending) deleteAt _ticket;
    ["WARNING", format ["Async %1 was refused (%2); calling it directly", _function, _result], nil, nil] call EFUNC(common,log);
    [_function, _arguments, false] call FUNC(extCall)
};

if (_isAsync) then {

    private _deadline = diag_tickTime + _asyncTimeout;
    waitUntil { _ticket in GVAR(asyncResults) || { diag_tickTime > _deadline } };

    private _asyncResult = GVAR(asyncResults) deleteAt _ticket;
    if (isNil "_asyncResult") then {
        // onAsync drops (and clears) a result that arrives after this.
        GVAR(asyncPending) deleteAt _ticket;
        ["WARNING", format ["%1 did not answer within %2 seconds", _function, _asyncTimeout], nil, nil] call EFUNC(common,log);
        _result = format ["Error: %1 timed out", _function];
        _success = false;
    } else {
        _result = _asyncResult;
        _success = true;
    };
};

if (
    _success
    && { _result isEqualType "" }
    && { (_result find _unsupportedRoutePrefix) == 0 }
    && { !_usesChunkedRequest }
) exitWith {
    [_function, _arguments] call _callExtensionCommand
};

["assemble", _result, _success, _chunkPrefix, _chunkPrefixLength, _callExtensionCommand] call FUNC(transport)
