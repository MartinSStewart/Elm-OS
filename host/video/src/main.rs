//! elmos-video: decodes one H.264 video for /init (init/src/video.rs starts one for each
//! video on screen).
//!
//! It is a process of its own because it reads files from anywhere: a broken one that makes
//! the decoder panic, or hang, or fill its memory ends or slows this process and nothing
//! else. For a file made to take the decoder over, it gives up what it could do harm with
//! (`lock_down`): it is nobody, can't open files or make connections, and has only its
//! stdin, its stdout and the memory for pictures (descriptor 3).
//!
//! common/src/video.rs has what goes over stdin and stdout. What the video is, how far to read
//! ahead in it and which picture to show is up to Elm and /init; this only decodes the pictures it
//! is sent, in order, while it has free places to put them.

use common::video::{self, Shared, SLOTS};
use rusty_h264_decoder::Decoder;
use std::collections::VecDeque;
use std::io::{Read, Write};
use std::time::{Duration, Instant};

/// Memory for the decoder, on top of the shared pictures (which count too).
const MEMORY_LIMIT: u64 = (SLOTS * video::SLOT_BYTES) as u64 + (1 << 30);

/// While behind (after a jump into the middle, or when this computer is too slow for the
/// video), pictures whose time has passed are skipped, but one is shown this often.
const SHOW_LATE_EVERY: Duration = Duration::from_millis(250);

/// How far ahead of the screen to decode, in milliseconds, once `READY` pictures are ready:
/// each takes memory until it is shown.
const AHEAD: f64 = 300.0;
const READY: usize = 8;

struct Unit {
    time: f64,
    data: Vec<u8>,
}

impl Unit {
    /// Whether decoding can start at it: Elm puts the parameter sets in front of those
    /// (VideoFile.elm).
    fn is_key(&self) -> bool {
        self.data.get(..5).is_some_and(|d| d[..4] == [0, 0, 0, 1] && d[4] & 31 == 7)
    }
}

/// How many pictures to leave out when this computer is too slow for the video: those before the
/// last one that is due and that decoding can start at. The sound goes on, so without this the
/// picture would fall ever further behind it.
fn to_skip(units: &VecDeque<Unit>, now: f64) -> usize {
    units.iter().rposition(|u| u.is_key() && u.time <= now).unwrap_or(0)
}

struct State {
    decoder: Decoder,
    epoch: u32,
    units: VecDeque<Unit>,
    free: Vec<u32>,
    /// What the screen shows, in the video's time.
    now: f64,
    /// What came in and isn't a whole message yet.
    input: Vec<u8>,
    shown_late: Instant,
    /// The last error, so that a video full of them doesn't fill the log.
    error: String,
}

fn number<const N: usize>(bytes: &[u8]) -> Option<[u8; N]> {
    bytes.get(..N)?.try_into().ok()
}

impl State {
    /// Acts on the first message in `input`, if it is all there.
    fn message(&mut self) -> bool {
        let Some((&kind, rest)) = self.input.split_first() else { return false };
        let used = match kind {
            1 => {
                let Some(epoch) = number(rest) else { return false };
                self.epoch = u32::from_le_bytes(epoch);
                self.units.clear();
                self.decoder = Decoder::new();
                self.now = f64::MIN;
                4
            }
            2 => {
                let (Some(time), Some(len)) = (number(rest), rest.get(8..).and_then(number)) else { return false };
                let len = u32::from_le_bytes(len) as usize;
                let Some(data) = rest.get(12..12 + len) else { return false };
                self.units.push_back(Unit { time: f64::from_le_bytes(time), data: data.to_vec() });
                12 + len
            }
            3 => {
                let Some(time) = number(rest) else { return false };
                self.now = f64::from_le_bytes(time);
                8
            }
            4 => {
                let Some(slot) = number(rest) else { return false };
                self.free.push(u32::from_le_bytes(slot));
                4
            }
            _ => {
                eprintln!("[video] a message of kind {kind} from /init");
                std::process::exit(1);
            }
        };
        self.input.drain(..1 + used);
        true
    }

    /// Takes in what /init has sent; with `wait`, once there is something. False once it is gone.
    fn read(&mut self, wait: bool) -> bool {
        let mut buf = vec![0u8; 1 << 16];
        let mut wait = wait;
        loop {
            let mut poll = libc::pollfd { fd: 0, events: libc::POLLIN, revents: 0 };
            // SAFETY: polls one descriptor.
            if unsafe { libc::poll(&mut poll, 1, if wait { -1 } else { 0 }) } <= 0 {
                break;
            }
            match std::io::stdin().lock().read(&mut buf) {
                Ok(0) => return false,
                Ok(n) => self.input.extend_from_slice(&buf[..n]),
                Err(e) if e.kind() == std::io::ErrorKind::Interrupted => continue,
                Err(_) => return false,
            }
            wait = false;
        }
        while self.message() {}
        true
    }

    /// Whether to decode the next picture now.
    fn is_wanted(&self) -> bool {
        let ready = SLOTS.saturating_sub(self.free.len());
        !self.free.is_empty() && self.units.front().is_some_and(|u| ready < READY || u.time <= self.now + AHEAD)
    }

