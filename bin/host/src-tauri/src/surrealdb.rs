//! Host's own copy of SurrealDB.
//!
//! The API only works with the SurrealDB versions its client was made for: a
//! 3.x client refuses a 4.x server, and a 4.x server converts a 3.x database
//! for good. So Host downloads one exact version into its own folder and never
//! uses a SurrealDB that is installed on the PC, which can be any version.

use std::fs::{self, File};
use std::io::Write;
use std::path::{Path, PathBuf};
use std::time::Duration;

use crate::{AppState, append_log};

/// Keep it the same as in forge-webapi's docker-compose.yml. A new major
/// version needs a new `surrealdb` crate there, and existing data converted.
pub const VERSION: &str = "3.3.5";
const DOWNLOAD_BASE_URL: &str = "https://download.surrealdb.com";
/// Gives up when the download stops receiving data for this long.
const STALL_TIMEOUT: Duration = Duration::from_secs(30);

/// Where Host keeps SurrealDB, whether it has been downloaded yet or not.
pub fn executable_path() -> Result<PathBuf, String> {
    let variable = if cfg!(windows) {
        "LOCALAPPDATA"
    } else {
        "HOME"
    };
    let base = std::env::var_os(variable)
        .map(PathBuf::from)
        .ok_or_else(|| format!("{variable} is not set, so there is no place for SurrealDB"))?;
    let folder = if cfg!(windows) {
        "Forge Host"
    } else {
        ".forge-host"
    };
    Ok(base
        .join(folder)
        .join(format!("surreal-{VERSION}{}", std::env::consts::EXE_SUFFIX)))
}

/// Downloads SurrealDB unless Host already has it.
pub async fn ensure_installed(state: &AppState) -> Result<(), String> {
    let path = executable_path()?;
    if path.is_file() {
        return Ok(());
    }
    {
        let mut progress = state
            .surreal_download
            .lock()
            .map_err(|_| "Download lock poisoned".to_string())?;
        if progress.is_some() {
            return Err("SurrealDB is still downloading".to_string());
        }
        *progress = Some(0);
    }
    let result = download(state, &path).await;
    if let Ok(mut progress) = state.surreal_download.lock() {
        *progress = None;
    }
    if result.is_ok() {
        append_log(
            &state.logs,
            format!("[surrealdb] saved to {}", path.display()),
        );
    }
    result
}

async fn download(state: &AppState, path: &Path) -> Result<(), String> {
    let failed = |error: &dyn std::fmt::Display| format!("SurrealDB download failed: {error}");
    if let Some(folder) = path.parent() {
        fs::create_dir_all(folder)
            .map_err(|error| format!("Failed to create {}: {error}", folder.display()))?;
    }

    let mut response = reqwest::Client::builder()
        .connect_timeout(STALL_TIMEOUT)
        .read_timeout(STALL_TIMEOUT)
        .build()
        .map_err(|error| failed(&error))?
        .get(download_url()?)
        .send()
        .await
        .and_then(reqwest::Response::error_for_status)
        .map_err(|error| failed(&error))?;
    let total = response.content_length().unwrap_or(0);
    append_log(
        &state.logs,
        format!(
            "[surrealdb] downloading SurrealDB {VERSION} ({} MB)",
            total / 1_000_000
        ),
    );

    // Renamed once complete, so an interrupted download is never started.
    let partial = path.with_extension("part");
    let mut file = File::create(&partial).map_err(|error| failed(&error))?;
    let mut received = 0;
    while let Some(chunk) = response.chunk().await.map_err(|error| failed(&error))? {
        file.write_all(&chunk).map_err(|error| failed(&error))?;
        received += chunk.len() as u64;
        if let Some(percent) = (received * 100).checked_div(total)
            && let Ok(mut progress) = state.surreal_download.lock()
        {
            *progress = Some(percent);
        }
    }
    file.sync_all().map_err(|error| failed(&error))?;
    drop(file);
    install(&partial, path)
}

fn download_url() -> Result<String, String> {
    let suffix = match (std::env::consts::OS, std::env::consts::ARCH) {
        ("windows", "x86_64") => "windows-amd64.exe",
        ("linux", "x86_64") => "linux-amd64.tgz",
        ("macos", "x86_64") => "darwin-amd64.tgz",
        ("macos", "aarch64") => "darwin-arm64.tgz",
        (os, arch) => return Err(format!("Host can't download SurrealDB for {os}-{arch}")),
    };
    Ok(format!(
        "{DOWNLOAD_BASE_URL}/v{VERSION}/surreal-v{VERSION}.{suffix}"
    ))
}

#[cfg(windows)]
fn install(downloaded: &Path, path: &Path) -> Result<(), String> {
    fs::rename(downloaded, path).map_err(|error| format!("Failed to save SurrealDB: {error}"))
}

#[cfg(not(windows))]
fn install(downloaded: &Path, path: &Path) -> Result<(), String> {
    use std::os::unix::fs::PermissionsExt;

    let failed = |error: std::io::Error| format!("Failed to unpack SurrealDB: {error}");
    let archive = File::open(downloaded).map_err(failed)?;
    let mut archive = tar::Archive::new(flate2::read::GzDecoder::new(archive));
    for entry in archive.entries().map_err(failed)? {
        let mut entry = entry.map_err(failed)?;
        let is_surreal = entry
            .path()
            .map_err(failed)?
            .file_name()
            .is_some_and(|name| name == "surreal");
        if is_surreal {
            let unpacked = path.with_extension("unpacked");
            entry.unpack(&unpacked).map_err(failed)?;
            fs::set_permissions(&unpacked, fs::Permissions::from_mode(0o755)).map_err(failed)?;
            fs::rename(&unpacked, path).map_err(failed)?;
            return fs::remove_file(downloaded).map_err(failed);
        }
    }
    Err("The SurrealDB download has no surreal program in it".to_string())
}
