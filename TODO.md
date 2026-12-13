# TODO

## compat_ace: re-save the Tanoa mission without ACE

The addons no longer require ACE: `forge_client_compat_ace` and
`forge_server_compat_ace` load only with ACE, and the base addons fall back
to vanilla (arsenal, holster, a "Defuse IED" hold action). The example mission
still does: `forge_pmc_simulator_v3.Tanoa/mission.sqm` lists 15 ACE addons
(`ace_explosives`, `ace_cargo`, `ace_dragging`, `ace_medical_treatment`, ...)
because of ACE attributes on placed objects. Open it in Eden without ACE,
remove what breaks, and save. Its `CfgStartingEquipment.hpp` also lists
`ACE_EarPlugs`.

Still to check in game: a defuse task without ACE (hold action, needs a
ToolKit) and with ACE; the virtual locker with both arsenals.

## Check in game

Built and deployed, but not yet tried in Arma:

- Tablet: the fixed 1280x800 screen on an ultrawide and at 1366x768 /
  1280x720; the keys on the bottom bezel; CAD's map, bars and side panel
  lined up; whether Windows display scaling changes the CEF page size.
- Chat: the new top bar and close button.
- Phone: new emails and texts show the real date and time; opening a
  conversation clears its unread count and it stays cleared after a resync.
- Async: a new player joining (fresh database), creating an organization
  (and a double click on create), disbanding one, and the registration fee
  refund when creation fails.

## Async extension calls: what is left

Join (new players' create calls), org create and disband, and the virtual
garage and arsenal setup now wait on forge-webapi off the game thread (see
the extension README). Still direct:

- The default org check at server start (`fnc_initOrgStore.sqf`), which runs
  once in unscheduled code.
- Bank `init` from the org payload builder and other unscheduled callers;
  these are answered from memory when the player was preloaded.
- A hot-state miss (data not preloaded, such as an org nobody online belongs
  to) still loads from forge-webapi on the game thread.

## Extension lint

`cargo fmt --check` flags `src/config.rs`, `src/storage/bank.rs` and
`src/storage/org.rs`, and clippy has one collapsible `if` in `config.rs`.
All were already on master.

## Forge Host: running forge-webapi and SurrealDB

Forge Host (`bin/host`) has to catch up with persistence going through
forge-webapi. Today Host still installs and runs its own local
SurrealDB (`[surrealdb]` service, installer in `src-tauri/src/main.rs`), which
nothing in Forge uses: forge-webapi runs its own SurrealDB in its
`docker compose` stack, and Host knows nothing about the API.

Decided: Host's SurrealDB portion (the `[surrealdb]` service, the installer
and version picker, the SurrealDB settings panel) can be removed, but only in
the same change that adds the forge-webapi service below, so Host is never
left without a way to run persistence. That means Docker only: Host does not
run SurrealDB or `forge-api.exe` natively.

Plan:

- Replace the SurrealDB service with a forge-webapi service pointed at a
  configured forge-webapi folder.
- Start with `docker compose up -d` and stop with `docker compose down`
  (killing the process does not stop the containers).
- Health from `GET /health`, showing API and database state separately.
- Logs from `docker compose logs -f api` in the log panel.
- Check that `.env` with `SURREAL_PASSWORD` exists, without storing it.
- Keep `[api] base_url` in line with the API port.
- Show "Docker not found" when `docker` is missing.
- Remove the SurrealDB installer, version picker and settings panel.
- An old `[surrealdb]` section in existing configs is kept (and ignored),
  since Host keeps sections it does not manage.

### Alternative: embedded API and database (no Docker)

Instead of (or alongside) Docker, Host could run forge-webapi with SurrealDB
embedded, so Host needs neither Docker nor `surreal.exe`. If this is chosen,
it changes the "Docker only" decision above; Docker stays the recommended
production setup.

- forge-webapi: switch `crates/forge-api/src/db.rs` from the HTTP-only engine
  (`Surreal<Client>`) to `engine::any`, so the address picks the engine:
  `http://surrealdb:8000` keeps the compose setup, `surrealkv://<folder>`
  stores data in a local folder (pure Rust, builds on Windows without the C
  toolchain RocksDB needs). Enable the `kv-surrealkv` feature.
- forge-webapi: split `forge-api` into a library (`serve(config)`) plus the
  existing binary.
- Host, preferred: launch `forge-api.exe` as a bundled sidecar process (like
  ICOM), so an API crash cannot take down the Host window and the binary also
  runs on its own. Alternative: call `serve` in-process on Tauri's async
  runtime (simpler, but the API stops whenever Host closes or crashes).
- Health from `/health`; data folder set in Host settings.

Trade-offs: only one process can open the data folder, so Surrealist cannot
connect while the API runs (inspect through the API, or stop it first);
noticeably longer compile time and a larger binary; two deployment modes to
test.
