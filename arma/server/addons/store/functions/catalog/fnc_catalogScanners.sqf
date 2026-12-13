#include "..\..\script_component.hpp"

/*
 * File: fnc_catalogScanners.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Scanners: reading weapons, attachments, vehicles, units and
 * backpacks from the game config into categories.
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
 * call forge_server_store_fnc_catalogScanners
 */

#pragma hemtt ignore_variables ["_self"]
createHashMapFromArray [
    ["appendCfgWeaponsByItemInfoType", compileFinal {
        params [["_items", [], [[]]], ["_itemInfoType", -1, [0]], ["_itemKind", "", [""]], ["_typeLabel", "", [""]], ["_fallbackDescription", "", [""]]];

        {
            private _cfg = _x;
            private _className = configName _cfg;
            private _itemType = [_className] call BIS_fnc_itemType;
            private _kind = _itemType param [1, ""];
            if (
                _self call ["isVisibleConfig", [_cfg]]
                && {
                    (getNumber (_cfg >> "ItemInfo" >> "type") isEqualTo _itemInfoType)
                    || { _kind isEqualTo _itemKind }
                }
            ) then {
                _items pushBack (_self call ["buildCatalogItem", [_cfg, _typeLabel, _fallbackDescription]]);
            };
        } forEach ("true" configClasses (configFile >> "CfgWeapons"));

        _items
    }],
    ["appendCfgWeaponsByType", compileFinal {
        params [["_items", [], [[]]], ["_weaponType", -1, [0]], ["_typeLabel", "", [""]], ["_fallbackDescription", "", [""]]];

        {
            private _cfg = _x;
            if (
                _self call ["isVisibleConfig", [_cfg]]
                && { getNumber (_cfg >> "type") isEqualTo _weaponType }
            ) then {
                _items pushBack (_self call ["buildCatalogItem", [_cfg, _typeLabel, _fallbackDescription]]);
            };
        } forEach ("true" configClasses (configFile >> "CfgWeapons"));

        _items
    }],
    ["isAceClassName", compileFinal {
        params [["_cfg", configNull, [configNull]]];

        ((toLowerANSI (configName _cfg)) select [0, 4]) isEqualTo "ace_"
    }],
    ["isAttachmentConfig", compileFinal {
        params [["_cfg", configNull, [configNull]]];

        if !(_self call ["isVisibleConfig", [_cfg]]) exitWith { false };
        if (_self call ["isAceClassName", [_cfg]]) exitWith { false };

        private _className = configName _cfg;
        private _itemType = [_className] call BIS_fnc_itemType;
        private _group = toLowerANSI (_itemType param [0, ""]);
        private _kind = toLowerANSI (_itemType param [1, ""]);

        (_group find "accessory") >= 0
            || { (_kind find "accessory") >= 0 }
            || { _kind in ["accessorymuzzle", "accessorypointer", "accessorysights", "accessorybipod"] }
    }],
    ["resolveAttachmentTypeLabel", compileFinal {
        params [["_cfg", configNull, [configNull]]];

        private _className = configName _cfg;
        private _itemType = [_className] call BIS_fnc_itemType;
        private _kind = toLowerANSI (_itemType param [1, ""]);

        if ((_kind find "muzzle") >= 0) exitWith { "Muzzle Attachment" };
        if ((_kind find "optic") >= 0 || { (_kind find "sight") >= 0 }) exitWith { "Optic Attachment" };
        if ((_kind find "pointer") >= 0 || { (_kind find "flash") >= 0 } || { (_kind find "light") >= 0 }) exitWith { "Light Attachment" };
        if ((_kind find "bipod") >= 0) exitWith { "Bipod Attachment" };

        "Attachment"
    }],
    ["appendCfgAttachments", compileFinal {
        params [["_items", [], [[]]], ["_fallbackDescription", "", [""]]];

        {
            private _cfg = _x;
            if (_self call ["isAttachmentConfig", [_cfg]]) then {
                private _typeLabel = _self call ["resolveAttachmentTypeLabel", [_cfg]];
                _items pushBack (_self call ["buildCatalogItem", [_cfg, _typeLabel, _fallbackDescription]]);
            };
        } forEach ("true" configClasses (configFile >> "CfgWeapons"));

        _items
    }],
    ["appendCfgVehiclesByKind", compileFinal {
        params [["_items", [], [[]]], ["_baseClass", "", [""]], ["_typeLabel", "", [""]], ["_fallbackDescription", "", [""]]];

        {
            private _cfg = _x;
            private _className = configName _cfg;
            if (
                _self call ["isVisibleConfig", [_cfg]]
                && { getNumber (_cfg >> "isBackpack") isEqualTo 0 }
                && { !(_className isKindOf ["CAManBase", configFile >> "CfgVehicles"]) }
                && { !(_className isKindOf ["StaticWeapon", configFile >> "CfgVehicles"]) }
                && { _className isKindOf [_baseClass, configFile >> "CfgVehicles"] }
            ) then {
                _items pushBack (_self call ["buildCatalogItem", [_cfg, _typeLabel, _fallbackDescription, "editorPreview", true]]);
            };
        } forEach ("true" configClasses (configFile >> "CfgVehicles"));

        _items
    }],
    ["appendCfgUnits", compileFinal {
        params [["_items", [], [[]]], ["_typeLabel", "Unit", [""]], ["_fallbackDescription", "", [""]]];

        {
            private _cfg = _x;
            private _className = configName _cfg;
            if (
                _self call ["isVisibleConfig", [_cfg]]
                && { _className isKindOf ["CAManBase", configFile >> "CfgVehicles"] }
            ) then {
                _items pushBack (_self call ["buildCatalogItem", [_cfg, _typeLabel, _fallbackDescription, "editorPreview", true]]);
            };
        } forEach ("true" configClasses (configFile >> "CfgVehicles"));

        _items
    }],
    ["isBackpackConfig", compileFinal {
        params [["_cfg", configNull, [configNull]]];

        getNumber (_cfg >> "isBackpack") isEqualTo 1
            || { getNumber (_cfg >> "ItemInfo" >> "type") isEqualTo TYPE_BACKPACK }
    }],
    ["appendCfgBackpacks", compileFinal {
        params [["_items", [], [[]]], ["_typeLabel", "Backpack", [""]], ["_fallbackDescription", "", [""]]];

        {
            private _cfg = _x;
            if (
                _self call ["isVisibleConfig", [_cfg]]
                && { _self call ["isBackpackConfig", [_cfg]] }
            ) then {
                _items pushBack (_self call ["buildCatalogItem", [_cfg, _typeLabel, _fallbackDescription]]);
            };
        } forEach ("true" configClasses (configFile >> "CfgVehicles"));

        _items
    }],
    ["scanCategoryItems", compileFinal {
        params [["_category", "", [""]]];

        private _categoryKey = _self call ["normalizeCategoryKey", [_category]];
        if (_categoryKey isEqualTo "") exitWith { [] };

        private _items = [];

        switch (_categoryKey) do {
            case "uniforms": { _items = _self call ["appendCfgWeaponsByItemInfoType", [_items, TYPE_UNIFORM, "Uniform", "Uniform", "Live uniform entry generated from the game inventory."]]; };
            case "headgear": { _items = _self call ["appendCfgWeaponsByItemInfoType", [_items, TYPE_HEADGEAR, "Headgear", "Headgear", "Live headgear entry generated from the game inventory."]]; };
            case "vests": { _items = _self call ["appendCfgWeaponsByItemInfoType", [_items, TYPE_VEST, "Vest", "Vest", "Live vest entry generated from the game inventory."]]; };
            case "backpacks": { _items = _self call ["appendCfgBackpacks", [_items, "Backpack", "Live backpack entry generated from the game inventory."]]; };
            case "attachments": {
                _items = _self call ["appendCfgAttachments", [_items, "Live attachment entry generated from the game inventory."]];
            };
            case "facewear": {
                { if (_self call ["isVisibleConfig", [_x]]) then { _items pushBack (_self call ["buildCatalogItem", [_x, "Facewear", "Live facewear entry generated from the game inventory."]]); }; } forEach ("true" configClasses (configFile >> "CfgGlasses"));
            };
            case "ammo": {
                { if (_self call ["isVisibleConfig", [_x]]) then { _items pushBack (_self call ["buildCatalogItem", [_x, "Magazine", "Live ammunition entry generated from the game inventory."]]); }; } forEach ("true" configClasses (configFile >> "CfgMagazines"));
            };
            case "misc": {
                {
                    private _cfg = _x;
                    private _className = configName _cfg;
                    private _itemType = [_className] call BIS_fnc_itemType;
                    private _group = _itemType param [0, ""];
                    private _kind = _itemType param [1, ""];
                    private _weaponType = getNumber (_cfg >> "type");
                    private _isAceClass = _self call ["isAceClassName", [_cfg]];

                    if (
                        _self call ["isVisibleConfig", [_cfg]]
                        && { !(_weaponType in [1, 2, 4]) }
                        && { (_group in ["Item", "Equipment"]) || { _isAceClass } }
                        && { !(_kind in ["Uniform", "Vest", "Headgear"]) }
                        && { !(_self call ["isAttachmentConfig", [_cfg]]) }
                        && { (getNumber (_cfg >> "ItemInfo" >> "type") isNotEqualTo TYPE_BACKPACK) }
                    ) then {
                        private _typeLabel = [_kind, "Item"] select (_kind isEqualTo "");
                        _items pushBack (_self call ["buildCatalogItem", [_cfg, _typeLabel, "Live utility entry generated from the game inventory."]]);
                    };
                } forEach ("true" configClasses (configFile >> "CfgWeapons"));
            };
            case "primary": { _items = _self call ["appendCfgWeaponsByType", [_items, 1, "Primary Weapon", "Live primary weapon entry generated from the game inventory."]]; };
            case "handgun": { _items = _self call ["appendCfgWeaponsByType", [_items, 2, "Handgun", "Live sidearm entry generated from the game inventory."]]; };
            case "secondary": { _items = _self call ["appendCfgWeaponsByType", [_items, 4, "Launcher", "Live launcher entry generated from the game inventory."]]; };
            case "cars": { _items = _self call ["appendCfgVehiclesByKind", [_items, "Car", "Vehicle", "Live wheeled vehicle entry generated from the game inventory."]]; };
            case "armor": { _items = _self call ["appendCfgVehiclesByKind", [_items, "Tank", "Vehicle", "Live armored vehicle entry generated from the game inventory."]]; };
            case "helis": { _items = _self call ["appendCfgVehiclesByKind", [_items, "Helicopter", "Aircraft", "Live helicopter entry generated from the game inventory."]]; };
            case "planes": { _items = _self call ["appendCfgVehiclesByKind", [_items, "Plane", "Aircraft", "Live fixed-wing entry generated from the game inventory."]]; };
            case "naval": { _items = _self call ["appendCfgVehiclesByKind", [_items, "Ship", "Naval", "Live naval vehicle entry generated from the game inventory."]]; };
            case "units": { _items = _self call ["appendCfgUnits", [_items, "Unit", "Live unit entry generated from the game inventory."]]; };
            case "other": {
                {
                    private _cfg = _x;
                    private _className = configName _cfg;
                    private _isSupportedVehicle = _className isKindOf ["AllVehicles", configFile >> "CfgVehicles"];
                    private _isKnownCategory =
                        _className isKindOf ["Car", configFile >> "CfgVehicles"]
                        || { _className isKindOf ["Tank", configFile >> "CfgVehicles"] }
                        || { _className isKindOf ["Helicopter", configFile >> "CfgVehicles"] }
                        || { _className isKindOf ["Plane", configFile >> "CfgVehicles"] }
                        || { _className isKindOf ["Ship", configFile >> "CfgVehicles"] };

                    if (
                        _self call ["isVisibleConfig", [_cfg]]
                        && { _isSupportedVehicle }
                        && { !_isKnownCategory }
                        && { getNumber (_cfg >> "isBackpack") isEqualTo 0 }
                        && { !(_className isKindOf ["CAManBase", configFile >> "CfgVehicles"]) }
                        && { !(_className isKindOf ["StaticWeapon", configFile >> "CfgVehicles"]) }
                    ) then {
                        _items pushBack (_self call ["buildCatalogItem", [_cfg, "Special Vehicle", "Live specialty vehicle entry generated from the game inventory.", "editorPreview", true]]);
                    };
                } forEach ("true" configClasses (configFile >> "CfgVehicles"));
            };
        };

        private _sortedItems = _items apply { [toLowerANSI (_x getOrDefault ["name", ""]), _x] };
        _sortedItems sort true;
        _sortedItems apply { _x select 1 }
    }]
]
