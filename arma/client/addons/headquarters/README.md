# Forge Client Headquarters

## Overview
Going into the office an organization bought: the elevator, the furniture of
the rooms it owns, its name on the wall, lamps, sounds, the blinds and the
washroom mirror. The server `headquarters` addon decides who may go in.

## Dependencies
- `forge_client_main`
- `forge_client_common`
- `forge_client_notifications`
- `forge_client_actor`, whose interaction menu shows the entries
- Optional: the Forge Headquarters mod with the interiors
  (`CfgForgeInteriors`). Without it the player gets a message at the entrance.

## Main Components
- `fnc_initElevator.sqf` creates `Elevator`: menu entries, going up and down,
  hiding the building on this computer, and map markers for the entrances.
- `fnc_initInterior.sqf` creates `Interior`: furniture, letters, doors and
  blinds. Everything is local and placed relative to the office.
- `fnc_initAmbience.sqf` creates `Ambience`: lamps, sounds, brightness of the
  picture, and the mirror. Runs only while the player is inside.

## Event Surface
| Event | Direction | Data |
| --- | --- | --- |
| `forge_server_headquarters_requestOffice` | to server | UID, and `enter`, `visit`, `invite`, `sendOut` with the guest's UID, or `left` |
| `forge_client_headquarters_enterOffice` | from server | office, entrance, building |
| `forge_client_headquarters_officeRefused` | from server | none |
| `forge_client_headquarters_leaveOffice` | from server | entrance, message |
| `forge_client_headquarters_invited` | from server | organization, seconds |

## Runtime Notes
- A player who is moved out of the office in another way, such as a respawn
  or an admin teleport, is noticed within a moment; the furniture is removed
  and the building shown again.
