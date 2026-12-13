#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

use serde::{Deserialize, Serialize};
use std::collections::{HashMap, VecDeque};
use std::fs;
use std::io::{BufRead, BufReader, Read, Seek, SeekFrom};
use std::net::{SocketAddr, TcpStream};
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};

#[cfg(windows)]
use std::os::windows::process::CommandExt;

/// Lines kept for the Logs tab, across all services.
const LOG_LIMIT: usize = 5000;
/// How often log files (Arma RPT, extension logs) are checked for new lines.
const FILE_LOG_POLL: Duration = Duration::from_secs(1);
/// Lines shown from a log file that already existed when Host started.
const FILE_LOG_BACKLOG_LINES: usize = 20;
/// Most bytes read from one log file per poll, so a flood cannot stall Host.
const FILE_LOG_MAX_READ: u64 = 512 * 1024;
#[cfg(windows)]
const CREATE_NO_WINDOW: u32 = 0x08000000;
const SURREAL_VERSION_URL: &str = "https://version.surrealdb.com";
const SURREAL_DOWNLOAD_BASE_URL: &str = "https://download.surrealdb.com";

#[derive(Clone, Debug, Deserialize, Serialize)]
struct ServiceConfig {
    enabled: bool,
    command: String,
    args: Vec<String>,
    working_dir: String,
    health_host: String,
    health_port: u16,
}

#[derive(Clone, Debug, Deserialize, Serialize)]
struct HostConfig {
    #[serde(default)]
    server: IcomServerConfig,
    /// The Arma extension's forge-webapi connection (`[api]`).
    #[serde(default)]
    api: ExtensionApiConfig,
    /// How Forge Host runs forge-webapi (`[webapi]`).
    #[serde(default)]
    webapi: WebApiConfig,
    /// SurrealDB for the API in Local mode.
    #[serde(default = "default_surrealdb_service")]
    surrealdb: ServiceConfig,
    #[serde(default = "default_icom_service")]
    icom: ServiceConfig,
    #[serde(default = "default_arma_service")]
    arma: ServiceConfig,
    /// Sections Forge Host does not manage (for example an old
    /// `[surreal]`), kept as-is so saving never drops them.
    #[serde(flatten)]
    extra: toml::Table,
}

#[derive(Clone, Debug, Deserialize, Serialize)]
struct IcomServerConfig {
    host: String,
    port: u16,
}

impl Default for IcomServerConfig {
    fn default() -> Self {
        Self {
            host: "0.0.0.0".to_string(),
            port: 9090,
        }
    }
}

/// The `[api]` section read by the Arma server extension: where
/// forge-webapi listens. Mirrors `ApiConfig` in
/// `arma/server/extension/src/config.rs`.
#[derive(Clone, Debug, Deserialize, Serialize)]
#[serde(default)]
struct ExtensionApiConfig {
    base_url: String,
    timeout_ms: u64,
}

impl Default for ExtensionApiConfig {
    fn default() -> Self {
        Self {
            base_url: "http://127.0.0.1:8080".to_string(),
            timeout_ms: 10000,
        }
    }
}

/// How forge-webapi is run.
#[derive(Clone, Copy, Debug, Default, Deserialize, Serialize, PartialEq, Eq)]
#[serde(rename_all = "lowercase")]
enum WebApiMode {
    /// Runs elsewhere (another machine, a Windows service, a host); Host
    /// only checks `GET /health` at `[api] base_url`.
    External,
    /// `docker compose up -d` / `down` in the forge-webapi folder.
    #[default]
    Docker,
    /// Host runs `forge-api.exe` and SurrealDB (`[surrealdb]`) itself.
    Local,
}

/// The `[webapi]` section: how Forge Host runs forge-webapi. Credentials are
/// never stored here; Docker and Local read them from `<folder>/.env`.
#[derive(Clone, Debug, Deserialize, Serialize)]
#[serde(default)]
struct WebApiConfig {
    mode: WebApiMode,
    /// The forge-webapi folder, with `docker-compose.yml` and `.env`.
    /// Relative paths are resolved from the config.toml directory.
    folder: String,
    /// Local mode: the forge-api executable, relative to `folder` or absolute.
    api_command: String,
}

impl Default for WebApiConfig {
    fn default() -> Self {
        Self {
            mode: WebApiMode::Docker,
            folder: String::new(),
            api_command: "target/release/forge-api.exe".to_string(),
        }
    }
}

#[derive(Clone, Copy)]
enum ServiceKind {
    WebApi,
    SurrealDb,
    Icom,
    Arma,
}

impl ServiceKind {
    fn from_name(name: &str) -> Result<Self, String> {
        match name {
            "webapi" => Ok(Self::WebApi),
            "surrealdb" => Ok(Self::SurrealDb),
            "icom" => Ok(Self::Icom),
            "arma" => Ok(Self::Arma),
            _ => Err(format!("Unknown service '{name}'")),
        }
    }

    fn name(self) -> &'static str {
        match self {
            Self::WebApi => "webapi",
            Self::SurrealDb => "surrealdb",
            Self::Icom => "icom",
            Self::Arma => "arma",
        }
    }
}

#[derive(Debug, Serialize)]
struct ServiceStatus {
    name: String,
    enabled: bool,
    configured: bool,
    running: bool,
    healthy: bool,
    ping_ms: Option<u32>,
    pid: Option<u32>,
    command: String,
    health: String,
    /// Host can start and stop it (false for an External API).
    managed: bool,
    /// One line on its state, or what is missing before it can start.
    detail: String,
}

#[derive(Debug, Serialize)]
struct HostSnapshot {
    config_path: String,
    config: HostConfig,
    statuses: Vec<ServiceStatus>,
    logs: Vec<String>,
}

#[derive(Debug, Serialize)]
struct SurrealDbInstallInfo {
    installed: bool,
    version: Option<String>,
    path: Option<String>,
    latest: Option<String>,
}

struct ManagedProcess {
    child: Child,
}

#[derive(Default)]
struct Processes {
    /// Local mode: forge-api. Docker mode: the `docker compose logs -f` follower.
    webapi: Option<ManagedProcess>,
    surrealdb: Option<ManagedProcess>,
    icom: Option<ManagedProcess>,
    arma: Option<ManagedProcess>,
}

struct AppState {
    config_path: PathBuf,
    config: Arc<Mutex<HostConfig>>,
    processes: Mutex<Processes>,
    logs: Arc<Mutex<VecDeque<String>>>,
    /// Set while `docker compose down` runs, so the snapshot does not attach
    /// a new log follower to containers that are going away.
    webapi_stopping: AtomicBool,
}

fn main() {
    tauri::Builder::default()
        .plugin(tauri_plugin_dialog::init())
        .manage(AppState::new())
        .invoke_handler(tauri::generate_handler![
            get_snapshot,
            start_service,
            stop_service,
            save_config,
            get_surrealdb_install_info,
            get_latest_surrealdb_version,
            install_surrealdb,
            create_arma_server_config,
            read_text_file,
            write_text_file
        ])
        .run(tauri::generate_context!())
        .expect("failed to run Forge Host");
}

impl AppState {
    fn new() -> Self {
        let config_path = locate_config_path();
        let config = load_config(&config_path)
            .or_else(|_| load_example_config())
            .unwrap_or_else(|error| {
                eprintln!("Failed to load Forge Host config: {error}");
                default_config()
            });

        if !config_path.exists() {
            eprintln!(
                "Forge Host config not found; using defaults until saved to {}",
                config_path.display()
            );
        }

        let config = Arc::new(Mutex::new(config));
        let logs = Arc::new(Mutex::new(VecDeque::new()));
        let config_dir = config_path
            .parent()
            .map(Path::to_path_buf)
            .unwrap_or_else(|| PathBuf::from("."));
        spawn_file_log_follower(Arc::clone(&config), config_dir, Arc::clone(&logs));

        Self {
            config_path,
            config,
            processes: Mutex::new(Processes::default()),
            logs,
            webapi_stopping: AtomicBool::new(false),
        }
    }
}

fn load_example_config() -> Result<HostConfig, String> {
    if let Some(repo_root) = find_repo_root() {
        let example = repo_root
            .join("bin")
            .join("host")
            .join("config.example.toml");
        return load_config(&example);
    }

    Err("No Forge Host example config found".to_string())
}

