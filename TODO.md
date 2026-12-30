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
- Phone calls, with two players: ringing and the popup with the phone put
  away; both hear each other and nobody else does; mute; the previous voice
  channel comes back after hanging up; a call ends on death, disconnect and
  after 30 seconds of ringing; the popup's text fits at other resolutions and
  UI sizes. (Answering, the keys and push to talk were tried alone with a
  simulated call and work.)
- ATAK items with AIO - Arma Inventory Overhaul: move a phone in and out of a
  shared crate on a dedicated server. (Works in a hosted game.)
- Async: a new player joining (fresh database), creating an organization
  (and a double click on create), disbanding one, and the registration fee
  refund when creation fails.

## Bugs to come back to

### An item can go missing from a full uniform after reconnecting

Seen on 2026-12-29 on a dedicated server with AIO and ATAK. After the player
joined, their game showed the ATAK phone in the uniform, but the server's next
save (`getUnitLoadout` on the server) didn't have it, so it was gone at the
join after that. It happened twice; re-equipping the phone fixed it only until
the next join. The database stored what the server sent. The game was running
without `@forge_server`, so that isn't the cause.

Not proven yet, but likely the uniform's weight limit: the contents weighed
about 28.5 without the phone and 31.5 with it, similar uniforms hold 30, and
the phone was last in the list. `applyLoadout` in the client's actor
`fnc_initRepository.sqf` uses `setUnitLoadout`, which stops filling a container
at its limit, while AIO lets players go over it.

- To confirm: after joining, compare `getUnitLoadout` and
  `maxLoad uniformContainer` for the player on the client and on the server.
- To fix: add what the server is missing with the global cargo commands, which
  ignore the limit, and don't save until the server has everything. AIO's
  `aio_storage_fnc_setUnitLoadout` may not be enough: it only adds what the
  client is missing.

### A game with `@forge_server` loaded saves over a dedicated server's data

The save handlers in the server's main `XEH_preInit.sqf` (autosave, `Ended`,
`MPEnded`) have no `isServer` check. A player who joins a dedicated server with
`@forge_server` loaded, and whose `config.toml` reaches the same API, also saves
their own older copy. In a test this put an organization's funds back to an
earlier amount until the server saved again. Until it is fixed, turn off
`@forge_server` before joining a dedicated server.

## Phone calls: later

Known in v1, only during a call with the phone open: clicks often need a
second try and things highlight, and the player can walk but not turn.
`fnc_updateFocus` takes the keyboard from the page every 0.25 s so push to talk
works, and the click that gives it back seems to be lost. To try: leave it with
the page while the mouse is moving, and take it once the mouse rests.

Calls use Arma's own voice chat. Next, each on its own: TFAR and ACRE2 voice
(another `CallVoice`, see `docs/CLIENT_PHONE_USAGE_GUIDE.md`), group calls,
speakerphone, a ring that nearby players hear, and calls to dispatch.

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

## Forge Host: online databases (later)

The API can run inside Forge Host with a SurrealDB on the same PC; see
`docs/forge-webapi-setup.md`. Next would be a SurrealDB somewhere else, on an
own server or a hosted service. For that, forge-webapi needs:

- a secure connection (`https://`); `db.rs` uses the plain `Http` engine and
  `host:port` without a scheme
- a namespace or database account; it only signs in as a root user

## Phone: custom wallpaper and notification sound (later)

Let players choose their own phone wallpaper and notification sound. Build
on the phone repository, which saves the choice to the player's profile
(`saveProfileNamespace` on each change).

- Built-in choices (works for everyone): a Wallpaper and a Notification
  Sound picker in the phone's Settings, with several wallpapers and sounds
  shipped in the mod. `images/bg/bgdark_02_ca.png` and `bglight_02_ca.png`
  are already there but unused (convert them to `.paa`). Today the wallpaper
  is fixed per theme (`HomeScreen.js`) and every Forge notification plays
  one sound (`notifications/CfgSounds.hpp`, `playSound`). Decide whether
  the sound choice is phone-only or for all notifications.
- Optional "Custom" entry from `Arma 3\userconfig\forge\phone\`
  (`wallpaper.paa`, `notify.ogg`), shown only when `isFilePatchingEnabled`
  and `fileExists` find the file; otherwise keep the built-in choice.
  Loose files need the client to launch with `-filePatching`, and the
  server must allow it (`allowedFilePatching = 2` or `filePatchingExceptions[]`).
  The default `0` refuses those clients, and allowing it also lets them
  load changed loose copies of other mods' files.
- To test in game: whether `A3API.RequestTexture` reads a `\userconfig\`
  path, and `playSoundUI` with a `\userconfig\...\notify.ogg` path.
- Document for players: image to `.paa` (power-of-two size, e.g. 512x1024)
  and sound as `.ogg`.
