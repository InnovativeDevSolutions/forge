# Custom Factions

Organizations have a standing with BLUFOR, OPFOR, Independent and Civilians.
A mission or mod can add its own factions next to those four, so a contract
can come from the harbor authority and hurting a smuggling ring only costs
standing with that ring.

Without any custom factions, standing works with the four sides as before.

## Adding factions in a mission

Put a `CfgForgeFactions` class in `description.ext`, or in a file it includes:

```cpp
class CfgForgeFactions {
    class HarborAuthority {
        title = "Harbor Authority";
        side = "CIV";
        members[] = {"CIV_F"};
        rivals[] = {"Smugglers"};
        contracts[] = {"Delivery", "Defuse"};
    };
    class Smugglers {
        title = "Smugglers";
        side = "GUER";
        members[] = {"IND_C_F"};
        rivals[] = {"HarborAuthority"};
    };
};
```

| Setting | Needed | Meaning |
| --- | --- | --- |
| `title` | no | Name players see. The class name when left out |
| `side` | yes | `WEST`, `EAST`, `GUER` or `CIV`: the side its units fight on |
| `members[]` | no | `CfgFactionClasses` names whose units belong to it |
| `rivals[]` | no | Factions that lose standing when it is helped |
| `contracts[]` | no | Contract types it offers: `Attack`, `Defend`, `Hostage`, `HVTKill`, `HVTCapture`, `Defuse`, `Delivery`, `Destroy` |

A faction whose `side` is missing or wrong is ignored, with an error in the
server log. So is a rival that does not exist, with a warning.

A class named `WEST`, `EAST`, `GUER` or `CIV` changes that side's own entry,
for example `class WEST { title = "NATO"; };`.

## Adding factions in a mod

Use the same class in the mod's `config.cpp`, with `forge_server_org` in
`requiredAddons[]`. The server needs the mod loaded. A mission's class wins
over a mod's class of the same name; all others are used together.

## What it changes

- **Contracts.** A generated contract comes from a random faction that lists
  its type in `contracts[]`, never the one the enemy belongs to. When no
  faction lists the type, the issuer is picked as before. An `issuer` on the
  type in the mission's own `CfgMissions` always wins, so remove it there to
  let custom factions offer that type.
- **Kills.** A unit counts against the first custom faction on its side that
  has the unit's faction in `members[]`, else against its side. Set
  `forge_faction` on a unit or group to choose one yourself:

  ```sqf
  (group this) setVariable ["forge_faction", "Smugglers", true];
  ```

- **Rivals.** Finishing a contract costs standing with each of the issuer's
  rivals (`contractSuccessRival`, -3). It works one way; list each in the
  other's `rivals[]` for both.
- **Prices.** Set `storeFaction` or `serviceFaction` in `CfgForgeStandings` to
  a custom faction, or `forge_faction` on one store object.
- **Civilians.** Destroyed buildings, tips and ambushes use `civilianFaction`
  in `CfgForgeStandings`, `CIV` by default.
- **Org app.** Custom factions are always listed. Sides that are neutral and
  not used for prices or civilians are hidden.

## Contracts placed in Eden or started by a script

Task modules have a **Custom Issuer** box; type the class name there. It wins
over the **Issuer** list. Scripts pass the class name as `issuer` (and
optionally `target`) in the task parameters of `forge_server_task_fnc_startTask`.

## Limits

- Standings are saved under the class name. Renaming a class starts it again
  from 0; changing its `title` is safe.
- Standings with factions a mission does not define are kept, unchanged, for
  the missions that do.
- Arma only knows four sides. Two factions on the same side do not fight each
  other, and standing does not change who shoots at players.
- `CfgForgeFactions` is read once, when the mission starts.

## Scripting

```sqf
// Any side, name or class name -> faction id ("" when unknown)
["HarborAuthority"] call forge_server_org_fnc_resolveFaction;

// Which faction a unit class belongs to on a side
["IND_C_F", independent] call forge_server_org_fnc_factionForClass;

// [ids in order, id -> faction, name -> id]
call forge_server_org_fnc_getFactions;
```