#[tauri::command]
async fn get_snapshot(state: tauri::State<'_, AppState>) -> Result<HostSnapshot, String> {
    snapshot(&state).await
}

/// The current state of every service. Checks forge-webapi's `/health`
/// first, without holding any lock across the request.
async fn snapshot(state: &AppState) -> Result<HostSnapshot, String> {
    let config = current_config(state)?;
    let api_health = check_api_health(&config.api).await;
    let config_dir = config_dir(state);
    let mut processes = state
        .processes
        .lock()
        .map_err(|_| "Process lock poisoned".to_string())?;

    // Docker containers started outside Host (or before it opened) still get
    // their logs followed once the API answers.
    if config.webapi.mode == WebApiMode::Docker
        && api_health.reachable
        && !state.webapi_stopping.load(Ordering::SeqCst)
        && webapi_problem(&config, &config_dir).is_none()
    {
        let follower_alive = processes
            .webapi
            .as_mut()
            .is_some_and(|managed| matches!(managed.child.try_wait(), Ok(None)));
        if !follower_alive {
            processes.webapi = None;
            if let Ok(folder) = webapi_folder(&config, &config_dir) {
                processes.webapi = follow_docker_logs(&folder, &state.logs);
            }
        }
    }

    let mut statuses = Vec::new();
    if config.webapi.mode == WebApiMode::Local {
        statuses.push(service_status(
            ServiceKind::SurrealDb,
            &config.surrealdb,
            &mut processes,
        ));
    }
    statuses.push(webapi_status(
        &config,
        &config_dir,
        &mut processes,
        &api_health,
    ));
    statuses.push(service_status(
        ServiceKind::Icom,
        &config.icom,
        &mut processes,
    ));
    statuses.push(service_status(
        ServiceKind::Arma,
        &config.arma,
        &mut processes,
    ));

    Ok(HostSnapshot {
        config_path: state.config_path.display().to_string(),
        config,
        statuses,
        logs: read_logs(&state.logs),
    })
}

fn current_config(state: &AppState) -> Result<HostConfig, String> {
    state
        .config
        .lock()
        .map(|config| config.clone())
        .map_err(|_| "Config lock poisoned".to_string())
}

fn config_dir(state: &AppState) -> PathBuf {
    state
        .config_path
        .parent()
        .map(Path::to_path_buf)
        .unwrap_or_else(|| PathBuf::from("."))
}

#[tauri::command]
async fn start_service(
    name: String,
    state: tauri::State<'_, AppState>,
) -> Result<HostSnapshot, String> {
    let kind = ServiceKind::from_name(&name)?;
    let config = current_config(&state)?;

    match kind {
        ServiceKind::WebApi => start_webapi(&state, &config).await?,
        ServiceKind::SurrealDb => {
            if config.webapi.mode != WebApiMode::Local {
                return Err(
                    "Forge Host runs SurrealDB only in Local mode; Docker runs its own and an External API brings its own."
                        .to_string(),
                );
            }
            // Same credentials as the API, from the forge-webapi .env,
            // passed as SURREAL_USER / SURREAL_PASS so they are neither
            // stored in config.toml nor visible on the command line.
            let folder = webapi_folder(&config, &config_dir(&state))?;
            let env = read_api_env(&folder)?;
            let credentials = vec![
                (
                    "SURREAL_USER".to_string(),
                    env_value(&env, "SURREAL_USER")
                        .unwrap_or("root")
                        .to_string(),
                ),
                (
                    "SURREAL_PASS".to_string(),
                    env_value(&env, "SURREAL_PASSWORD")
                        .unwrap_or_default()
                        .to_string(),
                ),
            ];
            let args = strip_credential_args(&config.surrealdb.args);
            start_process(&state, kind, &config.surrealdb, &args, &credentials)?;
        }
        ServiceKind::Icom => start_process(&state, kind, &config.icom, &config.icom.args, &[])?,
        ServiceKind::Arma => start_process(&state, kind, &config.arma, &config.arma.args, &[])?,
    }

    snapshot(&state).await
}

/// Starts a managed process, piping its output into the log panel. Does
/// nothing when it is already running.
fn start_process(
    state: &AppState,
    kind: ServiceKind,
    service: &ServiceConfig,
    args: &[String],
    envs: &[(String, String)],
) -> Result<(), String> {
    if !service.enabled {
        return Err(format!("{} is disabled in host config", kind.name()));
    }
    if !matches!(kind, ServiceKind::SurrealDb) && service.command.trim().is_empty() {
        return Err(format!("{} command is empty", kind.name()));
    }

    let mut processes = state
        .processes
        .lock()
        .map_err(|_| "Process lock poisoned".to_string())?;
    if process_slot(kind, &mut processes).is_some() {
        return Ok(());
    }

    let working_dir = resolve_optional_path(&config_dir(state), &service.working_dir);
    let command_name = effective_service_command(kind, service);
    let command_path = resolve_command(&working_dir, &command_name);
    validate_service_command(kind, &command_path)?;

    append_log(
        &state.logs,
        format!(
            "[{}] starting: {} {}",
            kind.name(),
            command_path.display(),
            args.join(" ")
        ),
    );

    let mut command = Command::new(&command_path);
    command
        .args(args)
        .current_dir(&working_dir)
        .envs(envs.iter().cloned());
    let child = spawn_logged(kind, &mut command, &state.logs)
        .map_err(|error| format!("Failed to start {}: {}", kind.name(), error))?;
    *process_slot(kind, &mut processes) = Some(ManagedProcess { child });
    Ok(())
}

/// Spawns a command with stdout and stderr piped into the log panel.
fn spawn_logged(
    kind: ServiceKind,
    command: &mut Command,
    logs: &Arc<Mutex<VecDeque<String>>>,
) -> std::io::Result<Child> {
    command.stdout(Stdio::piped()).stderr(Stdio::piped());
    hide_child_console(command);
    let mut child = command.spawn()?;
    if let Some(stdout) = child.stdout.take() {
        pipe_logs(kind, "out", stdout, Arc::clone(logs));
    }
    if let Some(stderr) = child.stderr.take() {
        pipe_logs(kind, "err", stderr, Arc::clone(logs));
    }
    Ok(child)
}

#[tauri::command]
async fn stop_service(
    name: String,
    state: tauri::State<'_, AppState>,
) -> Result<HostSnapshot, String> {
    let kind = ServiceKind::from_name(&name)?;
    if matches!(kind, ServiceKind::WebApi) {
        let config = current_config(&state)?;
        stop_webapi(&state, &config).await?;
    } else {
        stop_process(&state, kind)?;
    }
    snapshot(&state).await
}

fn stop_process(state: &AppState, kind: ServiceKind) -> Result<(), String> {
    let mut processes = state
        .processes
        .lock()
        .map_err(|_| "Process lock poisoned".to_string())?;
    if let Some(mut managed) = process_slot(kind, &mut processes).take() {
        append_log(&state.logs, format!("[{}] stopping", kind.name()));
        managed
            .child
            .kill()
            .map_err(|error| format!("Failed to stop {}: {}", kind.name(), error))?;
        let _ = managed.child.wait();
    }
    Ok(())
}

#[tauri::command]
async fn save_config(
    config: HostConfig,
    state: tauri::State<'_, AppState>,
) -> Result<HostSnapshot, String> {
    let text = toml::to_string_pretty(&config)
        .map_err(|error| format!("Failed to serialize config: {error}"))?;
    fs::write(&state.config_path, text)
        .map_err(|error| format!("Failed to write config: {error}"))?;
    *state
        .config
        .lock()
        .map_err(|_| "Config lock poisoned".to_string())? = config;
    append_log(
        &state.logs,
        format!("[host] saved config to {}", state.config_path.display()),
    );
    snapshot(&state).await
}

#[tauri::command]
fn get_surrealdb_install_info() -> Result<SurrealDbInstallInfo, String> {
    let path = find_surreal_executable();
    let version = path.as_ref().and_then(|path| surreal_version(path).ok());

    Ok(SurrealDbInstallInfo {
        installed: path.is_some(),
        version,
        path: path.map(|path| path.display().to_string()),
        latest: None,
    })
}

