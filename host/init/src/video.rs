//! Videos on the screen (`Effect::VideoData`, `Effect::ShowVideos`).
//!
//! Elm (VideoStream.elm) sends the compressed pictures of each video a little ahead of when
//! they are shown, and with each frame the moment each video is at. Each video gets a process,
//! elmos-video (host/video), which decodes them into memory it shares with us
//! (common/src/video.rs); each frame we pick the newest picture that is due, and the renderer
//! draws the triangles that show the video with it.
//!
//! Nothing here waits for a picture: when one isn't ready in time, the one before stays. After a
//! jump to another place, too, until the first picture from there is.

use std::collections::VecDeque;
use std::fs::File;
use std::io::{Read, Write};
use std::os::fd::{AsRawFd, FromRawFd};
use std::os::unix::process::CommandExt;
use std::process::{Child, Command, Stdio};
use std::sync::mpsc::{self, Receiver, Sender};

use common::video::{self, Colors, Picture, Shared, Shown};
use protocol::{ShownVideo, VideoPicture};

/// The most videos at once: each has a process and up to 24 pictures in memory.
const MAX_VIDEOS: usize = 8;

/// The renderer may still be reading the pictures of this many frames before the newest.
const FRAMES_READING: usize = 2;

/// A picture elmos-video has decoded.
#[derive(Clone, Copy)]
struct Decoded {
    epoch: u32,
    slot: u32,
    w: u32,
    h: u32,
    time: f64,
}

struct Video {
    id: u32,
    child: Child,
    /// To the thread that writes to its stdin, which can wait for it to read.
    commands: Sender<Vec<u8>>,
    /// From the thread that reads its stdout.
    decoded: Receiver<Decoded>,
    file: File,
    memory: Shared,
    /// `Shown::memory`.
    serial: u32,
    /// Counts the restarts, so that pictures from before the last one can be told apart.
    epoch: u32,
    /// Decoded and not shown yet.
    waiting: Vec<Decoded>,
    /// What it shows, and `Shown::stamp`.
    current: Option<(Decoded, u32)>,
    /// The places of pictures shown before that.
    retired: VecDeque<u32>,
    time: Option<f64>,
}

impl Drop for Video {
    fn drop(&mut self) {
        let _ = self.child.kill();
        let _ = self.child.wait();
    }
}

/// Memory for the pictures. Its size can't change, so elmos-video can't shorten it under us
/// (reading it would then end this process).
fn memory() -> std::io::Result<File> {
    // SAFETY: makes a new descriptor, which `file` owns.
    let file = unsafe {
        let fd = libc::memfd_create(c"video".as_ptr(), libc::MFD_CLOEXEC | libc::MFD_ALLOW_SEALING);
        if fd < 0 {
            return Err(std::io::Error::last_os_error());
        }
        File::from_raw_fd(fd)
    };
    file.set_len((video::SLOTS * video::SLOT_BYTES) as u64)?;
    // SAFETY: a system call on our descriptor.
    if unsafe { libc::fcntl(file.as_raw_fd(), libc::F_ADD_SEALS, libc::F_SEAL_SHRINK | libc::F_SEAL_GROW | libc::F_SEAL_SEAL) } < 0 {
        return Err(std::io::Error::last_os_error());
    }
    Ok(file)
}

/// /usr/bin/elmos-video, or for the dev runner the one built for this computer, next to it.
fn program() -> std::path::PathBuf {
    let installed = std::path::Path::new("/usr/bin/elmos-video");
    match std::env::current_exe() {
        Ok(exe) if !installed.exists() => exe.with_file_name("elmos-video-dev"),
        _ => installed.to_owned(),
    }
}

