//! Playing sound on the sound card, and recording from a microphone, with ALSA's kernel interface (/dev/snd), without
//! alsa-lib: the few ioctls that needs, as tinyalsa does. The layouts are those of
//! <sound/asound.h> on x86-64 (the tests check their sizes against it).
//!
//! `Pcm::open` takes the first playback device that isn't HDMI's (else HDMI's), at 16-bit
//! stereo, 48 kHz where it can, with a short buffer: ALSA's own `start_threshold` (the
//! first frame written starts it) and `stop_threshold` (an empty buffer is an underrun)
//! are left as they are. `unmute` turns the card's playback switches on and its
//! playback volumes up, as nothing else (alsactl) does at boot. `Microphone` is the same
//! for recording.

use std::fs::{File, OpenOptions};
use std::io;
use std::os::fd::AsRawFd;
use std::os::unix::fs::OpenOptionsExt;
use std::time::Duration;

const HW_PARAMS: u64 = 0xc260_4111;
const PREPARE: u64 = 0x4140;
const DELAY: u64 = 0x8008_4121;
const WRITEI_FRAMES: u64 = 0x4018_4150;
const DROP: u64 = 0x4143;
const READI_FRAMES: u64 = 0x8018_4151;
const CTL_ELEM_LIST: u64 = 0xc050_5510;
const CTL_ELEM_INFO: u64 = 0xc110_5511;
const CTL_ELEM_READ: u64 = 0xc4c8_5512;
const CTL_ELEM_WRITE: u64 = 0xc4c8_5513;
const CTL_TLV_READ: u64 = 0xc008_551a;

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
const FORMAT_S32_LE: u32 = 10;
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
    /// Only read from when playing.
    buf: *mut u8,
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

/// The playback devices (card, device, name), the speakers' and headphones' before HDMI's.
fn playback_devices() -> Vec<(u32, u32, String)> {
    let mut found = devices("playback");
    found.sort_by_key(|(card, device, name)| (is_hdmi(name), *card, *device));
    found
}

/// The devices for `what` ("playback" or "capture"): card, device and name, from
/// /proc/asound/pcm.
fn devices(what: &str) -> Vec<(u32, u32, String)> {
    let text = std::fs::read_to_string("/proc/asound/pcm").unwrap_or_default();
    text.lines()
        .filter(|line| line.contains(what))
        .filter_map(|line| {
            let (ids, rest) = line.split_once(':')?;
            let (card, device) = ids.trim().split_once('-')?;
            let name = rest.split(':').next().unwrap_or("").trim().to_owned();
            Some((card.parse().ok()?, device.parse().ok()?, name))
        })
        .collect()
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
            let mut x = XferI { result: 0, buf: samples[at..].as_ptr() as *mut u8, frames: ((samples.len() - at) / 4) as u64 };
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
    let (file, controls) = controls(card)?;
    for (id, name) in controls {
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
        set_control(&file, &info, &name, to);
    }
    Ok(())
}

/// The controls of a sound card, with their names, and the file to set them through.
fn controls(card: u32) -> io::Result<(File, Vec<(ElemId, String)>)> {
    let file = OpenOptions::new().read(true).write(true).open(format!("/dev/snd/controlC{card}"))?;
    let empty = ElemId { numid: 0, iface: 0, device: 0, subdevice: 0, name: [0; 44], index: 0 };
    let mut list = ElemList { offset: 0, space: 0, used: 0, count: 0, pids: std::ptr::null_mut(), reserved: [0; 50] };
    ioctl(&file, CTL_ELEM_LIST, &mut list)?;
    let mut ids = vec![empty; list.count as usize];
    list.space = list.count;
    list.pids = ids.as_mut_ptr();
    ioctl(&file, CTL_ELEM_LIST, &mut list)?;
    ids.truncate(list.used as usize);
    let named = ids.into_iter().map(|id| {
        let name_len = id.name.iter().position(|&b| b == 0).unwrap_or(id.name.len());
        (id, String::from_utf8_lossy(&id.name[..name_len]).into_owned())
    });
    Ok((file, named.collect()))
}

