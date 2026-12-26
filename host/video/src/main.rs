//! elmos-video: decodes one H.264 or VP8 video for /init (init/src/video.rs starts one for each
//! video on screen).
//!
//! It is a process of its own because it reads files from anywhere: a broken one that makes
//! the decoder panic, or hang, or fill its memory ends or slows this process and nothing
//! else. For a file made to take the decoder over, it gives up what it could do harm with
//! (`lock_down`): it is nobody, sees no files but an empty folder, and has only its stdin,
//! its stdout and the memory for pictures (descriptor 3). It may have no more descriptors, but
//! one that was taken over can close one of these and make a connection in its place: what
//! keeps saved data safe is that it can't read it.
//!
//! common/src/video.rs has what goes over stdin and stdout. What the video is, how far to read
//! ahead in it and which picture to show is up to Elm and /init; this only decodes the pictures it
//! is sent, in order, while it has free places to put them.

use common::video::{self, Shared, SLOTS};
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
    /// H.264, which has start codes, rather than VP8, where these bytes can't be the start of a
    /// picture (a VP8 one that decoding can start at goes on with 0x9d).
    fn is_h264(&self) -> bool {
        self.data.starts_with(&[0, 0, 0, 1])
    }

    /// Whether decoding can start at it. For H.264 that is one with the parameter sets in front:
    /// Elm puts them there (VideoFile.elm), and browsers do in calls, some after a delimiter
    /// (a unit of kind 9, of 2 bytes).
    fn is_key(&self) -> bool {
        let first = |at: usize| self.data.get(at..at + 5).filter(|d| d[..4] == [0, 0, 0, 1]).map(|d| d[4] & 31);
        if self.is_h264() {
            first(0) == Some(7) || first(0) == Some(9) && first(6) == Some(7)
        } else {
            self.data.first().is_some_and(|b| b & 1 == 0)
        }
    }
}

/// For films (H.264) and calls (either).
enum Decoder {
    H264(rusty_h264_decoder::Decoder),
    Vp8(vp8_decoder::Decoder),
}

/// The brightness, or one of the two colours, of a decoded picture: its rows are `stride` apart.
struct Plane<'a> {
    from: &'a [u8],
    stride: usize,
}

impl Decoder {
    /// One for pictures like `unit`.
    fn new(unit: &Unit) -> Decoder {
        if unit.is_h264() {
            Decoder::H264(rusty_h264_decoder::Decoder::new())
        } else {
            Decoder::Vp8(vp8_decoder::Decoder::new())
        }
    }

    fn is_for(&self, unit: &Unit) -> bool {
        matches!(self, Decoder::H264(_)) == unit.is_h264()
    }

    /// Decodes a picture and gives it to `show`: its size, and its Y, Cb and Cr.
    fn decode(&mut self, data: &[u8], show: impl FnOnce(u32, u32, [Plane; 3])) -> Result<(), String> {
        match self {
            Decoder::H264(decoder) => {
                if let Some(picture) = decoder.decode(data).map_err(|e| format!("{e:?}"))? {
                    let plane = |from, stride| Plane { from, stride };
                    let planes = [plane(&picture.y, picture.width), plane(&picture.u, picture.width / 2), plane(&picture.v, picture.width / 2)];
                    show(picture.width as u32, picture.height as u32, planes);
                    decoder.recycle_frame(picture);
                }
            }
            Decoder::Vp8(decoder) => {
                if let Some(picture) = decoder.decode(data).map_err(|e| format!("{e:?}"))? {
                    let colour = |from| Plane { from, stride: picture.uv_stride };
                    let planes = [Plane { from: picture.y, stride: picture.y_stride }, colour(picture.u), colour(picture.v)];
                    // Without the last column and row of an odd size, which VP8 allows (a shared
                    // window can have one): the pictures we share are of whole chroma pixels.
                    show(picture.width & !1, picture.height & !1, planes);
                }
            }
        }
        Ok(())
    }
}

/// How many pictures to leave out when this computer is too slow for the video: those before the
/// last one that is due and that decoding can start at. The sound goes on, so without this the
/// picture would fall ever further behind it.
fn to_skip(units: &VecDeque<Unit>, now: f64) -> usize {
    units.iter().rposition(|u| u.is_key() && u.time <= now).unwrap_or(0)
}

