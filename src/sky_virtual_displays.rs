//! SKY: a computer can ask for a number of displays while somebody is connected to it
//! (Settings, Security). The ones it lacks are plugged in as virtual displays when a remote
//! session starts; `virtual_display_manager::reset_all()` plugs them out with the last session.

use crate::{
    server::{AuthConnType, AUTHED_CONNS},
    virtual_display_manager::{self, amyuni_idd},
};
use hbb_common::{config::Config, log};
use std::{
    sync::atomic::{AtomicBool, Ordering},
    time::{Duration, Instant},
};

pub const OPTION_DISPLAYS_ON_CONNECTION: &str = "sky-displays-on-connection";
const PLUG_IN_TIMEOUT: Duration = Duration::from_secs(5);

static PLUGGING_IN: AtomicBool = AtomicBool::new(false);

pub fn on_remote_connection() {
    let wanted = wanted_displays(&Config::get_option(OPTION_DISPLAYS_ON_CONNECTION));
    if wanted == 0
        || !virtual_display_manager::is_amyuni_idd()
        || !virtual_display_manager::is_virtual_display_supported()
        || !crate::platform::is_installed()
    {
        return;
    }
    if PLUGGING_IN.swap(true, Ordering::SeqCst) {
        return;
    }
    // The driver may have to be installed first and each display takes a moment to appear.
    std::thread::spawn(move || {
        plug_in_missing(wanted);
        PLUGGING_IN.store(false, Ordering::SeqCst);
    });
}

fn wanted_displays(option: &str) -> usize {
    match option.parse::<usize>() {
        Ok(n) if (2..=4).contains(&n) => n,
        _ => 0,
    }
}

fn missing_displays(wanted: usize, present: usize) -> usize {
    wanted.saturating_sub(present)
}

fn remote_connection_count() -> usize {
    AUTHED_CONNS
        .lock()
        .unwrap()
        .iter()
        .filter(|c| c.conn_type == AuthConnType::Remote)
        .count()
}

fn plug_in_missing(wanted: usize) {
    for _ in 0..wanted {
        let present = match scrap::Display::all() {
            Ok(displays) => displays.len(),
            Err(e) => {
                log::warn!("sky displays: cannot list the displays: {}", e);
                return;
            }
        };
        if missing_displays(wanted, present) == 0 {
            return;
        }
        let virtual_before = amyuni_idd::get_monitor_count();
        if let Err(e) = virtual_display_manager::plug_in_monitor(0, Vec::new()) {
            log::warn!("sky displays: {} of {} present, plug in failed: {}", present, wanted, e);
            return;
        }
        let started = Instant::now();
        while amyuni_idd::get_monitor_count() <= virtual_before {
            if started.elapsed() > PLUG_IN_TIMEOUT {
                log::warn!("sky displays: the virtual display did not appear");
                return;
            }
            std::thread::sleep(Duration::from_millis(100));
        }
        // The session ended meanwhile and has already plugged out what was there at that moment.
        if remote_connection_count() == 0 {
            let _ = virtual_display_manager::reset_all();
            return;
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn option_values() {
        assert_eq!(wanted_displays(""), 0);
        assert_eq!(wanted_displays("1"), 0);
        assert_eq!(wanted_displays("4"), 4);
        assert_eq!(wanted_displays("9"), 0);
    }

    #[test]
    fn only_the_missing_displays_are_added() {
        assert_eq!(missing_displays(4, 1), 3);
        assert_eq!(missing_displays(4, 2), 2);
        assert_eq!(missing_displays(2, 5), 0);
    }
}
