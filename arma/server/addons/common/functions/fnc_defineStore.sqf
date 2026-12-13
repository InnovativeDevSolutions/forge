#include "..\script_component.hpp"

/*
 * File: fnc_defineStore.sqf
 * Author: IDSolutions
 * Public: Yes
 *
 * Description:
 * Builds a store declaration out of modules, so a large store can be split
 * by topic (state, members, treasury...) the way Pinia or a React store
 * splits state, getters and actions.
 *
 * Each module is a hashmap of methods (and, at most once, "#create"). They
 * are merged over the base declaration in order. Two modules defining the
 * same method is a mistake, so it is logged; the later module wins. A
 * module may still override a base method on purpose.
 *
 * Create the store from the result with createHashMapObject.
 *
 * Arguments:
 * 0: Type name, set as "#type" <STRING>
 * 1: Base declaration, e.g. forge_server_common_BaseStore <HASHMAP>
 * 2: Modules <ARRAY of HASHMAP>
 *
 * Return Value:
 * Store declaration, final <HASHMAP>
 *
 * Example:
 * GVAR(OrgBaseStore) = ["OrgBaseStore", EGVAR(common,BaseStore), [
 *     call FUNC(orgStoreState),
 *     call FUNC(orgStoreMembers)
 * ]] call EFUNC(common,defineStore);
 * GVAR(OrgStore) = createHashMapObject [GVAR(OrgBaseStore), []];
 */

params [
    ["_type", "", [""]],
    ["_base", createHashMap, [createHashMap]],
    ["_modules", [], [[]]]
];

private _declaration = +_base;
private _definedBy = createHashMap;

{
    private _moduleIndex = _forEachIndex;
    {
        private _previous = _definedBy getOrDefault [_x, -1];
        if (_previous >= 0) then {
            ["WARNING", format ["%1: method '%2' is defined by modules %3 and %4; the later one is used.", _type, _x, _previous, _moduleIndex]] call FUNC(log);
        };

        _definedBy set [_x, _moduleIndex];
        _declaration set [_x, _y];
    } forEach _x;
} forEach _modules;

_declaration set ["#type", _type];
compileFinal _declaration
