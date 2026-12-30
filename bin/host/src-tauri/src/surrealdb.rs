//! Host's own copy of SurrealDB.
//!
//! The API only works with the SurrealDB versions its client was made for, and
//! a new major version converts older data for good. So Host downloads one
//! exact version into its own folder and never uses a SurrealDB that is
//! installed on the PC, which can be any version.

use std::fs::{self, File};
use std::io::Write;
use std::path::{Path, PathBuf};
use std::sync::{Mutex, PoisonError};
use std::time::Duration;

use crate::{AppState, append_log};

/// Keep it the same as in forge-webapi's docker-compose.yml. A new major
/// version needs a new `surrealdb` crate there, and `prepare_data` to convert
/// existing data.
pub const VERSION: &str = "4.1.5";
/// Lets SurrealDB 4 convert a 3.x database. It does nothing for other data.
const CONVERT_VARIABLE: &str = "SURREAL_EXPERIMENTAL_UPGRADE_FROM_3X";
/// Host puts this file in the data folder once SurrealDB 4 may open it. Data
/// from Host's 3.x days doesn't have it, and neither does a restored backup.
const MARKER: &str = "forge-host.txt";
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

/// Makes the data folder ready for SurrealDB 4 and returns the environment
/// variables to start it with. A 3.x database is copied first, because the
/// conversion can't be undone.
pub fn prepare_data(
    working_dir: &Path,
    args: &[String],
    log: impl Fn(String),
) -> Result<Vec<(String, String)>, String> {
    // Only the SurrealKV folder that Host sets up. For anything else SurrealDB
    // refuses 3.x data itself and says why in the log.
    let Some(data) = data_folder(working_dir, args) else {
        return Ok(Vec::new());
    };
    // A second start waits here instead of disturbing the first one's backup.
    static PREPARING: Mutex<()> = Mutex::new(());
    let _guard = PREPARING.lock().unwrap_or_else(PoisonError::into_inner);
    let marker = data.join(MARKER);
    if !marker.is_file() {
        let failed = |error: std::io::Error| {
            format!(
                "SurrealDB was not started, because {} could not be backed up: {error}",
                data.display()
            )
        };
        fs::create_dir_all(&data).map_err(failed)?;
        if fs::read_dir(&data).map_err(failed)?.next().is_some() {
            log(format!(
                "backing up {} before SurrealDB {VERSION} converts it",
                data.display()
            ));
            let backup = back_up(&data).map_err(failed)?;
            log(format!("backup saved to {}", backup.display()));
        }
        fs::write(
            &marker,
            format!("Forge Host opened this database with SurrealDB {VERSION}.\n"),
        )
        .map_err(failed)?;
    }
    // Every time, so that an interrupted conversion continues.
    Ok(vec![(CONVERT_VARIABLE.to_string(), "true".to_string())])
}

/// The folder in SurrealDB's `surrealkv://` argument.
fn data_folder(working_dir: &Path, args: &[String]) -> Option<PathBuf> {
    let path = args
        .iter()
        .find_map(|argument| argument.strip_prefix("surrealkv://"))?;
    let path = path.split('?').next().unwrap_or(path);
    (!path.is_empty()).then(|| working_dir.join(path))
}

/// Copies the data folder next to itself, never over an earlier backup.
fn back_up(data: &Path) -> std::io::Result<PathBuf> {
    let sibling = |suffix: String| {
        let mut name = data.file_name().unwrap_or_default().to_os_string();
        name.push(suffix);
        data.with_file_name(name)
    };
    let backup = (1..)
        .map(|number| match number {
            1 => sibling("-before-surrealdb-4".to_string()),
            _ => sibling(format!("-before-surrealdb-4-{number}")),
        })
        .find(|path| !path.exists())
        .expect("there is always a next number");

    // Renamed once complete, so an interrupted copy doesn't look like a backup.
    let partial = sibling("-backup-unfinished".to_string());
    if partial.exists() {
        fs::remove_dir_all(&partial)?;
    }
    if let Err(error) = copy_folder(data, &partial) {
        let _ = fs::remove_dir_all(&partial);
        return Err(error);
    }
    fs::rename(&partial, &backup)?;
    Ok(backup)
}

fn copy_folder(from: &Path, to: &Path) -> std::io::Result<()> {
    fs::create_dir_all(to)?;
    for entry in fs::read_dir(from)? {
        let entry = entry?;
        let target = to.join(entry.file_name());
        if entry.file_type()?.is_dir() {
            copy_folder(&entry.path(), &target)?;
        } else {
            fs::copy(entry.path(), target)?;
        }
    }
    Ok(())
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

#[cfg(test)]
mod tests {
    use super::*;

    fn test_folder() -> PathBuf {
        let folder = std::env::temp_dir().join(format!("forge-host-{}", uuid::Uuid::new_v4()));
        fs::create_dir_all(&folder).unwrap();
        folder
    }

    fn args() -> Vec<String> {
        vec!["start".to_string(), "surrealkv://forge.db".to_string()]
    }

    #[test]
    fn old_data_is_backed_up_once() {
        let folder = test_folder();
        let data = folder.join("forge.db");
        fs::create_dir_all(data.join("wal")).unwrap();
        fs::write(data.join("wal/0.wal"), "players").unwrap();

        for _ in 0..2 {
            let envs = prepare_data(&folder, &args(), |_| ()).unwrap();
            assert_eq!(envs[0].0, CONVERT_VARIABLE);
        }

        let backup = folder.join("forge.db-before-surrealdb-4");
        assert_eq!(
            fs::read_to_string(backup.join("wal/0.wal")).unwrap(),
            "players"
        );
        assert!(!backup.join(MARKER).exists());
        assert_eq!(fs::read_dir(&folder).unwrap().count(), 2);

        // Going back to the old data and upgrading again keeps both backups.
        fs::remove_file(data.join(MARKER)).unwrap();
        prepare_data(&folder, &args(), |_| ()).unwrap();
        assert!(folder.join("forge.db-before-surrealdb-4-2").is_dir());
        fs::remove_dir_all(folder).unwrap();
    }

    #[test]
    fn new_data_needs_no_backup() {
        let folder = test_folder();
        prepare_data(&folder, &args(), |_| ()).unwrap();
        assert!(folder.join("forge.db").join(MARKER).is_file());
        assert_eq!(fs::read_dir(&folder).unwrap().count(), 1);
        fs::remove_dir_all(folder).unwrap();
    }

    #[test]
    fn other_storage_is_left_alone() {
        let folder = test_folder();
        let envs = prepare_data(&folder, &["memory".to_string()], |_| ()).unwrap();
        assert!(envs.is_empty());
        assert_eq!(fs::read_dir(&folder).unwrap().count(), 0);
        fs::remove_dir_all(folder).unwrap();
    }
}
