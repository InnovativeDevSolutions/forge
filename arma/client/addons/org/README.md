# Forge Client Organization

## Overview
The organization addon provides the client organization portal UI and bridge for
organization hydrate, registration, membership, invitations, credit lines,
leave/disband actions, assets, fleet, and treasury display. Registration shows
the $50,000 personal funds requirement enforced by the server org addon.

The org portal is an app on the tablet (`forge_client_tablet`), next to the
CAD. Its close button returns to the tablet home screen.

## Dependencies
- `forge_client_common`
- `forge_client_main`
- `forge_client_tablet`
- server organization events from `forge_server_org`
- notifications for user feedback

## Main Components
- `fnc_initRepository.sqf` caches organization portal state.
- `fnc_initUIBridge.sqf` sends browser requests to server org RPCs and pushes
  hydrate/sync events back to the browser.
- `fnc_handleUIEvents.sqf` handles `org::*` browser events.
- `fnc_openUI.sqf` opens the tablet on the org app.
- `fnc_tabletApp.sqf` is the tablet app handler: it loads the org page on
  first launch and resets the bridge when the tablet closes.
- `ui/TabletApp.hpp` registers the app and adds its browser control to
  `RscTablet`.
- `ui/src/views/PortalView.js` shows the portal header, tab bar and active
  tab. Each tab is its own file in `ui/src/views/portal/` (`OverviewTab.js`,
  `MembersTab.js`, `FleetTab.js`, `TreasuryTab.js`, `SettingsTab.js`), with
  shared pieces in `helpers.js` and `Header.js`, all registered on
  `OrgPortal.portalParts`.

## Browser Events
- `org::login::request`
- `org::create::request`
- `org::disband::request`
- `org::leave::request`
- `org::credit::request`
- `org::invite::request`
- `org::invite::accept`
- `org::invite::decline`

## Runtime Notes
The client portal is a view/controller. Organization state, funds, reputation,
credit lines, assets, fleet, and membership are authoritative on the server.
