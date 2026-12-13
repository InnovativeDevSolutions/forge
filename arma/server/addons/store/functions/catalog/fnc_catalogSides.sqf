#include "..\..\script_component.hpp"

/*
 * File: fnc_catalogSides.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Sides: which side an item belongs to, so players only see their
 * side's gear.
 *
 * One module of the store catalog service (forge_server_store_StoreCatalogService); fnc_initCatalogService.sqf joins the
 * modules with forge_server_common_fnc_defineStore.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Store methods <HASHMAP>
 *
 * Example:
 * call forge_server_store_fnc_catalogSides
 */

#pragma hemtt ignore_variables ["_self"]
createHashMapFromArray [
    ["resolveSideLabel", compileFinal {
        params [["_sideValue", -1, [0]]];

        switch _sideValue do {
            case 0: { "OPFOR" };
            case 1: { "BLUFOR" };
            case 2: { "Independent" };
            case 3: { "Civilian" };
            default { "Unknown" };
        }
    }],
    ["resolveSideKey", compileFinal {
        params [["_sideValue", -1, [0]]];

        switch _sideValue do {
            case 0: { "east" };
            case 1: { "west" };
            case 2: { "resistance" };
            case 3: { "civilian" };
            default { "" };
        }
    }],
    ["resolvePlayerSideKey", compileFinal {
        params [["_player", objNull, [objNull]]];

        if (isNull _player) exitWith { "" };
        switch (side group _player) do {
            case west: { "west" };
            case east: { "east" };
            case independent: { "resistance" };
            case civilian: { "civilian" };
            default { "" };
        }
    }],
    ["doesItemMatchPlayerSide", compileFinal {
        params [["_item", createHashMap, [createHashMap]], ["_player", objNull, [objNull]]];

        if (_item isEqualTo createHashMap) exitWith { false };

        private _playerSideKey = _self call ["resolvePlayerSideKey", [_player]];
        if (_playerSideKey isEqualTo "") exitWith { true };

        private _itemSideKey = _item getOrDefault ["side", ""];
        _itemSideKey isEqualTo "" || { _itemSideKey isEqualTo _playerSideKey }
    }],
    ["applyPlayerSideFilter", compileFinal {
        params [["_category", "", [""]], ["_items", [], [[]]], ["_player", objNull, [objNull]]];

        if !(_self call ["isUnitCategory", [_category]]) exitWith { +_items };
        _items select { _self call ["doesItemMatchPlayerSide", [_x, _player]] }
    }]
]
