//! Sleeping: `PowerAction::Sleep`, which Elm asks for when a laptop's lid closes
//! (Main.elm). Suspends to RAM and returns once the computer wakes, with a report of
//! how it went (`SleepReport`), which the System info app shows.
//!
//! While asleep only the lid and the power button should wake the computer: a
//! keyboard, touchpad or USB device would wake it in a bag (the lid pressing on the
//! keys), and then it stays awake with the lid closed. Their wakeups are turned off
//! for the sleep and back on after.
//!
//! Elm can ask to be woken at a time (`wake_at`: the next calendar notification). That
//! is an alarm in the hardware clock (the RTC), which runs while the computer sleeps, so
//! waiting for it costs no battery. With the lid still closed, the computer then stays
//! awake for a few seconds (`AWAKE_FOR`), for Elm to show the notification and play its
//! sound, and sleeps again.
//!
//! Suspend-to-idle ("s2idle", most laptops since about 2020) only saves much battery
//! when the chipset reaches S0ix; the report says how long it did (ACPI's LPIT), and
//! `no_driver` lists the PCI devices Linux leaves powered on because no driver looks
//! after them, the usual reason it doesn't.

use protocol::SleepReport;
use std::path::{Path, PathBuf};

use crate::sys::{self, now};

/// Where Linux says how long the chipset spent in S0ix, in microseconds.
const LOW_POWER_RESIDENCY: &str = "/sys/devices/system/cpu/cpuidle/low_power_idle_system_residency_us";

/// The devices whose wakeups are turned off while asleep: by their bus.
const QUIET_BUSES: [&str; 4] = ["serio", "i2c", "usb", "hid"];

/// Woken with the lid still closed after sleeping at least this long (seconds): sleep
/// again at once. Sooner than that, wait (`Retry`) so a computer that can't stay asleep
/// doesn't spin.
const SLEEP_AGAIN_AFTER: f64 = 10.0;
const FIRST_WAIT: f64 = 15.0;
const LONGEST_WAIT: f64 = 120.0;

/// The hardware clock's alarm.
const WAKE_ALARM: &str = "/sys/class/rtc/rtc0/wakealarm";

/// How long the computer stays awake for what it was woken for, with the lid closed
/// (seconds).
const AWAKE_FOR: f64 = 10.0;
/// An alarm this soon (seconds) could go off before the computer is asleep, and then
/// nothing would wake it: stay awake for it instead.
const TOO_SOON: f64 = 10.0;
/// Hardware clocks that can't set an alarm for a date only take one within a day: for a
/// later one wake up on the way there (seconds). With the lid closed it sleeps again at
/// once, with a new alarm.
const FARTHEST: f64 = 23.0 * 3600.0;

/// What to do about a `wake_at`.
#[derive(Debug, PartialEq)]
pub enum Plan {
    /// Sleep, with an alarm after so many seconds, if any.
    Sleep(Option<f64>),
    /// It is almost time: don't sleep for so many seconds.
    StayAwake(f64),
}

/// Both in milliseconds since 1970. A `wake_at` long past is no reason to stay awake.
pub fn plan(wake_at: Option<f64>, now_ms: f64) -> Plan {
    match wake_at.map(|at| (at - now_ms) / 1000.0) {
        Some(s) if s > TOO_SOON => Plan::Sleep(Some(s)),
        Some(s) if s > -TOO_SOON => Plan::StayAwake(s.max(0.0) + AWAKE_FOR),
        _ => Plan::Sleep(None),
    }
}

/// How long to wait before trying to sleep again, while the lid stays closed.
pub struct Retry {
    wait: f64,
}

impl Retry {
    pub fn new() -> Retry {
        Retry { wait: FIRST_WAIT }
    }

    /// After a sleep (or a failed one) with the lid still closed: how many seconds
    /// until trying again (0: now). The wait doubles each time the computer woke
    /// straight away or couldn't sleep, up to two minutes, and starts again after a
    /// good sleep. Woken by the alarm, it stays awake for `AWAKE_FOR`.
    pub fn after(&mut self, report: &SleepReport) -> f64 {
        if report.woke_by == ALARM {
            self.wait = FIRST_WAIT;
            AWAKE_FOR
        } else if report.error.is_empty() && report.asleep_s >= SLEEP_AGAIN_AFTER {
            self.wait = FIRST_WAIT;
            0.0
        } else {
            let wait = self.wait;
            self.wait = (self.wait * 2.0).min(LONGEST_WAIT);
            wait
        }
    }

