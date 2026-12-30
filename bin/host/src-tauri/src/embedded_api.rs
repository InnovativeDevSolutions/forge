//! forge-webapi running inside Forge Host (Embedded mode), and the password of
//! the SurrealDB that Host runs for it.

use std::collections::VecDeque;
use std::io;
use std::sync::{Arc, Mutex};

use forge_api::{Config, Server};
use tracing_subscriber::filter::{LevelFilter, Targets};
use tracing_subscriber::{Layer, layer::SubscriberExt, util::SubscriberInitExt};

use crate::append_log;
use crate::hosted::Hosted;

const KEYRING_SERVICE: &str = "Forge Host";
/// SurrealDB's admin user, and the name its password is stored under.
pub const DATABASE_USER: &str = "root";

/// Starts the API inside Host. Fails when its address is already in use.
/// Stopping it lets requests that are being handled finish.
pub async fn start(config: Config) -> Result<Hosted, String> {
    let server = Server::bind(config).await?;
    Ok(Hosted::spawn(|stopped| async move {
        let shutdown = async {
            let _ = stopped.await;
        };
        if let Err(error) = server.run(shutdown).await {
            tracing::error!(target: "forge_api", "{error}");
        }
    }))
}

/// The address to listen on for `[api] base_url`: only this PC when the URL
/// says so, since the API has no login of its own; otherwise every network
/// interface.
pub fn bind_address(base_url: &str, port: u16) -> String {
    let rest = base_url.trim();
    let rest = rest.split_once("://").map_or(rest, |(_, rest)| rest);
    let authority = rest.split('/').next().unwrap_or_default();
    if authority.starts_with("[::1]") {
        return format!("[::1]:{port}");
    }
    let host = authority.split(':').next().unwrap_or_default();
    if host.eq_ignore_ascii_case("localhost") || host.starts_with("127.") {
        format!("127.0.0.1:{port}")
    } else {
        format!("0.0.0.0:{port}")
    }
}

fn password_entry() -> Result<keyring::Entry, String> {
    keyring::Entry::new(KEYRING_SERVICE, DATABASE_USER)
        .map_err(|error| format!("Cannot open the credential store: {error}"))
}

/// The database password from the system's credential store (Windows
/// Credential Manager), if Host has created one.
pub fn saved_password() -> Result<Option<String>, String> {
    match password_entry()?.get_password() {
        Ok(password) => Ok(Some(password)),
        Err(keyring::Error::NoEntry) => Ok(None),
        Err(error) => Err(format!("Cannot read the database password: {error}")),
    }
}

/// The database password, created on first use.
pub fn database_password() -> Result<String, String> {
    if let Some(password) = saved_password()? {
        return Ok(password);
    }
    let password = format!(
        "{}{}",
        uuid::Uuid::new_v4().simple(),
        uuid::Uuid::new_v4().simple()
    );
    password_entry()?
        .set_password(&password)
        .map_err(|error| format!("Cannot save the database password: {error}"))?;
    Ok(password)
}

/// Shows the API's own log lines in the Logs tab.
pub fn log_to(logs: Arc<Mutex<VecDeque<String>>>) {
    let layer = tracing_subscriber::fmt::layer()
        .with_ansi(false)
        .with_writer(move || LogWriter(Arc::clone(&logs)))
        .with_filter(
            Targets::new()
                .with_target("forge_api", LevelFilter::INFO)
                .with_target("tower_http", LevelFilter::INFO),
        );
    let _ = tracing_subscriber::registry().with(layer).try_init();
}

struct LogWriter(Arc<Mutex<VecDeque<String>>>);

impl io::Write for LogWriter {
    fn write(&mut self, bytes: &[u8]) -> io::Result<usize> {
        for line in String::from_utf8_lossy(bytes).lines() {
            append_log(&self.0, format!("[webapi:out] {line}"));
        }
        Ok(bytes.len())
    }

    fn flush(&mut self) -> io::Result<()> {
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn listens_on_the_network_only_when_the_url_does() {
        assert_eq!(
            bind_address("http://127.0.0.1:8080", 8080),
            "127.0.0.1:8080"
        );
        assert_eq!(bind_address("http://localhost:81/", 81), "127.0.0.1:81");
        assert_eq!(bind_address("http://[::1]:8080", 8080), "[::1]:8080");
        assert_eq!(bind_address("http://10.0.0.5:8080", 8080), "0.0.0.0:8080");
        assert_eq!(bind_address("https://api.example.com", 443), "0.0.0.0:443");
    }

    #[tokio::test]
    async fn starts_reports_a_used_address_and_stops() {
        let config = |bind: &str| Config {
            bind_addr: bind.to_string(),
            // Nothing listens here, so the API runs without a database.
            surreal_endpoint: "127.0.0.1:1".to_string(),
            surreal_namespace: "forge".to_string(),
            surreal_database: "main".to_string(),
            surreal_user: DATABASE_USER.to_string(),
            surreal_password: "unused".to_string(),
        };
        let free = std::net::TcpListener::bind("127.0.0.1:0").unwrap();
        let taken = free.local_addr().unwrap().to_string();
        drop(free);
        let api = start(config(&taken)).await.unwrap();
        assert!(api.is_running());
        assert!(start(config(&taken)).await.is_err());
        api.stop().await;
        assert!(start(config(&taken)).await.is_ok());
    }
}
