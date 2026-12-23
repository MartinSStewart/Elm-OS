//! Talking to the GPU renderer, /usr/bin/elmos-gpu (host/gpu). /init is one static
//! binary, and Mesa's drivers are shared libraries that can't be loaded into it, so
//! the renderer is its own dynamically linked program that owns the display.
//!
//!   its stdin  <- frames: u32 number of writes into the textures, each u32 texture
//!                 (0 the atlas, 1 the image texture: images::Texture::id), left,
//!                 top, width, height and its pixels (common/src/images.rs);
//!                 then u32 number of videos and the picture each shows
//!                 (common/src/video.rs, Shown); then u32 number of scenes, and for each the display's connector
//!                 id, a u32 count and that many Tri (common/src/atlas.rs)
//!   its stdout -> "out CONNECTOR X Y W H MM_W MM_H NAME" for each display, then
//!                 "ok CURSOR RENDERER" once they are up; then "f GPU_NS" for each
//!                 frame shown, or "d" for one skipped
//!   its fd 3   <- cursor commands: "m CONNECTOR X Y" shows it at X, Y on that display
//!                 (and on no other), "c RGBA W H HX HY PIXELS" redraws it: fill colour
//!                 and the picture (common::cursor::Picture::line)

use common::atlas::Tri;
use common::cursor::Picture;
use common::images;
use common::video::Shown;
use protocol::Display;
use std::fs::File;
use std::io::{Read, Write};
use std::os::fd::{AsRawFd, FromRawFd};
use std::os::unix::process::CommandExt;
use std::process::{Child, Command, Stdio};

const GPU_RENDERER: &str = "/usr/bin/elmos-gpu";

pub struct Gpu {
    child: Child,
    frames: File,
    acks: Option<File>,
    cursor: File,
    /// The displays it drives, as it arranged them.
    pub displays: Vec<Display>,
    /// The renderer drew the cursor on a cursor plane.
    pub cursor_plane: bool,
    pub name: String,
    ack_buf: Vec<u8>,
}

fn pipe() -> Option<(File, File)> {
    let mut fds = [0; 2];
    // SAFETY: fills in two file descriptors.
    if unsafe { libc::pipe2(fds.as_mut_ptr(), libc::O_CLOEXEC) } < 0 {
        return None;
    }
    // SAFETY: we own both new descriptors.
    Some(unsafe { (File::from_raw_fd(fds[0]), File::from_raw_fd(fds[1])) })
}

/// "out CONNECTOR X Y W H MM_W MM_H NAME"
fn parse_display(line: &str) -> Option<Display> {
    let mut f = line.splitn(9, ' ');
    if f.next()? != "out" {
        return None;
    }
    let mut num = || f.next()?.parse::<i64>().ok();
    let (id, x, y, w, h, mm_w, mm_h) = (num()?, num()?, num()?, num()?, num()?, num()?, num()?);
    Some(Display {
        id: id as u32,
        x: x as i32,
        y: y as i32,
        w: w as u32,
        h: h as u32,
        width_mm: mm_w as u32,
        height_mm: mm_h as u32,
        name: f.next().unwrap_or("").to_owned(),
    })
}

fn set_nonblocking(f: &File) {
    // SAFETY: fcntl on a descriptor we own.
    unsafe {
        let flags = libc::fcntl(f.as_raw_fd(), libc::F_GETFL);
        libc::fcntl(f.as_raw_fd(), libc::F_SETFL, flags | libc::O_NONBLOCK);
    }
}

