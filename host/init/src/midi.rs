//! MIDI inputs: a USB piano keyboard, say. The kernel's USB audio driver
//! (snd-usb-audio) gives each one a raw MIDI device, /dev/snd/midiC<card>D<device>,
//! which reads as the bytes the keyboard sends. Elm gets them as they come
//! (`ToElm::Midi`) and puts the messages together itself (MidiViewer/Midi.elm).
//!
//! A thread of ours looks in /dev/snd once a second for devices plugged in (as
//! input.rs does for /dev/input), and reads the ones it has opened as bytes arrive. A
//! device that is unplugged fails its next read and is dropped. Each change goes to Elm
//! as the whole list (`ToElm::MidiDevices`), and so does the first look, even when it
//! finds nothing, so a program never keeps a keyboard from before a restart.
//!
//! Keyboards send real-time bytes several times a second whether anyone plays or not
//! (active sensing, and a clock while a rhythm plays): those are dropped here, as every
//! message Elm gets is written to the message log.
//!
//! ELMOS_MIDI_FILE=PATH (kernel command line, or the dev runner's environment) reads
//! PATH as one more MIDI device, named "test": a FIFO a test writes MIDI bytes into,
//! or a serial port. It is opened again whenever it ends.

use std::fs::{File, OpenOptions};
use std::io::Read;
use std::os::fd::AsRawFd;
use std::os::unix::fs::OpenOptionsExt;
use std::time::{Duration, Instant};

use protocol::{MidiDevice, ToElm};

/// How often to look for devices plugged in.
const SCAN_EVERY: Duration = Duration::from_secs(1);

struct Device {
    path: String,
    id: u64,
    name: String,
    file: File,
}

pub fn start() {
    let _ = std::thread::Builder::new().name("midi".into()).spawn(run);
}

fn run() {
    let test_file = std::env::var("ELMOS_MIDI_FILE").ok().filter(|p| !p.is_empty());
    let mut devices: Vec<Device> = Vec::new();
    let mut ids = Ids::default();
    // Paths that failed to open, so each failure is logged once.
    let mut failed: Vec<String> = Vec::new();
    let mut first = true;
    let mut scanned_at = Instant::now() - SCAN_EVERY;
    let mut buf = [0u8; 4096];
    loop {
        let mut changed = first;
        first = false;
        if scanned_at.elapsed() >= SCAN_EVERY {
            scanned_at = Instant::now();
            for (path, card) in device_paths(test_file.as_deref()) {
                if devices.iter().any(|d| d.path == path) {
                    continue;
                }
                // Non-blocking, so a FIFO with no writer yet doesn't hold us up.
                match OpenOptions::new().read(true).custom_flags(libc::O_NONBLOCK | libc::O_CLOEXEC).open(&path) {
                    Ok(file) => {
                        raw_if_terminal(&file);
                        let name = card.map_or_else(|| "test".to_string(), card_name);
                        log!("midi", "{path}: {name}");
                        failed.retain(|p| *p != path);
                        devices.push(Device { path, id: ids.next(), name, file });
                        changed = true;
                    }
                    Err(e) => {
                        // Another program has it (on the dev runner), or it is going away.
                        if !failed.contains(&path) {
                            log!("midi", "{path}: {e}");
                            failed.push(path);
                        }
                    }
                }
            }
        }
        if changed {
            send_devices(&devices);
        }

        let mut fds: Vec<libc::pollfd> =
            devices.iter().map(|d| libc::pollfd { fd: d.file.as_raw_fd(), events: libc::POLLIN, revents: 0 }).collect();
        let wait = SCAN_EVERY.saturating_sub(scanned_at.elapsed()).as_millis() as i32;
        if fds.is_empty() {
            std::thread::sleep(Duration::from_millis(wait.max(1) as u64));
            continue;
        }
        // SAFETY: polls descriptors we own, in a vector of the length given.
        unsafe { libc::poll(fds.as_mut_ptr(), fds.len() as libc::nfds_t, wait.max(1)) };

        let mut gone = Vec::new();
        for (i, fd) in fds.iter().enumerate() {
            if fd.revents == 0 {
                continue;
            }
            match read_all(&mut devices[i].file, &mut buf) {
                Ok(data) => {
                    let data = without_real_time(&data);
                    if !data.is_empty() {
                        crate::elm::send(&ToElm::Midi { device: devices[i].id, time: protocol::wall_clock_ms(), data });
                    }
                }
                Err(e) => {
                    log!("midi", "{}: {e}; dropped", devices[i].path);
                    gone.push(i);
                }
            }
        }
        if !gone.is_empty() {
            for i in gone.into_iter().rev() {
                devices.remove(i);
            }
            send_devices(&devices);
        }
    }
}

/// Everything waiting, or an error once the device is gone (a FIFO with no writer
/// left reads as its end, which counts as gone too: it is opened again at the next scan).
fn read_all(file: &mut File, buf: &mut [u8]) -> std::io::Result<Vec<u8>> {
    let mut out = Vec::new();
    loop {
        match file.read(buf) {
            Ok(0) if out.is_empty() => return Err(std::io::Error::new(std::io::ErrorKind::UnexpectedEof, "ended")),
            Ok(0) => return Ok(out),
            Ok(n) => out.extend_from_slice(&buf[..n]),
            Err(e) if e.kind() == std::io::ErrorKind::WouldBlock => return Ok(out),
            Err(e) if e.kind() == std::io::ErrorKind::Interrupted => {}
            Err(e) => return Err(e),
        }
    }
}

