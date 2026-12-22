//! Playing sound on the sound card, with ALSA's kernel interface (/dev/snd), without
//! alsa-lib: the few ioctls a player needs, as tinyalsa does. The layouts are those of
//! <sound/asound.h> on x86-64 (the tests check their sizes against it).
//!
//! `Pcm::open` takes the first playback device that isn't HDMI's (else HDMI's), at 16-bit
//! stereo, 48 kHz where it can, with a short buffer: ALSA's own `start_threshold` (the
//! first frame written starts it) and `stop_threshold` (an empty buffer is an underrun)
//! are left as they are. `unmute` turns the card's playback switches on and its
//! playback volumes up, as nothing else (alsactl) does at boot.

use std::fs::{File, OpenOptions};
use std::io;
use std::os::fd::AsRawFd;
use std::time::Duration;

const HW_PARAMS: u64 = 0xc260_4111;
const PREPARE: u64 = 0x4140;
const DELAY: u64 = 0x8008_4121;
const WRITEI_FRAMES: u64 = 0x4018_4150;
const DROP: u64 = 0x4143;
const CTL_ELEM_LIST: u64 = 0xc050_5510;
const CTL_ELEM_INFO: u64 = 0xc110_5511;
const CTL_ELEM_WRITE: u64 = 0xc4c8_5513;

const ACCESS: usize = 0;
const FORMAT: usize = 1;
const SUBFORMAT: usize = 2;
// Intervals, from SNDRV_PCM_HW_PARAM_SAMPLE_BITS (8).
const CHANNELS: usize = 10 - 8;
const RATE: usize = 11 - 8;
const PERIOD_SIZE: usize = 13 - 8;
const PERIODS: usize = 15 - 8;
const BUFFER_SIZE: usize = 17 - 8;

const ACCESS_RW_INTERLEAVED: u32 = 3;
const FORMAT_S16_LE: u32 = 2;
const SUBFORMAT_STD: u32 = 0;
const INTERVAL_INTEGER: u32 = 4;

#[repr(C)]
#[derive(Clone, Copy)]
struct Mask {
    bits: [u32; 8],
}

#[repr(C)]
#[derive(Clone, Copy)]
struct Interval {
    min: u32,
    max: u32,
    flags: u32,
}

#[repr(C)]
#[derive(Clone, Copy)]
struct HwParams {
    flags: u32,
    masks: [Mask; 3],
    mres: [Mask; 5],
    intervals: [Interval; 12],
    ires: [Interval; 9],
    rmask: u32,
    cmask: u32,
    info: u32,
    msbits: u32,
    rate_num: u32,
    rate_den: u32,
    fifo_size: u64,
    sync: [u8; 16],
    reserved: [u8; 48],
}

#[repr(C)]
struct XferI {
    result: i64,
    buf: *const u8,
    frames: u64,
}

#[repr(C)]
#[derive(Clone, Copy)]
struct ElemId {
    numid: u32,
    iface: i32,
    device: u32,
    subdevice: u32,
    name: [u8; 44],
    index: u32,
}

#[repr(C)]
struct ElemList {
    offset: u32,
    space: u32,
    used: u32,
    count: u32,
    pids: *mut ElemId,
    reserved: [u8; 50],
}

#[repr(C)]
struct ElemInfo {
    id: ElemId,
    kind: i32,
    access: u32,
    count: u32,
    owner: i32,
    // For an integer control: min, max, step.
    value: [i64; 16],
    reserved: [u8; 64],
}

#[repr(C)]
struct ElemValue {
    id: ElemId,
    indirect: u32,
    value: [i64; 128],
    reserved: [u8; 128],
}

const _: () = assert!(std::mem::size_of::<HwParams>() == 608);
const _: () = assert!(std::mem::size_of::<XferI>() == 24);
const _: () = assert!(std::mem::size_of::<ElemId>() == 64);
const _: () = assert!(std::mem::size_of::<ElemList>() == 80);
const _: () = assert!(std::mem::size_of::<ElemInfo>() == 272);
const _: () = assert!(std::mem::size_of::<ElemValue>() == 1224);

const ELEM_TYPE_BOOLEAN: i32 = 1;
const ELEM_TYPE_INTEGER: i32 = 2;

fn ioctl<T>(file: &File, request: u64, arg: *mut T) -> io::Result<()> {
    // SAFETY: `arg` points to the struct `request` reads and writes, of its size.
    let r = unsafe { libc::ioctl(file.as_raw_fd(), request as _, arg) };
    if r < 0 {
        Err(io::Error::last_os_error())
    } else {
        Ok(())
    }
}

impl HwParams {
    /// Anything goes, as snd_pcm_hw_params_any.
    fn any() -> HwParams {
        let all = Mask { bits: [!0, !0, 0, 0, 0, 0, 0, 0] };
        let none = Mask { bits: [0; 8] };
        let any = Interval { min: 0, max: !0, flags: 0 };
        let zero = Interval { min: 0, max: 0, flags: 0 };
        HwParams {
            flags: 0,
            masks: [all; 3],
            mres: [none; 5],
            intervals: [any; 12],
            ires: [zero; 9],
            rmask: !0,
            cmask: 0,
            info: !0,
            msbits: 0,
            rate_num: 0,
            rate_den: 0,
            fifo_size: 0,
            sync: [0; 16],
            reserved: [0; 48],
        }
    }