/// Sets every channel of a control.
fn set_control(file: &File, info: &ElemInfo, name: &str, to: i64) {
    let mut value = ElemValue { id: info.id, indirect: 0, value: [0; 128], reserved: [0; 128] };
    for v in value.value.iter_mut().take((info.count as usize).min(128)) {
        *v = to;
    }
    match ioctl(file, CTL_ELEM_WRITE, &mut value) {
        Ok(()) => log!("audio", "{name}: {to}"),
        Err(e) => log!("audio", "couldn't set {name}: {e}"),
    }
}

/// How loud a microphone is set, in hundredths of a decibel over its own level: speech is
/// quiet without it.
const MICROPHONE_GAIN: i64 = 1200;

/// Turns the capture switches of `card` on and its capture volumes to `MICROPHONE_GAIN`, or
/// for one that doesn't say how loud its steps are, to two thirds.
fn turn_on_microphone(card: u32) -> io::Result<()> {
    let (file, controls) = controls(card)?;
    for (id, name) in controls {
        let switch = name.ends_with("Capture Switch");
        if !switch && !name.ends_with("Capture Volume") {
            continue;
        }
        let mut info = ElemInfo { id, kind: 0, access: 0, count: 0, owner: 0, value: [0; 16], reserved: [0; 64] };
        if ioctl(&file, CTL_ELEM_INFO, &mut info).is_err() {
            continue;
        }
        let (min, max) = (info.value[0], info.value[1]);
        let to = match (info.kind, switch) {
            (ELEM_TYPE_BOOLEAN, true) => 1,
            (ELEM_TYPE_INTEGER, false) => match decibels(&file, &info) {
                Some((lowest, step)) if step > 0 => (min + (MICROPHONE_GAIN - lowest) / step).clamp(min, max),
                _ => min + (max - min) * 2 / 3,
            },
            _ => continue,
        };
        set_control(&file, &info, &name, to);
    }
    Ok(())
}

/// What a volume control's lowest value means, and each step up from it, in hundredths of a
/// decibel, if it has steps of the same size (SNDRV_CTL_TLVT_DB_SCALE).
fn decibels(file: &File, info: &ElemInfo) -> Option<(i64, i64)> {
    const DB_SCALE: u32 = 1;
    #[repr(C)]
    struct Tlv {
        numid: u32,
        length: u32,
        tlv: [u32; 64],
    }
    let mut tlv = Tlv { numid: info.id.numid, length: 256, tlv: [0; 64] };
    ioctl(file, CTL_TLV_READ, &mut tlv).ok()?;
    (tlv.tlv[0] == DB_SCALE).then(|| (tlv.tlv[2] as i32 as i64, (tlv.tlv[3] & 0xffff) as i64))
}

/// Whether a headset's microphone is plugged into the card's jack.
fn headset_plugged_in(card: u32) -> bool {
    let Ok((file, controls)) = controls(card) else { return false };
    controls.into_iter().any(|(id, name)| {
        let mut value = ElemValue { id, indirect: 0, value: [0; 128], reserved: [0; 128] };
        name.contains("Mic") && name.ends_with("Jack") && ioctl(&file, CTL_ELEM_READ, &mut value).is_ok() && value.value[0] & 1 == 1
    })
}

/// How much to rather record from a device than from others, less being better: a USB one was
/// plugged in to be used, and so was a headset. Then the microphones built into a laptop
/// ("DMIC", from SOF), then a jack that may have nothing in it.
fn microphone_order(name: &str, headset: bool) -> u32 {
    match name {
        _ if name.contains("USB") => 0,
        _ if name.contains("DMIC16k") => 4,
        _ if name.contains("DMIC") => 2,
        _ if headset => 1,
        _ => 3,
    }
}

/// A recording stream.
pub struct Microphone {
    file: File,
    pub name: String,
    pub rate: u32,
    channels: usize,
    /// 32-bit samples rather than 16-bit.
    wide: bool,
}

impl Microphone {
    pub fn open() -> io::Result<Microphone> {
        let mut devices = devices("capture");
        devices.sort_by_cached_key(|(card, device, name)| (microphone_order(name, headset_plugged_in(*card)), *card, *device));
        let mut last = io::Error::new(io::ErrorKind::NotFound, "no microphone");
        for (card, device, name) in devices {
            let path = format!("/dev/snd/pcmC{card}D{device}c");
            // Not waiting for one that another program has (on the dev runner).
            let opened = OpenOptions::new().read(true).write(true).custom_flags(libc::O_NONBLOCK).open(&path);
            match opened.and_then(|file| Microphone::set_up(file, format!("{name} ({path})"))) {
                Ok(microphone) => {
                    if let Err(e) = turn_on_microphone(card) {
                        log!("audio", "couldn't turn the microphone up: {e}");
                    }
                    return Ok(microphone);
                }
                Err(e) => {
                    log!("audio", "couldn't use {path} ({name}): {e}");
                    last = e;
                }
            }
        }
        Err(last)
    }

