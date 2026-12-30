//! Servers that run inside Host's own process: the API and the ICOM hub.

use std::future::Future;

use tokio::sync::oneshot;
use tokio::task::JoinHandle;

/// A running server. Dropping it stops the server too.
pub struct Hosted {
    stop: oneshot::Sender<()>,
    task: JoinHandle<()>,
}

impl Hosted {
    /// Runs `server` on Host's async runtime. The receiver it gets completes
    /// when it should stop.
    pub fn spawn<F>(server: impl FnOnce(oneshot::Receiver<()>) -> F) -> Self
    where
        F: Future<Output = ()> + Send + 'static,
    {
        let (stop, stopped) = oneshot::channel();
        let task = tokio::spawn(server(stopped));
        Self { stop, task }
    }

    pub fn is_running(&self) -> bool {
        !self.task.is_finished()
    }

    /// Asks the server to stop and waits until it has.
    pub async fn stop(self) {
        let _ = self.stop.send(());
        let _ = self.task.await;
    }
}
