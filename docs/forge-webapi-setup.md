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
| Inside Forge Host (default) | Runs the API itself, and SurrealDB next to it | Nothing: Host downloads SurrealDB the first time (about 320 MB) |
| Docker Compose | `docker compose up -d` and `docker compose down` in the forge-webapi folder, and shows the API container's log | Docker Desktop, the forge-webapi folder with its `.env` |
| External | Only checks `GET /health` at the API URL. Start and stop it where it runs. | The API running elsewhere: another machine, a Windows service, a hosting provider |

The API URL is the same `[api] base_url` the Arma extension uses. **Start All**
starts SurrealDB before the API, and the overview card shows the API and
database state separately, as `/health` reports them.

With the API inside Forge Host:

- Host has to stay open while the Arma server runs. Closing its window keeps it
  in the system tray; **Quit** in the tray menu stops the API and the database.
- Host creates the database password and keeps it in the system's credential
  store (Windows Credential Manager, entry `root.Forge Host`), never in
  `config.toml`. The database only accepts that password, so keep a copy: use
  **Copy password** on the Forge API page.
- Host uses its own copy of SurrealDB, in the version the API needs, and leaves
  one you installed yourself alone.
- The data is in `forge.db` in SurrealDB's working directory. To back it up,
  stop SurrealDB and copy that folder.
- With `127.0.0.1` or `localhost` in the API URL, only programs on this PC can
  reach the API. With any other address it listens on the network, and like the
  Docker setup it has no login of its own, so let only your Arma server through
  the firewall.
- It doesn't see data stored by the Docker setup; the two have separate
  databases. They also use the same ports, so stop one before starting the
  other.

### SurrealDB Versions

The API works with SurrealDB 3.x. It can't connect to SurrealDB 4, which is what
SurrealDB's own installer gives you now. Forge Host and the Docker setup both
use 3.3.5, so this only matters when you run SurrealDB yourself: install 3.3.5
there. The API then reports `database: unavailable` with the reason in
`/health`, and Host shows it on the overview card.

Don't open Forge's database with SurrealDB 4 either: it converts the data, and
SurrealDB 3 can't read it afterwards.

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
namespace, database and credentials from forge-webapi's `.env`. When the API
runs inside Forge Host, those are `forge`, `main`, `root` and the password from
**Copy password**. Edit records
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
