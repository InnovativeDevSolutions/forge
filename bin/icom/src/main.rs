//! The standalone `forge-icom` program, configured by `config.toml`.
//!
//! See [`forge_icom::hub`] for how the hub works.

use forge_icom::hub::Hub;
use std::sync::Arc;

mod config;

#[tokio::main]
async fn main() -> std::io::Result<()> {
    println!("🔥 Forge ICOM Server starting...");
    let address = config::load().server.bind_address();
    println!("Binding to {address}");
    let hub = Hub::bind(&address, Arc::new(|line| println!("{line}"))).await?;
    println!("Server ready - listening for connections");
    hub.run(std::future::pending()).await;
    Ok(())
}
