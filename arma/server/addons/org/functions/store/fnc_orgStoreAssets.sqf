#include "..\..\script_component.hpp"

/*
 * File: fnc_orgStoreAssets.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Assets: equipment and fleet vehicles the organization owns.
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
 * call forge_server_org_fnc_orgStoreAssets
 */

#pragma hemtt ignore_variables ["_self"]
createHashMapFromArray [
    ["addAssets", compileFinal {
        params [["_requesterUid", "", [""]], ["_assets", [], [[]]], ["_commit", false, [false]], ["_orgID", "", [""]]];

        private _result = createHashMapFromArray [
            ["success", false],
            ["message", "Unable to update organization assets."],
            ["patch", createHashMap],
            ["memberUids", []],
            ["persisted", false],
            ["persistenceMessage", ""]
        ];

        if (_assets isEqualTo []) exitWith {
            _result set ["success", true];
            _result set ["message", ""];
            _result
        };

        private _resolvedOrgID = _orgID;
        if (_resolvedOrgID isEqualTo "") then {
            _resolvedOrgID = EGVAR(actor,ActorStore) call ["getOrganization", [_requesterUid]];
        };
        if (_resolvedOrgID isEqualTo "") then { _resolvedOrgID = "default"; };

        private _context = createHashMapFromArray [
            ["requesterUid", _requesterUid],
            ["orgId", _resolvedOrgID],
            ["commit", _commit]
        ];
        private _assetSeeds = _assets apply {
            createHashMapFromArray [
                ["classname", _x getOrDefault ["classname", ""]],
                ["category", toLowerANSI (_x getOrDefault ["category", "items"])],
                ["quantity", floor ((_x getOrDefault ["quantity", 0]) max 0)]
            ]
        };

        private _envelope = _self call ["callHotOrgEnvelope", ["org:hot:add_assets", [toJSON _context, toJSON _assetSeeds]]];
        if (_envelope isEqualTo createHashMap) exitWith {
            _result set ["message", "Failed to update organization asset cache."];
            _result
        };

        _result set ["success", true];
        _result set ["message", _envelope getOrDefault ["message", ""]];
        _result set ["patch", _envelope getOrDefault ["patch", createHashMap]];
        _result set ["memberUids", _envelope getOrDefault ["memberUids", []]];
        _self call ["persistMutationResult", [_resolvedOrgID, _result, "Organization asset update"]]
    }],
    ["addFleetVehicles", compileFinal {
        params [["_requesterUid", "", [""]], ["_vehicles", [], [[]]], ["_commit", false, [false]], ["_orgID", "", [""]]];

        private _result = createHashMapFromArray [
            ["success", false],
            ["message", "Unable to update organization fleet."],
            ["patch", createHashMap],
            ["memberUids", []],
            ["persisted", false],
            ["persistenceMessage", ""]
        ];

        if (_vehicles isEqualTo []) exitWith {
            _result set ["success", true];
            _result set ["message", ""];
            _result
        };

        private _resolvedOrgID = _orgID;
        if (_resolvedOrgID isEqualTo "") then {
            _resolvedOrgID = EGVAR(actor,ActorStore) call ["getOrganization", [_requesterUid]];
        };
        if (_resolvedOrgID isEqualTo "") then { _resolvedOrgID = "default"; };

        private _context = createHashMapFromArray [
            ["requesterUid", _requesterUid],
            ["orgId", _resolvedOrgID],
            ["commit", _commit]
        ];
        private _fleetSeeds = _vehicles apply {
            createHashMapFromArray [
                ["classname", _x getOrDefault ["classname", ""]],
                ["category", toLowerANSI (_x getOrDefault ["category", "other"])]
            ]
        };

        private _envelope = _self call ["callHotOrgEnvelope", ["org:hot:add_fleet", [toJSON _context, toJSON _fleetSeeds]]];
        if (_envelope isEqualTo createHashMap) exitWith {
            _result set ["message", "Failed to update organization fleet cache."];
            _result
        };

        _result set ["success", true];
        _result set ["message", _envelope getOrDefault ["message", ""]];
        _result set ["patch", _envelope getOrDefault ["patch", createHashMap]];
        _result set ["memberUids", _envelope getOrDefault ["memberUids", []]];
        _self call ["persistMutationResult", [_resolvedOrgID, _result, "Organization fleet update"]]
    }]
]
