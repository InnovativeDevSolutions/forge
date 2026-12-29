# Forge Server Transport

## Overview
Paid travel between points placed in the mission, for a player and the
vehicles and players near them. Mission setup, prices and per-point options
are in the
[Transport Service Guide](../../../../docs/TRANSPORT_SERVICE_GUIDE.md).

## Dependencies
- `forge_server_main`
- `forge_server_common` for the event bus and logging
- `forge_server_bank` to charge the player
- `forge_server_economy` to charge the organization when the player can't pay

## Main Components
- `fnc_initTransportService.sqf` creates `TransportService`: finds the travel
  points, works out the fare, charges for it, and moves the player and cargo.
- `XEH_preInit.sqf` receives the client's request.

## Requesting transport
The client's interaction menu sends `forge_server_transport_requestTransport`
with `[_unit, _fromNode, _toNode, _options]`. Server code can use the event bus
instead:

```sqf
forge_server_common_EventBus call ["emit", ["transport.request", createHashMapFromArray [
    ["unit", _unit],
    ["from", transport_1],
    ["to", transport_2]
]]];
```

The fare is taken from the player's bank, then cash, then the organization's
credit line. Nobody is moved until it is paid.
