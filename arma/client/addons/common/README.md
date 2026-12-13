# Forge Client Common

## Overview
The common addon contains shared client-side UI bridge helpers and common
configuration used by browser-based feature addons.

## Dependencies
- `forge_client_main`

## Main Components
- `fnc_initWebUIBridge.sqf` provides shared bridge behavior for web browser UI
  controls.
- `WEB_UI_FRAMEWORK.md` documents the proposed shared browser runtime and event
  API for Forge web UIs.
- `fnc_handleUIPerf.sqf` (temporary) writes page render timing to the RPT.
- `ui/src` is the shared browser runtime (`forge-webui.js`):
  - `runtime.js`: signals, `h()`, `mount()` and `island()`.
  - `morph.js`: updates the page in place when a mounted view re-renders.
    Nodes that did not change are kept, so they keep focus, typed text and
    scroll. Give list rows a `key` prop so they are matched by key.
  - `perf.js` (temporary): times every render. See "Render timing".

## Islands
`ForgeWebUI.island(name, render)` returns one node that keeps itself up to
date, for a section of a larger view. The view can include it on every render
without rebuilding it, and the island re-renders only when the signals its own
`render` read change. The store page uses islands for its navbar, catalog and
cart, so adding to the cart does not rebuild the catalog.

## Render timing (temporary)
Every mounted section is timed. Each page sends a `ui::perf` summary every 10
seconds while it renders, plus a report for any render over 8 ms (at most once
a second per section). In Arma these appear in the client RPT as
`[FORGE:UI:Perf] <page> <summary|slow> {...}` with renders, average, max, the
time spent building (`renderMs`) and updating the page (`patchMs`), and the
slow count. CAD pages report the same way through `window.mapUI.perf`. In a
browser they go to the console. To remove it: delete `ui/src/perf.js` and its
line in `tools/build-webui.mjs`, `fnc_handleUIPerf.sqf` and its `PREP`, the
`handleUIPerf` line in each `JSDialog` handler, and `perf` in CAD `shared.js`.

## Notes
Keep feature-specific behavior in the owning addon. Common should hold reusable
browser bridge patterns, not copied application logic.