#[tauri::command]
async fn get_latest_surrealdb_version() -> Result<String, String> {
    latest_surreal_version().await
}

#[tauri::command]
async fn install_surrealdb(
    version: String,
    state: tauri::State<'_, AppState>,
) -> Result<SurrealDbInstallInfo, String> {
    let target = normalize_surreal_version(&version)?;
    let resolved_version = resolve_surreal_version(&target).await?;
    let install_path = surreal_install_path()?;
    let install_dir = install_path
        .parent()
        .ok_or_else(|| "Unable to resolve SurrealDB install directory".to_string())?;

    fs::create_dir_all(install_dir)
        .map_err(|error| format!("Failed to create SurrealDB install directory: {error}"))?;

    append_log(
        &state.logs,
        format!(
            "[surrealdb] installing {resolved_version} to {}",
            install_path.display()
        ),
    );

    let download_url = surreal_download_url(&resolved_version)?;
    let bytes = reqwest::get(&download_url)
        .await
        .map_err(|error| format!("Failed to download SurrealDB: {error}"))?
        .error_for_status()
        .map_err(|error| format!("SurrealDB download failed: {error}"))?
        .bytes()
        .await
        .map_err(|error| format!("Failed to read SurrealDB download: {error}"))?;

    install_surreal_binary(&bytes, &install_path)?;
    ensure_surreal_on_user_path(install_dir)?;

    let info = get_surrealdb_install_info()?;
    append_log(
        &state.logs,
        format!(
            "[surrealdb] installed {}",
            info.version.as_deref().unwrap_or("SurrealDB")
        ),
    );
    Ok(info)
}

#[cfg(windows)]
fn hide_child_console(command: &mut Command) {
    command.creation_flags(CREATE_NO_WINDOW);
}

#[cfg(not(windows))]
fn hide_child_console(_command: &mut Command) {}

#[tauri::command]
fn create_arma_server_config(path: String, template: String) -> Result<(), String> {
    let path = PathBuf::from(path);
    if path.exists() {
        return Err(format!("Config file already exists: {}", path.display()));
    }

    if let Some(parent) = path.parent() {
        fs::create_dir_all(parent)
            .map_err(|error| format!("Failed to create config directory: {error}"))?;
    }

    let content = arma_config_template(&template)?;

    fs::write(&path, content).map_err(|error| format!("Failed to write server config: {error}"))
}

#[tauri::command]
fn read_text_file(path: String) -> Result<String, String> {
    fs::read_to_string(&path).map_err(|error| format!("Failed to read {path}: {error}"))
}

#[tauri::command]
fn write_text_file(path: String, content: String) -> Result<(), String> {
    fs::write(&path, content).map_err(|error| format!("Failed to write {path}: {error}"))
}

fn normalize_surreal_version(value: &str) -> Result<String, String> {
    let trimmed = value.trim();
    if trimmed.eq_ignore_ascii_case("latest") {
        return Ok("latest".to_string());
    }
    if trimmed.chars().all(|character| character.is_ascii_digit()) {
        return Ok(trimmed.to_string());
    }
    let without_v = trimmed.strip_prefix('v').unwrap_or(trimmed);
    let parts: Vec<&str> = without_v.split('.').collect();
    if parts.len() == 3
        && parts.iter().all(|part| {
            !part.is_empty() && part.chars().all(|character| character.is_ascii_digit())
        })
    {
        return Ok(format!("v{without_v}"));
    }

    Err(format!(
        "Unsupported SurrealDB version '{value}'. Use a major version like '3', an exact version like 'v3.1.2', or 'latest'."
    ))
}

async fn latest_surreal_version() -> Result<String, String> {
    reqwest::get(SURREAL_VERSION_URL)
        .await
        .map_err(|error| format!("Failed to check latest SurrealDB version: {error}"))?
        .error_for_status()
        .map_err(|error| format!("SurrealDB version lookup failed: {error}"))?
        .text()
        .await
        .map(|text| text.trim().to_string())
        .map_err(|error| format!("Failed to read latest SurrealDB version: {error}"))
}

async fn resolve_surreal_version(target: &str) -> Result<String, String> {
    if target == "latest" {
        return latest_surreal_version().await;
    }

    if target.chars().all(|character| character.is_ascii_digit()) {
        let latest = latest_surreal_version().await?;
        if latest
            .trim_start_matches('v')
            .starts_with(&format!("{target}."))
        {
            return Ok(latest);
        }
        return Err(format!(
            "Latest SurrealDB is {latest}, not {target}.x. Enter an exact version or use latest after confirming compatibility."
        ));
    }

    Ok(target.to_string())
}

fn surreal_download_url(version: &str) -> Result<String, String> {
    Ok(format!(
        "{SURREAL_DOWNLOAD_BASE_URL}/{version}/surreal-{version}.{}",
        surreal_download_suffix()?
    ))
}

fn surreal_download_suffix() -> Result<&'static str, String> {
    match (std::env::consts::OS, std::env::consts::ARCH) {
        ("windows", "x86_64") => Ok("windows-amd64.exe"),
        ("linux", "x86_64") => Ok("linux-amd64.tgz"),
        ("macos", "x86_64") => Ok("darwin-amd64.tgz"),
        ("macos", "aarch64") => Ok("darwin-arm64.tgz"),
        (os, arch) => Err(format!(
            "SurrealDB in-app install is not configured for {os}-{arch}"
        )),
    }
}

#[cfg(windows)]
fn install_surreal_binary(bytes: &[u8], install_path: &Path) -> Result<(), String> {
    fs::write(install_path, bytes).map_err(|error| format!("Failed to write surreal.exe: {error}"))
}

#[cfg(not(windows))]
fn install_surreal_binary(bytes: &[u8], install_path: &Path) -> Result<(), String> {
    use flate2::read::GzDecoder;
    use std::io::Cursor;
    use std::os::unix::fs::PermissionsExt;
    use tar::Archive;

    let decoder = GzDecoder::new(Cursor::new(bytes));
    let mut archive = Archive::new(decoder);
    for entry in archive
        .entries()
        .map_err(|error| format!("Failed to read SurrealDB archive: {error}"))?
    {
        let mut entry =
            entry.map_err(|error| format!("Failed to read SurrealDB archive entry: {error}"))?;
        let path = entry
            .path()
            .map_err(|error| format!("Failed to read SurrealDB archive path: {error}"))?;
        if path
            .file_name()
            .and_then(|name| name.to_str())
            .is_some_and(|name| name == "surreal")
        {
            entry
                .unpack(install_path)
                .map_err(|error| format!("Failed to write SurrealDB executable: {error}"))?;
            let mut permissions = fs::metadata(install_path)
                .map_err(|error| format!("Failed to inspect SurrealDB executable: {error}"))?
                .permissions();
            permissions.set_mode(0o755);
            fs::set_permissions(install_path, permissions).map_err(|error| {
                format!("Failed to mark SurrealDB executable runnable: {error}")
            })?;
            return Ok(());
        }
    }

    Err("SurrealDB archive did not contain a surreal executable".to_string())
}

fn surreal_install_path() -> Result<PathBuf, String> {
    if let Some(existing) = find_surreal_executable() {
        return Ok(existing);
    }

    #[cfg(windows)]
    {
        let base = std::env::var_os("LOCALAPPDATA")
            .map(PathBuf::from)
            .or_else(|| std::env::var_os("USERPROFILE").map(PathBuf::from))
            .ok_or_else(|| "Unable to resolve LOCALAPPDATA for SurrealDB install".to_string())?;
        Ok(base.join("SurrealDB").join("surreal.exe"))
    }

    #[cfg(not(windows))]
    {
        let home = std::env::var_os("HOME")
            .map(PathBuf::from)
            .ok_or_else(|| "Unable to resolve HOME for SurrealDB install".to_string())?;
        Ok(home.join(".surrealdb").join("bin").join("surreal"))
    }
}

fn find_surreal_executable() -> Option<PathBuf> {
    find_executable_on_path(surreal_executable_name())
        .or_else(|| default_surreal_install_path().filter(|path| path.exists()))
}

