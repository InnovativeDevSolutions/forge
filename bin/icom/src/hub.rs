//! Forge ICOM (Internal Communication) Server
//!
//! A centralized hub server that enables real-time communication between multiple
//! Arma 3 game servers. The server maintains persistent connections with each game
//! server and routes events between them.
//!
//! # Architecture
//!
//! - **TCP Server**: Listens on port 9090 for incoming connections
//! - **Server Registry**: Maintains a map of connected servers by their ID
//! - **Message Router**: Forwards events to specific servers or broadcasts to all
//! - **Session Management**: Handles registration, disconnection, and duplicate connections
//!
//! # Protocol
//!
//! Communication uses line-delimited JSON messages. Each message is a JSON object
//! terminated with a newline character (`\n`).
//!
//! ## Message Types
//!
//! - **Register**: Client identifies itself with a server_id
//! - **Event**: Send event to a specific server
//! - **Broadcast**: Send event to all connected servers
//! - **Ack**: Acknowledgment of message receipt
//! - **Error**: Error notification
//!
//! The `forge-icom` program and Forge Host, which runs the hub inside its own
//! process, both use [`Hub`].

use crate::Message;
use std::collections::HashMap;
use std::future::Future;
use std::net::SocketAddr;
use std::sync::Arc;
use std::time::Duration;
use tokio::io::{AsyncBufReadExt, AsyncWriteExt, BufReader};
use tokio::net::{TcpListener, TcpStream};
use tokio::sync::{RwLock, mpsc, oneshot};
use tokio::task::JoinSet;
use uuid::Uuid;

type BoxError = Box<dyn std::error::Error + Send + Sync>;

/// Represents a connected Arma server
///
/// Each connected server has:
/// - A unique server_id chosen by the client
/// - The socket address they connected from
/// - A message sender channel for outgoing messages
/// - A kill switch to terminate old connections when server reconnects
#[allow(dead_code)]
struct ServerConnection {
    server_id: String,
    addr: SocketAddr,
    tx: mpsc::UnboundedSender<String>,
    kill_tx: oneshot::Sender<()>,
}

/// Shared state across all connections
///
/// The registry is wrapped in Arc<RwLock<>> to allow safe concurrent access
/// from multiple connection handler tasks.
type ServerRegistry = Arc<RwLock<HashMap<String, ServerConnection>>>;

/// Receives the hub's log lines.
pub type Logger = Arc<dyn Fn(String) + Send + Sync>;

/// The ICOM hub with its address reserved, ready to [`run`](Hub::run).
pub struct Hub {
    listener: TcpListener,
    log: Logger,
}

impl Hub {
    /// Reserves the address. Fails when it is already in use.
    pub async fn bind(address: &str, log: Logger) -> std::io::Result<Self> {
        let listener = TcpListener::bind(address).await?;
        Ok(Self { listener, log })
    }

    /// Routes messages until `shutdown` completes, then disconnects everyone.
    ///
    /// Each connection is handled in its own task.
    pub async fn run(self, shutdown: impl Future<Output = ()>) {
        let Self { listener, log } = self;
        let registry: ServerRegistry = Arc::new(RwLock::new(HashMap::new()));
        // Dropped on return, which ends the connections.
        let mut connections = JoinSet::new();
        tokio::pin!(shutdown);

        loop {
            tokio::select! {
                () = &mut shutdown => return,
                Some(_) = connections.join_next() => {}
                accepted = listener.accept() => match accepted {
                    Ok((socket, addr)) => {
                        log(format!("New connection from {addr}"));
                        let registry = Arc::clone(&registry);
                        let log = Arc::clone(&log);
                        connections.spawn(async move {
                            if let Err(e) = handle_connection(socket, addr, registry, &log).await {
                                log(format!("Error handling connection from {addr}: {e}"));
                            }
                        });
                    }
                    Err(e) => {
                        log(format!("Failed to accept a connection: {e}"));
                        tokio::time::sleep(Duration::from_millis(100)).await;
                    }
                },
            }
        }
    }
}

