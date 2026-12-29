# Forge Client Mission Setup

## Overview
Optional screen shown at the start of a mission. The setup operator picks the
opposing faction and the limits for generated missions before the mission
manager starts. It is off by default; turn it on with the server CBA setting
`forge_server_task_enableMissionSetup`.

The settings and how to add your own mission generator are in
[Custom Mission Generators](../../../../docs/CUSTOM_MISSION_GENERATORS.md).

## Dependencies
- `forge_client_main`
- `forge_client_common`
- `forge_server_task`, which decides who may open it and applies the settings

## Main Components
- `XEH_postInitClient.sqf` asks the server to open the screen once the
  player's data has loaded.
- `fnc_openUI.sqf` opens the dialog.
- `fnc_initRepository.sqf` builds what the screen shows, such as the opposing
  factions that have units to spawn.
- `fnc_handleUIEvents.sqf` handles the page's events.
- `ui/_site` holds the page. It is edited by hand, not built.

## Flow
1. The client sends `forge_server_task_requestOpenMissionSetup`.
2. The server checks the player against
   `forge_server_task_missionSetup_allowedUnitVariables` (default `ceo`) and
   answers with `forge_client_mission_setup_openMissionSetup`.
3. The page sends `missionSetup::ready` and gets `missionSetup::hydrate`.
4. Apply sends the choices to the server with
   `forge_server_task_requestApplyMissionSetupSettings`. Cancel and close send
   no choices, so the defaults are used.
