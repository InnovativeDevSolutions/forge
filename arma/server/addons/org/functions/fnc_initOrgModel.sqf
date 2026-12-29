#include "..\script_component.hpp"

/*
 * File: fnc_initOrgModel.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Creates the organization model (forge_server_org_OrgModel): an
 * organization's default fields, how missing fields are filled in, and
 * validation. The org store uses it when it reads an organization.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Org model [HASHMAP OBJECT]
 *
 * Example:
 * call forge_server_org_fnc_initOrgModel
 */

#pragma hemtt ignore_variables ["_self"]
GVAR(OrgModel) = compileFinal createHashMapObject [[
    ["#type", "OrgModel"],
    ["defaults", compileFinal {
        private _org = createHashMap;

        _org set ["id", ""];
        _org set ["owner", ""];
        _org set ["name", ""];
        _org set ["funds", 0];
        _org set ["reputation", 0];
        _org set ["credit_lines", createHashMap];
        _org set ["assets", createHashMap];
        _org set ["fleet", createHashMap];
        _org set ["members", createHashMap];
        _org set ["pending_invites", createHashMap];

        _org
    }],
    ["fillDefaults", compileFinal {
        params [["_org", createHashMap, [createHashMap]]];

        private _defaults = _self call ["defaults", []];
        {
            if !(_x in _org) then { _org set [_x, _y]; };
        } forEach _defaults;

        private _assets = _org getOrDefault ["assets", createHashMap];
        if !(_assets isEqualType createHashMap) then {
            _assets = createHashMap;
        };

        _org set ["assets", _assets];

        private _creditLines = _org getOrDefault ["credit_lines", createHashMap];
        if !(_creditLines isEqualType createHashMap) then {
            _creditLines = createHashMap;
        };

        _org set ["credit_lines", _creditLines];

        private _pendingInvites = _org getOrDefault ["pending_invites", createHashMap];
        if !(_pendingInvites isEqualType createHashMap) then {
            _pendingInvites = createHashMap;
        };

        _org set ["pending_invites", _pendingInvites];

        _org
    }],
    ["validate", compileFinal {
        params [["_org", createHashMap, [createHashMap]]];

        private _id = _org get "id";
        private _owner = _org get "owner";
        private _name = _org get "name";
        private _funds = _org get "funds";
        private _reputation = _org get "reputation";
        private _creditLines = _org getOrDefault ["credit_lines", createHashMap];

        [_id, _owner, _name, _funds, _reputation, _creditLines] try {
            if (_id isEqualTo "" || !(_id isEqualType "")) then { throw "Invalid ID!"; };
            if (_owner isEqualTo "" || !(_owner isEqualType "")) then { throw "Invalid Owner!"; };
            if (_name isEqualTo "" || !(_name isEqualType "")) then { throw "Invalid Name!"; };
            if (_funds isEqualTo 0 || !(_funds isEqualType 0)) then { throw "Invalid Funds!"; };
            if (_reputation isEqualTo 0 || !(_reputation isEqualType 0)) then { throw "Invalid Reputation!"; };
            if !(_creditLines isEqualType createHashMap) then { throw "Invalid Credit Lines!"; };
        } catch {
            ["ERROR", format ["Failed to validate org %1!", _exception]] call EFUNC(common,log);
            false
        };

        true
    }]
]];

GVAR(OrgModel)
