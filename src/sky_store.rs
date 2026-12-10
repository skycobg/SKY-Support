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
