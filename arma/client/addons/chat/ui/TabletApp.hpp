// Chat as a tablet app: the app entry and the browser control it adds to the
// tablet display (forge_client_tablet). The page fills the tablet screen.
class CfgForgeTablet {
    class Apps {
        class chat {
            title = "Chat";
            description = "Talk to everyone on the server";
            icon = "chat";
            order = 30;
            controls[] = {1301};
            handler = QFUNC(tabletApp);
        };
    };
};

class RscTablet {
    class controls {
        class ChatBrowser: RscText {
            type = 106;
            idc = 1301;
            x = "safeZoneX + (safeZoneW * 0.1)";
            y = "safeZoneY + (safeZoneH * 0.1)";
            w = "safeZoneW * 0.8";
            h = "safeZoneH * 0.8";
            colorBackground[] = {0, 0, 0, 0};
        };
    };
};