    fn mask(&mut self, which: usize, value: u32) {
        self.masks[which].bits = [0; 8];
        self.masks[which].bits[(value / 32) as usize] = 1 << (value % 32);
    }

    fn range(&mut self, which: usize, min: u32, max: u32) {
        self.intervals[which] = Interval { min, max, flags: INTERVAL_INTEGER };
    }
}

/// A playback stream: 16-bit little-endian stereo.
pub struct Pcm {
    file: File,
    pub name: String,
    pub rate: u32,
    /// Frames in a period, and in the whole buffer.
    pub period: u32,
    pub buffer: u32,
    pub card: u32,
}

/// How long after it starts the kernel has to find the speakers' sound card, in seconds:
/// until then, `Pcm::open` waits for one.
const CARDS_FOUND_BY: f64 = 10.0;

fn is_hdmi(name: &str) -> bool {
    name.contains("HDMI") || name.contains("DP")
}

/// The playback devices (card, device, name), from /proc/asound/pcm, the speakers' and
/// headphones' before HDMI's.
fn playback_devices() -> Vec<(u32, u32, String)> {
    let text = std::fs::read_to_string("/proc/asound/pcm").unwrap_or_default();
    let mut found: Vec<(u32, u32, String)> = text
        .lines()
        .filter(|line| line.contains("playback"))
        .filter_map(|line| {
            let (ids, rest) = line.split_once(':')?;
            let (card, device) = ids.trim().split_once('-')?;
            let name = rest.split(':').next().unwrap_or("").trim().to_owned();
            Some((card.parse().ok()?, device.parse().ok()?, name))
        })
        .collect();
    found.sort_by_key(|(card, device, name)| (is_hdmi(name), *card, *device));
    found
}

impl Pcm {
    pub fn open() -> io::Result<Pcm> {
        let mut devices = playback_devices();
        // The startup sound comes as soon as the first frame is on screen, when the
        // kernel may still be finding the sound cards, or have only the graphics card's.
        while crate::sys::now() < CARDS_FOUND_BY && !devices.iter().any(|(_, _, name)| !is_hdmi(name)) {
            std::thread::sleep(Duration::from_millis(50));
            devices = playback_devices();
        }
        if devices.is_empty() {
            return Err(io::Error::new(io::ErrorKind::NotFound, "no sound card (no playback device in /proc/asound/pcm)"));
        }
        let mut last = None;
        for (card, device, name) in devices {
            let path = format!("/dev/snd/pcmC{card}D{device}p");
            match OpenOptions::new().write(true).open(&path).and_then(|file| Pcm::set_up(file, card, format!("{name} ({path})"))) {
                Ok(pcm) => return Ok(pcm),
                Err(e) => {
                    log!("audio", "couldn't use {path} ({name}): {e}");
                    last = Some(e);
                }
            }
        }
        Err(last.unwrap_or_else(|| io::Error::other("no playback device")))
    }

    fn set_up(file: File, card: u32, name: String) -> io::Result<Pcm> {
        // 10 ms periods, four of them, at 48 kHz; or whatever is closest.
        let tries: [(u32, (u32, u32), (u32, u32)); 3] = [
            (48000, (480, 480), (4, 4)),
            (48000, (256, 1024), (2, 8)),
            (44100, (256, 1024), (2, 8)),
        ];
        let mut last = None;
        for (rate, period, periods) in tries {
            let mut p = HwParams::any();
            p.mask(ACCESS, ACCESS_RW_INTERLEAVED);
            p.mask(FORMAT, FORMAT_S16_LE);
            p.mask(SUBFORMAT, SUBFORMAT_STD);
            p.range(CHANNELS, 2, 2);
            p.range(RATE, rate, rate);
            p.range(PERIOD_SIZE, period.0, period.1);
            p.range(PERIODS, periods.0, periods.1);
            p.range(BUFFER_SIZE, 0, 4096);
            match ioctl(&file, HW_PARAMS, &mut p) {
                Ok(()) => {
                    let pcm = Pcm {
                        file,
                        name,
                        rate: p.intervals[RATE].min,
                        period: p.intervals[PERIOD_SIZE].min,
                        buffer: p.intervals[BUFFER_SIZE].min,
                        card,
                    };
                    pcm.prepare()?;
                    return Ok(pcm);
                }
                Err(e) => last = Some(e),
            }
        }
        Err(last.unwrap_or_else(|| io::Error::other("no hardware parameters")))
    }

    pub fn prepare(&self) -> io::Result<()> {
        ioctl::<u8>(&self.file, PREPARE, std::ptr::null_mut())
    }

    /// Stops at once, dropping what's buffered (then `prepare` to play again).
    pub fn drop_buffered(&self) -> io::Result<()> {
        ioctl::<u8>(&self.file, DROP, std::ptr::null_mut())
    }

