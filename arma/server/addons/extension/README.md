# Forge Server Extension

## Overview
The extension addon is the SQF bridge to the `forge_server` arma-rs extension.
It normalizes `callExtension` responses, routes large payloads through the
transport layer, and exposes helper functions used by extension-backed server
addons.

## Dependencies
- `forge_server_main`

## Main Components
- `fnc_extCall.sqf` is the primary extension call wrapper.
- `fnc_transport.sqf` stages large requests and assembles chunked responses.
- `fnc_setHandler.sqf` registers local SQF handlers for extension callback
  integration.

## Transport Behavior
Most commands use direct `callExtension`. Commands that can return large
payloads, or requests whose encoded arguments exceed the chunk threshold, are
routed through `transport:invoke` or staged transport requests.

The wrapper falls back to direct calls if the transport route is unsupported and
the request was not chunked.

## Async Calls
`[_function, _arguments, true] call EFUNC(extension,extCall)` runs the command
on the extension's runtime (`transport:invoke_async`) and waits for the result
without holding the game thread. Use it for commands that talk to forge-webapi
(phone, cold org/actor/bank reads): a direct call freezes the whole server for
the length of the HTTP request.

- It only takes effect in a script that can suspend (`spawn`); in an event
  handler or other unscheduled code the call is made directly as before.
- The result comes back through `fnc_onAsync.sqf`, called by
  `forge_server_main`'s `ExtensionCallback` handler. Large results use the
  same chunked transport as `transport:invoke`.
- A call with no answer after 30 seconds returns `Error: <function> timed
  out`; a late answer is dropped.
- An extension build without the async commands is called directly instead.
- Calls run in parallel, so two async calls for the same player can finish
  in either order.

Commands that always make an HTTP request run async without the flag
whenever the script can suspend: `actor:exists`, `actor:create`,
`bank:exists`, `bank:create`, `org:exists`, `org:create`, `org:delete`,
`org:hot:register`, `org:hot:disband`, `owned:garage:exists`,
`owned:garage:hot:init`, `owned:locker:exists` and `owned:locker:hot:init`
(`_apiCommands` in `fnc_extCall.sqf`). Hot-state calls stay direct: they are
answered from memory once `preload` has loaded the player, and saves go
through the background persistence queue.

Where these run scheduled:

- A store `init` waiting on `preload` runs in a spawned script
  (`fnc_onPreload.sqf`), so a new player's `exists`/`create` calls don't stall
  the server.
- The org create and disband handlers run spawned, one at a time per player.
- The phone's handlers run spawned (see the phone README).

Money handlers (checkout, payroll, transfers, credit lines) stay unscheduled
on purpose: they only touch hot state, and running them spawned would let two
of them interleave between reading and writing a balance. Code that waits on
an async call must not restore balances it read before the wait; the org
registration fee, for example, is refunded by adding the amount back.

## Notes
Domain addons should call `EFUNC(extension,extCall)` instead of calling the
extension directly. This keeps response handling, chunking, and error logging
consistent.
