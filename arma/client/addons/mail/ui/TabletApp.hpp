// Mail as a tablet app: the app entry and the browser control it adds to the
// tablet display (forge_client_tablet). The page fills the tablet screen.
class CfgForgeTablet {
    class Apps {
        class mail {
            title = "Mail";
            description = "Read and send mail";
            icon = "mail";
            order = 40;
            controls[] = {1401};
            handler = QFUNC(tabletApp);
        };
    };
};

class RscTablet {
    class controls {
        class MailBrowser: RscText {
            type = 106;
            idc = 1401;
            x = "safeZoneX + (safeZoneW * 0.1)";
            y = "safeZoneY + (safeZoneH * 0.1)";
            w = "safeZoneW * 0.8";
            h = "safeZoneH * 0.8";
            colorBackground[] = {0, 0, 0, 0};
        };
    };
};
