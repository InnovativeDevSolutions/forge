# Forge Server Garage

## Overview
The garage addon is the server-side bridge for player vehicle storage and
owner-scoped vehicle unlock storage.

Garage hot state is owned by the extension. SQF checks requests, creates and
removes the vehicles, sends client syncs, and marks editor-placed garage objects.

## Dependencies
- `forge_server_main`
- `forge_server_common`
- `forge_server_extension` at runtime for garage extension calls
- `forge_client_garage` for response RPCs

## Main Components
- `fnc_initGarage.sqf` initializes garage world objects.
- `fnc_initGarageStore.sqf` manages player garage hot state.
- `fnc_initVGStore.sqf` manages owner-scoped vehicle unlock state.
- `fnc_initVehicleService.sqf` brings vehicles out and puts them away.

## Supported Operations
- initialize player garage data
- save player and owner-scoped garage state
- store and retrieve player vehicles
- initialize and save owner-scoped vehicle storage

## Bringing Out and Storing
The player's game only names the vehicle and the garage object. The server checks
that:

- the player is within 15 m of a garage object
- the garage has a spot for the category, and it is free (6 m around it)
- a vehicle from the virtual garage is unlocked
- a vehicle to store is empty, near the garage or the player (30 m), and not
  another player's

It reads class, fuel, damage, paint and parts from the vehicle itself, and gives
them back when the vehicle comes out. Cargo and used ammo are not kept. Vehicles from a garage
carry `forge_garage_owner_uid`, the UID of the player who brought them out.
Vehicles without an owner can be stored by anybody.

Spots are map markers within 25 m of the garage object whose name contains
`garage` and the category, such as `garage_hq_cars`. A marker that contains the
garage object's own name goes before the others, then the nearest.

## Runtime Notes
`forge_server_main_fnc_saveHotState` saves both `GarageStore` and
`VGarageStore` on autosave, on disconnect, when a host opens the pause menu,
and at mission end (see "Hot State Flush" in the
[main README](../main/README.md)).

Garage listens for sync events through the event bus:
- `garage.vgarage.sync.requested` - updates client vehicles and unlock state when granted by store/task checkout
- `notification.requested` - storage and vehicle modification alerts

The store module emits these events when granting vehicles; garage applies the changes to player state.

## Starting Unlocks
Missions can include `CfgStartingEquipment.hpp` from `description.ext` to
configure initial virtual garage unlocks for new players.

```cpp
class CfgStartingEquipment {
    class Unlocks {
        class Garage {
            cars[] = {"B_Quadbike_01_F"};
            armor[] = {};
            helis[] = {};
            planes[] = {};
            naval[] = {};
            other[] = {};
        };
    };
};
```

The extension virtual garage default is intentionally empty. The server addon
seeds `CfgStartingEquipment` unlocks only when a player does not already have a
persistent owner-scoped garage record.