    /// Frames written that haven't been heard yet.
    pub fn delay(&self) -> io::Result<i64> {
        let mut frames: i64 = 0;
        ioctl(&self.file, DELAY, &mut frames)?;
        Ok(frames)
    }

    /// Writes all of `samples` (left, right, 16-bit little-endian), waiting for room. An
    /// underrun (EPIPE) or a suspend (ESTRPIPE) gets `prepare`d and the write tried
    /// again; `Ok(true)` says that happened, so the caller knows the timing slipped.
    pub fn write(&self, samples: &[u8]) -> io::Result<bool> {
        let mut slipped = false;
        let mut at = 0;
        while at < samples.len() {
            let mut x = XferI { result: 0, buf: samples[at..].as_ptr(), frames: ((samples.len() - at) / 4) as u64 };
            match ioctl(&self.file, WRITEI_FRAMES, &mut x) {
                Ok(()) => at += x.result.max(0) as usize * 4,
                Err(e) if e.raw_os_error() == Some(libc::EPIPE) || e.raw_os_error() == Some(libc::ESTRPIPE) => {
                    slipped = true;
                    self.prepare()?;
                }
                Err(e) if e.kind() == io::ErrorKind::Interrupted => {}
                Err(e) => return Err(e),
            }
        }
        Ok(slipped)
    }
}

/// Turns the playback switches of `card`'s outputs on and their playback volumes up to
/// the top (0 dB, on HD Audio codecs), as alsactl would at boot. The switches and
/// volumes of its inputs (`is_output`) are left as they are, off.
pub fn unmute(card: u32) -> io::Result<()> {
    let file = OpenOptions::new().read(true).write(true).open(format!("/dev/snd/controlC{card}"))?;
    let empty = ElemId { numid: 0, iface: 0, device: 0, subdevice: 0, name: [0; 44], index: 0 };
    let mut list = ElemList { offset: 0, space: 0, used: 0, count: 0, pids: std::ptr::null_mut(), reserved: [0; 50] };
    ioctl(&file, CTL_ELEM_LIST, &mut list)?;
    let mut ids = vec![empty; list.count as usize];
    list.space = list.count;
    list.pids = ids.as_mut_ptr();
    ioctl(&file, CTL_ELEM_LIST, &mut list)?;
    ids.truncate(list.used as usize);
    for id in ids {
        let name_len = id.name.iter().position(|&b| b == 0).unwrap_or(id.name.len());
        let name = String::from_utf8_lossy(&id.name[..name_len]).into_owned();
        let switch = name.ends_with("Playback Switch");
        let volume = name.ends_with("Playback Volume");
        if !switch && !volume || !is_output(&name) {
            continue;
        }
        let mut info = ElemInfo { id, kind: 0, access: 0, count: 0, owner: 0, value: [0; 16], reserved: [0; 64] };
        if ioctl(&file, CTL_ELEM_INFO, &mut info).is_err() {
            continue;
        }
        let to = match (info.kind, switch) {
            (ELEM_TYPE_BOOLEAN, true) => 1,
            (ELEM_TYPE_INTEGER, false) => info.value[1],
            _ => continue,
        };
        let mut value = ElemValue { id, indirect: 0, value: [0; 128], reserved: [0; 128] };
        for v in value.value.iter_mut().take((info.count as usize).min(128)) {
            *v = to;
        }
        match ioctl(&file, CTL_ELEM_WRITE, &mut value) {
            Ok(()) => log!("audio", "{name}: {to}"),
            Err(e) => log!("audio", "couldn't set {name}: {e}"),
        }
    }
    Ok(())
}

/// Whether a "... Playback Switch" or "... Playback Volume" control is one of an
/// output's (Master, PCM, Speaker, Headphone, ...), not of an input's. HD Audio codecs
/// can play their inputs (the internal microphone, line in, the PC beeper) straight
/// out of the speakers: turned up, a microphone next to them rings with whatever
/// plays, and howls. alsactl keeps those off and quiet too.
fn is_output(name: &str) -> bool {
    let words: Vec<&str> = name.split(' ').collect();
    !words.iter().enumerate().any(|(i, word)| {
        ["Mic", "CD", "Aux", "Beep", "Phone", "Video", "Loopback"].iter().any(|input| word.starts_with(input))
            // "Line" is line in; "Line Out" is an output.
            || word.starts_with("Line") && words.get(i + 1) != Some(&"Out")
    })
}

#[cfg(test)]
mod tests {
    use super::is_output;

    #[test]
    fn outputs_only() {
        for name in ["Master", "PCM", "Speaker", "Headphone", "Front", "Bass Speaker", "Line Out", "Surround"] {
            assert!(is_output(&format!("{name} Playback Volume")), "{name}");
        }
        for name in ["Mic", "Internal Mic", "Headset Mic", "Front Mic", "Line", "Line2", "Dock Line", "Beep", "CD", "Aux"] {
            assert!(!is_output(&format!("{name} Playback Switch")), "{name}");
        }
    }
}
