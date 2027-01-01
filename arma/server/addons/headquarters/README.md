# Forge Server Headquarters

## Overview
Offices that organizations buy, and the rooms they add to them. The
organization app shows them on its Headquarters tab. Off by default; see
`CfgForgeHeadquarters.hpp` for the settings and how a mission changes them.

The extension checks a purchase or sale, moves the money and records it in one
step.
This addon looks up prices and requirements, so none of them come from the
player.

## Dependencies
- `forge_server_main`
- `forge_server_common`
- `forge_server_extension`
- `forge_server_org`
- `forge_server_actor`, which saves the position of a player inside as the
  entrance
- Optional: the Forge Headquarters mod with the interiors
  (`CfgForgeInteriors`). Without it offices can't be entered.

## Main Components
- `CfgForgeHeadquarters.hpp`: locations, rooms, prices and requirements.
- `fnc_initHeadquartersService.sqf` creates `HeadquartersService`: settings,
  taken floors, buying, trading in, selling, and the payload for the app.
- `fnc_initOfficeService.sqf` creates `OfficeService`: finds the buildings,
  builds an office on the first visit, decides who may go in, and sends people
  out when they or the organization lose it.
- `fnc_revokeOffice.sqf` takes an organization's office back. For server
  owners.

## Runtime Notes
- The server creates only the empty rooms and the quartermaster. Each client
  adds the furniture from the office's public state, and hides the building
  for itself.
- Nothing can be bought until the taken floors are loaded, or when
  forge-webapi is too old to save an office.
- An organization keeps what it bought when a location, floor or room is
  removed from the settings.
