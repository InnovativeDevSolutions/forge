// The bank as a tablet app: online banking (transfers, credit repayment,
// earnings) without the cash deposit and withdraw, which stay at banks and
// ATMs. The page fills the tablet screen.
class CfgForgeTablet {
    class Apps {
        class bank {
            title = "Bank";
            description = "Online banking";
            icon = "bank";
            order = 50;
            controls[] = {1501};
            handler = QFUNC(tabletApp);
        };
    };
};

class RscTablet {
    class controls {
        class BankBrowser: RscText {
            type = 106;
            idc = 1501;
            x = QUOTE(TABLET_SCREEN_X);
            y = QUOTE(TABLET_SCREEN_Y);
            w = QUOTE(TABLET_SCREEN_W);
            h = QUOTE(TABLET_SCREEN_H);
            colorBackground[] = {0, 0, 0, 0};
        };
    };
};
