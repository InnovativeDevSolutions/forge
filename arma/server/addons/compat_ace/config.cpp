#include "script_component.hpp"

// Loads only with ACE3. skipWhenMissingDependencies makes Arma skip this
// addon quietly when ACE is not loaded, so the rest of Forge falls back to
// vanilla behaviour.
class CfgPatches {
    class ADDON {
        author = AUTHOR;
        authors[] = {"IDSolutions"};
        url = ECSTRING(main,url);
        name = COMPONENT_NAME;
        requiredVersion = REQUIRED_VERSION;
        requiredAddons[] = {
            "cba_main",
            "forge_server_main",
            "forge_server_task",
            "ace_main",
            "ace_explosives"
        };
        skipWhenMissingDependencies = 1;
        units[] = {};
        weapons[] = {};
        VERSION_CONFIG;
    };
};

#include "CfgEventHandlers.hpp"
