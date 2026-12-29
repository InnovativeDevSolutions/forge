# Forge Client

Forge Client contains the Arma client-side addons for Forge. It owns player UI,
browser bridges, client repositories, local event handling, and client-to-server
CBA RPC requests.

The client mod pairs with `arma/server`: client addons collect player input and
render state, while server addons and the Rust extension own authoritative
state and persistence.

## Requirements
- CBA A3
- Optional: ACE3, supported by `compat_ace` (without ACE the virtual locker
  uses the vanilla arsenal and fuel is not billed)
- Forge Server running the matching server-side addons
- Optional: AIO - Arma Inventory Overhaul, supported by `compat_aio`
- Optional: TFAR, supported by `compat_tfar`

## Addons
- `main`: shared client mod config and macros
- `common`: shared browser UI bridge helpers
- `actor`: player interaction menu and actor repository
- `bank`: banking UI and account request bridge
- `cad`: map/CAD UI for contracts, groups, and (with the server dispatch addon)
  dispatch orders and support requests
- `compat_ace`: loads only with ACE; ACE arsenal, weapon select and refuel
  billing
- `compat_aio`: loads only with AIO; keeps lockers working with its inventory
- `compat_tfar`: loads only with TFAR; stops it replacing the player's saved watch
- `garage`: vehicle storage and virtual garage UI
- `locker`: locker and virtual arsenal repositories
- `mission_setup`: optional setup screen for generated missions
- `notifications`: notification HUD and sounds
- `org`: organization portal, an app on the tablet
- `chat`: global chat, an app on the tablet
- `mail`: the phone's mailbox, an app on the tablet
- `phone`: phone, contacts, messages, and email UI
- `store`: storefront catalog and checkout UI
- `tablet`: the tablet device: home screen, F1 home key and app switching
  for the CAD, org, chat and mail apps

## UI Pattern
Most feature UIs use an Arma display with a `CT_WEBBROWSER` control. JavaScript
sends JSON events through A3API, SQF handles them in `fnc_handleUIEvents.sqf`,
and response events are sent back into the browser with `ctrlWebBrowserAction
["ExecJS", ...]`.

Client repositories cache the most recent state for display only. Server addons
and the extension remain authoritative.

## Documentation
- [Root client usage guide](../../docs/CLIENT_USAGE_GUIDE.md)
- [Client docs](./docs/README.md)
- [Common web UI framework notes](./addons/common/WEB_UI_FRAMEWORK.md)
- [CAD map integration notes](./addons/cad/MAP_README.md)

## License
Forge Client is licensed under [APL-SA](./LICENSE.md).
