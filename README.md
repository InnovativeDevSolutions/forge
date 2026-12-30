# Forge

Forge is a framework for Arma 3 persistent game servers. It combines SQF
addons, a Rust `arma-rs` extension, shared service crates, and web-based client
interfaces for player data, organizations, banking, garages, lockers, phones,
CAD, stores, and task workflows.

## Storage

Durable persistence is handled by forge-webapi, a standalone Rust HTTP API
backed by SurrealDB. The server extension keeps live player state in memory and
writes it to the API in the background; it never connects to SurrealDB itself.
See [forge-webapi Setup](./docs/forge-webapi-setup.md).

```toml
[api]
base_url = "http://127.0.0.1:8080"
timeout_ms = 10000
```

## Workspace

```text
arma/
  mod/         Shared client/server config addon built as @forge_mod
  client/      Client-side addons and browser UIs
  server/      Server-side addons and extension crate
bin/
  host/        Tauri host control panel for SurrealDB, ICOM, and Arma server
  icom/        Interprocess communication helper
lib/
  models/      Shared domain models
  repositories/ Repository traits and in-memory test stores
  services/    Domain business logic
  shared/      Cross-crate helpers
tools/         Web UI build tooling
```

The Forge Launcher, which players use to install and update the mods, has its
own repository:
[InnovativeDevSolutions/launcher](https://github.com/InnovativeDevSolutions/launcher).

## Common Commands

```powershell
cargo test
npm run build:webui
npm run host:dev
.\build-arma.ps1
```

`.\build-arma.ps1` builds `arma/mod`, `arma/client`, and `arma/server`. Load
the resulting `@forge_mod` on both clients and servers, `@forge_client` on
clients, and `@forge_server` on the server only.

## Documentation

- [Framework Documentation](./docs/README.md)
- [Framework Architecture](./docs/FRAMEWORK_ARCHITECTURE.md)
- [Module Reference](./docs/MODULE_REFERENCE.md)
- [Development Guide](./docs/DEVELOPMENT_GUIDE.md)

## Extension Status

```sqf
"forge_server" callExtension ["status", []];
"forge_server" callExtension ["api:status", []];
"forge_server" callExtension ["persistence:pending", []];
```

The first two report the forge-webapi connection state; `persistence:pending`
reports how many background writes are still queued.

## Host Control Panel

`bin/host` contains a Tauri control app for local Forge server hosting. It can
run the Forge API with its SurrealDB, the ICOM hub, and an Arma 3 dedicated
server, edit their settings, and show their health and logs.

Releases after v2.0.0 include it as `forge-host.exe`; see
[From Forge Host](docs/forge-webapi-setup.md#from-forge-host) to set it up.

```powershell
# Run the host UI during development
npm run host:dev

# Build the packaged desktop app
npm run host:build
```

The app reads the shared `config.toml` from the repo root during development, or
from the current/executable directory in packaged use. Start from
`bin/host/config.example.toml` when you want one shared config for Forge Host,
ICOM, and the Arma extension. Saving from the Settings view writes the active
shared `config.toml`.

The shared file includes:

- `[server]` for the address the ICOM hub listens on.
- `[api]` for the Arma extension's forge-webapi connection.
- `[webapi]` for how Forge Host runs the API.
- `[surrealdb]`, `[icom]`, and `[arma]` for the services Forge Host runs.

The save button shows on the settings pages while there are unsaved settings, or
no `config.toml` yet.
Services start with the saved settings, so Host offers to save first.

Saving keeps `[api]` and any section Forge Host does not manage (such as an
old `[surreal]`, which the extension ignores).

By default the API runs inside Forge Host, with a SurrealDB that Host installs
and starts on the same PC. Docker Compose and an API running elsewhere work too;
see [forge-webapi Setup](docs/forge-webapi-setup.md#from-forge-host).

Forge Host manages the two Arma dedicated server config files separately:
`server.cfg` is launched with `-config` for server rules, missions, passwords,
and admins, while `basic.cfg` is launched with `-cfg` for network tuning. The
Arma Server settings view can create either file from `bin/host/server.example.cfg`
or `bin/host/basic.example.cfg`, then open it in the built-in editor.

Component-specific examples still exist for narrow deployments:
`bin/icom/config.example.toml` contains only `[server]`, and
`arma/server/extension/config.example.toml` contains only `[api]`.