fn default_surreal_install_path() -> Option<PathBuf> {
    #[cfg(windows)]
    {
        std::env::var_os("LOCALAPPDATA")
            .map(PathBuf::from)
            .or_else(|| std::env::var_os("USERPROFILE").map(PathBuf::from))
            .map(|base| base.join("SurrealDB").join("surreal.exe"))
    }

    #[cfg(not(windows))]
    {
        std::env::var_os("HOME")
            .map(PathBuf::from)
            .map(|home| home.join(".surrealdb").join("bin").join("surreal"))
    }
}

fn surreal_executable_name() -> &'static str {
    if cfg!(windows) {
        "surreal.exe"
    } else {
        "surreal"
    }
}

fn find_executable_on_path(executable: &str) -> Option<PathBuf> {
    let paths = std::env::var_os("PATH")?;
    std::env::split_paths(&paths)
        .map(|path| path.join(executable))
        .find(|path| path.is_file())
}

fn surreal_version(path: &Path) -> Result<String, String> {
    let mut command = Command::new(path);
    command.arg("version");
    hide_child_console(&mut command);
    let output = command
        .output()
        .map_err(|error| format!("Failed to run {} version: {error}", path.display()))?;
    if !output.status.success() {
        return Err(format!(
            "Failed to read SurrealDB version from {}",
            path.display()
        ));
    }

    let text = String::from_utf8_lossy(&output.stdout).trim().to_string();
    Ok(text)
}

#[cfg(windows)]
fn ensure_surreal_on_user_path(install_dir: &Path) -> Result<(), String> {
    let current_path = std::env::var_os("PATH").unwrap_or_default();
    let mut path_parts: Vec<PathBuf> = std::env::split_paths(&current_path).collect();
    if !path_parts.iter().any(|path| path == install_dir) {
        path_parts.insert(0, install_dir.to_path_buf());
        let joined = std::env::join_paths(path_parts)
            .map_err(|error| format!("Failed to update process PATH: {error}"))?;
        unsafe {
            std::env::set_var("PATH", joined);
        }
    }

    let install_dir_text = install_dir.display().to_string();
    let script = format!(
        "$dir = '{}'; $path = [Environment]::GetEnvironmentVariable('Path', 'User'); if (($path -split ';') -notcontains $dir) {{ [Environment]::SetEnvironmentVariable('Path', (($dir, $path) -join ';').Trim(';'), 'User') }}",
        install_dir_text.replace('\'', "''")
    );
    let mut command = Command::new("powershell");
    command.args([
        "-NoProfile",
        "-ExecutionPolicy",
        "Bypass",
        "-Command",
        &script,
    ]);
    hide_child_console(&mut command);
    let output = command
        .output()
        .map_err(|error| format!("Failed to update user PATH: {error}"))?;
    if output.status.success() || output.status.code().is_none() {
        Ok(())
    } else {
        Err(format!(
            "Failed to update user PATH: {}",
            String::from_utf8_lossy(&output.stderr)
        ))
    }
}

#[cfg(not(windows))]
fn ensure_surreal_on_user_path(_install_dir: &Path) -> Result<(), String> {
    Ok(())
}

fn arma_config_template(template: &str) -> Result<&'static str, String> {
    match template {
        "basic" => Ok(include_str!("../../basic.example.cfg")),
        "server" | "" => Ok(include_str!("../../server.example.cfg")),
        other => Err(format!("Unknown Arma config template '{other}'")),
    }
}

fn process_slot<'a>(
    kind: ServiceKind,
    processes: &'a mut Processes,
) -> &'a mut Option<ManagedProcess> {
    match kind {
        ServiceKind::WebApi => &mut processes.webapi,
        ServiceKind::SurrealDb => &mut processes.surrealdb,
        ServiceKind::Icom => &mut processes.icom,
        ServiceKind::Arma => &mut processes.arma,
    }
}

fn service_status(
    kind: ServiceKind,
    config: &ServiceConfig,
    processes: &mut Processes,
) -> ServiceStatus {
    let slot = process_slot(kind, processes);
    let running = match slot {
        Some(managed) => match managed.child.try_wait() {
            Ok(Some(_)) => {
                *slot = None;
                false
            }
            Ok(None) => true,
            Err(_) => false,
        },
        None => false,
    };
    let pid = slot.as_ref().map(|managed| managed.child.id());

    let (healthy, ping_ms) = if matches!(kind, ServiceKind::Icom | ServiceKind::Arma) {
        if running {
            (true, Some(0))
        } else {
            (false, None)
        }
    } else {
        check_health(&config.health_host, config.health_port)
    };

    ServiceStatus {
        name: kind.name().to_string(),
        enabled: config.enabled,
        configured: matches!(kind, ServiceKind::SurrealDb) || !config.command.trim().is_empty(),
        running,
        healthy,
        ping_ms,
        pid,
        command: effective_service_command(kind, config),
        health: format!("{}:{}", config.health_host, config.health_port),
        managed: true,
        detail: format!("{}:{}", config.health_host, config.health_port),
    }
}

fn effective_service_command(kind: ServiceKind, config: &ServiceConfig) -> String {
    match kind {
        ServiceKind::SurrealDb => find_surreal_executable()
            .map(|path| path.display().to_string())
            .unwrap_or_else(|| "surreal".to_string()),
        ServiceKind::WebApi | ServiceKind::Icom | ServiceKind::Arma => config.command.clone(),
    }
}

// ---------------------------------------------------------------------------
// forge-webapi
// ---------------------------------------------------------------------------

/// What `GET <base_url>/health` said. The API answers 200 while it is up even
/// when SurrealDB is down; `database` reports that separately.
#[derive(Debug, Default)]
struct ApiHealth {
    reachable: bool,
    ok: bool,
    database: Option<String>,
    ping_ms: Option<u32>,
}

async fn check_api_health(api: &ExtensionApiConfig) -> ApiHealth {
    let url = format!("{}/health", api.base_url.trim().trim_end_matches('/'));
    let Ok(client) = reqwest::Client::builder()
        .timeout(Duration::from_millis(1500))
        .build()
    else {
        return ApiHealth::default();
    };
    let started = Instant::now();
    let Ok(response) = client.get(&url).send().await else {
        return ApiHealth::default();
    };
    let ping_ms = u32::try_from(started.elapsed().as_millis())
        .unwrap_or(u32::MAX)
        .max(1);
    let success = response.status().is_success();
    let body: serde_json::Value = response
        .text()
        .await
        .ok()
        .and_then(|text| serde_json::from_str(&text).ok())
        .unwrap_or_default();
    parse_api_health(success, &body, ping_ms)
}

fn parse_api_health(success: bool, body: &serde_json::Value, ping_ms: u32) -> ApiHealth {
    ApiHealth {
        reachable: true,
        ok: success && body["status"].as_str() == Some("ok"),
        database: body["database"].as_str().map(str::to_string),
        ping_ms: Some(ping_ms),
    }
}

fn api_health_detail(health: &ApiHealth) -> String {
    if !health.reachable {
        return "API not reachable".to_string();
    }
    format!(
        "API {} · database {}",
        if health.ok { "ok" } else { "error" },
        health.database.as_deref().unwrap_or("unknown")
    )
}

fn webapi_status(
    config: &HostConfig,
    config_dir: &Path,
    processes: &mut Processes,
    health: &ApiHealth,
) -> ServiceStatus {
    let slot = &mut processes.webapi;
    let process_alive = match slot {
        Some(managed) => match managed.child.try_wait() {
            Ok(None) => true,
            _ => {
                *slot = None;
                false
            }
        },
        None => false,
    };
    let pid = slot.as_ref().map(|managed| managed.child.id());
    let base_url = config.api.base_url.trim().trim_end_matches('/').to_string();
    let problem = webapi_problem(config, config_dir);

    let (managed, running, pid, command) = match config.webapi.mode {
        WebApiMode::External => (false, health.reachable, None, base_url.clone()),
        WebApiMode::Docker => (
            true,
            health.reachable,
            None,
            format!("docker compose · {}", display_folder(config, config_dir)),
        ),
        WebApiMode::Local => (
            true,
            process_alive,
            pid,
            webapi_folder(config, config_dir)
                .map(|folder| {
                    resolve_command(&folder, &config.webapi.api_command)
                        .display()
                        .to_string()
                })
                .unwrap_or_else(|_| config.webapi.api_command.clone()),
        ),
    };

    let detail = match &problem {
        Some(problem) if !running => problem.clone(),
        _ => api_health_detail(health),
    };

    ServiceStatus {
        name: ServiceKind::WebApi.name().to_string(),
        enabled: true,
        configured: problem.is_none(),
        running,
        healthy: health.ok,
        ping_ms: health.ping_ms,
        pid,
        command,
        health: format!("{base_url}/health"),
        managed,
        detail,
    }
}