impl Gpu {
    /// Starts the renderer and waits for it to report its displays and "ok".
    pub fn start(software_cursor: bool) -> Option<Gpu> {
        if std::env::var("ELMOS_RENDERER").as_deref() == Ok("cpu") {
            return None;
        }
        if !std::path::Path::new(GPU_RENDERER).exists() {
            return None;
        }
        let (cursor_read, cursor_write) = pipe()?;
        let cursor_fd = cursor_read.as_raw_fd();
        let mut cmd = Command::new(GPU_RENDERER);
        cmd.stdin(Stdio::piped()).stdout(Stdio::piped());
        if std::env::var_os("MESA_SHADER_CACHE_DISABLE").is_none() {
            cmd.env("MESA_SHADER_CACHE_DISABLE", "true"); // there is no disk to cache on
        }
        // SAFETY: only dup2 between fork and exec.
        unsafe {
            cmd.pre_exec(move || {
                if libc::dup2(cursor_fd, 3) < 0 {
                    return Err(std::io::Error::last_os_error());
                }
                Ok(())
            });
        }
        let mut child = match cmd.spawn() {
            Ok(c) => c,
            Err(e) => {
                log!("host", "spawn {}: {}", GPU_RENDERER, e);
                return None;
            }
        };
        drop(cursor_read);
        // SAFETY: we take ownership of the child's pipes.
        let frames = unsafe { File::from_raw_fd(std::os::fd::IntoRawFd::into_raw_fd(child.stdin.take()?)) };
        let mut out = unsafe { File::from_raw_fd(std::os::fd::IntoRawFd::into_raw_fd(child.stdout.take()?)) };

        // Loading Mesa can take a while under emulation.
        let mut displays = Vec::new();
        let mut answer = None;
        while answer.is_none() {
            let mut line = Vec::new();
            let mut byte = [0u8; 1];
            loop {
                let mut pfd = [crate::sys::pollfd(out.as_raw_fd())];
                crate::sys::poll(&mut pfd, std::time::Duration::from_secs(60));
                if pfd[0].revents == 0 || line.len() >= 255 {
                    break;
                }
                match out.read(&mut byte) {
                    Ok(1) if byte[0] != b'\n' => line.push(byte[0]),
                    _ => break,
                }
            }
            let line = String::from_utf8_lossy(&line).into_owned();
            match parse_display(&line) {
                Some(d) => displays.push(d),
                None => answer = Some(line),
            }
        }
        let line = answer.unwrap_or_default();
        let mut parts = line.splitn(3, ' ');
        let parsed = (|| {
            if parts.next()? != "ok" || displays.is_empty() {
                return None;
            }
            let hw: i32 = parts.next()?.parse().ok()?;
            Some((hw != 0, parts.next().unwrap_or("").to_string()))
        })();
        let Some((plane, name)) = parsed else {
            log!(
                "host",
                "GPU renderer unavailable ({}); drawing on the CPU",
                if line.is_empty() { "no answer" } else { &line }
            );
            let _ = child.kill();
            let _ = child.wait();
            return None;
        };
        let mut gpu = Gpu {
            child,
            frames,
            acks: None,
            cursor: cursor_write,
            displays,
            cursor_plane: plane && !software_cursor,
            name,
            ack_buf: Vec::new(),
        };
        set_nonblocking(&gpu.cursor);
        if plane && software_cursor {
            for d in &gpu.displays.clone() {
                let _ = gpu.cursor_command(&format!("m {} -200 0\n", d.id)); // hide it off screen
            }
        }
        log!(
            "host",
            "{}",
            if gpu.cursor_plane {
                "cursor on the cursor plane"
            } else {
                "no cursor plane; Elm draws the cursor"
            }
        );
        for d in &gpu.displays {
            log!("host", "display {} {}x{} at {},{} on the GPU ({})", d.name, d.w, d.h, d.x, d.y, gpu.name);
        }
        set_nonblocking(&out);
        gpu.acks = Some(out);
        Some(gpu)
    }

    pub fn pid(&self) -> u32 {
        self.child.id()
    }

    /// The fd that is readable when the renderer has shown or skipped frames.
    pub fn ack_fd(&self) -> i32 {
        self.acks.as_ref().map_or(-1, |f| f.as_raw_fd())
    }

