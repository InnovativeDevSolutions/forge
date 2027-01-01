# Forge Server Headquarters

## Overview
Offices that organizations buy, and the rooms they add to them. The
organization app shows them on its Headquarters tab. Off by default; see
`CfgForgeHeadquarters.hpp` for the settings and how a mission changes them.

The extension checks a purchase, takes the money and records it in one step.
This addon looks up prices and requirements, so none of them come from the
player.

## Dependencies
- `forge_server_main`
- `forge_server_common`
- `forge_server_extension`
- `forge_server_org`

## Main Components
- `CfgForgeHeadquarters.hpp`: locations, rooms, prices and requirements.
- `fnc_initHeadquartersService.sqf` creates `HeadquartersService`: settings,
  taken floors, buying, and the payload for the app.
- `fnc_revokeOffice.sqf` takes an organization's office back. For server
  owners.

## Runtime Notes
- Nothing can be bought until the taken floors are loaded, or when
  forge-webapi is too old to save an office.
- An organization keeps what it bought when a location, floor or room is
  removed from the settings.