fn display_folder(config: &HostConfig, config_dir: &Path) -> String {
    webapi_folder(config, config_dir)
        .map(|folder| folder.display().to_string())
        .unwrap_or_else(|_| "folder not set".to_string())
}

/// What stops the API from being started in the current mode, if anything.
fn webapi_problem(config: &HostConfig, config_dir: &Path) -> Option<String> {
    if config.api.base_url.trim().is_empty() {
        return Some("Set the API URL".to_string());
    }
    if config.webapi.mode == WebApiMode::External {
        return None;
    }
    let folder = match webapi_folder(config, config_dir) {
        Ok(folder) => folder,
        Err(error) => return Some(error),
    };
    if config.webapi.mode == WebApiMode::Docker {
        if docker_executable().is_none() {
            return Some("Docker not found".to_string());
        }
        if !folder.join("docker-compose.yml").is_file() {
            return Some(format!("No docker-compose.yml in {}", folder.display()));
        }
    } else {
        let command = resolve_command(&folder, &config.webapi.api_command);
        let found = if command.components().count() > 1 {
            command.is_file()
        } else {
            find_executable_on_path(&config.webapi.api_command).is_some()
        };
        if !found {
            return Some(format!("forge-api not found: {}", command.display()));
        }
    }
    read_api_env(&folder).err()
}

fn webapi_folder(config: &HostConfig, config_dir: &Path) -> Result<PathBuf, String> {
    let folder = config.webapi.folder.trim();
    if folder.is_empty() {
        return Err("Set the forge-webapi folder".to_string());
    }
    let folder = resolve_optional_path(config_dir, folder);
    if !folder.is_dir() {
        return Err(format!(
            "forge-webapi folder not found: {}",
            folder.display()
        ));
    }
    Ok(folder)
}

/// Reads `<folder>/.env`, which must set SURREAL_PASSWORD. The values are
/// only passed to the processes Host starts; they are never stored or logged.
fn read_api_env(folder: &Path) -> Result<Vec<(String, String)>, String> {
    let path = folder.join(".env");
    let text = fs::read_to_string(&path).map_err(|_| {
        format!(
            "No .env in {} (copy .env.example and set SURREAL_PASSWORD)",
            folder.display()
        )
    })?;
    let env = parse_env(&text);
    match env_value(&env, "SURREAL_PASSWORD") {
        Some(password) if !password.is_empty() && !password.starts_with("change-me") => Ok(env),
        _ => Err("SURREAL_PASSWORD is not set in .env".to_string()),
    }
}

/// `KEY=value` lines; blank lines and `#` comments are skipped and matching
/// quotes around a value are removed.
fn parse_env(text: &str) -> Vec<(String, String)> {
    text.lines()
        .filter_map(|line| {
            let line = line.trim();
            if line.is_empty() || line.starts_with('#') {
                return None;
            }
            let line = line.strip_prefix("export ").unwrap_or(line);
            let (key, value) = line.split_once('=')?;
            let value = value.trim();
            let value = value
                .strip_prefix('"')
                .and_then(|value| value.strip_suffix('"'))
                .or_else(|| {
                    value
                        .strip_prefix('\'')
                        .and_then(|value| value.strip_suffix('\''))
                })
                .unwrap_or(value);
            Some((key.trim().to_string(), value.to_string()))
        })
        .collect()
}

fn env_value<'a>(env: &'a [(String, String)], key: &str) -> Option<&'a str> {
    env.iter()
        .rev()
        .find(|(name, _)| name == key)
        .map(|(_, value)| value.as_str())
}

/// Drops `--user`/`--pass` (and `-u`/`-p`) with their values, so the
/// credentials from .env are the ones SurrealDB uses.
fn strip_credential_args(args: &[String]) -> Vec<String> {
    let mut kept = Vec::new();
    let mut skip_next = false;
    for arg in args {
        if skip_next {
            skip_next = false;
            continue;
        }
        match arg.as_str() {
            "--user" | "--pass" | "-u" | "-p" => skip_next = true,
            other if other.starts_with("--user=") || other.starts_with("--pass=") => {}
            _ => kept.push(arg.clone()),
        }
    }
    kept
}

/// The port in `[api] base_url`, so a Local API listens where the Arma
/// extension looks for it.
fn api_port(base_url: &str) -> u16 {
    let trimmed = base_url.trim();
    let (default_port, rest) = if let Some(rest) = trimmed.strip_prefix("https://") {
        (443, rest)
    } else {
        (80, trimmed.strip_prefix("http://").unwrap_or(trimmed))
    };
    let authority = rest.split('/').next().unwrap_or_default();
    authority
        .rsplit_once(':')
        .and_then(|(_, port)| port.parse().ok())
        .unwrap_or(default_port)
}

fn docker_executable() -> Option<PathBuf> {
    find_executable_on_path(if cfg!(windows) {
        "docker.exe"
    } else {
        "docker"
    })
}

fn docker_compose(folder: &Path, args: &[&str]) -> Result<Command, String> {
    let docker = docker_executable().ok_or_else(|| "Docker not found".to_string())?;
    let mut command = Command::new(docker);
    command.arg("compose").args(args).current_dir(folder);
    Ok(command)
}

/// Runs a command to completion, logging its output; an error carries the
/// last line it printed.
fn run_logged(
    mut command: Command,
    label: &str,
    logs: &Arc<Mutex<VecDeque<String>>>,
) -> Result<(), String> {
    hide_child_console(&mut command);
    let output = command
        .output()
        .map_err(|error| format!("Failed to run {label}: {error}"))?;
    let text = format!(
        "{}{}",
        String::from_utf8_lossy(&output.stdout),
        String::from_utf8_lossy(&output.stderr)
    );
    let mut last = String::new();
    for line in text.lines().filter(|line| !line.trim().is_empty()) {
        append_log(logs, format!("[{label}] {line}"));
        last = line.trim().to_string();
    }
    if output.status.success() {
        Ok(())
    } else {
        Err(format!("{label} failed: {last}"))
    }
}

async fn start_webapi(state: &AppState, config: &HostConfig) -> Result<(), String> {
    let config_dir = config_dir(state);
    if config.webapi.mode == WebApiMode::External {
        return Err(
            "The Forge API runs externally; Host only checks it. Start it where it is hosted."
                .to_string(),
        );
    }
    if let Some(problem) = webapi_problem(config, &config_dir) {
        return Err(problem);
    }
    let folder = webapi_folder(config, &config_dir)?;

    match config.webapi.mode {
        WebApiMode::External => Ok(()),
        WebApiMode::Docker => {
            append_log(
                &state.logs,
                format!("[webapi] docker compose up -d in {}", folder.display()),
            );
            let command = docker_compose(&folder, &["up", "-d"])?;
            let logs = Arc::clone(&state.logs);
            tauri::async_runtime::spawn_blocking(move || {
                run_logged(command, "webapi:compose", &logs)
            })
            .await
            .map_err(|error| format!("docker compose did not finish: {error}"))??;

            // Follow the containers' logs in the log panel.
            let mut processes = state
                .processes
                .lock()
                .map_err(|_| "Process lock poisoned".to_string())?;
            if let Some(mut previous) = processes.webapi.take() {
                let _ = previous.child.kill();
                let _ = previous.child.wait();
            }
            processes.webapi = follow_docker_logs(&folder, &state.logs);
            Ok(())
        }
        WebApiMode::Local => {
            let mut processes = state
                .processes
                .lock()
                .map_err(|_| "Process lock poisoned".to_string())?;
            if processes.webapi.is_some() {
                return Ok(());
            }
            let env = read_api_env(&folder)?;
            let command_path = resolve_command(&folder, &config.webapi.api_command);
            let bind = format!("0.0.0.0:{}", api_port(&config.api.base_url));
            let endpoint = format!(
                "{}:{}",
                config.surrealdb.health_host, config.surrealdb.health_port
            );
            append_log(
                &state.logs,
                format!(
                    "[webapi] starting: {} (listening on {bind}, SurrealDB at {endpoint})",
                    command_path.display()
                ),
            );
            let mut command = Command::new(&command_path);
            command
                .current_dir(&folder)
                .envs(env)
                .env("SURREAL_ENDPOINT", endpoint)
                .env("FORGE_API_BIND", bind);
            let child = spawn_logged(ServiceKind::WebApi, &mut command, &state.logs)
                .map_err(|error| format!("Failed to start forge-api: {error}"))?;
            processes.webapi = Some(ManagedProcess { child });
            Ok(())
        }
    }
}

