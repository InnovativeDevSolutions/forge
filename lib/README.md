# Forge Shared Libraries

The `lib` workspace contains reusable Rust crates for Forge domain models,
repository traits, services, and shared helpers.

## Crates

- `forge-models`: serializable domain models shared by services and extension
  routes.
- `forge-repositories`: repository traits plus in-memory implementations used
  by tests and transient hot-state stores.
- `forge-services`: business logic for actor, bank, garage, locker, org,
  phone, store, task, and dispatch workflows. Large services are folders
  split by topic; for example `src/org/` has `records.rs` (stored data),
  `state.rs` (hot state), `membership.rs`, `treasury.rs`, `assets.rs`,
  `support.rs` and `tests.rs`, each adding methods to the same service.
- `forge-shared`: validation and cross-crate helpers.

Durable persistence is implemented in the server extension with repository
implementations that call forge-webapi over HTTP.

## Test

```powershell
cargo test -p forge-models
cargo test -p forge-repositories
cargo test -p forge-services
cargo test -p forge-shared
```
