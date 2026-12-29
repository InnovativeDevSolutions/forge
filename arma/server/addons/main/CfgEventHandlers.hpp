class Extended_PreStart_EventHandlers {
    class ADDON {
        init = QUOTE(call COMPILE_SCRIPT(XEH_preStart));
    };
};

class Extended_PreInit_EventHandlers {
    class ADDON {
        init = QUOTE(call COMPILE_SCRIPT(XEH_preInit));
    };
};

class Extended_PostInit_EventHandlers {
    class ADDON {
        init = QUOTE(call COMPILE_SCRIPT(XEH_postInit));
    };
};

// The host's pause menu: see onPauseMenu in XEH_preInit.sqf.
class Extended_DisplayLoad_EventHandlers {
    class RscDisplayInterrupt {
        ADDON = QUOTE(_this call (missionNamespace getVariable [ARR_2(QQGVAR(onPauseMenu),{})]));
    };
    class RscDisplayMPInterrupt {
        ADDON = QUOTE(_this call (missionNamespace getVariable [ARR_2(QQGVAR(onPauseMenu),{})]));
    };
};