/// `docker compose down`, after stopping the log follower (killing a process
/// would leave the containers running).
async fn stop_docker(state: &AppState, config: &HostConfig) -> Result<(), String> {
    // Stop following the log first, then take the stack down
    // (killing a process would leave the containers running).
    let follower = state
        .processes
        .lock()
        .ok()
        .and_then(|mut processes| processes.webapi.take());
    if let Some(mut follower) = follower {
        let _ = follower.child.kill();
        let _ = follower.child.wait();
    }
    let folder = webapi_folder(config, &config_dir(state))?;
    append_log(
        &state.logs,
        format!("[webapi] docker compose down in {}", folder.display()),
    );
    let command = docker_compose(&folder, &["down"])?;
    let logs = Arc::clone(&state.logs);
    tauri::async_runtime::spawn_blocking(move || run_logged(command, "webapi:compose", &logs))
        .await
        .map_err(|error| format!("docker compose did not finish: {error}"))?
}

async fn stop_webapi(state: &AppState, config: &HostConfig) -> Result<(), String> {
    match config.webapi.mode {
        WebApiMode::External => {
            Err("The Forge API runs externally; stop it where it is hosted.".to_string())
        }
        WebApiMode::Local => stop_process(state, ServiceKind::WebApi),
        WebApiMode::Docker => {
            state.webapi_stopping.store(true, Ordering::SeqCst);
            let result = stop_docker(state, config).await;
            state.webapi_stopping.store(false, Ordering::SeqCst);
            result
        }
    }
}

/// Follows every container's log (`api` and `surrealdb`), starting with
/// the last 20 lines. Lines keep compose's `service-1 |` prefix.
fn follow_docker_logs(
    folder: &Path,
    logs: &Arc<Mutex<VecDeque<String>>>,
) -> Option<ManagedProcess> {
    let mut command = docker_compose(folder, &["logs", "-f", "--no-color", "--tail", "20"]).ok()?;
    match spawn_logged(ServiceKind::WebApi, &mut command, logs) {
        Ok(child) => Some(ManagedProcess { child }),
        Err(error) => {
            append_log(logs, format!("[webapi] cannot follow docker logs: {error}"));
            None
        }
    }
}

// ---------------------------------------------------------------------------
// Log files: the Arma server RPT and the Forge extension logs
// ---------------------------------------------------------------------------

/// A group of log files to follow, tagged in the Logs tab.
struct LogSource {
    dir: PathBuf,
    extension: &'static str,
    /// Follow only the newest file (the RPT is new on every server start).
    newest_only: bool,
}

/// Where the Arma server writes its logs, from `[arma]`: the RPT in the
/// `-profiles=` folder (or `%LOCALAPPDATA%\Arma 3` without one), and the
/// extension's `@forge_server\logs\*.log` under the Arma working directory.
fn arma_log_sources(config: &HostConfig, config_dir: &Path) -> Vec<LogSource> {
    let arma = &config.arma;
    if !arma.enabled || arma.working_dir.trim().is_empty() {
        return Vec::new();
    }
    let working_dir = resolve_optional_path(config_dir, &arma.working_dir);
    let profiles = arma
        .args
        .iter()
        .find_map(|arg| {
            let lower = arg.to_ascii_lowercase();
            lower
                .starts_with("-profiles=")
                .then(|| arg["-profiles=".len()..].trim_matches('"').to_string())
        })
        .map(|dir| resolve_optional_path(&working_dir, &dir))
        .or_else(|| std::env::var_os("LOCALAPPDATA").map(|dir| PathBuf::from(dir).join("Arma 3")));

    let mut sources = Vec::new();
    if let Some(dir) = profiles {
        sources.push(LogSource {
            dir,
            extension: "rpt",
            newest_only: true,
        });
    }
    sources.push(LogSource {
        dir: working_dir.join("@forge_server").join("logs"),
        extension: "log",
        newest_only: false,
    });
    sources
}

fn log_files(source: &LogSource) -> Vec<PathBuf> {
    let Ok(entries) = fs::read_dir(&source.dir) else {
        return Vec::new();
    };
    let mut files: Vec<(std::time::SystemTime, PathBuf)> = entries
        .filter_map(Result::ok)
        .map(|entry| entry.path())
        .filter(|path| {
            path.is_file()
                && path
                    .extension()
                    .is_some_and(|ext| ext.eq_ignore_ascii_case(source.extension))
        })
        .filter_map(|path| {
            let modified = fs::metadata(&path).and_then(|meta| meta.modified()).ok()?;
            Some((modified, path))
        })
        .collect();
    if source.newest_only {
        files.sort_by_key(|(modified, _)| std::cmp::Reverse(*modified));
        files.truncate(1);
    }
    files.into_iter().map(|(_, path)| path).collect()
}

/// The Logs tab tag for a file: `arma:rpt` for the RPT, `arma:<category>`
/// for an extension log such as `bank.log`.
fn log_file_tag(path: &Path) -> String {
    let is_rpt = path
        .extension()
        .is_some_and(|ext| ext.eq_ignore_ascii_case("rpt"));
    if is_rpt {
        return "arma:rpt".to_string();
    }
    let stem = path
        .file_stem()
        .map(|stem| stem.to_string_lossy().to_string())
        .unwrap_or_default();
    format!("arma:{stem}")
}

/// Polls the Arma log files and appends new lines to the Logs tab. Files
/// that existed when Host started show their last few lines; files that
/// appear later (a new RPT after a restart) are read from the start.
fn spawn_file_log_follower(
    config: Arc<Mutex<HostConfig>>,
    config_dir: PathBuf,
    logs: Arc<Mutex<VecDeque<String>>>,
) {
    std::thread::spawn(move || {
        let mut offsets: HashMap<PathBuf, u64> = HashMap::new();
        let mut first_pass = true;
        loop {
            let sources = match config.lock() {
                Ok(config) => arma_log_sources(&config, &config_dir),
                Err(_) => return,
            };
            let mut seen = Vec::new();
            for source in &sources {
                for path in log_files(source) {
                    let tag = log_file_tag(&path);
                    let offset = match offsets.get(&path) {
                        Some(offset) => *offset,
                        None if first_pass => backlog_offset(&path),
                        None => {
                            if source.newest_only {
                                append_log(&logs, format!("[{tag}] following {}", path.display()));
                            }
                            0
                        }
                    };
                    let next = read_new_lines(&path, offset, |line| {
                        append_log(&logs, format!("[{tag}] {line}"));
                    });
                    offsets.insert(path.clone(), next);
                    seen.push(path);
                }
            }
            // Forget files no longer followed (an older RPT), so they are
            // read from the start if they come back.
            offsets.retain(|path, _| seen.contains(path));
            first_pass = false;
            std::thread::sleep(FILE_LOG_POLL);
        }
    });
}

/// Where to start reading a file that existed before Host started: the
/// start of its last few lines.
fn backlog_offset(path: &Path) -> u64 {
    let Ok(mut file) = fs::File::open(path) else {
        return 0;
    };
    let Ok(len) = file.seek(SeekFrom::End(0)) else {
        return 0;
    };
    let start = len.saturating_sub(16 * 1024);
    let mut tail = Vec::new();
    if file.seek(SeekFrom::Start(start)).is_err() || file.read_to_end(&mut tail).is_err() {
        return len;
    }
    backlog_start(&tail, start, FILE_LOG_BACKLOG_LINES)
}

