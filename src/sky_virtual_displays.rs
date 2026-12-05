//! SKY: a computer can ask for a number of displays while somebody is connected to it
//! (Settings, Security). The ones it lacks are plugged in as virtual displays when a remote
//! session starts and plugged out when the last one ends.

use crate::{
    server::{AuthConnType, AUTHED_CONNS},
    virtual_display_manager::{self, amyuni_idd},
};
use hbb_common::{config::Config, log};
use std::{
    sync::Mutex,
    time::{Duration, Instant},
};

pub const OPTION_DISPLAYS_ON_CONNECTION: &str = "sky-displays-on-connection";
const MAX_VIRTUAL_DISPLAYS: usize = 4;
const DRIVER_TIMEOUT: Duration = Duration::from_secs(5);

// Plugging in and out take seconds and must not overlap.
static WORK: Mutex<()> = Mutex::new(());

pub fn on_remote_connection() {
    let wanted = wanted_displays();
    if wanted == 0 {
        return;
    }
    // The driver may have to be installed first and each display takes a moment to appear.
    std::thread::spawn(move || {
        let _work = WORK.lock().unwrap();
        plug_in_missing(wanted);
    });
}

pub fn on_last_remote_connection_closed() {
    if wanted_displays() == 0 {
        return;
    }
    // `virtual_display_manager::reset_all()` sends all its plug-outs at once and the driver
    // drops some of them.
    std::thread::spawn(|| {
        let _work = WORK.lock().unwrap();
        plug_out_left();
    });
}

fn wanted_displays() -> usize {
    if !virtual_display_manager::is_amyuni_idd()
        || !virtual_display_manager::is_virtual_display_supported()
        || !crate::platform::is_installed()
    {
        return 0;
    }
    parse_wanted(&Config::get_option(OPTION_DISPLAYS_ON_CONNECTION))
}

fn parse_wanted(option: &str) -> usize {
    match option.parse::<usize>() {
        Ok(n) if (2..=4).contains(&n) => n,
        _ => 0,
    }
}

fn virtual_displays_needed(wanted: usize, physical: usize) -> usize {
    wanted.saturating_sub(physical).min(MAX_VIRTUAL_DISPLAYS)
}

fn remote_connection_count() -> usize {
    AUTHED_CONNS
        .lock()
        .unwrap()
        .iter()
        .filter(|c| c.conn_type == AuthConnType::Remote)
        .count()
}

// A display that has just been plugged in or out is listed late, so only the physical ones are
// counted here and the virtual ones are counted by the driver.
fn physical_display_count() -> Option<usize> {
    for _ in 0..3 {
        match scrap::Display::all() {
            Ok(displays) if !displays.is_empty() => {
                return Some(
                    displays
                        .iter()
                        .filter(|d| !amyuni_idd::is_my_display(&d.name()))
                        .count(),
                );
            }
            Ok(_) => {}
            Err(e) => {
                log::warn!("sky displays: cannot list the displays: {}", e);
                return None;
            }
        }
        // None at all is what a session that is still switching shows.
        std::thread::sleep(Duration::from_millis(500));
    }
    Some(0)
}

fn wait_for_virtual_count(changed_from: usize) -> bool {
    let started = Instant::now();
    while amyuni_idd::get_monitor_count() == changed_from {
        if started.elapsed() > DRIVER_TIMEOUT {
            return false;
        }
        std::thread::sleep(Duration::from_millis(100));
    }
    true
}

fn plug_in_missing(wanted: usize) {
    let Some(physical) = physical_display_count() else {
        return;
    };
    let needed = virtual_displays_needed(wanted, physical);
    for _ in 0..needed {
        // The closing side plugs out whatever is there.
        if remote_connection_count() == 0 {
            return;
        }
        let present = amyuni_idd::get_monitor_count();
        if present >= needed {
            return;
        }
        if let Err(e) = virtual_display_manager::plug_in_monitor(0, Vec::new()) {
            log::warn!(
                "sky displays: {} of {} virtual displays, plug in failed: {}",
                present,
                needed,
                e
            );
            return;
        }
        if !wait_for_virtual_count(present) {
            log::warn!("sky displays: the virtual display did not appear");
            return;
        }
    }
}

fn plug_out_left() {
    for _ in 0..MAX_VIRTUAL_DISPLAYS * 2 {
        if remote_connection_count() != 0 {
            return;
        }
        let present = amyuni_idd::get_monitor_count();
        if present == 0 {
            return;
        }
        // One at a time; also the ones the driver's own count has lost.
        if let Err(e) = virtual_display_manager::plug_out_monitor(0, false, true) {
            log::info!("sky displays: {} virtual displays stay: {}", present, e);
            return;
        }
        wait_for_virtual_count(present);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn option_values() {
        assert_eq!(parse_wanted(""), 0);
        assert_eq!(parse_wanted("0"), 0);
        assert_eq!(parse_wanted("1"), 0);
        assert_eq!(parse_wanted("4"), 4);
        assert_eq!(parse_wanted("9"), 0);
    }

    #[test]
    fn only_the_missing_displays_are_added() {
        assert_eq!(virtual_displays_needed(4, 1), 3);
        assert_eq!(virtual_displays_needed(4, 2), 2);
        assert_eq!(virtual_displays_needed(2, 5), 0);
        assert_eq!(virtual_displays_needed(4, 0), 4);
    }
}
