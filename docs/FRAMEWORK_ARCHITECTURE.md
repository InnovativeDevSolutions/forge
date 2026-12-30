# Framework Architecture

Forge is organized around domain modules. A domain usually has SQF addon
entry points, Rust models, repository traits, service logic, extension command
handlers, and optional browser UI.

## Runtime Flow

![Runtime flow from the client addon to SurrealDB](images/architecture-flow.svg)

```text
Arma client UI or SQF action
  -> shared config classes from @forge_mod
  -> client addon bridge
  -> server addon function
  -> forge_server callExtension command
  -> extension command group
  -> forge-services domain service
  -> forge-repositories trait
  -> API repository implementation (arma/server/extension/src/storage)
  -> forge-webapi HTTP API
  -> SurrealDB (owned by forge-webapi)
```

For small payloads, server SQF calls `forge_server` directly through the
extension bridge. For large payloads, `arma/server/addons/extension` stages
request and response chunks through the extension transport module.

## Main Layers

### Shared Mod

The shared mod lives under `arma/mod` and builds to `@forge_mod`. It contains
mission-facing config classes that must exist on both clients and servers, such
as Forge task Eden modules and shared vehicle definitions. Missions should
depend on these `forge_mod_*` addons when placing Forge modules.

`@forge_mod` does not own server runtime behavior. Task module config can point
at server-owned functions, but those functions still live in `@forge_server`
and execute only on the server.

### Client Addons

Client addons live under `arma/client/addons`. They own local player UX,
keybinds, browser UI dialogs, and UI-to-SQF event handling. When a client needs
durable or authoritative state, it routes work to the matching server addon
instead of touching persistence directly.

### Server Addons

Server addons live under `arma/server/addons`. They own server-side SQF
initialization, game-object integration, validation near the Arma runtime, and
calls into the Rust extension. The `extension` addon is the shared bridge for
`callExtension` and transport handling.

They start only on the server (`isServer`: dedicated, hosted or single player).
A player who joins with `@forge_server` loaded gets its settings but runs none of
its code, and neither does the main menu's background scene. Start a new server
addon's `XEH_preInit.sqf` and `XEH_postInit.sqf` with `SERVER_ONLY;` from the
main addon's `script_macros.hpp`.

Server addons may require `forge_mod_*` addons for shared class definitions.
They should keep authoritative logic in `@forge_server` so clients only need
shared config and client UX packages.

### Rust Extension

The server extension lives under `arma/server/extension`. It registers the
`forge_server` command groups, loads configuration, builds the forge-webapi HTTP
client, and maps SQF command inputs into service calls.

The extension should stay thin:

- Parse and validate command arguments that arrive from SQF.
- Resolve Arma-specific context such as player UID when required.
- Call the matching service.
- Serialize the service result back to JSON or a simple string.

### Shared Rust Crates

The `lib` workspace contains reusable Rust crates:

- `forge-models`: shared domain structs and serialization rules.
- `forge-repositories`: storage-agnostic repository traits and in-memory
  implementations used by tests and hot-state services.
- `forge-services`: domain behavior, validation, and mutation workflows.
- `forge-shared`: cross-crate helpers.

### Persistence

Durable storage is forge-webapi, a standalone Rust HTTP API (axum) backed by
SurrealDB. The extension never talks to SurrealDB itself: the concrete
repository implementations under `arma/server/extension/src/storage` call the
API through the client in `arma/server/extension/src/api.rs`, and the API owns
the database schema. Writes from hot state are queued in the background; use
`persistence:pending` and `persistence:flush` to wait for them.

Task and CAD state is deliberately kept in memory per mission and is not
written to the API.

Repository traits stay in `lib/repositories` so service logic remains testable
without a database.

## Hot State

Several domains have `hot` command groups. Hot state keeps a runtime copy of
frequently accessed data in memory, then saves it back to durable storage when
requested. This is useful for player state that changes often during a session.

Typical hot-state flow:

```text
actor:hot:init
actor:hot:get
actor:hot:override
actor:hot:save
actor:hot:remove
```

Use hot state for session workflows. Use normal domain commands for direct
durable CRUD operations.

## Transport Layer

The transport layer exists because Arma extension calls have practical payload
size limits. It provides chunked request and response handling while still
routing to the same domain command groups.

Common direct command:

```sqf
"forge_server" callExtension ["status", []];
```

Common transport path:

```text
server addon fnc_extCall
  -> transport:request:append
  -> transport:invoke_stored
  -> transport:response:get
```

## Configuration

The server extension reads `config.toml` from the server working directory,
`@forge_server/config.toml`, or beside the extension DLL. When Forge Host is
used during development, the repo-root `config.toml` can be shared across Forge
Host, ICOM, and the extension. The extension reads the `[api]` section and
ignores every other section (including an old `[surreal]` section). The
persistence section is:

```toml
[api]
base_url = "http://127.0.0.1:8080"
timeout_ms = 10000
```

`config.toml` is a launch prerequisite for server owners and developers. Use
`arma/server/extension/config.example.toml` for an extension-only config, or
`bin/host/config.example.toml` for the shared host-managed config. forge-webapi
must already be running at `base_url` before starting a Forge-enabled
dedicated server or local multiplayer test. Clients and mission designers do not
run this configuration unless they are hosting locally, but the server they
connect to must have it in place.

Arma's own dedicated server files remain separate from Forge's TOML config.
Launch `server.cfg` with `-config` for server rules, mission rotation, passwords,
and admin settings. Launch `basic.cfg` with `-cfg` for network and performance
tuning. Forge Host exposes both paths in the Arma Server settings view and can
create them from `bin/host/server.example.cfg` and
`bin/host/basic.example.cfg`.

For install links and role-based setup guidance, see
[forge-webapi Setup](./forge-webapi-setup.md).

Check persistence readiness before issuing commands that require storage:

```sqf
"forge_server" callExtension ["status", []];
"forge_server" callExtension ["api:status", []];
```