    /// The lid opened: start again from the shortest wait.
    pub fn reset(&mut self) {
        self.wait = FIRST_WAIT;
    }
}

/// `SleepReport::woke_by` when the alarm's time had come.
const ALARM: &str = "alarm";

/// Sleeps, and says how it went. Wakes after `alarm` seconds at the latest, if given.
/// Only as PID 1.
pub fn sleep(alarm: Option<f64>) -> SleepReport {
    let mut report = SleepReport {
        at: 0.0,
        asleep_s: 0.0,
        kind: String::new(),
        low_power_s: None,
        woke_by: String::new(),
        alarm_s: None,
        alarm_error: String::new(),
        error: String::new(),
    };
    if !sys::is_pid1() {
        report.error = "not PID 1".into();
        return report;
    }
    let state = match pick_state(&std::fs::read_to_string("/sys/power/state").unwrap_or_default()) {
        Some(s) => s,
        None => {
            report.error = "the kernel can't sleep here".into();
            report.at = protocol::wall_clock_ms();
            return report;
        }
    };
    // "s2idle [deep]": the one in brackets is what "mem" does.
    let mem_sleep = std::fs::read_to_string("/sys/power/mem_sleep").unwrap_or_default();
    report.kind = if state == "freeze" { "s2idle".into() } else { chosen(&mem_sleep).unwrap_or("mem").into() };
    log!("host", "sleeping: {state} ({})", mem_sleep.trim());

    let quieted = quiet_wakeups();
    if let Some(after) = alarm {
        match set_alarm(after) {
            Ok(set) => {
                log!("host", "the alarm will wake it in {set:.0} s");
                report.alarm_s = Some(set);
            }
            Err(e) => {
                log!("host", "couldn't set the alarm: {e}");
                report.alarm_s = Some(after);
                report.alarm_error = e;
            }
        }
    }
    let counts = wakeup_counts();
    let residency = read_number(LOW_POWER_RESIDENCY);
    let (boot, mono) = (clock(libc::CLOCK_BOOTTIME), now());
    let result = std::fs::write("/sys/power/state", state);
    // The boot-time clock counts the time asleep; the monotonic one doesn't.
    let passed = clock(libc::CLOCK_BOOTTIME) - boot;
    report.asleep_s = (passed - (now() - mono)).max(0.0);
    if report.alarm_s.is_some() && report.alarm_error.is_empty() {
        // So it doesn't go off later, awake or turned off.
        let _ = std::fs::write(WAKE_ALARM, "0");
    }
    report.at = protocol::wall_clock_ms();
    match result {
        Err(e) => report.error = format!("{state}: {e}"),
        Ok(()) => {
            report.low_power_s =
                residency.zip(read_number(LOW_POWER_RESIDENCY)).map(|(a, b)| b.saturating_sub(a) as f64 / 1e6);
            report.woke_by = woken_by(&counts, &wakeup_counts());
            // Whatever the kernel calls the clock. By the time rather than by its wakeups:
            // it is also time if the lid opened just then.
            if alarm.is_some_and(|after| passed >= after - 1.0) {
                report.woke_by = ALARM.into();
            }
            if report.woke_by.is_empty() {
                if let Some(irq) = read_number("/sys/power/pm_wakeup_irq") {
                    report.woke_by = format!("irq {irq}");
                }
            }
        }
    }
    for path in quieted {
        let _ = std::fs::write(path, "enabled");
    }
    if report.error.is_empty() {
        log!(
            "host",
            "awake after {:.1} s asleep ({}), {} in S0ix, woken by {}",
            report.asleep_s,
            report.kind,
            report.low_power_s.map_or("unknown time".into(), |s| format!("{s:.1} s")),
            if report.woke_by.is_empty() { "?" } else { &report.woke_by }
        );
    } else {
        log!("host", "couldn't sleep: {}", report.error);
    }
    report
}

/// Sets the hardware clock's alarm so many seconds from now, or sooner if it can't be set
/// that far ahead: how many it was set to.
fn set_alarm(after: f64) -> Result<f64, String> {
    // The kernel refuses a new alarm while there is one.
    std::fs::write(WAKE_ALARM, "0").map_err(|e| format!("{WAKE_ALARM}: {e}"))?;
    // "+N": from what the hardware clock says now, which may differ from the system's.
    // It counts whole seconds, so one more, to never be early.
    let set = |s: f64| std::fs::write(WAKE_ALARM, format!("+{:.0}", s.ceil() + 1.0)).map(|_| s);
    set(after)
        .or_else(|e| if after > FARTHEST { set(FARTHEST) } else { Err(e) })
        .map_err(|e| format!("{WAKE_ALARM}: {e}"))
}

