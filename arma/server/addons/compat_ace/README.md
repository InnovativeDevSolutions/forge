# Forge Server Compat - ACE

## Overview
Optional compatibility addon for [ACE3](https://ace3.acemod.org/). It loads
only when ACE is loaded (`skipWhenMissingDependencies = 1` with `ace_main` and
`ace_explosives` in `requiredAddons`); without ACE, Arma skips it quietly and
Forge uses vanilla behaviour.

## What it does
| Feature | Without ACE (base addons) | With this addon |
| --- | --- | --- |
| Defusing task IEDs | "Defuse IED" hold action (8 s, needs a ToolKit) | ACE explosives defuse (`ace_explosives_defuse`) |

Both paths count through `forge_server_task_fnc_handleIedDefused`.

Other ACE content needs no code here: the defuse generator skips IED classes
that are not loaded (the ACE `_Range` IEDs), and the starting loadout and
virtual arsenal unlocks add `ACE_EarPlugs` only when the class exists.

## Dependencies
- `forge_server_main`, `forge_server_task`
- CBA_A3
- ACE3 (`ace_main`, `ace_explosives`)
