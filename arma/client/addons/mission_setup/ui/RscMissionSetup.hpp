class RscText;

class RscMissionSetup {
    idd = 94010;
    fadeIn = 0;
    fadeOut = 0;
    duration = 1e011;
    onLoad = "uiNamespace setVariable ['RscMissionSetup', _this select 0]";
    onUnLoad = "uiNamespace setVariable ['RscMissionSetup', nil]";

    class controlsBackground {
        // Solid black behind the setup window so the briefing map and the
        // mission-load screen don't show through. Closes with the dialog.
        class Backdrop: RscText {
            idc = -1;
            x = "safeZoneXAbs";
            y = "safeZoneY";
            w = "safeZoneWAbs";
            h = "safeZoneH";
            colorBackground[] = {0, 0, 0, 1};
        };
    };
    class controls {
        class Browser: RscText {
            type = 106;
            idc = 94011;
            x = "safeZoneXAbs + (safeZoneWAbs * 0.125)";
            y = "safeZoneY + (safeZoneH * 0.125)";
            w = "safeZoneWAbs * 0.75";
            h = "safeZoneH * 0.75";
            colorBackground[] = {0, 0, 0, 0};
        };
    };
};
