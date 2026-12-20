#include "..\..\script_component.hpp"

/*
 * File: fnc_catalogCategories.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Categories: building, caching and sending a category's items to
 * the store page.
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
 * call forge_server_store_fnc_catalogCategories
 */

#pragma hemtt ignore_variables ["_self"]
createHashMapFromArray [
    ["isVehicleCategory", compileFinal {
        params [["_category", "", [""]]];

        (toLowerANSI _category) in ["cars", "armor", "helis", "planes", "naval", "other"]
    }],
    ["isUnitCategory", compileFinal {
        params [["_category", "", [""]]];

        (toLowerANSI _category) isEqualTo "units"
    }],
    ["buildPayloadCategory", compileFinal {
        params [["_category", "", [""]]];

        switch (toLowerANSI _category) do {
            case "units": { "units" };
            case "backpacks": { "backpack" };
            case "attachments": { "attachment" };
            case "ammo": { "magazine" };
            case "primary";
            case "secondary";
            case "handgun": { "weapon" };
            case "cars";
            case "armor";
            case "helis";
            case "planes";
            case "naval";
            case "other": { toLowerANSI _category };
            default { "item" };
        }
    }],
    ["isSupportedCategory", compileFinal {
        params [["_category", "", [""]]];

        (_self call ["normalizeCategoryKey", [_category]]) in ["uniforms", "headgear", "vests", "backpacks", "attachments", "facewear", "ammo", "misc", "primary", "handgun", "secondary", "cars", "armor", "helis", "planes", "naval", "other", "units"]
    }],
    ["buildCategoryItems", compileFinal {
        params [["_category", "", [""]]];

        private _categoryKey = _self call ["normalizeCategoryKey", [_category]];
        if (_categoryKey isEqualTo "") exitWith { [] };

        private _catalogCache = _self getOrDefault ["catalogCache", createHashMap];
        if (_categoryKey in (keys _catalogCache)) exitWith { _catalogCache get _categoryKey };

        private _items = _self call ["scanCategoryItems", [_categoryKey]];
        private _payloadCategory = _self call ["buildPayloadCategory", [_categoryKey]];
        private _entryKind = "item";
        if (_self call ["isVehicleCategory", [_categoryKey]]) then { _entryKind = "vehicle"; };
        if (_self call ["isUnitCategory", [_categoryKey]]) then { _entryKind = "unit"; };

        {
            _x set ["category", _payloadCategory];
            _x set ["entryKind", _entryKind];
        } forEach _items;

        _items = _self call ["applyMissionStoreFilter", [_categoryKey, _items]];

        _catalogCache set [_categoryKey, _items];
        _self set ["catalogCache", _catalogCache];

        _items
    }],
    ["buildCategoryResponse", compileFinal {
        params [["_category", "", [""]], ["_player", objNull, [objNull]]];

        private _categoryKey = _self call ["normalizeCategoryKey", [_category]];
        private _response = createHashMapFromArray [["success", false], ["category", _categoryKey], ["items", []], ["message", "No store category was provided."]];

        if (_categoryKey isEqualTo "") exitWith { _response };
        if !(_self call ["isSupportedCategory", [_categoryKey]]) exitWith {
            _response set ["message", format ["Unsupported store category: %1", _categoryKey]];
            _response
        };

        _response set ["success", true];
        _response set ["message", ""];

        private _items = _self call ["buildCategoryItems", [_categoryKey]];
        _items = _self call ["applyPlayerSideFilter", [_categoryKey, _items, _player]];

        // Show the price this player pays after faction standing.
        private _multiplier = _self call ["standingMultiplier", [_player]];
        if (_multiplier isNotEqualTo 1) then {
            _items = _items apply {
                private _item = +_x;
                private _priceValue = _self call ["applyStandingPrice", [_item getOrDefault ["priceValue", 0], _multiplier]];
                _item set ["priceValue", _priceValue];
                _item set ["price", _self call ["formatCurrency", [_priceValue]]];
                _item
            };
        };
        _response set ["items", _items];
        _response
    }]
]
