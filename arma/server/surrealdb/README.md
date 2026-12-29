# Forge Host SurrealDB Working Directory

Forge Host uses this folder for the SurrealDB it runs itself (`[surrealdb]` in
`bin/host/config.example.toml`). The database files (`forge.db/`) are
gitignored.

Whether it is used depends on how Forge Host runs forge-webapi (`[webapi]
mode`):

| Mode | Database |
| --- | --- |
| `local` | The one in this folder. Forge Host starts it, then forge-webapi. |
| `docker` | The one in forge-webapi's own `docker compose` stack. This folder is not used. |
| `external` | Whatever that forge-webapi uses. This folder is not used. |

The Arma server extension never connects to SurrealDB. It only talks to
forge-webapi, using the `[api]` section of `config.toml`. See
[forge-webapi Setup](../../../docs/forge-webapi-setup.md).
