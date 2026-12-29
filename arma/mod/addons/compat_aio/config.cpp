#include "script_component.hpp"

// Loads only with AIO - Arma Inventory Overhaul: skipWhenMissingDependencies
// makes Arma skip this addon quietly without it.
class CfgPatches {
    class ADDON {
        author = AUTHOR;
        authors[] = {"IDSolutions"};
        url = "https://github.com/IDSolutions/MOD_REPO";
        name = COMPONENT_NAME;
        requiredVersion = REQUIRED_VERSION;
        requiredAddons[] = {
            "forge_mod_main",
            "aio_items"
        };
        skipWhenMissingDependencies = 1;
        units[] = {};
        weapons[] = {};
        VERSION_CONFIG;
    };
};

class Extended_PreInit_EventHandlers {
    class ADDON {
        init = "call compile preprocessFileLineNumbers '\forge\forge_mod\addons\compat_aio\XEH_preInit.sqf'";
    };
};
