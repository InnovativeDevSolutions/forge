// CAD as a tablet app: the app entry and the controls it adds to the tablet
// display (forge_client_tablet). Positions are inside the tablet screen box.
//
// Sizes are in screen pixels (pixelW/pixelH), like the pages drawn inside
// them, so the layout is the same at every Interface Size: a 56px top bar
// (its control is 130px so dropdowns can open over the map), a 30px bottom
// bar, and a side panel 24% of the screen wide, kept between 300 and 440px.
// The screen box is TABLET_SCREEN_* (main/script_macros.hpp).

#define CAD_SIDE_W (((TABLET_SCREEN_W * 0.24) max (300 * pixelW)) min (440 * pixelW))
class CfgForgeTablet {
    class Apps {
        class cad {
            title = "Dispatch";
            description = "Contracts, groups and dispatch";
            icon = "dispatch";
            order = 10;
            controls[] = {1001, 1002, 1003, 1005, 1006};
            handler = QFUNC(tabletApp);
        };
    };
};

class RscTablet {
    class controlsBackground {
        class CadMap: RscMapControl {
            idc = 1001;
            x = QUOTE(TABLET_SCREEN_X);
            y = QUOTE(TABLET_SCREEN_Y + (56 * pixelH));  // Below the visible top bar
            w = QUOTE(TABLET_SCREEN_W);
            h = QUOTE(TABLET_SCREEN_H - (86 * pixelH));  // Minus the 56px top and 30px bottom bars
            
            // Map specific settings
            maxSatelliteAlpha = 0.85;
            alphaFadeStartScale = 0.35;
            alphaFadeEndScale = 0.4;
            colorBackground[] = {0.969, 0.957, 0.949, 1};
            colorSea[] = {0.467, 0.631, 0.851, 0.5};
            colorForest[] = {0.624, 0.78, 0.388, 0.5};
            colorRocks[] = {0, 0, 0, 0};
            colorCountlines[] = {0.572, 0.354, 0.318, 0.25};
            colorMainCountlines[] = {0.572, 0.354, 0.318, 0.5};
            colorCountlinesWater[] = {0.491, 0.577, 0.702, 0.3};
            colorMainCountlinesWater[] = {0.491, 0.577, 0.702, 0.6};
            colorForestBorder[] = {0, 0, 0, 0};
            colorRocksBorder[] = {0, 0, 0, 0};
            colorPowerLines[] = {0.1, 0.1, 0.1, 1};
            colorRailWay[] = {0.8, 0.2, 0, 1};
            colorNames[] = {0.1, 0.1, 0.1, 0.9};
            colorInactive[] = {1, 1, 1, 0.5};
            colorLevels[] = {0.286, 0.177, 0.094, 0.5};
            colorTracks[] = {0.84, 0.76, 0.65, 0.15};
            colorRoads[] = {0.7, 0.7, 0.7, 1};
            colorMainRoads[] = {0.9, 0.5, 0.3, 1};
            colorTracksFill[] = {0.84, 0.76, 0.65, 1};
            colorRoadsFill[] = {1, 1, 1, 1};
            colorMainRoadsFill[] = {1, 0.6, 0.4, 1};
            colorGrid[] = {0.1, 0.1, 0.1, 0.6};
            colorGridMap[] = {0.1, 0.1, 0.1, 0.6};
            colorText[] = {1, 1, 1, 1};
            font = "PuristaMedium";
            sizeEx = 0.04;
            showCountourInterval = 0;
            scaleMin = 0.001;
            scaleMax = 1;
            scaleDefault = 0.16;
        };
    };

    class controls {
        // Top bar browser
        class CadTopBar: RscText {
            type = 106;
            idc = 1002;
            x = QUOTE(TABLET_SCREEN_X);
            y = QUOTE(TABLET_SCREEN_Y);
            w = QUOTE(TABLET_SCREEN_W);
            h = "130 * pixelH";  // 56px bar plus room for dropdowns over the map
            colorBackground[] = {0, 0, 0, 0};
        };
        
        // Bottom bar browser
        class CadBottomBar: RscText {
            type = 106;
            idc = 1003;
            x = QUOTE(TABLET_SCREEN_X);
            y = QUOTE(TABLET_SCREEN_Y + TABLET_SCREEN_H - (30 * pixelH));
            w = QUOTE(TABLET_SCREEN_W);
            h = "30 * pixelH";
            colorBackground[] = {0, 0, 0, 0};
        };
        
        // Side panel browser (overlays from right side of 80% box)
        class CadSidePanel: RscText {
            type = 106;
            idc = 1005;
            x = QUOTE(TABLET_SCREEN_X + TABLET_SCREEN_W - CAD_SIDE_W);  // Right edge of the screen minus the panel width
            y = QUOTE(TABLET_SCREEN_Y + (56 * pixelH));  // Below the visible top bar
            w = QUOTE(CAD_SIDE_W);  // 24% of the screen, 300-440px
            h = QUOTE(TABLET_SCREEN_H - (86 * pixelH));  // Full height minus the bars
            colorBackground[] = {0, 0, 0, 0};
        };

        class CadDispatcher: RscText {
            type = 106;
            idc = 1006;
            x = QUOTE(TABLET_SCREEN_X);
            y = QUOTE(TABLET_SCREEN_Y + (56 * pixelH));
            w = QUOTE(TABLET_SCREEN_W);
            h = QUOTE(TABLET_SCREEN_H - (86 * pixelH));
            colorBackground[] = {0, 0, 0, 0};
        };
    };
};