/// The file offset where the last `lines` complete lines of `tail` (which
/// starts at file offset `start`) begin.
fn backlog_start(tail: &[u8], start: u64, lines: usize) -> u64 {
    let mut newlines = 0;
    // Skip a trailing newline so it does not count as an empty line.
    let end = tail
        .len()
        .saturating_sub(usize::from(tail.last() == Some(&b'\n')));
    for index in (0..end).rev() {
        if tail[index] == b'\n' {
            newlines += 1;
            if newlines == lines {
                return start + index as u64 + 1;
            }
        }
    }
    start
}

/// Reads complete lines after `offset`, calling `emit` for each non-empty
/// one, and returns the offset after the last complete line. A file that got
/// shorter (truncated or replaced) is read again from the start.
fn read_new_lines(path: &Path, offset: u64, mut emit: impl FnMut(&str)) -> u64 {
    let Ok(mut file) = fs::File::open(path) else {
        return offset;
    };
    let Ok(len) = file.seek(SeekFrom::End(0)) else {
        return offset;
    };
    let offset = if len < offset { 0 } else { offset };
    if len == offset || file.seek(SeekFrom::Start(offset)).is_err() {
        return offset;
    }
    let mut buffer = Vec::new();
    if file
        .take(FILE_LOG_MAX_READ)
        .read_to_end(&mut buffer)
        .is_err()
    {
        return offset;
    }
    let Some(last_newline) = buffer.iter().rposition(|byte| *byte == b'\n') else {
        // No complete line yet, unless one line is longer than a whole read.
        if buffer.len() as u64 >= FILE_LOG_MAX_READ {
            emit(String::from_utf8_lossy(&buffer).trim_end());
            return offset + buffer.len() as u64;
        }
        return offset;
    };
    for line in String::from_utf8_lossy(&buffer[..last_newline]).lines() {
        let line = line.trim_end();
        if !line.is_empty() {
            emit(line);
        }
    }
    offset + last_newline as u64 + 1
}

fn check_health(host: &str, port: u16) -> (bool, Option<u32>) {
    let Ok(addr) = format!("{host}:{port}").parse::<SocketAddr>() else {
        return (false, None);
    };
    let started = Instant::now();
    match TcpStream::connect_timeout(&addr, Duration::from_millis(350)) {
        Ok(_) => {
            let elapsed_ms = started.elapsed().as_millis();
            let ping_ms = u32::try_from(elapsed_ms).unwrap_or(u32::MAX).max(1);
            (true, Some(ping_ms))
        }
        Err(_) => (false, None),
    }
}

fn pipe_logs<R>(
    kind: ServiceKind,
    stream_name: &'static str,
    reader: R,
    logs: Arc<Mutex<VecDeque<String>>>,
) where
    R: std::io::Read + Send + 'static,
{
    std::thread::spawn(move || {
        for line in BufReader::new(reader).lines() {
            match line {
                Ok(line) => {
                    append_log(&logs, format!("[{}:{}] {}", kind.name(), stream_name, line))
                }
                Err(error) => {
                    append_log(
                        &logs,
                        format!(
                            "[{}:{}] log read error: {}",
                            kind.name(),
                            stream_name,
                            error
                        ),
                    );
                    break;
                }
            }
        }
    });
}

fn append_log(logs: &Arc<Mutex<VecDeque<String>>>, line: String) {
    if let Ok(mut logs) = logs.lock() {
        if logs.len() >= LOG_LIMIT {
            logs.pop_front();
        }
        logs.push_back(line);
    }
}

fn read_logs(logs: &Arc<Mutex<VecDeque<String>>>) -> Vec<String> {
    logs.lock()
        .map(|logs| logs.iter().cloned().collect())
        .unwrap_or_default()
}

fn load_config(path: &Path) -> Result<HostConfig, String> {
    let text = fs::read_to_string(path).map_err(|error| error.to_string())?;
    toml::from_str(&text).map_err(|error| error.to_string())
}

fn locate_config_path() -> PathBuf {
    if let Some(repo_root) = find_repo_root() {
        return repo_root.join("config.toml");
    }

    let cwd_config = std::env::current_dir()
        .unwrap_or_else(|_| PathBuf::from("."))
        .join("config.toml");
    if cwd_config.exists() {
        return cwd_config;
    }

    std::env::current_exe()
        .ok()
        .and_then(|path| path.parent().map(|dir| dir.join("config.toml")))
        .unwrap_or(cwd_config)
}

fn find_repo_root() -> Option<PathBuf> {
    let mut candidates = Vec::new();
    if let Ok(cwd) = std::env::current_dir() {
        candidates.push(cwd);
    }
    if let Ok(exe) = std::env::current_exe() {
        if let Some(parent) = exe.parent() {
            candidates.push(parent.to_path_buf());
        }
    }

    for candidate in candidates {
        for ancestor in candidate.ancestors() {
            if ancestor.join("Cargo.toml").exists()
                && ancestor.join("bin").join("host").exists()
                && ancestor.join("arma").join("server").exists()
            {
                return Some(ancestor.to_path_buf());
            }
        }
    }

    None
}

fn resolve_optional_path(config_dir: &Path, path: &str) -> PathBuf {
    if path.trim().is_empty() {
        return config_dir.to_path_buf();
    }
    let path = PathBuf::from(path);
    if path.is_absolute() {
        path
    } else {
        config_dir.join(path)
    }
}

fn resolve_command(working_dir: &Path, command: &str) -> PathBuf {
    let command_path = PathBuf::from(command);
    if command_path.is_absolute() || command.contains('\\') || command.contains('/') {
        if command_path.is_absolute() {
            command_path
        } else {
            working_dir.join(command_path)
        }
    } else {
        command_path
    }
}

fn validate_service_command(kind: ServiceKind, command_path: &Path) -> Result<(), String> {
    if !matches!(kind, ServiceKind::Arma) {
        return Ok(());
    }

    let exe_name = command_path
        .file_name()
        .and_then(|name| name.to_str())
        .unwrap_or_default()
        .to_ascii_lowercase();

    if is_arma_server_executable(&exe_name) {
        return Ok(());
    }

    Err(format!(
        "Arma hosting must launch arma3server_x64.exe, not '{}'. Select the dedicated server executable.",
        command_path.display()
    ))
}

fn is_arma_server_executable(exe_name: &str) -> bool {
    exe_name.starts_with("arma3server")
}

fn default_config() -> HostConfig {
    HostConfig {
        server: IcomServerConfig::default(),
        api: ExtensionApiConfig::default(),
        webapi: WebApiConfig::default(),
        surrealdb: default_surrealdb_service(),
        icom: default_icom_service(),
        arma: default_arma_service(),
        extra: toml::Table::new(),
    }
}

fn default_surrealdb_service() -> ServiceConfig {
    ServiceConfig {
        enabled: true,
        command: "surreal".to_string(),
        // No --user/--pass: Local mode passes the forge-webapi .env
        // credentials as SURREAL_USER / SURREAL_PASS.
        args: vec![
            "start".to_string(),
            "--bind".to_string(),
            "127.0.0.1:8000".to_string(),
            "surrealkv://forge.db".to_string(),
        ],
        working_dir: "arma/server/surrealdb".to_string(),
        health_host: "127.0.0.1".to_string(),
        health_port: 8000,
    }
}

fn default_icom_service() -> ServiceConfig {
    ServiceConfig {
        enabled: true,
        command: "target/release/forge-icom.exe".to_string(),
        args: Vec::new(),
        working_dir: ".".to_string(),
        health_host: "127.0.0.1".to_string(),
        health_port: 9090,
    }
}