/// Handle an individual client connection
///
/// This function manages the lifecycle of a single server connection:
///
/// 1. Splits the socket into reader/writer for bidirectional communication
/// 2. Creates channels for outgoing messages and connection termination
/// 3. Spawns a writer task to handle outgoing messages asynchronously
/// 4. Enters a loop reading incoming messages and dispatching them
/// 5. Cleans up when the connection closes or is terminated
///
/// # Arguments
///
/// * `socket` - The TCP socket for this connection
/// * `addr` - The client's socket address
/// * `registry` - Shared registry of all connected servers
/// * `log` - Receives log lines
///
/// # Duplicate Connections
///
/// If a server with the same ID connects while already registered, the old
/// connection is terminated via its kill switch, allowing seamless reconnection.
async fn handle_connection(
    socket: TcpStream,
    addr: SocketAddr,
    registry: ServerRegistry,
    log: &Logger,
) -> Result<(), BoxError> {
    let (reader, mut writer) = socket.into_split();
    let mut reader = BufReader::new(reader);

    // Create channel for outgoing messages
    let (tx, mut rx) = mpsc::unbounded_channel::<String>();

    // Create kill switch channel
    let (kill_tx, mut kill_rx) = oneshot::channel::<()>();

    // Spawn task to handle outgoing messages
    let writer_log = Arc::clone(log);
    let writer_handle = tokio::spawn(async move {
        while let Some(msg) = rx.recv().await {
            if let Err(e) = writer.write_all(msg.as_bytes()).await {
                writer_log(format!("Failed to write message: {}", e));
                break;
            }
            if let Err(e) = writer.write_all(b"\n").await {
                writer_log(format!("Failed to write newline: {}", e));
                break;
            }
        }
    });

    let mut server_id: Option<String> = None;
    let mut line = String::new();
    let mut kill_tx = Some(kill_tx);

    loop {
        line.clear();

        let read_future = reader.read_line(&mut line);

        tokio::select! {
            _ = &mut kill_rx => {
                log(format!("Connection replaced by new session: {}", addr));
                break;
            }
            res = read_future => {
                match res {
                    Ok(0) => {
                        log(format!("Connection closed by {}", addr));
                        break;
                    }
                    Ok(_) => {
                        let trimmed = line.trim();
                        if trimmed.is_empty() {
                            continue;
                        }

                        match serde_json::from_str::<Message>(trimmed) {
                            Ok(msg) => {
                                match handle_message(msg, &mut server_id, addr, &tx, &registry, &mut kill_tx, log).await {
                                    Ok(_) => {}
                                    Err(e) => {
                                        let error_msg = Message::Error {
                                            message: e.to_string(),
                                        };
                                        let _ = tx.send(serde_json::to_string(&error_msg)?);
                                    }
                                }
                            }
                            Err(e) => {
                                log(format!("Failed to parse message from {}: {}", addr, e));
                                let error_msg = Message::Error {
                                    message: format!("Invalid JSON: {}", e),
                                };
                                let _ = tx.send(serde_json::to_string(&error_msg)?);
                            }
                        }
                    }
                    Err(e) => {
                        log(format!("Error reading from {}: {}", addr, e));
                        break;
                    }
                }
            }
        }
    }

    // Cleanup on disconnect
    if let Some(id) = server_id {
        let mut registry = registry.write().await;
        // A server that reconnected already has a newer entry under this ID.
        if registry.get(&id).is_some_and(|conn| conn.addr == addr) {
            registry.remove(&id);
            log(format!("Unregistered server: {}", id));
        }
    }

    writer_handle.abort();
    Ok(())
}

