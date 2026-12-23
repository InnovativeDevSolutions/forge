# Forge Client CAD

## Overview
The CAD addon provides the client map and dispatch interface: contracts,
group assignment, accept/decline by the group leader, and group roster, role
and status. When the server runs `forge_server_dispatch`, the same UI also
shows dispatch orders, support requests, the activity feed and generated task
requests.

The CAD is the first app on the tablet (`forge_client_tablet`). Its controls
live in the tablet display and are shown when the app is opened.

## Dependencies
- `forge_client_main`
- `forge_client_tablet`
- server CAD events from `forge_server_cad`
- optional dispatch events from `forge_server_dispatch`

## Main Components
- `fnc_initRepository.sqf` caches hydrated CAD view state.
- `fnc_tabletApp.sqf` is the tablet app handler: it wires and loads the native
  map, top bar, bottom bar, side panel and dispatcher controls on first
  launch, and shows or hides them.
- `ui/TabletApp.hpp` registers the app and adds its controls to `RscTablet`.
- `fnc_initUIBridge.sqf` sends browser actions to server CAD and dispatch RPCs
  and pushes state back to the UI.
- `fnc_handleUIEvents.sqf` handles `cad::*` browser events.
- `fnc_openUI.sqf` opens the tablet on the CAD app. The close button in the
  top bar goes back to the tablet home screen.
- `ui/src/sidepanel/` is the side panel page. `index.js` holds its state and
  joins the parts, which share `this`: `selectors.js` (read-only questions
  about the state), `layout.js` (tabs, mode, status line), `actions.js`
  (player actions sent to the game), `requests.js` (support requests and
  alerts), `contracts.js`, `roster.js`, and `requestTypes.js` (the support
  request forms).
- `ui/src/dispatcher/` is the dispatch board, split the same way. It has four
  tabs (Overview, Contracts, Groups, Requests). Its lists are drawn as HTML;
  buttons carry `data-action` and `data-id`, handled by `runAction` in
  `index.js`. Pass text from the game through `text()` before putting it in
  HTML.

## Supported Actions
- hydrate CAD state
- assign contracts to groups (dispatcher)
- accept or decline the assigned contract (group leader)
- update group status and role (leader or dispatcher)
- focus groups, members, contracts and requests on the map

With `forge_server_dispatch`:
- create and close dispatch orders
- submit and close support requests
- request generated mission tasks

## Dispatch gating
The hydrate payload carries `dispatchEnabled`. When it is `false` the side
panel hides the Requests and Activity tabs, and the dispatch board hides the
Requests tab and the order, generated task and activity controls.

## Notes
CAD task visibility depends on server-side task catalog entries. Tasks created
through Forge task modules or `forge_server_task_fnc_startTask` are the normal
CAD-compatible task sources. A contract that was declined shows "Declined by
<group>" until it is reassigned.

See [MAP_README.md](./MAP_README.md) for details on the integrated native map
and browser layout.
