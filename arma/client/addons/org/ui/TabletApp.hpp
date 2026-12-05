// Org as a tablet app: the app entry and the browser control it adds to the
// tablet display (forge_client_tablet). The page fills the tablet screen.
class CfgForgeTablet {
    class Apps {
        class org {
            title = "Organization";
            description = "Members, treasury and assets";
            icon = "org";
            order = 20;
            controls[] = {1201};
            handler = QFUNC(tabletApp);
        };
    };
};

class RscTablet {
    class controls {
        class OrgBrowser: RscText {
            type = 106;
            idc = 1201;
            x = "safeZoneX + (safeZoneW * 0.1)";
            y = "safeZoneY + (safeZoneH * 0.1)";
            w = "safeZoneW * 0.8";
            h = "safeZoneH * 0.8";
            colorBackground[] = {0, 0, 0, 0};
        };
    };
};
