// The tablet device. The screen is the TABLET_SCREEN_* box (a centred
// 1280x800 px screen that scales down to fit small windows, see
// main/script_macros.hpp); the frame extends 50px past it on every side (10px outside room for the side buttons + 40px
// bezel, see --outer/--bezel in frame.css).
//
// Apps add their own controls to this class from their addon config, inside
// the screen box. The tablet hides them until the app is launched.
class RscTablet {
    idd = 1004;
    movingEnable = 0;
    enableSimulation = 1;
    fadein = 0;
    fadeout = 0;
    duration = 1e+011;
    onLoad = "uiNamespace setVariable ['forge_client_tablet_Display', _this select 0];";
    onUnLoad = "if !(isNil 'forge_client_tablet_Tablet') then { forge_client_tablet_Tablet call ['handleUnload', [_this select 0]]; }; uiNamespace setVariable ['forge_client_tablet_Display', nil];";

    class controlsBackground {
        class FrameBrowser: RscText {
            type = 106;
            idc = IDC_TABLET_FRAME;
            x = QUOTE(TABLET_SCREEN_X - (50 * pixelW));
            y = QUOTE(TABLET_SCREEN_Y - (50 * pixelH));
            w = QUOTE(TABLET_SCREEN_W + (100 * pixelW));
            h = QUOTE(TABLET_SCREEN_H + (100 * pixelH));
            colorBackground[] = {0, 0, 0, 0};
        };

        class SurfaceBackground: RscText {
            idc = -1;
            x = QUOTE(TABLET_SCREEN_X);
            y = QUOTE(TABLET_SCREEN_Y);
            w = QUOTE(TABLET_SCREEN_W);
            h = QUOTE(TABLET_SCREEN_H);
            colorBackground[] = {0.04, 0.06, 0.09, 0.96};
        };
    };

    class controls {
        // Home screen: the app launcher, fills the screen.
        class HomeBrowser: RscText {
            type = 106;
            idc = IDC_TABLET_HOME;
            x = QUOTE(TABLET_SCREEN_X);
            y = QUOTE(TABLET_SCREEN_Y);
            w = QUOTE(TABLET_SCREEN_W);
            h = QUOTE(TABLET_SCREEN_H);
            colorBackground[] = {0, 0, 0, 0};
        };

        // Hardware keys in the bottom bezel (F1 home, F2/F3 spare, power). It
        // sits on the bezel only, never over the screen.
        class NavBrowser: RscText {
            type = 106;
            idc = IDC_TABLET_NAV;
            x = QUOTE(TABLET_SCREEN_X + (TABLET_SCREEN_W / 2) - (170 * pixelW));
            y = QUOTE(TABLET_SCREEN_Y + TABLET_SCREEN_H);
            w = "340 * pixelW";
            h = "40 * pixelH";
            colorBackground[] = {0, 0, 0, 0};
        };
    };
};
