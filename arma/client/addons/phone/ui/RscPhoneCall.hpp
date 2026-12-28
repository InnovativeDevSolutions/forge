class RscStructuredText;

// Shown during a call while the phone is put away. See fnc_updateCallPopup.
class RscTitles {
    class RscPhoneCall {
        idd = -1;
        fadeIn = 0;
        fadeOut = 0;
        duration = 1e011;
        onLoad = "uiNamespace setVariable ['RscPhoneCall', _this select 0]";
        onUnload = "uiNamespace setVariable ['RscPhoneCall', displayNull]";

        class controls {
            class Text: RscStructuredText {
                idc = 1101;
                x = "safeZoneX + safeZoneW * 0.4";
                y = "safeZoneY + safeZoneH * 0.03";
                w = "safeZoneW * 0.2";
                h = "safeZoneH * 0.1";
                size = "safeZoneH * 0.022";
                colorBackground[] = {0.09, 0.09, 0.11, 0.9};
                text = "";
            };
        };
    };
};
