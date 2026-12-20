#include "..\..\script_component.hpp"

/*
 * File: fnc_catalogCheckout.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Checkout: checking a cart against the catalog and pricing it on
 * the server, so the page cannot set its own prices.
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
 * call forge_server_store_fnc_catalogCheckout
 */

#pragma hemtt ignore_variables ["_self"]
createHashMapFromArray [
    ["standingMultiplier", compileFinal {
        // Price factor from the player's org standing with the faction
        // running the nearest store: its forge_faction variable, else
        // CfgForgeStandings storeFaction.
        params [["_player", objNull, [objNull]]];

        if (isNull _player || { isNil QEGVAR(org,StandingService) }) exitWith { 1 };

        private _store = GVAR(StorefrontStore) call ["getClosestStoreObject", [_player]];
        private _faction = if (isNull _store) then { "" } else { _store getVariable ["forge_faction", ""] };
        if (_faction isEqualTo "") then {
            _faction = EGVAR(org,StandingService) call ["text", ["storeFaction", "CIV"]];
        };

        EGVAR(org,StandingService) call ["priceMultiplier", [getPlayerUID _player, _faction]]
    }],
    ["applyStandingPrice", compileFinal {
        params [["_priceValue", 0, [0]], ["_multiplier", 1, [0]]];

        if (_multiplier isEqualTo 1 || { _priceValue <= 0 }) exitWith { _priceValue };
        1 max round (_priceValue * _multiplier)
    }],
    ["resolveCheckoutCategories", compileFinal {
        params [["_entry", createHashMap, [createHashMap]]];

        private _entryKind = toLowerANSI (_entry getOrDefault ["entryKind", "item"]);
        private _category = toLowerANSI (_entry getOrDefault ["category", ""]);

        if (_entryKind isEqualTo "vehicle") exitWith { ["cars", "armor", "helis", "planes", "naval", "other"] };
        if (_entryKind isEqualTo "unit" || { _category isEqualTo "units" }) exitWith { ["units"] };
        if (_category isEqualTo "weapon") exitWith { ["primary", "handgun", "secondary"] };
        if (_category isEqualTo "backpack") exitWith { ["backpacks"] };
        if (_category isEqualTo "attachment") exitWith { ["attachments"] };
        if (_category isEqualTo "magazine") exitWith { ["ammo"] };

        ["uniforms", "headgear", "vests", "facewear", "misc", "attachments", "backpacks"]
    }],
    ["resolveCheckoutCatalogEntry", compileFinal {
        params [["_entry", createHashMap, [createHashMap]]];

        private _className = toLowerANSI (_entry getOrDefault ["classname", ""]);
        if (_className isEqualTo "") exitWith { createHashMap };

        private _resolved = createHashMap;
        {
            private _catalogEntries = _self call ["buildCategoryItems", [_x]];
            private _match = _catalogEntries select { (toLowerANSI (_x getOrDefault ["className", ""])) isEqualTo _className };

            if (_match isNotEqualTo []) exitWith { _resolved = _match select 0; };
        } forEach (_self call ["resolveCheckoutCategories", [_entry]]);

        _resolved
    }],
    ["buildCheckoutRequest", compileFinal {
        params [["_items", [], [[]]], ["_vehicles", [], [[]]], ["_units", [], [[]]], ["_player", objNull, [objNull]]];

        private _result = createHashMapFromArray [
            ["success", false],
            ["total", 0],
            ["message", "Checkout total must be greater than zero."],
            ["items", []],
            ["vehicles", []],
            ["units", []]
        ];
        private _total = 0;
        private _message = "";
        private _multiplier = _self call ["standingMultiplier", [_player]];
        private _resolvedItems = [];
        private _resolvedVehicles = [];
        private _resolvedUnits = [];

        {
            if (_message isEqualTo "") then {
                private _className = _x getOrDefault ["classname", ""];
                private _quantity = floor ((_x getOrDefault ["quantity", 1]) max 0);

                if (_className isEqualTo "" || { _quantity <= 0 }) then {
                    _message = "Checkout contains an invalid item entry.";
                } else {
                    private _catalogEntry = _self call ["resolveCheckoutCatalogEntry", [createHashMapFromArray [["classname", _className], ["category", _x getOrDefault ["category", "item"]], ["entryKind", "item"]]]];

                    if (_catalogEntry isEqualTo createHashMap) then {
                        _message = format ["Unsupported store item: %1", _className];
                    } else {
                        private _priceValue = _self call ["applyStandingPrice", [_catalogEntry getOrDefault ["priceValue", 0], _multiplier]];
                        _total = _total + (_priceValue * _quantity);
                        _resolvedItems pushBack (createHashMapFromArray [
                            ["classname", _className],
                            ["category", _catalogEntry getOrDefault ["category", "item"]],
                            ["priceValue", _priceValue],
                            ["quantity", _quantity]
                        ]);
                    };
                };
            };
        } forEach _items;

        {
            if (_message isEqualTo "") then {
                private _className = _x getOrDefault ["classname", ""];
                if (_className isEqualTo "") then {
                    _message = "Checkout contains an invalid vehicle entry.";
                } else {
                    private _catalogEntry = _self call ["resolveCheckoutCatalogEntry", [createHashMapFromArray [["classname", _className], ["category", _x getOrDefault ["category", ""]], ["entryKind", "vehicle"]]]];

                    if (_catalogEntry isEqualTo createHashMap) then {
                        _message = format ["Unsupported store vehicle: %1", _className];
                    } else {
                        private _priceValue = _self call ["applyStandingPrice", [_catalogEntry getOrDefault ["priceValue", 0], _multiplier]];
                        _total = _total + _priceValue;
                        _resolvedVehicles pushBack (createHashMapFromArray [
                            ["classname", _className],
                            ["category", _catalogEntry getOrDefault ["category", _x getOrDefault ["category", "other"]]],
                            ["priceValue", _priceValue]
                        ]);
                    };
                };
            };
        } forEach _vehicles;

        {
            if (_message isEqualTo "") then {
                private _className = _x getOrDefault ["classname", ""];
                if (_className isEqualTo "") then {
                    _message = "Checkout contains an invalid unit entry.";
                } else {
                    private _catalogEntry = _self call ["resolveCheckoutCatalogEntry", [createHashMapFromArray [["classname", _className], ["category", "units"], ["entryKind", "unit"]]]];

                    if (_catalogEntry isEqualTo createHashMap) then {
                        _message = format ["Unsupported store unit: %1", _className];
                    } else {
                        if !(_self call ["doesItemMatchPlayerSide", [_catalogEntry, _player]]) then {
                            _message = format ["Store unit is not available for your side: %1", _className];
                        };
                    };

                    if (_message isEqualTo "") then {
                        private _priceValue = _self call ["applyStandingPrice", [_catalogEntry getOrDefault ["priceValue", 0], _multiplier]];
                        _total = _total + _priceValue;
                        _resolvedUnits pushBack (createHashMapFromArray [
                            ["classname", _className],
                            ["category", "units"],
                            ["priceValue", _priceValue]
                        ]);
                    };
                };
            };
        } forEach _units;

        if (_message isNotEqualTo "") exitWith {
            _result set ["message", _message];
            _result
        };

        if (_total <= 0) exitWith { _result };

        _result set ["success", true];
        _result set ["total", floor _total];
        _result set ["message", ""];
        _result set ["items", _resolvedItems];
        _result set ["vehicles", _resolvedVehicles];
        _result set ["units", _resolvedUnits];
        _result
    }],
    ["calculateCheckoutTotal", compileFinal {
        params [["_items", [], [[]]], ["_vehicles", [], [[]]], ["_units", [], [[]]]];

        private _checkout = _self call ["buildCheckoutRequest", [_items, _vehicles, _units]];
        createHashMapFromArray [
            ["success", _checkout getOrDefault ["success", false]],
            ["total", _checkout getOrDefault ["total", 0]],
            ["message", _checkout getOrDefault ["message", "Checkout total must be greater than zero."]]
        ]
    }]
]
