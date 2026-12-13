#include "..\script_component.hpp"

/*
 * File: fnc_initOrgStore.sqf
 * Author: IDSolutions
 * Date: 2026-02-13
 * Public: Yes
 *
 * Description:
 * Creates the organization store (forge_server_org_OrgStore). Org hot state
 * is owned by the extension; this store is the bridge for organizations,
 * members, the treasury, credit lines and assets.
 *
 * The store is split by topic into modules in functions\store, each a
 * hashmap of methods, joined here with forge_server_common_fnc_defineStore:
 *
 *   orgStoreState     - reading, syncing and saving organizations
 *   orgStoreLifecycle - joining, registering, disbanding, deleting
 *   orgStoreMembers   - membership and invites
 *   orgStoreTreasury  - funds, payroll, payments, checkouts
 *   orgStoreCredit    - credit lines and repayments
 *   orgStoreAssets    - equipment and fleet
 *
 * A new feature goes in the module it belongs to, or in a new module added
 * to the list below. Methods call each other through _self, whichever
 * module they are in.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Org store object [HASHMAP OBJECT]
 *
 * Examples:
 * call forge_server_org_fnc_initOrgStore
 */

#pragma hemtt ignore_variables ["_self"]
call FUNC(initOrgModel);

GVAR(OrgBaseStore) = ["OrgBaseStore", EGVAR(common,BaseStore), [
    createHashMapFromArray [
        // Makes sure the default organization exists and is loaded.
        ["#create", compileFinal {
            ["INFO", "Org Store Initialized!"] call EFUNC(common,log);

            ["org:exists", ["default"]] call EFUNC(extension,extCall) params ["_result", "_isSuccess"];
            if !(_isSuccess) exitWith {
                ["ERROR", "Failed to check for default org!"] call EFUNC(common,log);
                true
            };

            if (_result != "true") then {
                private _defaultJson = _self call ["toJSON", [_self call ["buildDefaultOrg", []]]];
                ["org:create", ["default", _defaultJson]] call EFUNC(extension,extCall);
            };

            _self call ["loadHotOrg", ["default", true]];
            true
        }],
        ["buildDefaultOrg", compileFinal {
            createHashMapFromArray [
                ["id", "default"],
                ["owner", "server"],
                ["name", "Forge Dynamics"],
                ["funds", 200000],
                ["reputation", 0],
                ["credit_lines", createHashMap],
                ["assets", createHashMap],
                ["fleet", createHashMap],
                ["members", createHashMap],
                ["pending_invites", createHashMap]
            ]
        }]
    ],
    call FUNC(orgStoreState),
    call FUNC(orgStoreLifecycle),
    call FUNC(orgStoreMembers),
    call FUNC(orgStoreTreasury),
    call FUNC(orgStoreCredit),
    call FUNC(orgStoreAssets)
]] call EFUNC(common,defineStore);

GVAR(OrgStore) = createHashMapObject [GVAR(OrgBaseStore), []];
true
