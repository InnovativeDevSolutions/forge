# CAD Map Layout

How the CAD app puts Arma's own map and four web pages on the tablet screen.
For the CAD's features see the [README](./README.md).

## Controls

`ui/TabletApp.hpp` registers the app in `CfgForgeTablet` and adds these
controls to `RscTablet`. The map is in `controlsBackground`, so the pages are
always drawn over it.

| IDC | Control | Page | Where |
| --- | --- | --- | --- |
| 1001 | `CadMap` | Arma's map (`RscMapControl`) | Between the two bars |
| 1002 | `CadTopBar` | `topbar.html` | Top. The bar is 56 px, the control 130 px, so its menus can open over the map |
| 1003 | `CadBottomBar` | `bottombar.html` | Bottom, 30 px |
| 1005 | `CadSidePanel` | `sidepanel.html` | Right side, 24% of the screen, 300 to 440 px wide |
| 1006 | `CadDispatcher` | `dispatcher.html` | Between the bars, full width (the dispatch board) |

Sizes use `pixelW` and `pixelH`, the same pixels as the pages, so the layout
does not change with Arma's Interface Size. The screen area comes from
`TABLET_SCREEN_*` in `main/script_macros.hpp`.

## Opening and closing

`fnc_openUI` opens the tablet on the CAD app. The tablet then calls
`fnc_tabletApp`:

| Action | What it does |
| --- | --- |
| `load` | First launch. Stores the controls in `uiNamespace`, adds the `JSDialog` handlers, loads the pages and centres the map on the player. |
| `show`, `hide` | Shows the controls the current mode uses, or hides them all. |
| `unload` | The tablet closed. Clears the stored controls. |

Which controls show depends on the mode: operations, dispatch board or
dispatch map. `applyVisibility` in `fnc_initUIBridge.sqf` decides.

## Messages

Pages send `{ event, data }` with `mapUI.sendEvent` (`ui/src/shared.js`), and
`fnc_handleUIEvents.sqf` handles them. The map's own events are:

| Event | What it does |
| --- | --- |
| `map::zoomIn`, `map::zoomOut` | Zoom the map |
| `map::search` | Search from the top bar |
| `map::close` | Back to the tablet's home screen |

Everything else is `cad::*`: contracts, groups, requests and dispatch. How
messages work in general is in the
[web UI framework guide](../common/WEB_UI_FRAMEWORK.md).

## Changing it

- **A page:** edit `ui/src`, then run `npm run build:webui` from the
  repository root. `ui/_site` is built.
- **Size or position:** edit `ui/TabletApp.hpp`. If a bar's height changes,
  change it in the map, side panel and dispatcher as well.
- **Debugging a page:** call
  `_ctrl ctrlWebBrowserAction ["OpenDevConsole"]` on its control. They are in
  `uiNamespace`, for example
  `uiNamespace getVariable "forge_client_cad_SidePanelCtrl"`.
