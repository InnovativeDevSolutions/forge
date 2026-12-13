#include "..\..\script_component.hpp"

/*
 * File: fnc_orgStoreState.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * State: reading and writing organizations in the extension's hot
 * store, saving them to forge-webapi, and the portal payload.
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
 * call forge_server_org_fnc_orgStoreState
 */

#pragma hemtt ignore_variables ["_self"]
createHashMapFromArray [
    ["callHotOrg", compileFinal {
        params [["_function", "", [""]], ["_arguments", [], [[]]]];

        if (_function isEqualTo "") exitWith { createHashMap };

        [_function, _arguments] call EFUNC(extension,extCall) params ["_result", "_isSuccess"];
        if !(_isSuccess) exitWith { createHashMap };
        if !(_result isEqualType "") exitWith { createHashMap };
        if ((_result find "Error:") == 0) exitWith {
            ["ERROR", format ["Org extension call '%1' failed: %2", _function, _result]] call EFUNC(common,log);
            createHashMap
        };

        private _data = fromJSON _result;
        if !(_data isEqualType createHashMap) exitWith { createHashMap };

        _self call ["syncHotOrg", [_data]]
    }],
    ["callHotOrgEnvelope", compileFinal {
        params [["_function", "", [""]], ["_arguments", [], [[]]]];

        if (_function isEqualTo "") exitWith { createHashMap };

        [_function, _arguments] call EFUNC(extension,extCall) params ["_result", "_isSuccess"];
        if !(_isSuccess) exitWith { createHashMap };
        if !(_result isEqualType "") exitWith { createHashMap };
        if ((_result find "Error:") == 0) exitWith {
            ["ERROR", format ["Org extension call '%1' failed: %2", _function, _result]] call EFUNC(common,log);
            createHashMap
        };

        private _data = fromJSON _result;
        if !(_data isEqualType createHashMap) exitWith { createHashMap };

        if ("org" in _data) then {
            private _syncedOrg = _self call ["syncHotOrg", [_data getOrDefault ["org", createHashMap]]];
            if (_syncedOrg isNotEqualTo createHashMap) then {
                _data set ["org", _syncedOrg];
            };
        };

        _data
    }],
    ["callHotOrgArray", compileFinal {
        params [["_function", "", [""]], ["_arguments", [], [[]]]];

        if (_function isEqualTo "") exitWith { [] };

        [_function, _arguments] call EFUNC(extension,extCall) params ["_result", "_isSuccess"];
        if !(_isSuccess) exitWith { [] };
        if !(_result isEqualType "") exitWith { [] };
        if ((_result find "Error:") == 0) exitWith {
            ["ERROR", format ["Org extension call '%1' failed: %2", _function, _result]] call EFUNC(common,log);
            []
        };

        private _data = fromJSON _result;
        if !(_data isEqualType []) exitWith { [] };

        _data
    }],
    ["syncHotOrg", compileFinal {
        params [["_org", createHashMap, [createHashMap]]];

        if !(_org isEqualType createHashMap) exitWith { createHashMap };

        private _migratedOrg = GVAR(OrgModel) call ["migrate", [+_org]];
        private _orgID = _migratedOrg getOrDefault ["id", ""];
        if (_orgID isEqualTo "") exitWith { createHashMap };

        _migratedOrg
    }],
    ["loadHotOrg", compileFinal {
        params [["_orgID", "", [""]], ["_initialize", false, [false]]];

        if (_orgID isEqualTo "") exitWith { createHashMap };

        private _command = ["org:hot:get", "org:hot:init"] select _initialize;
        _self call ["callHotOrg", [_command, [_orgID]]]
    }],
    ["get", compileFinal {
        params [["_orgID", "", [""]], ["_field", "", [""]]];

        private _org = _self call ["loadHotOrg", [_orgID, false]];
        if (_org isEqualTo createHashMap) then {
            _org = _self call ["loadHotOrg", [_orgID, true]];
        };

        if (_field isEqualTo "") exitWith { _org };
        _org getOrDefault [_field, createHashMap]
    }],
    ["loadById", compileFinal {
        params [["_orgID", "", [""]]];

        if (_orgID isEqualTo "") exitWith { createHashMap };

        _self call ["loadHotOrg", [_orgID, true]]
    }],
    ["saveById", compileFinal {
        params [["_orgID", "", [""]]];

        if (_orgID isEqualTo "") exitWith { createHashMap };

        _self call ["callHotOrg", ["org:hot:save", [_orgID]]]
    }],
    ["persistMutationResult", compileFinal {
        params [
            ["_orgID", "", [""]],
            ["_result", createHashMap, [createHashMap]],
            ["_actionLabel", "Organization update", [""]]
        ];

        if (_orgID isEqualTo "" || { _result isEqualTo createHashMap }) exitWith { _result };

        if !(_result getOrDefault ["success", false]) exitWith { _result };

        _result set ["persisted", false];
        _result set ["persistenceMessage", ""];

        private _savedOrg = _self call ["saveById", [_orgID]];
        if (_savedOrg isEqualTo createHashMap) exitWith {
            private _message = format ["%1 applied, but durable save failed for organization %2.", _actionLabel, _orgID];
            ["ERROR", _message] call EFUNC(common,log);
            _result set ["persistenceMessage", _message];
            _result
        };

        _result set ["persisted", true];
        _result
    }],
    ["buildPortalPayload", compileFinal {
        params [["_uid", "", [""]]];

        GVAR(OrgPayloadBuilder) call ["buildPortalPayload", [_uid]]
    }]
]
