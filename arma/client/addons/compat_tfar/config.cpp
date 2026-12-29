#include "script_component.hpp"

// Loads only with TFAR. skipWhenMissingDependencies makes Arma skip this
// addon quietly when TFAR is not loaded, so the rest of Forge works the same
// without it.
class CfgPatches {
    class ADDON {
        author = AUTHOR;
        authors[] = {"IDSolutions"};
        url = ECSTRING(main,url);
        name = COMPONENT_NAME;
        requiredVersion = REQUIRED_VERSION;
        requiredAddons[] = {
            "cba_main",
            "forge_client_main",
            "forge_client_actor",
            "tfar_core"
        };
        skipWhenMissingDependencies = 1;
        units[] = {};
        weapons[] = {};
        VERSION_CONFIG;
    };
};

#include "CfgEventHandlers.hpp"
