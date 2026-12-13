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
            x = QUOTE(TABLET_SCREEN_X);
            y = QUOTE(TABLET_SCREEN_Y);
            w = QUOTE(TABLET_SCREEN_W);
            h = QUOTE(TABLET_SCREEN_H);
            colorBackground[] = {0, 0, 0, 0};
        };
    };
};
