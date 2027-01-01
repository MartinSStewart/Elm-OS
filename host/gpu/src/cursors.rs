//! The cursor on each display's cursor plane, moved while a frame is being drawn.
//!
//! /init sends every step of the mouse, up to 1000 a second. A move can be slow, though: with a
//! page flip waiting for the display, Intel's driver has it wait for the flip (on laptops whose
//! screen refreshes itself, PSR2, each flip changes the cursor's plane too), and the next flip
//! waits for the move. Moves then piled up, so the cursor trailed behind the mouse, and frames came
//! late. So only the newest place is used, and never while that display waits for a flip:
//! `Cursor::before_flip` puts the cursor there just before one.

use crate::ffi::*;
use common::cursor::{Picture, Wanted, PLANE};
use common::drm;
use std::ffi::c_void;
use std::fs::File;
use std::io::Read;
use std::os::fd::{AsRawFd, FromRawFd};
use std::sync::{Arc, Mutex, MutexGuard};
use std::time::{Duration, Instant};

/// The driver still finishes a flip for a moment after it says it is on the screen.
const AFTER_FLIP: Duration = Duration::from_millis(2);

/// How long until a move that couldn't be made yet is tried again.
const RETRY_MS: i32 = 3;

/// A display's cursor plane: a 64 x 64 GBM buffer we write the cursor image into.
pub struct CursorPlane {
    connector: u32,
    pub crtc: u32,
    bo: *mut gbm_bo,
    /// A page flip is waiting for this display.
    flipping: bool,
    flipped_at: Instant,
    /// It doesn't show `State::image` yet.
    stale: bool,
}

impl CursorPlane {
    /// Blank until /init sends Elm's cursor.
    ///
    /// # Safety
    /// `gbm` is a GBM device that lives as long as the program.
    pub unsafe fn new(gbm: *mut gbm_device, card: &File, out: &drm::Output) -> Option<CursorPlane> {
        let bo = gbm_bo_create(
            gbm,
            PLANE as u32,
            PLANE as u32,
            GBM_FORMAT_ARGB8888,
            GBM_BO_USE_CURSOR | GBM_BO_USE_WRITE,
        );
        let c = CursorPlane { connector: out.connector, crtc: out.crtc, bo, flipping: false, flipped_at: Instant::now(), stale: false };
        if bo.is_null() || !c.draw(card, &Picture::default().plane_image(0), [0, 0]) {
            eprintln!("[gpu] no cursor plane on {}", out.name);
            return None;
        }
        Some(c)
    }

    /// Puts this image (Picture::plane_image) on the plane, its hot spot `hot`.
    fn draw(&self, card: &File, img: &[u32], hot: [usize; 2]) -> bool {
        // SAFETY: the buffer is 64 x 64 ARGB, the size of img.
        unsafe {
            if gbm_bo_write(self.bo, img.as_ptr() as *const c_void, img.len() * 4) != 0 {
                return false;
            }
        }
        // Setting the cursor again makes drivers that copy it (virtio-gpu) take the new image.
        drm::set_cursor(card, self.crtc, unsafe { gbm_bo_get_handle(self.bo) } as u32, PLANE as u32, hot)
    }

    pub fn hide(&self, card: &File) {
        drm::move_cursor(card, self.crtc, -2 * PLANE as i32, 0);
    }
}

struct State {
    card: Arc<File>,
    planes: Vec<CursorPlane>,
    /// The connector the cursor is on now; it is off screen on the others.
    on: u32,
    wanted: Wanted,
    /// The cursor (Picture::plane_image) and its hot spot.
    image: (Vec<u32>, [usize; 2]),
}

// SAFETY: after setup, the buffers are only used with the lock on this.
unsafe impl Send for State {}

impl State {
    /// Shows what is wanted on the displays that can take it now; the rest stays wanted.
    /// `about_to_flip` needn't wait for its last flip to settle: the next one would be late.
    fn show(&mut self, about_to_flip: Option<u32>) {
        if let Some((fill, picture)) = self.wanted.picture.take() {
            self.image = (picture.plane_image(fill), picture.hot);
            for p in &mut self.planes {
                p.stale = true;
            }
        }
        let free = |p: &CursorPlane| {
            !p.flipping && (about_to_flip == Some(p.connector) || p.flipped_at.elapsed() >= AFTER_FLIP)
        };
        for p in self.planes.iter_mut().filter(|p| p.stale && free(p)) {
            p.draw(&self.card, &self.image.0, self.image.1);
            p.stale = false;
        }
        let Some((connector, x, y)) = self.wanted.place else { return };
        // Both the display it goes to and the one it leaves, so it is never on two, or none.
        if !self.planes.iter().filter(|p| p.connector == connector || p.connector == self.on).all(free) {
            return;
        }
        self.wanted.place = None;
        if connector != self.on {
            for p in self.planes.iter().filter(|p| p.connector == self.on) {
                p.hide(&self.card);
            }
            self.on = connector;
        }
        for p in self.planes.iter().filter(|p| p.connector == connector) {
            drm::move_cursor(&self.card, p.crtc, x, y);
        }
    }
}

#[derive(Clone)]
pub struct Cursor(Arc<Mutex<State>>);

impl Cursor {
    /// Shows it on the first plane's display, and follows /init's commands on fd 3 on a thread of
    /// its own.
    pub fn start(card: Arc<File>, planes: Vec<CursorPlane>) -> Cursor {
        for p in &planes[1..] {
            p.hide(&card);
        }
        let on = planes[0].connector;
        let state = State { card, planes, on, wanted: Wanted::default(), image: (Vec::new(), [0, 0]) };
        let cursor = Cursor(Arc::new(Mutex::new(state)));
        let follows = cursor.clone();
        std::thread::spawn(move || {
            common::priority::before_others();
            follows.follow();
        });
        cursor
    }

    fn state(&self) -> MutexGuard<'_, State> {
        self.0.lock().unwrap_or_else(|e| e.into_inner())
    }

    fn follow(&self) {
        // SAFETY: /init gives us fd 3 for this.
        let mut commands = unsafe { File::from_raw_fd(3) };
        let mut input = Vec::new();
        let mut buf = [0u8; 4096];
        let mut waiting = false;
        loop {
            let mut fd = libc::pollfd { fd: commands.as_raw_fd(), events: libc::POLLIN, revents: 0 };
            // SAFETY: polls one descriptor.
            if unsafe { libc::poll(&mut fd, 1, if waiting { RETRY_MS } else { -1 }) } > 0 {
                match commands.read(&mut buf) {
                    Ok(0) => return,
                    Ok(n) => input.extend_from_slice(&buf[..n]),
                    Err(e) if e.kind() == std::io::ErrorKind::Interrupted => {}
                    Err(_) => return,
                }
            }
            let mut state = self.state();
            state.wanted.read(&mut input);
            state.show(None);
            waiting = !state.wanted.is_empty() || state.planes.iter().any(|p| p.stale);
        }
    }

    /// Right before a page flip on this display: until `flipped`, its cursor stays as it is.
    pub fn before_flip(&self, connector: u32) {
        let mut state = self.state();
        state.show(Some(connector));
        for p in state.planes.iter_mut().filter(|p| p.connector == connector) {
            p.flipping = true;
        }
    }

    /// That flip is on the screen.
    pub fn flipped(&self, connector: u32) {
        let mut state = self.state();
        for p in state.planes.iter_mut().filter(|p| p.connector == connector) {
            p.flipping = false;
            p.flipped_at = Instant::now();
        }
    }
}