    /// Decodes the next picture, into a free place unless it is too late for it.
    fn decode(&mut self, memory: &mut Shared) {
        let skip = to_skip(&self.units, self.now);
        if skip > 0 {
            self.units.drain(..skip);
            self.decoder = Decoder::new();
        }
        let Some(unit) = self.units.pop_front() else { return };
        let picture = match self.decoder.decode(&unit.data) {
            Ok(Some(picture)) => picture,
            Ok(None) => return,
            Err(e) => {
                let error = format!("{e:?}");
                if error != self.error {
                    eprintln!("[video] at {:.0} ms: {error}", unit.time);
                    self.error = error;
                }
                return;
            }
        };
        let (w, h) = (picture.width as u32, picture.height as u32);
        // Late, and one that comes after it is due already.
        let late = unit.time < self.now && self.units.iter().take(SLOTS).any(|u| u.time > unit.time && u.time <= self.now);
        if (late && self.shown_late.elapsed() < SHOW_LATE_EVERY) || !video::valid_size(w, h) {
            self.decoder.recycle_frame(picture);
            return;
        }
        if late {
            self.shown_late = Instant::now();
        }
        let Some(slot) = self.free.pop() else { return };
        let (luma, chroma) = (w as usize * h as usize, (w as usize / 2) * (h as usize / 2));
        let place = memory.slot_mut(slot as usize, luma + 2 * chroma);
        place[..luma].copy_from_slice(&picture.y[..luma]);
        place[luma..luma + chroma].copy_from_slice(&picture.u[..chroma]);
        place[luma + chroma..].copy_from_slice(&picture.v[..chroma]);
        self.decoder.recycle_frame(picture);
        let mut message = Vec::with_capacity(24);
        for n in [self.epoch, slot, w, h] {
            message.extend_from_slice(&n.to_le_bytes());
        }
        message.extend_from_slice(&unit.time.to_le_bytes());
        let mut out = std::io::stdout().lock();
        if out.write_all(&message).and_then(|_| out.flush()).is_err() {
            std::process::exit(0);
        }
    }
}

/// Gives up everything that decoding doesn't need.
fn lock_down() {
    let limit = |resource, most: u64| {
        let limit = libc::rlimit { rlim_cur: most, rlim_max: most };
        // SAFETY: reads `limit`.
        unsafe { libc::setrlimit(resource, &limit) };
    };
    limit(libc::RLIMIT_AS, MEMORY_LIMIT);
    limit(libc::RLIMIT_CORE, 0);
    // No more descriptors: poll allows as many as it may have open, so not 0.
    limit(libc::RLIMIT_NOFILE, 4);
    // SAFETY: plain system calls on this process. They fail harmlessly when it isn't root (the
    // dev runner).
    unsafe {
        libc::setgroups(0, std::ptr::null());
        libc::setgid(65534);
        libc::setuid(65534);
        libc::prctl(libc::PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0);
        // Falling behind shows as pictures left out; the mouse and the sound come first.
        libc::setpriority(libc::PRIO_PROCESS, 0, 5);
    }
}

fn main() {
    let Some(mut memory) = Shared::map(3, true) else {
        eprintln!("[video] couldn't map the memory for pictures");
        std::process::exit(1);
    };
    lock_down();
    let mut state = State {
        decoder: Decoder::new(),
        epoch: 0,
        units: VecDeque::new(),
        free: (0..SLOTS as u32).collect(),
        now: f64::MIN,
        input: Vec::new(),
        shown_late: Instant::now(),
        error: String::new(),
    };
    loop {
        let idle = !state.is_wanted();
        if !state.read(idle) {
            return;
        }
        if state.is_wanted() {
            state.decode(&mut memory);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn skips_to_a_picture_it_can_start_at() {
        let unit = |time: f64, kind: u8| Unit { time, data: vec![0, 0, 0, 1, kind, 0] };
        // Two groups of pictures, each in the order they are decoded in: 0x67 is a sequence
        // parameter set, 0x41 a part of a picture.
        let units: VecDeque<Unit> =
            [(0.0, 0x67), (80.0, 0x41), (40.0, 0x41), (120.0, 0x67), (200.0, 0x41), (160.0, 0x41)].map(|(t, k)| unit(t, k)).into();
        assert_eq!(to_skip(&units, 100.0), 0);
        assert_eq!(to_skip(&units, 120.0), 3);
        assert_eq!(to_skip(&units, 1000.0), 3);
        assert_eq!(to_skip(&units.into_iter().skip(1).take(2).collect(), 1000.0), 0);
    }

    /// Pictures that no other refers to, with the `frame_num` of the reference picture before them,
    /// as bilibili's videos have (../../rusty_h264-decoder/README.md). The film is ffmpeg's testsrc2
    /// (64x64, x264 with bframes=3:b-pyramid=normal) with those numbers, and
    /// gaps_in_frame_num_allowed_flag, changed; the sums are of the brightness of ffmpeg's pictures.
    #[test]
    fn repeated_frame_number_is_no_gap() {
        let film = include_bytes!("../tests-data/repeated-frame-number.h264");
        let sums: Vec<u32> = rusty_h264_decoder::split_access_units(film)
            .into_iter()
            .scan(Decoder::new(), |decoder, unit| Some(decoder.decode(unit).unwrap().unwrap()))
            .map(|picture| picture.y.iter().map(|&y| y as u32).sum())
            .collect();
        assert_eq!(
            sums,
            [344317, 343259, 345064, 346100, 343906, 340470, 342740, 341916, 339884, 338716, 338855, 339554]
        );
    }
}
