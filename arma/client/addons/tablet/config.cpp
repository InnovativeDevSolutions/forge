#include "script_component.hpp"

class CfgPatches {
    class ADDON {
        author = AUTHOR;
        authors[] = {"IDSolutions"};
        url = ECSTRING(main,url);
        name = COMPONENT_NAME;
        requiredVersion = REQUIRED_VERSION;
        requiredAddons[] = {
            "forge_client_main"
        };
        units[] = {};
        weapons[] = {};
        VERSION_CONFIG;
    };
};

// Apps register here from their own addon (which lists forge_client_tablet
// in requiredAddons) and add their controls to RscTablet. See README.md.
class CfgForgeTablet {
    // Every open app is its own browser, so hidden apps are unloaded to free
    // memory: after idleUnloadSeconds hidden, or the least recently used one
    // when more than maxLoadedApps are loaded. 0 turns either rule off. An
    // app can opt out with keepLoaded = 1 in its class.
    idleUnloadSeconds = 120;
    maxLoadedApps = 3;

    class Apps {};
};

#include "CfgEventHandlers.hpp"
#include "ui\RscCommon.hpp"
#include "ui\RscTablet.hpp"