    /// Hands a frame over: the writes into the textures since the last one (each
    /// `clipped`), the videos' pictures, then each display's triangles. False if the renderer is gone.
    pub fn send_frame(&mut self, writes: &[images::Write], videos: &[Shown], scenes: &[(u32, Vec<Tri>)]) -> bool {
        let mut head = (writes.len() as u32).to_ne_bytes().to_vec();
        for w in writes {
            for n in [w.texture.id(), w.left, w.top, w.width, w.height()] {
                head.extend_from_slice(&n.to_ne_bytes());
            }
            if self.frames.write_all(&head).is_err() || self.frames.write_all(&w.pixels).is_err() {
                return false;
            }
            head.clear();
        }
        head.extend_from_slice(&(videos.len() as u32).to_ne_bytes());
        for video in videos {
            head.extend_from_slice(&video.to_bytes());
        }
        head.extend_from_slice(&(scenes.len() as u32).to_ne_bytes());
        for (display, tris) in scenes {
            head.extend_from_slice(&display.to_ne_bytes());
            head.extend_from_slice(&(tris.len() as u32).to_ne_bytes());
            if self.frames.write_all(&head).is_err() || self.frames.write_all(Tri::as_bytes(tris)).is_err() {
                return false;
            }
            head.clear();
        }
        head.is_empty() || self.frames.write_all(&head).is_ok()
    }

    /// Non-blocking: if the pipe is backed up, skip it (the next move fixes the
    /// position). A line shorter than PIPE_BUF (4096 bytes) goes whole or not at all.
    /// False if it didn't go.
    fn cursor_command(&mut self, line: &str) -> bool {
        self.cursor.write(line.as_bytes()).is_ok_and(|n| n == line.len())
    }

    /// Shows the cursor at x, y on display `id` (in its own pixels).
    pub fn cursor_move(&mut self, id: u32, x: i32, y: i32) {
        let _ = self.cursor_command(&format!("m {id} {x} {y}\n"));
    }

    /// False if the renderer didn't get it (try again later).
    pub fn cursor_redraw(&mut self, fill: u32, picture: &Picture) -> bool {
        self.cursor_command(&format!("c {fill} {}\n", picture.line()))
    }

    /// Reads the renderer's "f GPU_NS GOT_US QUEUED_US SHOWN_US" (shown) and "d"
    /// (skipped) lines: one Ack for each frame it is done with, oldest first.
    pub fn read_acks(&mut self) -> Vec<Ack> {
        let mut done = Vec::new();
        let Some(acks) = self.acks.as_mut() else { return done };
        let mut buf = [0u8; 256];
        loop {
            match acks.read(&mut buf) {
                Ok(0) => {
                    // It exited; the next frame we send it finds out.
                    self.acks = None;
                    break;
                }
                Ok(n) => self.ack_buf.extend_from_slice(&buf[..n]),
                Err(_) => break,
            }
        }
        while let Some(nl) = self.ack_buf.iter().position(|&b| b == b'\n') {
            let line: Vec<u8> = self.ack_buf.drain(..=nl).collect();
            let line = String::from_utf8_lossy(&line[..nl]);
            if let Some(rest) = line.strip_prefix("f ") {
                let mut numbers = rest.split_whitespace().map(|x| x.parse::<i64>().ok());
                let mut next = || numbers.next().flatten();
                let gpu_ns = next().filter(|&ns| ns >= 0);
                let us = |x: Option<i64>| x.map(|us| us as f64 / 1e6);
                done.push(Ack::Shown {
                    gpu_ms: gpu_ns.map(|ns| ns as f64 / 1e6),
                    got: us(next()),
                    queued: us(next()),
                    shown: us(next()),
                });
            } else if line.starts_with('d') {
                done.push(Ack::Skipped);
            }
        }
        if self.ack_buf.len() > 4096 {
            self.ack_buf.clear(); // a line too long to be ours
        }
        done
    }
}

/// What elmos-gpu says about a frame it is done with (`read_acks`).
pub enum Ack {
    /// On the screen: the GPU time of a recent frame, and, in seconds on our clock
    /// (sys::now), when it had the whole frame, when it had queued the page flips, and
    /// the vblank the frame was shown at. None for what it didn't say.
    Shown { gpu_ms: Option<f64>, got: Option<f64>, queued: Option<f64>, shown: Option<f64> },
    /// Skipped for a newer frame.
    Skipped,
}

impl Drop for Gpu {
    fn drop(&mut self) {
        // SAFETY: signalling our own child.
        unsafe { libc::kill(self.child.id() as i32, libc::SIGTERM) };
        let _ = self.child.wait(); // it must let go of the display before we take it
    }
}
