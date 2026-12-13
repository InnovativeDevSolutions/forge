#include "..\..\script_component.hpp"

/*
 * File: fnc_catalogItems.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Items: turning a config class into a catalog item, with its name,
 * description and price.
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
 * call forge_server_store_fnc_catalogItems
 */

#pragma hemtt ignore_variables ["_self"]
createHashMapFromArray [
    ["formatCurrency", compileFinal {
        params [["_amount", 0, [0]]];

        format ["$%1", [_amount max 0] call EFUNC(common,formatNumber)]
    }],
    ["isVisibleConfig", compileFinal {
        params [["_cfg", configNull, [configNull]]];

        isClass _cfg
            && { getNumber (_cfg >> "scope") >= 2 }
            && { (getText (_cfg >> "displayName")) isNotEqualTo "" }
    }],
    ["buildDescription", compileFinal {
        params [["_cfg", configNull, [configNull]], ["_fallback", "", [""]]];

        private _description = getText (_cfg >> "descriptionShort");
        if (_description isEqualTo "") then { _description = _fallback; };

        _description
    }],
    ["normalizeCategoryKey", compileFinal {
        params [["_category", "", [""]]];

        private _categoryKey = toLowerANSI _category;
        if (_categoryKey isEqualTo "items") exitWith { "misc" };

        _categoryKey
    }],
    ["calculateCatalogPriceValue", compileFinal {
        params [
            ["_cfg", configNull, [configNull]],
            ["_isVehicle", false, [false]]
        ];

        if (isNull _cfg) exitWith { 50 };

        private _mass = 0;
        private _priceValue = 0;

        if (_isVehicle) then {
            _priceValue = getNumber (_cfg >> "cost");
        } else {
            private _weaponType = getNumber (_cfg >> "type");
            if (_weaponType in [1, 2, 4]) then { _mass = getNumber (_cfg >> "WeaponSlotsInfo" >> "mass"); };
            if (_mass <= 0) then { _mass = getNumber (_cfg >> "ItemInfo" >> "mass"); };
            if (_mass <= 0) then { _mass = getNumber (_cfg >> "mass"); };

            _priceValue = ceil ((_mass max 0) * 7.5);
        };

        _priceValue max 50
    }],
    ["buildCatalogItem", compileFinal {
        params [
            ["_cfg", configNull, [configNull]],
            ["_typeLabel", "", [""]],
            ["_fallbackDescription", "", [""]],
            ["_imageField", "picture", [""]],
            ["_isVehicle", false, [false]]
        ];

        if (isNull _cfg) exitWith { createHashMap };

        private _className = configName _cfg;
        private _displayName = getText (_cfg >> "displayName");
        private _sourceAddons = configSourceAddonList _cfg;
        private _sourceMod = configSourceMod _cfg;
        private _sourceDLC = getText (_cfg >> "DLC");
        private _sourceAuthor = getText (_cfg >> "author");
        private _picture = getText (_cfg >> _imageField);
        if (_picture isEqualTo "" && { _imageField isNotEqualTo "picture" }) then {
            _picture = getText (_cfg >> "picture");
        };

        private _priceValue = _self call ["calculateCatalogPriceValue", [_cfg, _isVehicle]];
        private _item = createHashMapFromArray [
            ["className", _className],
            ["code", _className],
            ["name", _displayName],
            ["description", _self call ["buildDescription", [_cfg, _fallbackDescription]]],
            ["price", _self call ["formatCurrency", [_priceValue]]],
            ["priceValue", _priceValue],
            ["image", _picture],
            ["type", _typeLabel],
            ["sourceAddons", _sourceAddons],
            ["sourceMod", _sourceMod],
            ["sourceDLC", _sourceDLC],
            ["sourceAuthor", _sourceAuthor]
        ];

        if (isNumber (_cfg >> "side")) then {
            private _sideValue = getNumber (_cfg >> "side");
            _item set ["sideValue", _sideValue];
            _item set ["side", _self call ["resolveSideKey", [_sideValue]]];
            _item set ["sideLabel", _self call ["resolveSideLabel", [_sideValue]]];
        };

        if (isText (_cfg >> "faction")) then {
            private _faction = getText (_cfg >> "faction");
            if (_faction isNotEqualTo "") then {
                private _factionName = getText (configFile >> "CfgFactionClasses" >> _faction >> "displayName");
                if (_factionName isEqualTo "") then { _factionName = _faction; };
                _item set ["faction", _faction];
                _item set ["factionName", _factionName];
            };
        };

        _item
    }]
]
