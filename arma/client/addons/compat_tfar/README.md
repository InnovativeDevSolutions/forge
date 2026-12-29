# Forge Client Compat - TFAR

## Overview
Optional compatibility addon for
[Task Force Arrowhead Radio](https://github.com/michail-nikolaev/task-force-arma-3-radio).
It loads only when TFAR is loaded (`skipWhenMissingDependencies = 1` with
`tfar_core` in `requiredAddons`).

## Why it is needed
TFAR gives every player a microDAGR just after they spawn. It goes in the
watch slot, so it replaced the watch Forge had restored from the player's saved
loadout, and gave out a free item on every join.

## What it does
While `forge_client_actor_enableGear` is on, it keeps
`TFAR_giveMicroDagrToSoldier` off, whatever TFAR's own setting says. A
microDAGR a player bought and wears is saved and restored like any other watch.
With `forge_client_actor_enableGear` off, TFAR's setting works as usual.

## Dependencies
- `forge_client_main`, `forge_client_actor`
- CBA_A3
- TFAR (`tfar_core`)
