//! SKY: the Microsoft Store build (`--features store`).
//!
//! The Store does not accept a product that installs drivers which are not Microsoft's
//! (policy 10.2.4.2, refused on 29.10.2026 and again on 08.12.2026 even after the driver files
//! had been taken out of the package: the code that installs them was still in the binary).
//! So the Store build has no remote printer and no virtual displays at all: every call into
//! `remote_printer` goes through here, and with `store` none of them is compiled in, so the
//! linker drops the driver installation code. The build for the site keeps everything.

use hbb_common::ResultType;

/// The Store build: no driver of any kind.
pub const IS_STORE: bool = cfg!(feature = "store");

#[cfg(not(feature = "store"))]
pub fn is_rd_printer_installed(app_name: &str) -> ResultType<bool> {
    remote_printer::is_rd_printer_installed(app_name)
}

#[cfg(feature = "store")]
pub fn is_rd_printer_installed(_app_name: &str) -> ResultType<bool> {
    Ok(false)
}

#[cfg(not(feature = "store"))]
pub fn install_update_printer(app_name: &str) -> ResultType<()> {
    remote_printer::install_update_printer(app_name)
}

#[cfg(feature = "store")]
pub fn install_update_printer(_app_name: &str) -> ResultType<()> {
    hbb_common::bail!("The remote printer is not part of the Microsoft Store version.")
}

#[cfg(not(feature = "store"))]
pub fn uninstall_printer(app_name: &str) {
    remote_printer::uninstall_printer(app_name)
}

#[cfg(feature = "store")]
pub fn uninstall_printer(_app_name: &str) {}

/// The command line switches that install or remove a driver or the drivers' test certificate
/// (`--install-idd`, `--uninstall-amyuni-idd`, `--install-remote-printer`,
/// `--uninstall-remote-printer`, `--uninstall-cert`). Returns `true` if `arg` was one of them
/// and has been handled. The Store refused 1.5.1-3 too (14.12.2026, policy 10.2.4.2) with no
/// driver code left, so the Store build has not even the switches, nor anything that calls them.
#[cfg(not(feature = "store"))]
pub fn handle_driver_cli(arg: &str) -> bool {
    use hbb_common::log;

    match arg {
        "--uninstall-cert" => {
            hbb_common::allow_err!(crate::platform::windows::uninstall_cert());
        }
        "--install-idd" => {
            if crate::virtual_display_manager::is_virtual_display_supported() {
                hbb_common::allow_err!(
                    crate::virtual_display_manager::rustdesk_idd::install_update_driver()
                );
            }
        }
        "--uninstall-amyuni-idd" => {
            hbb_common::allow_err!(crate::virtual_display_manager::amyuni_idd::uninstall_driver());
        }
        "--install-remote-printer" => {
            if crate::platform::is_win_10_or_greater() {
                match install_update_printer(&crate::get_app_name()) {
                    Ok(_) => log::info!("Remote printer installed/updated successfully"),
                    Err(e) => log::error!("Failed to install/update the remote printer: {}", e),
                }
            } else {
                log::error!("Win10 or greater required!");
            }
        }
        "--uninstall-remote-printer" => {
            if crate::platform::is_win_10_or_greater() {
                uninstall_printer(&crate::get_app_name());
                log::info!("Remote printer uninstalled");
            }
        }
        _ => return false,
    }
    true
}

#[cfg(feature = "store")]
pub fn handle_driver_cli(_arg: &str) -> bool {
    false
}
