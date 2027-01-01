# Forge Server Organization

## Overview
The organization addon is the server-side bridge for player organizations,
membership, treasury funds, reputation, credit lines, shared assets, fleet
entries, and invitations.

Organization hot state is owned by the extension. SQF coordinates Arma-facing
events, UI payloads, membership syncs, and integration with actor, bank, store,
and task flows.

Organization registration charges a $50,000 personal funds fee before the
player is assigned to the new organization.

## Dependencies
- `forge_server_main`
- `forge_server_common`
- `forge_server_extension` at runtime for organization extension calls
- `forge_server_actor` at runtime for organization membership lookups
- `forge_client_org` and `forge_client_notifications` for response RPCs

## Main Components
- `fnc_initOrgModel.sqf` creates `OrgModel`: an organization's defaults,
  filling in missing fields, and validation.
- `fnc_initOrgStore.sqf` creates `OrgStore` from the modules in
  `functions\store`, one per topic:
  - `fnc_orgStoreState.sqf`: reading, syncing and saving organizations
  - `fnc_orgStoreLifecycle.sqf`: loading a player's organization, registering,
    disbanding, deleting, and the registration fee
  - `fnc_orgStoreMembers.sqf`: membership and invites
  - `fnc_orgStoreTreasury.sqf`: funds, payroll, payments and checkouts
  - `fnc_orgStoreCredit.sqf`: credit lines and repayments
  - `fnc_orgStoreAssets.sqf`: equipment and fleet vehicles
- `fnc_initPayloadBuilder.sqf` builds portal, organization, member, asset, and
  fleet payloads. Members who can't manage the organization get a read-only
  view without UIDs or other credit lines.

## Supported Operations
- initialize and hydrate organization portal data
- register, leave, and disband organizations
- invite, accept, and decline members
- assign and repay credit lines
- update funds and reputation
- grant assets and fleet vehicles
- save organization hot state

## Runtime Notes
The addon ensures the `default` organization exists during store creation.
Task rewards and store checkout both rely on `OrgStore` for authoritative
organization-owned state.

Organization syncs and notifications route through the event bus:
- `org.sync.requested` - tells members to load the portal again; the patch
  itself is not sent to them
- `notification.requested` - alerts about funds, reputation, and membership changes

These events are emitted and listened to by the notifications addon.

## Faction Standing
`StandingService` (`fnc_initStandingService.sqf`) keeps each organization's
standing with `WEST`, `EAST`, `GUER`, `CIV` and any custom faction (see
`docs/CUSTOM_FACTIONS.md`) on the org record as
`standings`, from -100 to 100. Settings live in `CfgForgeStandings.hpp`; a
mission can override any of them with its own `CfgForgeStandings` class.

What changes it:
- contract outcomes: success raises standing with the contract's issuer and
  lowers it with its target and the issuer's rivals; failure lowers it with the issuer
- kills by a player: -1 with the victim's faction, -10 for civilians
- destroying a building: -3 with civilians (objects covering less than
  `minBuildingArea` don't count, and neither do a contract's own targets)
- drift: every 30 minutes each standing moves 2 points back toward 0

What it does:
- contracts from an issuer the org's standing is below `minContractStanding`
  are locked in the CAD (checked on assign, accept and claim), except types
  with `ignoresStanding = 1` (Delivery and Destroy), which stay open so the
  org can earn its standing back
- store prices (the nearest store's `forge_faction` variable, else
  `storeFaction`) and fuel, repair, rearm and medical prices (`serviceFaction`)
  change by `pricePerPoint` per point: 15% either way at the extremes.
  `forge_server_org_fnc_standingPrice` applies it
- contract funds change by `payPerPoint` per point of standing with the
  issuer: 25% more at +100. The standing from before the contract's own
  success bonus is used
- each civilian killed while working on a contract takes
  `fineCivilianShare` (10%) off its funds and each building
  `fineBuildingShare` (3%), up to `maxFineShare` (50%). Damage counts against
  the contract assigned to the player's group, or one of their org's that
  they took part in; the nearest if there are several
- high civilian standing sometimes tips the assigned group off about hostiles
  near an active contract; very low civilian standing can send armed locals
  after them

Kill and drift changes stay in hot state until the next autosave; contract
outcomes save at once. The Overview tab of the org app shows the standings.
