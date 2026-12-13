#include "..\script_component.hpp"

/*
 * File: fnc_initOrgModel.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Creates the organization model (forge_server_org_OrgModel): an
 * organization's default fields, how older records are migrated, and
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
    ["migrate", compileFinal {
        params [["_org", createHashMap, [createHashMap]]];

        private _defaults = _self call ["defaults", []];
        {
            if !(_x in _org) then { _org set [_x, _y]; };
        } forEach _defaults;

        private _assets = _org getOrDefault ["assets", createHashMap];
        if !(_assets isEqualType createHashMap) then {
            _assets = createHashMap;
        };

        private _migratedAssets = createHashMap;
        {
            private _categoryKey = _x;
            private _value = _y;

            if (_value isEqualType createHashMap) then {
                private _categoryMap = createHashMap;

                if (_categoryKey find ":" >= 0) then {
                    private _legacyAsset = +_value;
                    private _category = toLowerANSI (_legacyAsset getOrDefault ["type", "items"]);
                    private _className = _legacyAsset getOrDefault ["classname", ""];
                    if (_className isNotEqualTo "") then {
                        _categoryMap = +(_migratedAssets getOrDefault [_category, createHashMap]);
                        _categoryMap set [_className, _legacyAsset];
                        _migratedAssets set [_category, _categoryMap];
                    };
                } else {
                    {
                        if (_y isEqualType createHashMap) then {
                            _categoryMap set [_x, +_y];
                        };
                    } forEach _value;

                    _migratedAssets set [toLowerANSI _categoryKey, _categoryMap];
                };
            };
        } forEach _assets;

        _org set ["assets", _migratedAssets];

        private _creditLines = _org getOrDefault ["credit_lines", createHashMap];
        if !(_creditLines isEqualType createHashMap) then {
            _creditLines = createHashMap;
        };

        {
            if !(_y isEqualType createHashMap) then { continue; };

            private _line = +_y;
            private _legacyAmount = _line getOrDefault ["amount", 0];
            private _approvedAmount = _line getOrDefault ["approved_amount", _legacyAmount];
            private _availableAmount = _line getOrDefault ["available_amount", _approvedAmount];
            private _outstandingPrincipal = _line getOrDefault ["outstanding_principal", 0];
            private _interestRate = _line getOrDefault ["interest_rate", 0.1];
            private _amountDue = _line getOrDefault ["amount_due", 0];

            _line set ["uid", _line getOrDefault ["uid", _x]];
            _line set ["approved_amount", _approvedAmount];
            _line set ["available_amount", _availableAmount];
            _line set ["outstanding_principal", _outstandingPrincipal];
            _line set ["interest_rate", _interestRate];
            _line set ["amount_due", _amountDue];
            _line set ["amount", _availableAmount];
            _creditLines set [_x, _line];
        } forEach _creditLines;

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
