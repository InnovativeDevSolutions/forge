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
            x = QUOTE(TABLET_SCREEN_X);
            y = QUOTE(TABLET_SCREEN_Y);
            w = QUOTE(TABLET_SCREEN_W);
            h = QUOTE(TABLET_SCREEN_H);
            colorBackground[] = {0, 0, 0, 0};
        };
    };
};
