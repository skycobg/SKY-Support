// SKY Support: automatic updates from our own server instead of GitHub.
//
// `SKY_UPDATE_INFO_URL` (hbb_common config) serves a small JSON written by
// finish-release.sh:
//   {"version":"1.5.0-2","windows":{"url":"https://…/SKY-Support-1.5.0-2-x86_64.exe","sha256":"…"}}
// The service's updater (src/updater.rs) calls `check()` once a day and after
// start, and when the app asks it to (`ask_service_to_check()`: when the app
// starts and from "Check for updates" in About); a newer version is fetched with
// `download()`, verified by sha256 and installed through the upstream `--update`
// path, without asking the user, while no session is open.
// Our versions are `<upstream>-<n>` (1.5.0-2, 1.5.0-3, …, n ≤ 9): the
// upstream version comparison reserves that suffix for patch builds.

#![allow(dead_code)]

use hbb_common::{
    bail, config, get_version_number, log,
    sha2::{Digest, Sha256},
    ResultType,
};
use serde_derive::Deserialize;
use std::{io::Write, path::PathBuf};

#[derive(Deserialize, Debug)]
pub struct Asset {
    pub url: String,
    pub sha256: String,
}

#[derive(Deserialize, Debug)]
pub struct Info {
    pub version: String,
    #[serde(default)]
    pub windows: Option<Asset>,
    // SKY: the Microsoft Store build updates itself only to the Store exe (no drivers).
    #[serde(default)]
    pub windows_store: Option<Asset>,
}

pub struct Pending {
    pub version: String,
    pub url: String,
    pub sha256: String,
}

#[inline]
pub fn is_enabled() -> bool {
    !config::SKY_UPDATE_INFO_URL.is_empty()
}

/// Our defaults: a technician is asked for a note at the end of each session (kept with the connection
/// log on our server), the build updates itself without asking, and the window is not locked for the person
/// connected remotely (upstream darkens it and takes no clicks). They stay on unless the user turns them off;
/// the Flutter side writes "N" for that (`kOptionsOnByDefault`): an empty value would mean this default again.
pub fn apply_defaults() {
    config::DEFAULT_LOCAL_SETTINGS
        .write()
        .unwrap()
        .insert("allow-ask-for-note".to_owned(), "Y".to_owned());
    config::DEFAULT_SETTINGS.write().unwrap().insert(
        "allow-remote-config-modification".to_owned(),
        "Y".to_owned(),
    );
    if !is_enabled() {
        return;
    }
    config::DEFAULT_SETTINGS.write().unwrap().insert(
        base::config::keys::OPTION_ALLOW_AUTO_UPDATE.to_owned(),
        "Y".to_owned(),
    );
}

fn fetch_info() -> ResultType<Info> {
    let url = config::SKY_UPDATE_INFO_URL;
    let client = crate::hbbs_http::create_http_client_with_url_strict(url)?;
    let resp = client.get(url).send()?;
    if !resp.status().is_success() {
        bail!("sky update: version info: HTTP {}", resp.status());
    }
    Ok(serde_json::from_slice(&resp.bytes()?)?)
}

/// The version on our server, for "Check for updates" in About.
pub fn latest_version() -> ResultType<String> {
    Ok(fetch_info()?.version)
}

/// Asks the service, which installs the updates, to look for a new version now.
#[cfg(target_os = "windows")]
pub fn ask_service_to_check() {
    if let Err(e) = crate::ipc::set_config("sky-check-update", String::new()) {
        log::warn!("sky update: cannot ask the service to check: {}", e);
    }
}

/// Asks our server for the current version. `Ok(None)`: nothing newer.
pub fn check() -> ResultType<Option<Pending>> {
    let info = fetch_info()?;
    if get_version_number(&info.version) <= get_version_number(crate::VERSION) {
        log::debug!(
            "sky update: {} is current (server has {})",
            crate::VERSION,
            info.version
        );
        return Ok(None);
    }
    #[cfg(feature = "store")]
    let Some(asset) = info.windows_store else {
        bail!("sky update: version info has no windows_store asset");
    };
    #[cfg(not(feature = "store"))]
    let Some(asset) = info.windows else {
        bail!("sky update: version info has no windows asset");
    };
    if !asset.url.starts_with("https://") {
        bail!("sky update: download url must be https: {}", asset.url);
    }
    log::info!("sky update: new version {} at {}", info.version, asset.url);
    Ok(Some(Pending {
        version: info.version,
        url: asset.url,
        sha256: asset.sha256.to_lowercase(),
    }))
}

/// Downloads the new version into the temp dir and verifies its sha256.
pub fn download(p: &Pending) -> ResultType<PathBuf> {
    let file_name = p.url.rsplit('/').next().unwrap_or_default();
    if file_name.is_empty()
        || !file_name.to_lowercase().ends_with(".exe")
        || file_name.contains("..")
    {
        bail!("sky update: bad file name in {}", p.url);
    }
    let file_path = std::env::temp_dir().join(file_name);
    let client = crate::hbbs_http::create_http_client_with_url_strict(&p.url)?;
    let resp = client.get(&p.url).send()?;
    if !resp.status().is_success() {
        bail!("sky update: download failed: HTTP {}", resp.status());
    }
    let data = resp.bytes()?;
    let hex: String = Sha256::digest(&data)
        .iter()
        .map(|b| format!("{:02x}", b))
        .collect();
    if hex != p.sha256 {
        bail!(
            "sky update: sha256 mismatch for {}: got {}, expected {}",
            file_name,
            hex,
            p.sha256
        );
    }
    // The temp dir is shared: never write into a file somebody else created
    // there (it could be rewritten after the check), always a fresh one of ours.
    std::fs::remove_file(&file_path).ok();
    let mut file = std::fs::OpenOptions::new()
        .write(true)
        .create_new(true)
        .open(&file_path)?;
    file.write_all(&data)?;
    file.sync_all()?;
    drop(file);
    verify_file(&file_path, &p.sha256)?;
    log::info!("sky update: downloaded {} ({} bytes)", file_path.display(), data.len());
    Ok(file_path)
}

/// Re-hashes the file on disk; called again right before it is launched.
pub fn verify_file(path: &PathBuf, sha256: &str) -> ResultType<()> {
    let data = std::fs::read(path)?;
    let hex: String = Sha256::digest(&data)
        .iter()
        .map(|b| format!("{:02x}", b))
        .collect();
    if hex != sha256 {
        std::fs::remove_file(path).ok();
        bail!(
            "sky update: {} changed on disk (sha256 {}, expected {})",
            path.display(),
            hex,
            sha256
        );
    }
    Ok(())
}

#[cfg(test)]
mod defaults_tests {
    use super::*;

    #[test]
    fn remote_changes_are_allowed_by_default_and_can_be_turned_off() {
        const KEY: &str = "allow-remote-config-modification";
        apply_defaults();
        assert_eq!(
            config::DEFAULT_SETTINGS.read().unwrap().get(KEY).map(String::as_str),
            Some("Y")
        );
        assert!(config::option2bool(KEY, "Y"));
        assert!(!config::option2bool(KEY, "N"));
    }
}