/// Process a received message and route it appropriately
///
/// This function implements the core message routing logic:
///
/// - **Register**: Adds the server to the registry with a new session ID
/// - **Event**: Forwards the event to the target server (or returns error if not found)
/// - **Broadcast**: Sends the event to all registered servers except the sender
/// - **Other**: Echoes back unhandled message types
///
/// # Arguments
///
/// * `msg` - The parsed message to handle
/// * `server_id` - Mutable reference to this connection's server ID (set on registration)
/// * `addr` - The client's socket address (for logging)
/// * `tx` - Channel sender for outgoing messages to this connection
/// * `registry` - Shared registry of all connected servers
/// * `kill_tx` - Kill switch for terminating this connection (consumed on registration)
///
/// # Returns
///
/// Returns `Ok(())` on success, or an error if message processing fails.
async fn handle_message(
    msg: Message,
    server_id: &mut Option<String>,
    addr: SocketAddr,
    tx: &mpsc::UnboundedSender<String>,
    registry: &ServerRegistry,
    kill_tx: &mut Option<oneshot::Sender<()>>,
    log: &Logger,
) -> Result<(), BoxError> {
    match msg {
        Message::Register { server_id: id } => {
            // Register the server
            let session_id = Uuid::new_v4().to_string();

            // Take kill_tx
            let ktx = kill_tx
                .take()
                .ok_or("Cannot register twice or kill handle missing")?;

            let conn = ServerConnection {
                server_id: id.clone(),
                addr,
                tx: tx.clone(),
                kill_tx: ktx,
            };

            {
                let mut registry = registry.write().await;
                if let Some(old) = registry.insert(id.clone(), conn) {
                    log(format!("Disconnecting old session for {}", id));
                    let _ = old.kill_tx.send(());
                }
            }

            *server_id = Some(id.clone());
            log(format!(
                "Registered server: {} (session: {})",
                id, session_id
            ));

            // Send acknowledgment
            let response = Message::Registered { session_id };
            tx.send(serde_json::to_string(&response)?)?;
        }

        Message::Broadcast { event_name, data } => {
            // Broadcast to all servers except sender
            let registry = registry.read().await;
            let sender_id = server_id.as_ref();

            log(format!(
                "Broadcasting '{}' from {:?}",
                event_name, sender_id
            ));

            for (id, conn) in registry.iter() {
                if sender_id.map(|s| s == id).unwrap_or(false) {
                    continue; // Skip sender
                }

                let event = Message::Event {
                    target_server: id.clone(),
                    event_name: event_name.clone(),
                    data: data.clone(),
                };

                if let Err(e) = conn.tx.send(serde_json::to_string(&event)?) {
                    log(format!("Failed to send to {}: {}", id, e));
                }
            }

            // Ack to sender
            let ack = Message::Ack {
                message_id: None,
                success: true,
                error: None,
            };
            tx.send(serde_json::to_string(&ack)?)?;
        }

        Message::Event {
            ref target_server, ..
        } => {
            // Forward to specific server
            let registry = registry.read().await;

            if let Some(target) = registry.get(target_server) {
                log(format!("Forwarding message to {}", target_server));
                target.tx.send(serde_json::to_string(&msg)?)?;

                // Ack to sender
                let ack = Message::Ack {
                    message_id: None,
                    success: true,
                    error: None,
                };
                tx.send(serde_json::to_string(&ack)?)?;
            } else {
                let error = format!("Target server '{}' not found", target_server);
                let ack = Message::Ack {
                    message_id: None,
                    success: false,
                    error: Some(error),
                };
                tx.send(serde_json::to_string(&ack)?)?;
            }
        }

        _ => {
            // Echo back unhandled messages
            tx.send(serde_json::to_string(&msg)?)?;
        }
    }

    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::{Value, json};

    struct Client(BufReader<TcpStream>);

    impl Client {
        async fn register(address: &str, id: &str) -> Self {
            let stream = TcpStream::connect(address).await.unwrap();
            let mut client = Self(BufReader::new(stream));
            client
                .send(json!({"type": "register", "server_id": id}))
                .await;
            assert_eq!(client.receive().await["type"], "registered");
            client
        }

        async fn send(&mut self, message: Value) {
            let line = format!("{message}\n");
            self.0.get_mut().write_all(line.as_bytes()).await.unwrap();
        }

        /// The next message, or null once disconnected.
        async fn receive(&mut self) -> Value {
            let mut line = String::new();
            let read = self.0.read_line(&mut line);
            let read = tokio::time::timeout(Duration::from_secs(5), read).await;
            read.expect("no message").ok();
            serde_json::from_str(&line).unwrap_or_default()
        }
    }

    #[tokio::test]
    async fn routes_events_survives_reconnects_and_stops() {
        let hub = Hub::bind("127.0.0.1:0", Arc::new(|_| {})).await.unwrap();
        let address = hub.listener.local_addr().unwrap().to_string();
        assert!(Hub::bind(&address, Arc::new(|_| {})).await.is_err());
        let (stop, stopped) = oneshot::channel::<()>();
        let task = tokio::spawn(hub.run(async {
            let _ = stopped.await;
        }));

        let mut a = Client::register(&address, "a").await;
        let mut old_b = Client::register(&address, "b").await;
        let mut b = Client::register(&address, "b").await;
        assert_eq!(old_b.receive().await, Value::Null);

        let event = json!({"type": "event", "target_server": "b", "event_name": "hi", "data": 1});
        a.send(event.clone()).await;
        assert_eq!(a.receive().await["success"], true);
        assert_eq!(b.receive().await, event);

        b.send(json!({"type": "broadcast", "event_name": "all", "data": 2}))
            .await;
        assert_eq!(a.receive().await["event_name"], "all");

        stop.send(()).unwrap();
        task.await.unwrap();
        assert_eq!(a.receive().await, Value::Null);
        assert!(Hub::bind(&address, Arc::new(|_| {})).await.is_ok());
    }

    #[tokio::test]
    async fn clients_get_every_event_while_sending() {
        use crate::client::IComClient;

        let hub = Hub::bind("127.0.0.1:0", Arc::new(|_| {})).await.unwrap();
        let address = hub.listener.local_addr().unwrap().to_string();
        let task = tokio::spawn(hub.run(std::future::pending()));
        let a = IComClient::connect(&address, "a".into()).await.unwrap();
        let b = IComClient::connect(&address, "b".into()).await.unwrap();

        let send = async |from: &IComClient, to: &str| {
            for n in 0..50 {
                from.send_event(to, "n", json!(n)).await.unwrap();
            }
        };
        let receive = async |client: &IComClient| {
            let mut expected = 0;
            let _ = client
                .listen_for_events(|msg| {
                    let Message::Event { data, .. } = msg else {
                        return Err("not an event".into());
                    };
                    assert_eq!(data, expected);
                    expected += 1;
                    if expected == 50 {
                        Err("done".into())
                    } else {
                        Ok(())
                    }
                })
                .await;
            assert_eq!(expected, 50);
        };
        let all = async { tokio::join!(receive(&a), receive(&b), send(&a, "b"), send(&b, "a")) };
        tokio::time::timeout(Duration::from_secs(5), all)
            .await
            .expect("events were lost");
        assert!(a.send_event("missing", "n", json!(1)).await.is_err());
        task.abort();
    }
}