impl Video {
    fn start(id: u32, serial: u32) -> std::io::Result<Video> {
        let file = memory()?;
        let shared = Shared::map(file.as_raw_fd(), false).ok_or_else(std::io::Error::last_os_error)?;
        let fd = file.as_raw_fd();
        let mut command = Command::new(program());
        command.stdin(Stdio::piped()).stdout(Stdio::piped()).env_clear();
        // SAFETY: only dup2 and fcntl between fork and exec.
        unsafe {
            command.pre_exec(move || {
                let kept = if fd == 3 { libc::fcntl(3, libc::F_SETFD, 0) } else { libc::dup2(fd, 3) };
                if kept < 0 { Err(std::io::Error::last_os_error()) } else { Ok(()) }
            });
        }
        let mut child = command.spawn()?;
        let mut stdin = child.stdin.take().expect("piped");
        let mut stdout = child.stdout.take().expect("piped");
        let (commands, to_write) = mpsc::channel::<Vec<u8>>();
        let (read, decoded) = mpsc::channel();
        // Both threads end with the process, or when this Video is dropped.
        let writing = std::thread::Builder::new().name("video out".into()).spawn(move || {
            for bytes in to_write {
                if stdin.write_all(&bytes).is_err() {
                    break;
                }
            }
        });
        let reading = std::thread::Builder::new().name("video in".into()).spawn(move || {
            let mut m = [0u8; 24];
            while stdout.read_exact(&mut m).is_ok() {
                let n = |at: usize| u32::from_le_bytes(m[at..at + 4].try_into().unwrap());
                let time = f64::from_le_bytes(m[16..24].try_into().unwrap());
                if read.send(Decoded { epoch: n(0), slot: n(4), w: n(8), h: n(12), time }).is_err() {
                    break;
                }
            }
        });
        let video = Video {
            id,
            child,
            commands,
            decoded,
            file,
            memory: shared,
            serial,
            epoch: 0,
            waiting: Vec::new(),
            current: None,
            retired: VecDeque::new(),
            time: None,
        };
        // Without its threads it is stopped again (Drop).
        writing.and(reading).map(|_| video)
    }

    fn send(&self, kind: u8, fields: &[&[u8]]) {
        let mut message = vec![kind];
        for f in fields {
            message.extend_from_slice(f);
        }
        let _ = self.commands.send(message);
    }

    fn free(&self, slot: u32) {
        self.send(4, &[&slot.to_le_bytes()]);
    }

    fn ended(&mut self) -> bool {
        !matches!(self.child.try_wait(), Ok(None))
    }

    /// Picks the picture for this moment. `stamp` counts all videos' pictures.
    fn show(&mut self, time: f64, stamp: &mut u32) {
        if self.time != Some(time) {
            self.time = Some(time);
            self.send(3, &[&time.to_le_bytes()]);
        }
        while let Ok(d) = self.decoded.try_recv() {
            // What elmos-video says is checked: it reads untrusted files.
            if !video::valid_size(d.w, d.h) || d.slot as usize >= video::SLOTS || !d.time.is_finite() {
                log!("video", "elmos-video sent a picture that can't be: {}x{} in {}", d.w, d.h, d.slot);
            } else if d.epoch != self.epoch {
                self.free(d.slot);
            } else {
                self.waiting.push(d);
            }
        }
        self.waiting.sort_by(|a, b| a.time.total_cmp(&b.time));
        let due = self.waiting.iter().rposition(|d| d.time <= time);
        // A video can begin a little after its start: then its first picture shows until then.
        let nothing = !self.current.is_some_and(|(d, _)| d.epoch == self.epoch);
        let Some(i) = due.or((nothing && !self.waiting.is_empty()).then_some(0)) else { return };
        let picked = self.waiting[i];
        for skipped in self.waiting.drain(..=i).take(i).collect::<Vec<_>>() {
            self.free(skipped.slot);
        }
        // One that comes out late, after a newer one was shown, isn't shown any more.
        if self.current.is_some_and(|(d, _)| d.epoch == picked.epoch && d.time > picked.time && d.time <= time) {
            self.free(picked.slot);
            return;
        }
        *stamp = stamp.wrapping_add(1);
        if let Some((before, _)) = self.current.replace((picked, *stamp)) {
            self.retired.push_back(before.slot);
        }
        while self.retired.len() > FRAMES_READING {
            if let Some(slot) = self.retired.pop_front() {
                self.free(slot);
            }
        }
    }

