# Forge Client Garage

## Overview
The garage addon provides player vehicle storage UI, vehicle store/retrieve
actions, selected nearby vehicle service requests, and virtual garage state on
the client.

## Dependencies
- `forge_client_common`
- `forge_client_main`
- server garage events from `forge_server_garage`
- notifications for action feedback

## Main Components
- `fnc_initRepository.sqf` manages player garage view state.
- `fnc_initVGRepository.sqf` manages virtual garage view state.
- `fnc_initHelperService.sqf` resolves vehicle names, hit points, and payload
  details.
- `fnc_initContextService.sqf` gathers nearby/current vehicle context.
- `fnc_initPayloadService.sqf` builds browser hydrate payloads.
- `fnc_initActionService.sqf` asks the server to store, retrieve, refuel, repair
  or rearm a vehicle, and shows how it went.
- `fnc_initUIBridge.sqf` pushes hydrate/sync events to the browser.
- `fnc_openUI.sqf` opens `RscGarage`.
- `fnc_openVG.sqf` opens the Arma garage-style virtual garage view.
- `ui/src/components/AppShell.js` lays out the page from the parts in
  `ui/src/views/` (`Toolbar.js`, `VehicleList.js`, `DetailPanel.js`,
  `helpers.js`) and `ui/src/components/widgets.js`, all shared on
  `GarageApp.parts`. `ui/src/media.js` loads the vehicle pictures.

## Browser Events
- `garage::ready`
- `garage::refresh`
- `garage::vehicle::retrieve::request`
- `garage::vehicle::store::request`
- `garage::vehicle::refuel::request`
- `garage::vehicle::repair::request`
- `garage::close`

## Runtime Notes
The client shows the vehicles and sends requests. The server garage addon checks
them, creates and removes the vehicles, and reads their fuel and damage itself.
A vehicle that came out of a garage can only be stored by the player who brought
it out.

The virtual garage uses Arma's garage screen as a preview. When it closes, the
preview is removed and the server brings out the real vehicle with the same
look, in the spot for its category.

Refuel and repair buttons are available from the selected vehicle detail panel
for nearby world vehicles. Stored records must be retrieved before they can be
serviced because fuel and repair operate on live vehicle objects. Service
billing is handled by the server economy addon and charges organization funds.
