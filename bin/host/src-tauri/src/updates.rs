//! Tells the user when a newer Forge release with Host in it is out.

use serde::Deserialize;
use std::time::Duration;

const LATEST_RELEASE_API: &str =
    "https://api.github.com/repos/InnovativeDevSolutions/forge/releases/latest";
pub const LATEST_RELEASE_PAGE: &str =
    "https://github.com/InnovativeDevSolutions/forge/releases/latest";
/// Host's file name in a release, set by `.github/workflows/release.yml`.
const HOST_FILE: &str = "forge-host.exe";
const TIMEOUT: Duration = Duration::from_secs(15);

#[derive(Deserialize)]
struct Release {
    tag_name: String,
    #[serde(default)]
    assets: Vec<Asset>,
}

#[derive(Deserialize)]
struct Asset {
    name: String,
}

/// The version of the latest release, when it is newer than `current`.
pub async fn newer_version(current: &str) -> Result<Option<String>, String> {
    let failed = |error: reqwest::Error| format!("Update check failed: {error}");
    let text = reqwest::Client::builder()
        .user_agent("forge-host")
        .timeout(TIMEOUT)
        .build()
        .map_err(failed)?
        .get(LATEST_RELEASE_API)
        .send()
        .await
        .and_then(reqwest::Response::error_for_status)
        .map_err(failed)?
        .text()
        .await
        .map_err(failed)?;
    let release: Release =
        serde_json::from_str(&text).map_err(|error| format!("Update check failed: {error}"))?;
    Ok(newer_host(&release, current))
}

fn newer_host(release: &Release, current: &str) -> Option<String> {
    let has_host = release.assets.iter().any(|asset| asset.name == HOST_FILE);
    let latest = release.tag_name.trim_start_matches('v');
    (has_host && parse(latest)? > parse(current)?).then(|| latest.to_string())
}

/// `2.1.0` as numbers. Releases are always MAJOR.MINOR.PATCH.
fn parse(version: &str) -> Option<[u64; 3]> {
    let parts: Vec<u64> = version
        .split('.')
        .map(|part| part.parse().ok())
        .collect::<Option<_>>()?;
    parts.try_into().ok()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn release(tag: &str, files: &[&str]) -> Release {
        let assets = files.iter().map(|name| serde_json::json!({ "name": name }));
        serde_json::from_value(serde_json::json!({
            "tag_name": tag,
            "assets": assets.collect::<Vec<_>>(),
        }))
        .unwrap()
    }

    #[test]
    fn reports_only_newer_releases() {
        let latest = release("v2.10.0", &["@forge_mod-2.10.0.zip", HOST_FILE]);
        assert_eq!(newer_host(&latest, "2.9.3").as_deref(), Some("2.10.0"));
        assert_eq!(newer_host(&latest, "2.10.0"), None);
        assert_eq!(newer_host(&latest, "3.0.0"), None);
    }

    #[test]
    fn ignores_releases_it_cannot_use() {
        assert_eq!(newer_host(&release("v2.0.0", &["mods.zip"]), "0.1.0"), None);
        assert_eq!(newer_host(&release("nightly", &[HOST_FILE]), "0.1.0"), None);
    }

    /// Reads the real latest release: `cargo test -p forge-host -- --ignored`
    #[tokio::test]
    #[ignore = "needs the internet"]
    async fn reads_the_latest_release() {
        println!("{:?}", newer_version("0.1.0").await.unwrap());
        assert_eq!(newer_version("999.0.0").await.unwrap(), None);
    }
}
