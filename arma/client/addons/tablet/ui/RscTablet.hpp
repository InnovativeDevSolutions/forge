// The tablet device. The screen is the centred 80% box; the frame extends
// 50px past it on every side (10px outside room for the side buttons + 40px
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
            x = "safeZoneX + (safeZoneW * 0.1) - (50 * pixelW)";
            y = "safeZoneY + (safeZoneH * 0.1) - (50 * pixelH)";
            w = "(safeZoneW * 0.8) + (100 * pixelW)";
            h = "(safeZoneH * 0.8) + (100 * pixelH)";
            colorBackground[] = {0, 0, 0, 0};
        };

        class SurfaceBackground: RscText {
            idc = -1;
            x = "safeZoneX + (safeZoneW * 0.1)";
            y = "safeZoneY + (safeZoneH * 0.1)";
            w = "safeZoneW * 0.8";
            h = "safeZoneH * 0.8";
            colorBackground[] = {0.04, 0.06, 0.09, 0.96};
        };
    };

    class controls {
        // Home screen: the app launcher, fills the screen.
        class HomeBrowser: RscText {
            type = 106;
            idc = IDC_TABLET_HOME;
            x = "safeZoneX + (safeZoneW * 0.1)";
            y = "safeZoneY + (safeZoneH * 0.1)";
            w = "safeZoneW * 0.8";
            h = "safeZoneH * 0.8";
            colorBackground[] = {0, 0, 0, 0};
        };

        // Hardware keys in the bottom bezel (F1 home, F2/F3 spare, power). It
        // sits on the bezel only, never over the screen.
        class NavBrowser: RscText {
            type = 106;
            idc = IDC_TABLET_NAV;
            x = "safeZoneX + (safeZoneW * 0.5) - (170 * pixelW)";
            y = "safeZoneY + (safeZoneH * 0.9)";
            w = "340 * pixelW";
            h = "40 * pixelH";
            colorBackground[] = {0, 0, 0, 0};
        };
    };
};