struct State {
    /// None until the first picture.
    decoder: Option<Decoder>,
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
                self.decoder = None;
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
            self.decoder = None;
        }
        let Some(unit) = self.units.pop_front() else { return };
        // Late, and one that comes after it is due already.
        let late = unit.time < self.now && self.units.iter().take(SLOTS).any(|u| u.time > unit.time && u.time <= self.now);
        let left_out = late && self.shown_late.elapsed() < SHOW_LATE_EVERY;
        let mut decoder = self.decoder.take().filter(|d| d.is_for(&unit)).unwrap_or_else(|| Decoder::new(&unit));
        let free = &mut self.free;
        let mut placed = None;
        let result = decoder.decode(&unit.data, |w, h, planes| {
            if left_out || !video::valid_size(w, h) {
                return;
            }
            let Some(slot) = free.pop() else { return };
            let place = memory.slot_mut(slot as usize, video::picture_bytes(w, h));
            let (w2, h2) = (w as usize / 2, h as usize / 2);
            let mut at = 0;
            for (plane, (columns, rows)) in planes.iter().zip([(2 * w2, 2 * h2), (w2, h2), (w2, h2)]) {
                for row in plane.from.chunks(plane.stride).take(rows) {
                    place[at..at + columns].copy_from_slice(&row[..columns]);
                    at += columns;
                }
            }
            placed = Some((slot, w, h));
        });
        self.decoder = Some(decoder);
        if let Err(error) = result {
            if error != self.error {
                eprintln!("[video] at {:.0} ms: {error}", unit.time);
                self.error = error;
            }
        }
        let Some((slot, w, h)) = placed else { return };
        if late {
            self.shown_late = Instant::now();
        }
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

/// The folder that is this process's whole file system from then on (the Makefile makes it).
const NO_FILES: &std::ffi::CStr = c"/var/empty";

/// Gives up everything that decoding doesn't need, or as root, ends the process when it can't.
/// The dev runner's isn't root: it stays the user it is, and sees their files.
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
    // SAFETY: plain system calls on this process, and plain C strings.
    unsafe {
        if libc::geteuid() == 0 {
            let done = libc::chroot(NO_FILES.as_ptr()) == 0
                && libc::chdir(c"/".as_ptr()) == 0
                && libc::setgroups(0, std::ptr::null()) == 0
                && libc::setgid(65534) == 0
                && libc::setuid(65534) == 0;
            if !done {
                eprintln!("[video] couldn't give up root: {}", std::io::Error::last_os_error());
                std::process::exit(1);
            }
        }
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
        decoder: None,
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
            .scan(rusty_h264_decoder::Decoder::new(), |decoder, unit| Some(decoder.decode(unit).unwrap().unwrap()))
            .map(|picture| picture.y.iter().map(|&y| y as u32).sum())
            .collect();
        assert_eq!(
            sums,
            [344317, 343259, 345064, 346100, 343906, 340470, 342740, 341916, 339884, 338716, 338855, 339554]
        );
    }

    /// The first pictures of a call's camera (Chrome's made-up one, 640x480 VP8), each after its
    /// length: one that decoding can start at, then others. The sums are of the brightness of ffmpeg's pictures.
    #[test]
    fn vp8() {
        let mut film = &include_bytes!("../tests-data/call.vp8")[..];
        let mut decoder: Option<Decoder> = None;
        let mut sums = Vec::new();
        let mut keys = Vec::new();
        while let Some((length, rest)) = film.split_first_chunk() {
            let (data, rest) = rest.split_at(u32::from_le_bytes(*length) as usize);
            film = rest;
            let unit = Unit { time: 0.0, data: data.to_vec() };
            keys.push(unit.is_key());
            assert!(!unit.is_h264());
            let sum = |w: u32, h: u32, planes: [Plane; 3]| {
                let rows = planes[0].from.chunks(planes[0].stride).take(h as usize);
                sums.push(rows.map(|row| row[..w as usize].iter().map(|&y| y as u32).sum::<u32>()).sum::<u32>());
            };
            decoder.get_or_insert_with(|| Decoder::new(&unit)).decode(&unit.data, sum).unwrap();
        }
        assert_eq!(keys, [true, false, false, false]);
        assert_eq!(sums, [11012087, 12007444, 1427852, 2412365]);
    }
}