/// The devices open now, for the dev runner to send each program it starts (/init's
/// elm.rs keeps the last `MidiDevices` for that itself).
static OPEN: std::sync::Mutex<Vec<MidiDevice>> = std::sync::Mutex::new(Vec::new());

#[allow(dead_code)] // only the dev runner asks
pub fn devices_message() -> ToElm {
    ToElm::MidiDevices { devices: OPEN.lock().unwrap_or_else(|e| e.into_inner()).clone() }
}

fn send_devices(devices: &[Device]) {
    let devices: Vec<MidiDevice> = devices.iter().map(|d| MidiDevice { id: d.id, name: d.name.clone() }).collect();
    *OPEN.lock().unwrap_or_else(|e| e.into_inner()) = devices.clone();
    crate::elm::send(&ToElm::MidiDevices { devices });
}

/// The raw MIDI devices in /dev/snd, with their sound card's number, then the test file.
fn device_paths(test_file: Option<&str>) -> Vec<(String, Option<u32>)> {
    let mut paths: Vec<(String, Option<u32>)> = std::fs::read_dir("/dev/snd")
        .into_iter()
        .flatten()
        .flatten()
        .filter_map(|e| {
            let name = e.file_name().to_string_lossy().into_owned();
            let card = raw_midi_card(&name)?;
            Some((format!("/dev/snd/{name}"), Some(card)))
        })
        .collect();
    paths.sort();
    if let Some(path) = test_file {
        paths.push((path.to_string(), None));
    }
    paths
}

/// "midiC1D0" is card 1's first raw MIDI device.
fn raw_midi_card(name: &str) -> Option<u32> {
    let (card, device) = name.strip_prefix("midiC")?.split_once('D')?;
    device.parse::<u32>().ok()?;
    card.parse().ok()
}

/// The sound card's name as the driver gives it (the keyboard's USB product name,
/// for a USB one), or its short id.
fn card_name(card: u32) -> String {
    let id = || std::fs::read_to_string(format!("/sys/class/sound/card{card}/id")).ok();
    usb_product(card)
        .or_else(id)
        .map(|s| s.trim().to_string())
        .filter(|s| !s.is_empty())
        .unwrap_or_else(|| format!("card {card}"))
}

/// A USB card's product string, from the USB device the sound card hangs off.
fn usb_product(card: u32) -> Option<String> {
    let dev = std::fs::canonicalize(format!("/sys/class/sound/card{card}/device")).ok()?;
    // The sound card's device is a USB interface; its parent is the USB device.
    std::fs::read_to_string(dev.parent()?.join("product")).ok()
}

/// A serial port (ELMOS_MIDI_FILE=/dev/ttyS1, scripts/test-qemu.py) would otherwise
/// hold bytes back until a newline and change some of them, as for someone typing.
fn raw_if_terminal(file: &File) {
    // SAFETY: termios calls on a descriptor we own, into a struct of the right type.
    unsafe {
        let mut t: libc::termios = std::mem::zeroed();
        if libc::tcgetattr(file.as_raw_fd(), &mut t) == 0 {
            libc::cfmakeraw(&mut t);
            libc::tcsetattr(file.as_raw_fd(), libc::TCSANOW, &t);
        }
    }
}

/// Drops the real-time bytes, which may come anywhere, even inside another message.
fn without_real_time(data: &[u8]) -> Vec<u8> {
    data.iter().copied().filter(|&b| b < 0xF8).collect()
}

/// A new id for each device opened: the wall clock in microseconds, so they differ
/// from one boot to the next too, and never the same twice.
#[derive(Default)]
struct Ids {
    last: u64,
}

impl Ids {
    fn next(&mut self) -> u64 {
        let now = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map_or(0, |d| d.as_micros() as u64);
        self.last = now.max(self.last + 1);
        self.last
    }
}

#[cfg(test)]
mod tests {
    #[test]
    fn finds_raw_midi_devices_by_name() {
        assert_eq!(super::raw_midi_card("midiC1D0"), Some(1));
        assert_eq!(super::raw_midi_card("midiC12D3"), Some(12));
        assert_eq!(super::raw_midi_card("pcmC0D0p"), None);
        assert_eq!(super::raw_midi_card("midiC1"), None);
        assert_eq!(super::raw_midi_card("controlC0"), None);
    }

    #[test]
    fn real_time_bytes_are_dropped() {
        // Note on with active sensing (0xFE) and a clock (0xF8) in the middle of it.
        assert_eq!(super::without_real_time(&[0x90, 0xFE, 60, 0xF8, 100, 0xFE]), vec![0x90, 60, 100]);
    }

    #[test]
    fn ids_never_repeat() {
        let mut ids = super::Ids::default();
        let a = ids.next();
        let b = ids.next();
        assert!(b > a);
        assert!(a > 1_700_000_000_000_000);
    }
}
