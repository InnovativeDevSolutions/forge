# Forge Client Tablet

## Overview
The tablet is the device the CAD, the org portal, the chat, the mail and online
banking run on. It opens to a home screen with one tile per app, and a
light/dark theme switch in its status bar (see "Themes" in the common
README). In the bottom bezel, F1 goes back to the home screen and the power
key closes the tablet (F2 and F3 have no function yet).
Apps stay loaded while the tablet is open, so switching between them keeps
their state.

## Dependencies
- `forge_client_main`
- CBA_A3

## Opening it
```sqf
[] call forge_client_tablet_fnc_openUI;        // home screen
["cad"] call forge_client_tablet_fnc_openUI;   // straight into an app
["forge_client_tablet_open", ["org"]] call CBA_fnc_localEvent;
```
`forge_client_cad_fnc_openUI` and `forge_client_org_fnc_openUI` open the
tablet on their app. If the tablet is already open, these switch app.

## Adding an app
An app is a client addon that lists `forge_client_tablet` in
`requiredAddons` and does three things in its config.

1. Registers itself:
   ```cpp
   class CfgForgeTablet {
       class Apps {
           class myapp {
               title = "My App";              // home screen tile
               description = "What it is for";
               icon = "default";              // see ICONS in ui/src/home.js
               order = 30;                    // tile order
               controls[] = {1501};           // idcs it adds to RscTablet
               handler = QFUNC(tabletApp);
               // condition = "...";          // optional: list only when true
           };
       };
   };
   ```
2. Adds its controls to the tablet display, inside the screen box. The
   screen is a fixed 1280x800 px (16:10), centred, scaled down (keeping
   16:10) only when the window is too small to fit it with its frame. Use the
   `TABLET_SCREEN_X/Y/W/H` macros from `main/script_macros.hpp` so the app
   lines up with the tablet at every resolution:
   ```cpp
   class RscTablet {
       class controls {
           class MyAppBrowser: RscText {
               type = 106;
               idc = 1501;
               x = QUOTE(TABLET_SCREEN_X);
               y = QUOTE(TABLET_SCREEN_Y);
               w = QUOTE(TABLET_SCREEN_W);
               h = QUOTE(TABLET_SCREEN_H);
           };
       };
   };
   ```
   Pages inside should fit 1280x800 and still work down to about 930x580
   (a 1280x720 window).
   Use idcs that no other app uses. The tablet's own are 1007, 1100 and 1101;
   the CAD uses 1001–1006, the org app 1201, the chat 1301, the mail 1401 and
   the bank 1501.
3. Provides the handler, called as `[action, display]`:
   - `"load"`: first launch while the tablet is open. Load pages and add
     `JSDialog` handlers here.
   - `"show"`: the app is now in front. The tablet has just shown all of
     its `controls[]`; hide any the app does not need right now.
   - `"hide"`: another app or the home screen is in front. The tablet hides
     the controls after this.
   - `"unload"`: the tablet closed, or the app was unloaded while hidden.
     Reset anything tied to the old page; the next launch calls `"load"`
     again.

Every loaded app is its own browser, so the tablet unloads hidden apps to
free memory: one hidden for `idleUnloadSeconds` (120), or the least recently
used one when more than `maxLoadedApps` (3) are loaded. Both are in
`CfgForgeTablet`; 0 turns a rule off. When an app is unloaded, the tablet
removes its browsers' `JSDialog` handlers and loads an empty page in them,
so `"load"` can add them again. Add `keepLoaded = 1` to an app's class to
keep it loaded.

To show a number on the app's home screen tile (unread messages, for example),
call `forge_client_tablet_Tablet call ["setBadge", ["myapp", 3]]`; 0 removes it.

An app's close button should go home rather than close the dialog:
`forge_client_tablet_Tablet call ["showHome", []]`.

## Main components
- `fnc_initTablet.sqf`: the tablet controller (`forge_client_tablet_Tablet`):
  opening, app switching, and the state pushed to the home screen and keys.
- `fnc_handleUIEvents.sqf`: `tablet::*` events from the home screen and keys.
- `fnc_openUI.sqf`: opens the tablet.
- `ui/RscTablet.hpp`: the display: frame, home screen and bezel keys.
- `ui/src`: `frame.html` (the static device frame), and the home screen and
  bezel keys, built on the shared web UI runtime like the other apps:
  `registry/store.js` holds the state, `bridge.js` the events,
  `views/HomeView.js` and `views/KeysView.js` draw them, and `home.js` and
  `nav.js` start each page. The build makes `home.html` and `nav.html`.

## UI events
| Event | Data | Effect |
| --- | --- | --- |
| `tablet::ready` | | Page loaded; resend the state |
| `tablet::launch` | `{ app }` | Open an app |
| `tablet::home` | | Show the home screen |
| `tablet::close` | | Close the tablet |
| `tablet::theme` | `{ mode }` | Set the Screen theme: `phone`, `light` or `dark` |

The tablet sends `{ apps, activeApp, player, time, date, themeMode, theme }` to the home screen
and keys as the `tablet::state` bridge event, on every change and every 15
seconds for the clock.