/// "mem" (the platform's own sleep) if the kernel offers it, else "freeze".
fn pick_state(states: &str) -> Option<&'static str> {
    ["mem", "freeze"].into_iter().find(|s| states.split_whitespace().any(|t| t == *s))
}

/// The bracketed choice in /sys/power/mem_sleep.
fn chosen(mem_sleep: &str) -> Option<&str> {
    mem_sleep.split_whitespace().find_map(|t| t.strip_prefix('[')?.strip_suffix(']'))
}

fn read_number(path: &str) -> Option<u64> {
    std::fs::read_to_string(path).ok()?.trim().parse().ok()
}

fn clock(id: libc::clockid_t) -> f64 {
    let mut ts = libc::timespec { tv_sec: 0, tv_nsec: 0 };
    // SAFETY: writes into ts.
    unsafe { libc::clock_gettime(id, &mut ts) };
    ts.tv_sec as f64 + ts.tv_nsec as f64 / 1e9
}

/// Each wakeup source's device (/sys/class/wakeup/wakeupN/device), if it has one.
fn wakeup_devices() -> Vec<(PathBuf, PathBuf)> {
    let Ok(dir) = std::fs::read_dir("/sys/class/wakeup") else {
        return Vec::new();
    };
    dir.flatten().map(|e| (e.path(), e.path().join("device"))).collect()
}

/// Turns off the wakeups of keyboards, touchpads and USB devices: the files to turn
/// back on after.
fn quiet_wakeups() -> Vec<PathBuf> {
    let mut quieted = Vec::new();
    for (_, device) in wakeup_devices() {
        let bus = std::fs::read_link(device.join("subsystem"))
            .ok()
            .and_then(|p| p.file_name().map(|n| n.to_string_lossy().into_owned()))
            .unwrap_or_default();
        let control = device.join("power/wakeup");
        if QUIET_BUSES.contains(&bus.as_str())
            && std::fs::read_to_string(&control).is_ok_and(|s| s.trim() == "enabled")
            && std::fs::write(&control, "disabled").is_ok()
        {
            quieted.push(control);
        }
    }
    quieted
}

/// Each wakeup source's name and how many wakeup events it has had.
fn wakeup_counts() -> Vec<(String, u64)> {
    let read = |dir: &Path, f: &str| std::fs::read_to_string(dir.join(f)).ok().map(|s| s.trim().to_owned());
    wakeup_devices()
        .into_iter()
        .filter_map(|(dir, _)| Some((read(&dir, "name")?, read(&dir, "event_count")?.parse().ok()?)))
        .collect()
}

/// The sources that had wakeup events while asleep, by readable names: "lid", "power
/// button", or the kernel's (up to three). "" if none did.
fn woken_by(before: &[(String, u64)], after: &[(String, u64)]) -> String {
    let mut names: Vec<String> = after
        .iter()
        .filter(|(name, count)| before.iter().find(|(n, _)| n == name).map_or(*count > 0, |(_, c)| count > c))
        .map(|(name, _)| readable(name))
        .collect();
    names.dedup();
    names.truncate(3);
    names.join(", ")
}

fn readable(name: &str) -> String {
    match name.split(':').next().unwrap_or("") {
        "PNP0C0D" => "lid".into(),
        "PNP0C0C" | "LNXPWRBN" => "power button".into(),
        "ACPI0003" => "charger".into(),
        "PNP0C0A" => "battery".into(),
        _ => name.into(),
    }
}

/// The PCI devices without a driver: "00:1f.3 8086:a0c8 audio".
pub fn pci_without_driver() -> Vec<String> {
    let Ok(dir) = std::fs::read_dir("/sys/bus/pci/devices") else {
        return Vec::new();
    };
    let mut found: Vec<String> = dir
        .flatten()
        .filter(|e| !e.path().join("driver").exists())
        .map(|e| {
            let read = |f: &str| std::fs::read_to_string(e.path().join(f)).unwrap_or_default().trim().to_owned();
            let hex = |s: String| s.trim_start_matches("0x").to_owned();
            let class = u32::from_str_radix(read("class").trim_start_matches("0x"), 16).unwrap_or(0);
            let name = e.file_name().to_string_lossy().into_owned();
            let short = name.strip_prefix("0000:").unwrap_or(&name).to_owned();
            format!("{short} {}:{} {}", hex(read("vendor")), hex(read("device")), class_name(class))
        })
        .collect();
    found.sort();
    found
}

