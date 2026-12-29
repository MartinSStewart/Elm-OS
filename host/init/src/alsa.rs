//! Playing sound on the sound card, and recording from a microphone, with ALSA's kernel interface (/dev/snd), without
//! alsa-lib: the few ioctls that needs, as tinyalsa does. The layouts are those of
//! <sound/asound.h> on x86-64 (the tests check their sizes against it).
//!
//! `Pcm::open` takes the first playback device that isn't HDMI's (else HDMI's), at 16-bit
//! stereo, 48 kHz where it can, with a short buffer: ALSA's own `start_threshold` (the
//! first frame written starts it) and `stop_threshold` (an empty buffer is an underrun)
//! are left as they are. `unmute` turns the card's playback switches on and its
//! playback volumes up, as nothing else (alsactl) does at boot. `inputs` and `Microphone` are the
//! same for recording.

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
const FORMAT_S24_3LE: u32 = 32;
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
const ELEM_TYPE_ENUMERATED: i32 = 3;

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

/// How long after it starts the kernel has to find the speakers' sound card, in seconds.
pub const CARDS_FOUND_BY: f64 = 10.0;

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
    /// Waits for the speakers' card until then (`sys::now`), before it settles for HDMI's.
    pub fn open(cards_found_by: f64) -> io::Result<Pcm> {
        let mut devices = playback_devices();
        // The startup sound comes as soon as the first frame is on screen, when the
        // kernel may still be finding the sound cards, or have only the graphics card's.
        while crate::sys::now() < cards_found_by && !devices.iter().any(|(_, _, name)| !is_hdmi(name)) {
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

    pub fn is_hdmi(&self) -> bool {
        is_hdmi(&self.name)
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
/// quiet without it. A headset's has a control of its own for the first part (`Boost`).
const MICROPHONE_GAIN: i64 = 1200;
const MICROPHONE_BOOST: i64 = 2000;

/// Turns the capture switches of `card` on, its capture volumes to `MICROPHONE_GAIN` and its
/// microphones' boosts to `MICROPHONE_BOOST`, or for one that doesn't say how loud its steps
/// are, to two thirds.
fn turn_on_microphone(card: u32) -> io::Result<()> {
    let (file, controls) = controls(card)?;
    for (id, name) in controls {
        let switch = name.ends_with("Capture Switch");
        let gain = match () {
            _ if name.ends_with("Capture Volume") => MICROPHONE_GAIN,
            _ if name.contains("Mic") && name.ends_with("Boost Volume") => MICROPHONE_BOOST,
            _ if switch => 0,
            _ => continue,
        };
        let mut info = ElemInfo { id, kind: 0, access: 0, count: 0, owner: 0, value: [0; 16], reserved: [0; 64] };
        if ioctl(&file, CTL_ELEM_INFO, &mut info).is_err() {
            continue;
        }
        let (min, max) = (info.value[0], info.value[1]);
        let to = match (info.kind, switch) {
            (ELEM_TYPE_BOOLEAN, true) => 1,
            (ELEM_TYPE_INTEGER, false) => match decibels(&file, &info) {
                Some((lowest, step)) if step > 0 => (min + (gain - lowest) / step).clamp(min, max),
                _ => min + (max - min) * 2 / 3,
            },
            _ => continue,
        };
        set_control(&file, &info, &name, to);
    }
    Ok(())
}

/// What a volume control's lowest value means, and each step up from it, in hundredths of a
/// decibel, if it says so: with steps (SNDRV_CTL_TLVT_DB_SCALE, HD Audio's), or by its lowest and
/// highest (SNDRV_CTL_TLVT_DB_MINMAX, or with its lowest being silence; USB's).
fn decibels(file: &File, info: &ElemInfo) -> Option<(i64, i64)> {
    #[repr(C)]
    struct Tlv {
        numid: u32,
        length: u32,
        tlv: [u32; 64],
    }
    let mut tlv = Tlv { numid: info.id.numid, length: 256, tlv: [0; 64] };
    ioctl(file, CTL_TLV_READ, &mut tlv).ok()?;
    let lowest = tlv.tlv[2] as i32 as i64;
    match tlv.tlv[0] {
        1 => Some((lowest, (tlv.tlv[3] & 0xffff) as i64)),
        4 | 5 => Some((lowest, (tlv.tlv[3] as i32 as i64 - lowest) / (info.value[1] - info.value[0]).max(1))),
        _ => None,
    }
}

/// Whether a microphone is in one of the card's jacks: Nothing if it has none that can tell
/// (a "Phantom Jack" can't).
fn microphone_plugged_in(card: u32) -> Option<bool> {
    let (file, controls) = controls(card).ok()?;
    jacks(&file, &controls).into_iter().map(|(_, plugged_in)| plugged_in).reduce(|a, b| a || b)
}

/// The card's microphone jacks that can tell whether something is plugged in, without " Jack".
fn jacks(file: &File, controls: &[(ElemId, String)]) -> Vec<(String, bool)> {
    let jack = |(id, name): &(ElemId, String)| {
        let jack = name.strip_suffix(" Jack").filter(|jack| jack.contains("Mic") && !jack.ends_with("Phantom"))?;
        let mut value = ElemValue { id: *id, indirect: 0, value: [0; 128], reserved: [0; 128] };
        ioctl(file, CTL_ELEM_READ, &mut value).ok()?;
        Some((jack.to_owned(), value.value[0] & 1 == 1))
    };
    controls.iter().filter_map(jack).collect()
}

/// Has an HD Audio card with several inputs record from the jack that has something in it, or if
/// none can tell, from a headset's: it stays at the first otherwise, unless the driver switches by
/// itself, and then there is no such control.
fn choose_input(card: u32) -> io::Result<()> {
    let (file, controls) = controls(card)?;
    let jacks = jacks(&file, &controls);
    for (id, name) in controls.iter().filter(|(_, name)| ["Input Source", "Capture Source"].contains(&name.as_str())) {
        let item = |n: u32| {
            // For a list: how many items it has and which one this is about, then that one's name.
            let mut info = ElemInfo { id: *id, kind: 0, access: 0, count: 0, owner: 0, value: [0; 16], reserved: [0; 64] };
            info.value[0] = (n as i64) << 32;
            ioctl(&file, CTL_ELEM_INFO, &mut info).ok()?;
            let text: Vec<u8> = info.value[1..9].iter().flat_map(|v| v.to_le_bytes()).take_while(|&b| b != 0).collect();
            (info.kind == ELEM_TYPE_ENUMERATED).then(|| (info.value[0] as u32, String::from_utf8_lossy(&text).into_owned(), info))
        };
        let Some((count, _, info)) = item(0) else { continue };
        let names: Vec<String> = (0..count.min(32)).filter_map(|n| item(n).map(|(_, name, _)| name)).collect();
        if let Some(n) = input_to_use(&names, &jacks) {
            log!("audio", "{name}: {}", names[n]);
            // Each channel's is 32 bits of the 64.
            set_control(&file, &info, name, n as i64 | (n as i64) << 32);
        }
    }
    Ok(())
}

fn input_to_use(inputs: &[String], jacks: &[(String, bool)]) -> Option<usize> {
    let plugged_in = |input: &String| jacks.iter().any(|(jack, plugged_in)| *plugged_in && jack == input);
    inputs.iter().position(plugged_in).or_else(|| inputs.iter().position(|input| input.contains("Headset Mic")))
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

/// A device to record from.
#[derive(Clone, PartialEq)]
pub struct Input {
    card: u32,
    device: u32,
    name: String,
    /// It is the jack of a headset or microphone that is plugged in.
    headset: bool,
}

/// What there is to record from, the best first. This changes when something is plugged in or out:
/// a sound card whose microphone jacks all say they are empty isn't there, as it would record
/// silence.
pub fn inputs() -> Vec<Input> {
    let input = |(card, device, name): (u32, u32, String)| {
        let built_in_or_usb = name.contains("USB") || name.contains("DMIC");
        let plugged_in = if built_in_or_usb { None } else { microphone_plugged_in(card) };
        (plugged_in != Some(false)).then_some(Input { card, device, name, headset: plugged_in == Some(true) })
    };
    let mut inputs: Vec<Input> = devices("capture").into_iter().filter_map(input).collect();
    inputs.sort_by_key(|i| (microphone_order(&i.name, i.headset), i.card, i.device));
    inputs
}

/// How samples are written: in 2, 3 or 4 bytes, the last two of which are its highest 16 bits.
const SAMPLE_FORMATS: [(u32, usize); 3] = [(FORMAT_S16_LE, 2), (FORMAT_S32_LE, 4), (FORMAT_S24_3LE, 3)];

/// A recording stream.
pub struct Microphone {
    file: File,
    pub name: String,
    pub rate: u32,
    channels: usize,
    sample_bytes: usize,
    /// The channel used (`loudest_channel`).
    channel: usize,
}

impl Microphone {
    /// The first of these that can be recorded from.
    pub fn open(inputs: &[Input]) -> io::Result<Microphone> {
        let mut last = io::Error::new(io::ErrorKind::NotFound, "none is plugged in, and Elm OS found none built into this computer");
        for Input { card, device, name, headset } in inputs {
            let path = format!("/dev/snd/pcmC{card}D{device}c");
            // Not waiting for one that another program has (on the dev runner).
            let opened = OpenOptions::new().read(true).write(true).custom_flags(libc::O_NONBLOCK).open(&path);
            match opened.and_then(|file| Microphone::set_up(file, what_to_call_it(*card, name, *headset))) {
                Ok(microphone) => {
                    if let Err(e) = turn_on_microphone(*card).and_then(|()| choose_input(*card)) {
                        log!("audio", "couldn't turn the microphone up: {e}");
                    }
                    log!("audio", "recording from {path} ({name}), {} Hz, {} channels, {} bytes a sample, headset: {headset}",
                        microphone.rate, microphone.channels, microphone.sample_bytes);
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
        for rate in [48000, 44100, 96000, 32000, 24000, 16000, 8000] {
            for (format, sample_bytes) in SAMPLE_FORMATS {
                let mut p = HwParams::any();
                p.mask(ACCESS, ACCESS_RW_INTERLEAVED);
                p.mask(FORMAT, format);
                p.mask(SUBFORMAT, SUBFORMAT_STD);
                p.range(CHANNELS, 1, 32);
                p.range(RATE, rate, rate);
                p.range(PERIOD_SIZE, rate / 200, rate / 50);
                p.range(BUFFER_SIZE, rate / 20, rate / 2);
                // The kernel picks the lowest of what is left: the fewest channels.
                match ioctl(&file, HW_PARAMS, &mut p) {
                    Ok(()) => {
                        ioctl::<u8>(&file, PREPARE, std::ptr::null_mut())?;
                        let channels = p.intervals[CHANNELS].min as usize;
                        return Ok(Microphone { file, name, rate, channels, sample_bytes, channel: 0 });
                    }
                    Err(e) => last = Some(e),
                }
            }
        }
        Err(last.unwrap_or_else(|| io::Error::other("no hardware parameters")))
    }

    /// Frames heard that `read` hasn't given yet.
    pub fn pending(&self) -> io::Result<i64> {
        let mut frames: i64 = 0;
        ioctl(&self.file, DELAY, &mut frames)?;
        Ok(frames)
    }

    /// Waits for the next `frames` samples, 16-bit, of one channel.
    pub fn read(&mut self, frames: usize) -> io::Result<Vec<i16>> {
        let frame_bytes = self.channels * self.sample_bytes;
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
        let channels = split(&buffer, self.channels, self.sample_bytes);
        self.channel = loudest_channel(&channels, self.channel);
        Ok(channels.into_iter().nth(self.channel).unwrap_or_default())
    }
}

fn what_to_call_it(card: u32, name: &str, headset: bool) -> String {
    match name {
        _ if name.contains("DMIC") => "Built-in microphone".to_owned(),
        _ if headset => "Headset microphone".to_owned(),
        _ => card_name(card).unwrap_or(name.to_owned()),
    }
}

/// What the sound card is called, such as "Blue Yeti", from /proc/asound/cards:
/// ` 1 [Microphone     ]: USB-Audio - Blue Yeti`.
fn card_name(card: u32) -> Option<String> {
    let cards = std::fs::read_to_string("/proc/asound/cards").ok()?;
    let line = cards.lines().find(|line| line.split_once('[').is_some_and(|(number, _)| number.trim() == card.to_string()))?;
    line.split_once(" - ").map(|(_, name)| name.trim().to_owned())
}

/// Each channel's samples, as 16-bit.
fn split(buffer: &[u8], channels: usize, sample_bytes: usize) -> Vec<Vec<i16>> {
    let sample = |b: &[u8]| i16::from_le_bytes([b[sample_bytes - 2], b[sample_bytes - 1]]);
    (0..channels).map(|channel| buffer.chunks_exact(sample_bytes).skip(channel).step_by(channels).map(sample).collect()).collect()
}

/// The channel used before, unless another is a lot louder: a microphone may be on only one of
/// them, or on two with one upside down, which add up to silence.
fn loudest_channel(channels: &[Vec<i16>], before: usize) -> usize {
    let height = |channel: usize| channels[channel].iter().max().map_or(0, |&m| m as i32) - channels[channel].iter().min().map_or(0, |&m| m as i32);
    let loudest = (0..channels.len()).max_by_key(|&channel| height(channel)).unwrap_or(before);
    if height(loudest) > 4 * height(before) + 100 { loudest } else { before }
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
    use super::{input_to_use, is_output, loudest_channel, microphone_order, split};

    #[test]
    fn microphones() {
        let mut names = ["ALC3246 Analog", "DMIC16kHz (*)", "DMIC (*)", "USB Audio"];
        names.sort_by_key(|name| microphone_order(name, false));
        assert_eq!(names, ["USB Audio", "DMIC (*)", "ALC3246 Analog", "DMIC16kHz (*)"]);
        assert!(microphone_order("HDA Analog (*)", true) < microphone_order("DMIC (*)", true));
    }

    #[test]
    fn splits_channels() {
        assert_eq!(split(&[1, 0, 3, 0, 255, 255, 253, 255], 2, 2), [[1, -1], [3, -3]]);
        assert_eq!(split(&[9, 9, 5, 0, 9, 9, 254, 255], 1, 4), [[5, -2]]);
        assert_eq!(split(&[9, 5, 0, 9, 254, 255], 1, 3), [[5, -2]]);
    }

    #[test]
    fn picks_a_channel() {
        let (quiet, loud) = (vec![5, -5], vec![900, -900]);
        assert_eq!(loudest_channel(&[quiet.clone(), loud.clone()], 0), 1);
        assert_eq!(loudest_channel(&[loud.clone(), quiet], 0), 0);
        assert_eq!(loudest_channel(&[loud, vec![1000, -1000]], 0), 0);
    }

    #[test]
    fn picks_an_input() {
        let names = |names: &[&str]| names.iter().map(|n| n.to_string()).collect::<Vec<_>>();
        let desktop = names(&["Front Mic", "Rear Mic", "Line"]);
        assert_eq!(input_to_use(&desktop, &[("Front Mic".into(), false), ("Rear Mic".into(), true)]), Some(1));
        assert_eq!(input_to_use(&desktop, &[("Front Mic".into(), false)]), None);
        assert_eq!(input_to_use(&names(&["Headphone Mic", "Headset Mic"]), &[]), Some(1));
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
