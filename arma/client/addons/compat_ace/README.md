# Forge Client Compat - ACE

## Overview
Optional compatibility addon for [ACE3](https://ace3.acemod.org/). It loads
only when ACE is loaded (`skipWhenMissingDependencies = 1` with `ace_main`,
`ace_arsenal` and `ace_weaponselect` in `requiredAddons`); without ACE, Arma
skips it quietly and Forge uses vanilla behaviour.

## What it does
| Feature | Without ACE (base addons) | With this addon |
| --- | --- | --- |
| Virtual locker | Vanilla arsenal (`BIS_fnc_arsenal`, `BIS_fnc_addVirtual*Cargo`) | ACE arsenal, with save/load/export controls hidden |
| Holster on load | `action ["SwitchWeapon", ...]` | `ace_weaponselect_fnc_putWeaponAway` |
| Fuel billing | None (vanilla refuelling raises no events) | `ace_refuel_*` events billed through the server economy |

The base addons call `forge_client_locker_ArsenalProvider` and
`forge_client_actor_WeaponProvider`; this addon replaces both in its preInit.

## Dependencies
- `forge_client_main`, `forge_client_actor`, `forge_client_locker`
- CBA_A3
- ACE3 (`ace_main`, `ace_arsenal`, `ace_weaponselect`)