/// What a PCI class code (class, subclass, interface) is, in a word or two.
fn class_name(class: u32) -> String {
    match (class >> 16, (class >> 8) & 0xff) {
        (0x01, _) => "storage".into(),
        (0x02, _) => "network".into(),
        (0x03, _) => "display".into(),
        (0x04, _) => "audio".into(),
        (0x06, 0x04) => "PCI bridge".into(),
        (0x06, _) => "bridge".into(),
        (0x07, 0x80) => "management engine".into(),
        (0x07, _) => "serial".into(),
        (0x08, _) => "system".into(),
        (0x0c, 0x03) => "USB".into(),
        (0x0c, 0x05) => "SMBus".into(),
        (0x0c, 0x80) => "serial bus".into(),
        (0x0c, _) => "serial bus".into(),
        (0x10, _) => "encryption".into(),
        (0x11, _) => "signal processing".into(),
        (0x12, _) => "accelerator".into(),
        _ => format!("class {class:06x}"),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn report(asleep_s: f64, error: &str) -> SleepReport {
        SleepReport {
            at: 0.0,
            asleep_s,
            kind: "s2idle".into(),
            low_power_s: None,
            woke_by: String::new(),
            alarm_s: None,
            alarm_error: String::new(),
            error: error.into(),
        }
    }

    #[test]
    fn sleeps_again_at_once_after_a_good_sleep_and_backs_off_after_bad_ones() {
        let mut retry = Retry::new();
        assert_eq!(retry.after(&report(3600.0, "")), 0.0);
        assert_eq!(retry.after(&report(1.0, "")), 15.0);
        assert_eq!(retry.after(&report(0.0, "mem: Device or resource busy")), 30.0);
        assert_eq!(retry.after(&report(2.0, "")), 60.0);
        assert_eq!(retry.after(&report(2.0, "")), 120.0);
        assert_eq!(retry.after(&report(2.0, "")), 120.0);
        assert_eq!(retry.after(&report(600.0, "")), 0.0);
        assert_eq!(retry.after(&report(2.0, "")), 15.0);
        retry.after(&report(2.0, ""));
        retry.reset();
        assert_eq!(retry.after(&report(2.0, "")), 15.0);
    }

    #[test]
    fn stays_awake_a_little_after_the_alarm() {
        let mut retry = Retry::new();
        retry.after(&report(1.0, ""));
        let alarm = SleepReport { woke_by: ALARM.into(), ..report(3600.0, "") };
        assert_eq!(retry.after(&alarm), AWAKE_FOR);
        // Not a bad sleep, however short.
        assert_eq!(retry.after(&SleepReport { asleep_s: 2.0, ..alarm }), AWAKE_FOR);
        assert_eq!(retry.after(&report(1.0, "")), 15.0);
    }

    #[test]
    fn plans_the_alarm() {
        let now = 1_796_342_400_000.0;
        assert_eq!(plan(None, now), Plan::Sleep(None));
        assert_eq!(plan(Some(now + 3_600_000.0), now), Plan::Sleep(Some(3600.0)));
        assert_eq!(plan(Some(now + 4_000.0), now), Plan::StayAwake(14.0));
        assert_eq!(plan(Some(now - 500.0), now), Plan::StayAwake(10.0));
        assert_eq!(plan(Some(now - 60_000.0), now), Plan::Sleep(None));
    }

    #[test]
    fn names_what_woke_it() {
        let before = vec![("PNP0C0D:00".to_owned(), 3), ("serio0".to_owned(), 10), ("LNXPWRBN:00".to_owned(), 1)];
        let after = vec![
            ("PNP0C0D:00".to_owned(), 4),
            ("serio0".to_owned(), 10),
            ("LNXPWRBN:00".to_owned(), 1),
            ("0000:00:14.0".to_owned(), 1),
        ];
        assert_eq!(woken_by(&before, &after), "lid, 0000:00:14.0");
        assert_eq!(woken_by(&before, &before), "");
    }

    #[test]
    fn reads_the_kernels_sleep_states() {
        assert_eq!(pick_state("freeze mem disk\n"), Some("mem"));
        assert_eq!(pick_state("freeze\n"), Some("freeze"));
        assert_eq!(pick_state(""), None);
        assert_eq!(chosen("s2idle [deep]\n"), Some("deep"));
        assert_eq!(chosen("[s2idle]\n"), Some("s2idle"));
        assert_eq!(class_name(0x040380), "audio");
        assert_eq!(class_name(0x0c0340), "USB");
    }
}