    fn shown(&self, colors: Colors) -> Shown {
        match self.current {
            Some((d, stamp)) => {
                Shown { fd: self.file.as_raw_fd() as u32, memory: self.serial, stamp, slot: d.slot, w: d.w, h: d.h, colors }
            }
            None => Shown::default(),
        }
    }
}

#[derive(Default)]
pub struct Videos {
    videos: Vec<Video>,
    /// What each video of the newest `Effect::ShowVideos` shows, in its order.
    shown: Vec<Shown>,
    /// Count the pictures (`Shown::stamp`) and the videos started (`Shown::memory`) since boot, for
    /// every Elm program: elmos-gpu keeps a video's memory open for as long as its number is shown.
    stamp: u32,
    started: u32,
}

impl Videos {
    /// Another Elm program has started, which numbers its videos from the start again. The counts go
    /// on: when they began again too, elmos-gpu took the new program's first video for the last
    /// one's if it skipped the frame between them, and showed its last pictures over and over.
    pub fn program_started(&mut self) {
        self.videos.clear();
        self.shown.clear();
    }

    /// Effect::VideoData.
    pub fn data(&mut self, id: u32, restart: bool, pictures: Vec<VideoPicture>) {
        if restart && self.videos.iter_mut().any(|v| v.id == id && v.ended()) {
            self.videos.retain(|v| v.id != id);
        }
        if restart && !self.videos.iter().any(|v| v.id == id) {
            if self.videos.len() >= MAX_VIDEOS {
                log!("video", "{MAX_VIDEOS} videos are open: not opening another");
                return;
            }
            self.started = self.started.wrapping_add(1);
            match Video::start(id, self.started) {
                Ok(video) => self.videos.push(video),
                Err(e) => {
                    log!("video", "couldn't start {}: {e}", program().display());
                    return;
                }
            }
        }
        // Without one: it couldn't be started, or its decoder ended before a restart.
        let Some(video) = self.videos.iter_mut().find(|v| v.id == id) else { return };
        if restart {
            video.epoch = video.epoch.wrapping_add(1);
            for d in std::mem::take(&mut video.waiting) {
                video.free(d.slot);
            }
            video.time = None;
            video.send(1, &[&video.epoch.to_le_bytes()]);
        }
        for p in pictures {
            video.send(2, &[&p.time_ms.to_le_bytes(), &(p.data.len() as u32).to_le_bytes(), &p.data]);
        }
    }

    /// Effect::ShowVideos: closes the others, and picks each one's picture. Says whether any
    /// shows another picture than it did.
    pub fn show(&mut self, shown: &[ShownVideo]) -> bool {
        self.videos.retain(|v| shown.iter().any(|s| s.video == v.id));
        let mut now = Vec::with_capacity(shown.len());
        for s in shown {
            let colors = Colors { bt709: s.bt709, full_range: s.full_range };
            now.push(match self.videos.iter_mut().find(|v| v.id == s.video) {
                Some(video) => {
                    video.show(s.time_ms, &mut self.stamp);
                    video.shown(colors)
                }
                None => Shown::default(),
            });
        }
        let changed = now != self.shown;
        self.shown = now;
        changed
    }

    /// For elmos-gpu.
    pub fn shown(&self) -> &[Shown] {
        &self.shown
    }

    /// For the rasteriser.
    pub fn pictures(&self) -> Vec<Option<Picture<'_>>> {
        self.shown
            .iter()
            .map(|s| {
                let video = self.videos.iter().find(|v| v.serial == s.memory).filter(|_| s.is_valid())?;
                Some(Picture {
                    w: s.w as usize,
                    h: s.h as usize,
                    planes: video.memory.slot(s.slot as usize, video::picture_bytes(s.w, s.h)),
                    colors: s.colors,
                })
            })
            .collect()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// A video of the next Elm program isn't taken for one of the last program's by elmos-gpu.
    #[test]
    fn numbers_go_on_in_the_next_program() {
        let mut videos = Videos { stamp: 70, started: 1, ..Videos::default() };
        videos.shown.push(Shown { memory: 1, stamp: 70, ..Shown::default() });
        videos.program_started();
        assert!(videos.shown().is_empty());
        assert_eq!((videos.stamp, videos.started), (70, 1));
    }
}
