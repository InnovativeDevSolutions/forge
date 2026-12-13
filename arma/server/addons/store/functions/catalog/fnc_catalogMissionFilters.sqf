#include "..\..\script_component.hpp"

/*
 * File: fnc_catalogMissionFilters.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Mission filters: the mission's CfgStore settings, which mods' items
 * are sold, category lists, and price or visibility overrides.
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
 * call forge_server_store_fnc_catalogMissionFilters
 */

#pragma hemtt ignore_variables ["_self"]
createHashMapFromArray [
    ["getMissionStoreConfig", compileFinal {
        missionConfigFile >> "CfgStore"
    }],
    ["getMissionStoreMode", compileFinal {
        private _storeConfig = _self call ["getMissionStoreConfig", []];
        private _mode = toLowerANSI getText (_storeConfig >> "mode");

        if !(_mode in ["allowlist", "denylist", "dynamic"]) then { _mode = "dynamic"; };

        _mode
    }],
    ["getMissionStoreModMode", compileFinal {
        private _storeConfig = _self call ["getMissionStoreConfig", []];
        private _mode = toLowerANSI getText (_storeConfig >> "modMode");

        if !(_mode in ["allowlist", "denylist", "dynamic"]) then { _mode = "dynamic"; };

        _mode
    }],
    ["getMissionStoreModList", compileFinal {
        private _storeConfig = _self call ["getMissionStoreConfig", []];
        private _mods = [];

        if (isArray (_storeConfig >> "mods")) then {
            _mods = getArray (_storeConfig >> "mods");
        };

        _mods apply {
            private _modID = "";
            if (_x isEqualType "") then {
                _modID = _x;
            } else {
                _modID = str _x;
            };

            toLowerANSI _modID
        }
    }],
    ["getMissionStoreModSourceValues", compileFinal {
        params [["_modID", "", [""]], ["_key", "", [""]]];

        private _storeConfig = _self call ["getMissionStoreConfig", []];
        private _sourceConfig = _storeConfig >> "ModSources" >> _modID;
        private _values = [];

        if (isArray (_sourceConfig >> _key)) then {
            _values = getArray (_sourceConfig >> _key);
        };

        _values apply {
            if (_x isEqualType "") then {
                _x
            } else {
                str _x
            }
        }
    }],
    ["isMissionStoreModLoaded", compileFinal {
        params [["_modID", "", [""]]];

        private _patches = _self call ["getMissionStoreModSourceValues", [_modID, "patches"]];
        if (_patches isEqualTo []) exitWith { true };

        private _loaded = false;
        {
            if (isClass (configFile >> "CfgPatches" >> _x)) exitWith { _loaded = true; };
        } forEach _patches;

        _loaded
    }],
    ["describeMissionStoreModSources", compileFinal {
        params [["_mods", [], [[]]]];

        _mods apply {
            private _modID = _x;
            private _patches = _self call ["getMissionStoreModSourceValues", [_modID, "patches"]];
            private _addons = _self call ["getMissionStoreModSourceValues", [_modID, "addons"]];
            private _prefixes = _self call ["getMissionStoreModSourceValues", [_modID, "prefixes"]];
            private _contains = _self call ["getMissionStoreModSourceValues", [_modID, "contains"]];
            private _dlcs = _self call ["getMissionStoreModSourceValues", [_modID, "dlcs"]];
            private _loaded = _self call ["isMissionStoreModLoaded", [_modID]];

            format [
                "%1 loaded=%2 patches=%3 addons=%4 prefixes=%5 contains=%6 dlcs=%7",
                _modID,
                _loaded,
                _patches,
                _addons,
                _prefixes,
                _contains,
                _dlcs
            ]
        }
    }],
    ["doesValueMatchAnyPrefix", compileFinal {
        params [["_value", "", [""]], ["_prefixes", [], [[]]]];

        private _normalizedValue = toLowerANSI _value;
        private _matches = false;
        {
            private _prefix = toLowerANSI _x;
            if (_prefix isEqualTo "") then { continue; };
            if ((_normalizedValue select [0, count _prefix]) isEqualTo _prefix) exitWith { _matches = true; };
        } forEach _prefixes;

        _matches
    }],
    ["doesValueContainAnyToken", compileFinal {
        params [["_value", "", [""]], ["_tokens", [], [[]]]];

        private _normalizedValue = toLowerANSI _value;
        private _matches = false;
        {
            private _token = toLowerANSI _x;
            if (_token isEqualTo "") then { continue; };
            if ((_normalizedValue find _token) >= 0) exitWith { _matches = true; };
        } forEach _tokens;

        _matches
    }],
    ["doesItemMatchMissionStoreMod", compileFinal {
        params [["_item", createHashMap, [createHashMap]], ["_modID", "", [""]]];

        if (_item isEqualTo createHashMap || { _modID isEqualTo "" }) exitWith { false };
        if !(_self call ["isMissionStoreModLoaded", [_modID]]) exitWith { false };

        private _className = _item getOrDefault ["className", ""];
        private _sourceAddons = (_item getOrDefault ["sourceAddons", []]) apply { toLowerANSI _x };
        private _sourceMod = _item getOrDefault ["sourceMod", ""];
        private _sourceDLC = _item getOrDefault ["sourceDLC", ""];
        private _sourceAuthor = _item getOrDefault ["sourceAuthor", ""];
        private _addons = (_self call ["getMissionStoreModSourceValues", [_modID, "addons"]]) apply { toLowerANSI _x };
        private _prefixes = (_self call ["getMissionStoreModSourceValues", [_modID, "prefixes"]]) apply { toLowerANSI _x };
        private _contains = (_self call ["getMissionStoreModSourceValues", [_modID, "contains"]]) apply { toLowerANSI _x };
        private _dlcs = (_self call ["getMissionStoreModSourceValues", [_modID, "dlcs"]]) apply { toLowerANSI _x };
        private _matchPrefixes = _addons + _prefixes;
        private _sourceModLower = toLowerANSI _sourceMod;
        private _sourceDLCLower = toLowerANSI _sourceDLC;
        private _sourceAuthorLower = toLowerANSI _sourceAuthor;

        if (_sourceModLower in _addons) exitWith { true };
        if (_sourceDLCLower in _dlcs) exitWith { true };
        if (_sourceAuthorLower in _dlcs) exitWith { true };
        private _sourceAddonMatched = false;
        {
            if (_x in _addons) exitWith { _sourceAddonMatched = true; };
            if (_self call ["doesValueMatchAnyPrefix", [_x, _matchPrefixes]]) exitWith { _sourceAddonMatched = true; };
            if (_self call ["doesValueContainAnyToken", [_x, _contains]]) exitWith { _sourceAddonMatched = true; };
        } forEach _sourceAddons;
        if (_sourceAddonMatched) exitWith { true };
        if (_self call ["doesValueMatchAnyPrefix", [_className, _matchPrefixes]]) exitWith { true };
        if (_self call ["doesValueContainAnyToken", [_className, _contains]]) exitWith { true };
        if (_self call ["doesValueMatchAnyPrefix", [_sourceMod, _matchPrefixes]]) exitWith { true };
        if (_self call ["doesValueContainAnyToken", [_sourceMod, _contains]]) exitWith { true };
        if (_self call ["doesValueMatchAnyPrefix", [_sourceDLC, _dlcs]]) exitWith { true };
        if (_self call ["doesValueContainAnyToken", [_sourceDLC, _contains]]) exitWith { true };
        if (_self call ["doesValueMatchAnyPrefix", [_sourceAuthor, _dlcs]]) exitWith { true };
        if (_self call ["doesValueContainAnyToken", [_sourceAuthor, _contains]]) exitWith { true };

        false
    }],
    ["doesItemMatchMissionStoreMods", compileFinal {
        params [["_item", createHashMap, [createHashMap]], ["_mods", [], [[]]]];

        private _matches = false;
        {
            if (_self call ["doesItemMatchMissionStoreMod", [_item, _x]]) exitWith { _matches = true; };
        } forEach _mods;

        _matches
    }],
    ["applyMissionStoreModFilter", compileFinal {
        params [["_items", [], [[]]]];

        private _mode = _self call ["getMissionStoreModMode", []];
        private _mods = _self call ["getMissionStoreModList", []];
        private _beforeCount = count _items;
        if (_mode isEqualTo "dynamic" || { _mods isEqualTo [] }) exitWith {
            ["INFO", format [
                "Store mod filter skipped. Mode=%1 Mods=%2 Items=%3",
                _mode,
                _mods,
                _beforeCount
            ]] call EFUNC(common,log);
            +_items
        };

        private _filteredItems = switch (_mode) do {
            case "allowlist": {
                _items select { _self call ["doesItemMatchMissionStoreMods", [_x, _mods]] }
            };
            case "denylist": {
                _items select { !(_self call ["doesItemMatchMissionStoreMods", [_x, _mods]]) }
            };
            default {
                +_items
            };
        };

        ["INFO", format [
            "Store mod filter applied. Mode=%1 Mods=%2 Items=%3 -> %4 Sources=[%5]",
            _mode,
            _mods,
            _beforeCount,
            count _filteredItems,
            (_self call ["describeMissionStoreModSources", [_mods]]) joinString "; "
        ]] call EFUNC(common,log);

        _filteredItems
    }],
    ["getMissionStoreCategoryList", compileFinal {
        params [["_category", "", [""]]];

        private _storeConfig = _self call ["getMissionStoreConfig", []];
        private _categoryKey = _self call ["normalizeCategoryKey", [_category]];
        private _categoryConfig = _storeConfig >> "Categories" >> _categoryKey;
        private _classNames = [];

        if (isArray _categoryConfig) then {
            _classNames = getArray _categoryConfig;
        };

        _classNames apply {
            private _className = "";
            if (_x isEqualType "") then {
                _className = _x;
            } else {
                _className = str _x;
            };

            toLowerANSI _className
        }
    }],
    ["applyMissionStoreOverrides", compileFinal {
        params [["_item", createHashMap, [createHashMap]]];

        if (_item isEqualTo createHashMap) exitWith { _item };

        private _className = _item getOrDefault ["className", ""];
        if (_className isEqualTo "") exitWith { _item };

        private _override = (_self call ["getMissionStoreConfig", []]) >> "Overrides" >> _className;
        if !(isClass _override) exitWith { _item };

        if (isText (_override >> "displayName")) then {
            private _displayName = getText (_override >> "displayName");
            if (_displayName isNotEqualTo "") then { _item set ["name", _displayName]; };
        };

        if (isText (_override >> "description")) then {
            _item set ["description", getText (_override >> "description")];
        };

        if (isText (_override >> "image")) then {
            _item set ["image", getText (_override >> "image")];
        };

        if (isText (_override >> "type")) then {
            private _typeLabel = getText (_override >> "type");
            if (_typeLabel isNotEqualTo "") then { _item set ["type", _typeLabel]; };
        };

        if (isNumber (_override >> "price")) then {
            private _priceValue = floor (getNumber (_override >> "price") max 0);
            _item set ["priceValue", _priceValue];
            _item set ["price", _self call ["formatCurrency", [_priceValue]]];
        };

        _item
    }],
    ["applyMissionStoreFilter", compileFinal {
        params [["_category", "", [""]], ["_items", [], [[]]]];

        private _mode = _self call ["getMissionStoreMode", []];
        private _classNames = _self call ["getMissionStoreCategoryList", [_category]];
        private _filteredItems = _self call ["applyMissionStoreModFilter", [_items]];

        if (_classNames isNotEqualTo []) then {
            _filteredItems = _filteredItems select {
                (toLowerANSI (_x getOrDefault ["className", ""])) in _classNames
            };
        } else {
            switch (_mode) do {
                case "allowlist": { _filteredItems = []; };
                case "denylist": {
                    _filteredItems = _filteredItems select {
                        !((toLowerANSI (_x getOrDefault ["className", ""])) in _classNames)
                    };
                };
            };
        };

        _filteredItems apply { _self call ["applyMissionStoreOverrides", [_x]] }
    }]
]