    fn set_up(file: File, name: String) -> io::Result<Microphone> {
        // SAFETY: a system call on our descriptor: from here on, reads wait.
        unsafe { libc::fcntl(file.as_raw_fd(), libc::F_SETFL, 0) };
        let mut last = None;
        for rate in [48000, 44100, 32000, 16000] {
            for wide in [false, true] {
                let mut p = HwParams::any();
                p.mask(ACCESS, ACCESS_RW_INTERLEAVED);
                p.mask(FORMAT, if wide { FORMAT_S32_LE } else { FORMAT_S16_LE });
                p.mask(SUBFORMAT, SUBFORMAT_STD);
                p.range(CHANNELS, 1, 8);
                p.range(RATE, rate, rate);
                p.range(PERIOD_SIZE, rate / 200, rate / 50);
                p.range(BUFFER_SIZE, rate / 20, rate / 2);
                // The kernel picks the lowest of what is left: the fewest channels.
                match ioctl(&file, HW_PARAMS, &mut p) {
                    Ok(()) => {
                        ioctl::<u8>(&file, PREPARE, std::ptr::null_mut())?;
                        return Ok(Microphone { file, name, rate, channels: p.intervals[CHANNELS].min as usize, wide });
                    }
                    Err(e) => last = Some(e),
                }
            }
        }
        Err(last.unwrap_or_else(|| io::Error::other("no hardware parameters")))
    }

    /// Waits for the next `frames` samples: all the channels as one, 16-bit.
    pub fn read(&self, frames: usize) -> io::Result<Vec<i16>> {
        let frame_bytes = self.channels * if self.wide { 4 } else { 2 };
        let mut buffer = vec![0u8; frames * frame_bytes];
        let mut at = 0;
        while at < buffer.len() {
            let mut x = XferI { result: 0, buf: buffer[at..].as_mut_ptr(), frames: ((buffer.len() - at) / frame_bytes) as u64 };
            match ioctl(&self.file, READI_FRAMES, &mut x) {
                Ok(()) => at += x.result.max(0) as usize * frame_bytes,
                // We were late, or the computer slept: go on with what comes now.
                Err(e) if e.raw_os_error() == Some(libc::EPIPE) || e.raw_os_error() == Some(libc::ESTRPIPE) => {
                    ioctl::<u8>(&self.file, PREPARE, std::ptr::null_mut())?;
                }
                Err(e) if e.kind() == io::ErrorKind::Interrupted => {}
                Err(e) => return Err(e),
            }
        }
        Ok(mix(&buffer, self.channels, self.wide))
    }
}

/// The mean of each frame's channels, as 16-bit.
fn mix(buffer: &[u8], channels: usize, wide: bool) -> Vec<i16> {
    let sample = |b: &[u8]| if wide { i16::from_le_bytes([b[2], b[3]]) } else { i16::from_le_bytes([b[0], b[1]]) } as i32;
    let bytes = if wide { 4 } else { 2 };
    buffer.chunks_exact(channels * bytes).map(|frame| (frame.chunks_exact(bytes).map(sample).sum::<i32>() / channels as i32) as i16).collect()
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
    use super::{is_output, microphone_order, mix};

    #[test]
    fn microphones() {
        let mut names = ["ALC3246 Analog", "DMIC16kHz (*)", "DMIC (*)", "USB Audio"];
        names.sort_by_key(|name| microphone_order(name, false));
        assert_eq!(names, ["USB Audio", "DMIC (*)", "ALC3246 Analog", "DMIC16kHz (*)"]);
        assert!(microphone_order("HDA Analog (*)", true) < microphone_order("DMIC (*)", true));
    }

    #[test]
    fn mixes_channels() {
        assert_eq!(mix(&[1, 0, 3, 0, 255, 255, 253, 255], 2, false), [2, -2]);
        assert_eq!(mix(&[9, 9, 5, 0, 9, 9, 254, 255], 1, true), [5, -2]);
    }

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