fn default_arma_service() -> ServiceConfig {
    ServiceConfig {
        enabled: false,
        command: "arma3server_x64.exe".to_string(),
        args: vec![
            "-config=server.cfg".to_string(),
            "-cfg=basic.cfg".to_string(),
            "-port=2302".to_string(),
            "-profiles=serverprofiles".to_string(),
            "-name=server".to_string(),
            "-noBattlEye".to_string(),
        ],
        working_dir: String::new(),
        health_host: "127.0.0.1".to_string(),
        health_port: 2302,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const LEGACY: &str = r#"
[server]
host = "0.0.0.0"
port = 9090

[surreal]
endpoint = "127.0.0.1:8000"
namespace = "forge"

[api]
base_url = "http://10.0.0.5:8080"
timeout_ms = 2500

[custom]
note = "kept"
"#;

    #[test]
    fn save_keeps_api_and_unknown_sections() {
        let config: HostConfig = toml::from_str(LEGACY).unwrap();
        assert_eq!(config.api.base_url, "http://10.0.0.5:8080");
        assert_eq!(config.api.timeout_ms, 2500);

        let text = toml::to_string_pretty(&config).unwrap();
        let reloaded: toml::Table = toml::from_str(&text).unwrap();
        assert_eq!(
            reloaded["api"]["base_url"].as_str(),
            Some("http://10.0.0.5:8080")
        );
        assert_eq!(
            reloaded["surreal"]["endpoint"].as_str(),
            Some("127.0.0.1:8000")
        );
        assert_eq!(reloaded["custom"]["note"].as_str(), Some("kept"));
    }

    #[test]
    fn ui_json_round_trip_keeps_sections() {
        // The settings UI receives the config as JSON and sends it back.
        let config: HostConfig = toml::from_str(LEGACY).unwrap();
        let json = serde_json::to_value(&config).unwrap();
        let back: HostConfig = serde_json::from_value(json).unwrap();
        let text = toml::to_string_pretty(&back).unwrap();
        let reloaded: toml::Table = toml::from_str(&text).unwrap();
        assert_eq!(reloaded["api"]["timeout_ms"].as_integer(), Some(2500));
        assert_eq!(reloaded["surreal"]["namespace"].as_str(), Some("forge"));
        assert_eq!(reloaded["custom"]["note"].as_str(), Some("kept"));
    }

    #[test]
    fn missing_api_section_gets_defaults() {
        let config: HostConfig =
            toml::from_str("[server]\nhost = \"0.0.0.0\"\nport = 9090\n").unwrap();
        assert_eq!(config.api.base_url, "http://127.0.0.1:8080");
        let text = toml::to_string_pretty(&config).unwrap();
        assert!(text.contains("[api]"));
    }

    #[test]
    fn example_config_parses() {
        let text = include_str!("../../config.example.toml");
        let config: HostConfig = toml::from_str(text).unwrap();
        assert_eq!(config.api.base_url, "http://127.0.0.1:8080");
    }

    #[test]
    fn webapi_section_defaults_to_docker_and_round_trips() {
        let config: HostConfig = toml::from_str(LEGACY).unwrap();
        assert_eq!(config.webapi.mode, WebApiMode::Docker);

        let config: HostConfig =
            toml::from_str("[webapi]\nmode = \"local\"\nfolder = \"../webapi-main\"\n").unwrap();
        assert_eq!(config.webapi.mode, WebApiMode::Local);
        assert_eq!(config.webapi.api_command, "target/release/forge-api.exe");
        let text = toml::to_string_pretty(&config).unwrap();
        assert!(text.contains("mode = \"local\""));
        assert!(text.contains("folder = \"../webapi-main\""));
    }

    #[test]
    fn env_file_parsing() {
        let env = parse_env(
            "# comment\n\nSURREAL_USER=forge\nexport SURREAL_PASSWORD=\"a b=c\"\nEMPTY=\nQUOTED='x'\n",
        );
        assert_eq!(env_value(&env, "SURREAL_USER"), Some("forge"));
        assert_eq!(env_value(&env, "SURREAL_PASSWORD"), Some("a b=c"));
        assert_eq!(env_value(&env, "EMPTY"), Some(""));
        assert_eq!(env_value(&env, "QUOTED"), Some("x"));
        assert_eq!(env_value(&env, "MISSING"), None);
    }

    #[test]
    fn credential_args_are_removed() {
        let args: Vec<String> = [
            "start",
            "--user",
            "root",
            "--pass",
            "root",
            "--bind",
            "127.0.0.1:8000",
            "--pass=x",
            "surrealkv://forge.db",
        ]
        .iter()
        .map(|arg| arg.to_string())
        .collect();
        assert_eq!(
            strip_credential_args(&args),
            vec!["start", "--bind", "127.0.0.1:8000", "surrealkv://forge.db"]
        );
    }

    #[test]
    fn api_port_from_base_url() {
        assert_eq!(api_port("http://127.0.0.1:8080"), 8080);
        assert_eq!(api_port("http://10.0.0.5:9000/"), 9000);
        assert_eq!(api_port("http://api.example.com"), 80);
        assert_eq!(api_port("https://api.example.com/forge"), 443);
    }

    #[test]
    fn health_body_is_read_separately_for_api_and_database() {
        let body = serde_json::json!({"status": "ok", "database": "connected"});
        let health = parse_api_health(true, &body, 4);
        assert!(health.ok);
        assert_eq!(health.database.as_deref(), Some("connected"));
        assert_eq!(api_health_detail(&health), "API ok · database connected");

        let down = parse_api_health(
            true,
            &serde_json::json!({"status": "ok", "database": "disconnected"}),
            4,
        );
        assert_eq!(api_health_detail(&down), "API ok · database disconnected");
        assert_eq!(
            api_health_detail(&ApiHealth::default()),
            "API not reachable"
        );
    }

    #[test]
    fn env_without_a_real_password_is_rejected() {
        let dir = std::env::temp_dir().join(format!("forge-host-test-{}", std::process::id()));
        fs::create_dir_all(&dir).unwrap();
        assert!(read_api_env(&dir).is_err());
        fs::write(
            dir.join(".env"),
            "SURREAL_PASSWORD=change-me-to-a-long-random-password\n",
        )
        .unwrap();
        assert_eq!(
            read_api_env(&dir).unwrap_err(),
            "SURREAL_PASSWORD is not set in .env"
        );
        fs::write(dir.join(".env"), "SURREAL_PASSWORD=s3cret\n").unwrap();
        assert!(read_api_env(&dir).is_ok());
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn backlog_starts_at_the_last_lines() {
        let tail = b"one\ntwo\nthree\nfour\n";
        assert_eq!(backlog_start(tail, 100, 2), 100 + 8); // "three\nfour\n"
        assert_eq!(backlog_start(tail, 100, 10), 100);
        assert_eq!(backlog_start(b"no newline", 5, 2), 5);
    }

    #[test]
    fn new_lines_are_read_once_and_partial_lines_wait() {
        let dir = std::env::temp_dir().join(format!("forge-host-logs-{}", std::process::id()));
        fs::create_dir_all(&dir).unwrap();
        let path = dir.join("bank.log");
        fs::write(&path, "first\n\nsecond\npart").unwrap();

        let mut lines = Vec::new();
        let offset = read_new_lines(&path, 0, |line| lines.push(line.to_string()));
        assert_eq!(lines, ["first", "second"]);
        assert_eq!(offset, 14);

        lines.clear();
        assert_eq!(
            read_new_lines(&path, offset, |line| lines.push(line.to_string())),
            14
        );
        assert!(lines.is_empty());

        fs::write(&path, "first\n\nsecond\npartial done\n").unwrap();
        let offset = read_new_lines(&path, offset, |line| lines.push(line.to_string()));
        assert_eq!(lines, ["partial done"]);

        // A replaced, shorter file is read from the start.
        lines.clear();
        fs::write(&path, "new\n").unwrap();
        read_new_lines(&path, offset, |line| lines.push(line.to_string()));
        assert_eq!(lines, ["new"]);
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn arma_log_sources_follow_profiles_and_extension_logs() {
        let mut config: HostConfig = toml::from_str(LEGACY).unwrap();
        config.arma.enabled = true;
        config.arma.working_dir = r"D:\Arma 3".to_string();
        config.arma.args = vec![
            "-port=2302".to_string(),
            "-profiles=serverprofiles".to_string(),
        ];
        let sources = arma_log_sources(&config, Path::new(r"C:\config"));
        assert_eq!(sources.len(), 2);
        assert_eq!(sources[0].dir, Path::new(r"D:\Arma 3\serverprofiles"));
        assert!(sources[0].newest_only);
        assert_eq!(sources[1].dir, Path::new(r"D:\Arma 3\@forge_server\logs"));

        config.arma.enabled = false;
        assert!(arma_log_sources(&config, Path::new(r"C:\config")).is_empty());

        assert_eq!(
            log_file_tag(Path::new("x/arma3server_x64_2026.rpt")),
            "arma:rpt"
        );
        assert_eq!(log_file_tag(Path::new("x/bank.log")), "arma:bank");
    }
}
