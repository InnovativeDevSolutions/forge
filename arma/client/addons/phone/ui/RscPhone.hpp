class RscPhone {
    idd = 1000;
    movingEnable = 1;
    enableSimulation = 1;
    duration = 1e011;
    fadeIn = 0;
    fadeOut = 0;
    onLoad = "uiNamespace setVariable ['RscPhone', _this select 0]";

    class controlsBackground {};
    class controls {
        class Background: RscText {
            type = 106;
            idc = 1001;
            // The page is as big as the screen, with the 375 x 720 pixel phone
            // in its centre. Shift it so the phone's right edge is always 36
            // pixels from the screen edge, and its bottom at least 36 pixels.
            x = "safezoneX + (safezoneW * 0.5) - (224 * pixelW)";
            y = "safezoneY + ((safezoneH * 0.1) min ((safezoneH * 0.5) - (396 * pixelH)))";
            w = "safezoneW * 1";
            h = "safezoneH * 1";
            colorBackground[] = {0, 0, 0, 0};
        };
    };
};
