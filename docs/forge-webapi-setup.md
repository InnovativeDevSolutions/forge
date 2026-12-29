# forge-webapi Setup

Forge stores durable data through **forge-webapi**, a standalone Rust HTTP API
(axum) backed by SurrealDB. The Arma server extension (`forge_server_x64.dll`)
keeps live player state in memory and writes it to the API over HTTP. It never
talks to SurrealDB directly, so setup comes down to running the API stack and
pointing the extension's `config.toml` at it.

```text
Arma 3 server ──HTTP──▶ forge-webapi (8080) ──▶ SurrealDB (8000, localhost only)
```

## Launch Requirement

Before launching an Arma server or local multiplayer test with Forge enabled:

1. Start forge-webapi and confirm `GET /health` reports the database as
   connected.
2. Create the extension's `config.toml` beside `forge_server_x64.dll` (copy
   `arma/server/extension/config.example.toml`), or use the shared repo-root
   `config.toml` from `bin/host/config.example.toml` when Forge Host is used.
3. Make sure its `[api] base_url` points at the running API.

Server owners and developers must do this before starting the dedicated server
or hosting a test session. Mission designers and players do not need their own
API unless they are running the server locally, but the server they connect to
must have forge-webapi running and configured.

If the API is down, or `config.toml` points at the wrong address,
persistence-backed systems (actors, bank accounts, garages, lockers,
organizations and phone data) will not load or save. Tasks and CAD contracts
are per-mission and kept in memory, so they do not need the API.

## Run forge-webapi

forge-webapi lives in its own repository and ships one `docker compose` file per
community. It starts the API and its SurrealDB on an internal network; SurrealDB
is bound to `127.0.0.1` only and the API on port 8080 is the only public
surface.

```powershell
cd webapi-main
Copy-Item .env.example .env   # then set a long random SURREAL_PASSWORD
docker compose up --build
```

Check it is up:

```powershell
curl http://127.0.0.1:8080/health
# {"status":"ok","database":"connected"}
```

The API refuses to start without `SURREAL_PASSWORD`; there are no default
credentials. On first boot it defines its tables itself, so a fresh database
needs no migration step. The full variable list (`FORGE_API_BIND`,
`SURREAL_ENDPOINT`, `SURREAL_NAMESPACE`, `SURREAL_DATABASE`, `SURREAL_USER`,
`SURREAL_PASSWORD`) is in the forge-webapi README.

To run the API without Docker, start a SurrealDB yourself and run
`cargo run -p forge-api` with the same environment variables set.

### From Forge Host

Forge Host (`bin/host`) can run the API for you. On its **Forge API** page,
choose how it runs:

| Mode | What Host does | Needs |
|---|---|---|
| External | Only checks `GET /health` at the API URL. Start and stop it where it runs. | The API running elsewhere: another machine, a Windows service, a hosting provider |
| Docker Compose | `docker compose up -d` and `docker compose down` in the forge-webapi folder, and shows the API container's log | Docker Desktop, the forge-webapi folder with its `.env` |
| Local executable | Runs SurrealDB and `forge-api.exe` itself, no Docker | `forge-api.exe` (`cargo build --release -p forge-api`), SurrealDB (Host can install it), the forge-webapi folder with its `.env` |

The API URL is the same `[api] base_url` the Arma extension uses. In Local
mode the API listens on that URL's port, SurrealDB's user and password come
from the forge-webapi `.env` (Host never stores them), and **Start All**
starts SurrealDB first. The overview card shows the API and database state
separately, as `/health` reports them.

## Configure the Extension

Copy `arma/server/extension/config.example.toml` next to
`forge_server_x64.dll` as `config.toml`:

```toml
[api]
base_url = "http://127.0.0.1:8080"
timeout_ms = 10000
```

Missing fields fall back to these defaults. An old `[surreal]` section from an
earlier Forge version is ignored.

After launching the Arma server, verify the connection:

```sqf
"forge_server" callExtension ["status", []];
"forge_server" callExtension ["api:status", []];
"forge_server" callExtension ["persistence:pending", []]; // queued writes
```

## Inspecting Data

Mission designers and community managers who need to look at or adjust stored
data can either call the API's HTTP endpoints (for example
`GET /players/{uid}/bank`) or connect
[Surrealist Desktop](https://surrealdb.com/docs/surrealist/installation) to the
stack's SurrealDB at `http://127.0.0.1:8000` on the API host, using the
namespace, database and credentials from forge-webapi's `.env`. Edit records
only while no Arma server holds that player's hot state, or the next save will
overwrite the change.

## When Player Data Is Loaded

`callExtension` waits for its answer, so a read from forge-webapi made there
holds up the whole server until the API replies or the HTTP timeout runs out.
When a player joins, each module's `requestInit...` event (actor, bank, garage,
virtual garage, locker, virtual arsenal, organization) therefore calls
`forge_server_extension_fnc_preload` instead of reading directly. The
extension loads that data on a background thread, then calls back, and the
store's normal `init` runs from memory.

If a load fails, the error is logged and that store is not initialized; it
loads the data on its next use. A new player with nothing saved yet is not an
error: the actor, bank, virtual garage and virtual arsenal stores create their
records as before.

Reads still made directly inside `callExtension`:

- the first save of a new player's actor and bank account;
- data for other players who are not loaded, such as offline organization
  members;
- phone data, which has no hot state.

## When Player Data Is Saved

Gameplay changes (actor, bank, locker, virtual arsenal, garages, organization)
update the extension's in-memory hot state first. They are written to
forge-webapi by `forge_server_main_fnc_saveHotState` at these points:

| When | What is saved |
| --- | --- |
| Autosave | Every connected player, every `forge_server_main_autosaveInterval` minutes (CBA server setting, default 5, 0 = off). |
| Pause menu (player-hosted game) | Every connected player, when the host opens the pause menu, so leaving from it loses nothing. |
| Player disconnects | That player, with position and loadout taken from the unit they controlled (`HandleDisconnect`). |
| Server redirect | The redirected players; `forge_server_main_fnc_redirectPlayers` waits up to `forge_server_main_flushTimeout` ms for the writes before sending them on. |
| Mission end or server shutdown | Every known player, once (`Ended` / `MPEnded`); the server then waits up to `forge_server_main_flushTimeout` ms (default 10000) for the writes to finish. |

API writes run in the background. If the Arma server crashes, changes since the
last autosave are lost; data already written survives in forge-webapi. To force
a save from server code:

```sqf
[_uid] call forge_server_main_fnc_saveHotState;              // one player
["", objNull, true] call forge_server_main_fnc_saveHotState; // everyone, and wait for the writes
```
