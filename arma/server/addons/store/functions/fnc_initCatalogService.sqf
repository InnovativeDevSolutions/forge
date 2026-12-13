#include "..\script_component.hpp"

/*
 * File: fnc_initCatalogService.sqf
 * Author: IDSolutions
 * Date: 2026-03-14
 * Public: No
 *
 * Description:
 * Creates the store catalog service (forge_server_store_StoreCatalogService):
 * the server's own list of what is for sale and at what price.
 *
 * The service is split by topic into modules in functions\catalog, each a
 * hashmap of methods, joined here with forge_server_common_fnc_defineStore:
 *
 *   catalogMissionFilters - the mission's CfgStore rules and mod filters
 *   catalogSides          - showing players their own side's gear
 *   catalogItems          - building one item, with its price
 *   catalogScanners       - reading items from the game config
 *   catalogCategories     - building, caching and sending categories
 *   catalogCheckout       - checking and pricing a cart
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Store catalog service [HASHMAP OBJECT]
 *
 * Example:
 * call forge_server_store_fnc_initCatalogService
 */

#pragma hemtt ignore_variables ["_self"]
GVAR(StoreCatalogServiceBaseClass) = ["StoreCatalogServiceBaseClass", createHashMap, [
    createHashMapFromArray [
        // Built categories are cached here, by category key.
        ["#create", compileFinal {
            _self set ["catalogCache", createHashMap];
            ["INFO", "Store catalog service initialized!"] call EFUNC(common,log);
        }]
    ],
    call FUNC(catalogMissionFilters),
    call FUNC(catalogSides),
    call FUNC(catalogItems),
    call FUNC(catalogScanners),
    call FUNC(catalogCategories),
    call FUNC(catalogCheckout)
]] call EFUNC(common,defineStore);

GVAR(StoreCatalogService) = createHashMapObject [GVAR(StoreCatalogServiceBaseClass)];
GVAR(StoreCatalogService)
