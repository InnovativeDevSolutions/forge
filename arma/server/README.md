# Forge Server

Forge Server contains the Arma server-side addons for Forge and the Rust
extension they use. It owns the rules and the live state of the game: money,
gear, vehicles, organizations, contracts and messages. Client addons only show
that state and ask for changes.

Saved data lives in [forge-webapi](../../docs/forge-webapi-setup.md), a
separate web API with its own database.

## Requirements
- CBA A3
- `@forge_mod` on the server and on every client
- Forge Client on every player's computer
- forge-webapi running, with its address in the extension's `config.toml`
- Optional: ACE3, supported by `compat_ace`

Load `@forge_server` as a server-only mod (`-serverMod`).

## Addons
- `main`: startup, settings and saving player data
- `common`: shared helpers and the event bus
- `extension`: the link between SQF and the Rust extension
- `actor`: player identity, position, loadout and state
- `bank`: accounts, transfers, PINs, earnings and credit repayment
- `cad`: contracts, their groups, and accepting or declining them
- `chat`: global chat
- `compat_ace`: loads only with ACE; connects ACE's explosives to defuse tasks
- `dispatch`: optional; dispatch orders and support requests
- `economy`: fuel, service and medical costs, and medical respawn
- `garage`: stored vehicles and vehicle unlocks
- `locker`: stored items and equipment unlocks
- `org`: organizations, members, funds, reputation and standing
- `phone`: contacts, messages, email and phone calls
- `store`: store catalog and checkout
- `task`: contracts, generated missions, rewards and player pay
- `transport`: paid travel between points

Each addon has its own `README.md`.

## Other folders
- `extension/`: the Rust extension, `forge_server_x64.dll`
- `docs/`: [extension commands and examples](./docs/README.md)
- `surrealdb/`: database folder used when the API runs inside Forge Host

## Building
Run `hemtt build` in this folder for the addons, and this from the repository
root for the extension:

```sh
cargo build --release -p forge-server
```

## License
[APL-SA](./LICENSE.md)
