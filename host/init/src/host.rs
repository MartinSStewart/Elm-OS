//! The host thread: the display, input devices, frames and stats.
//!
//!   - starts the GPU renderer (gpu.rs) and, if there is no usable GPU, opens the
//!     first DRM card itself and draws on the CPU into dumb buffers instead, one for
//!     each connected display,
//!   - reads every input device (input.rs) and sends events to Elm; a touchpad works
//!     like a mouse, and the power button powers the machine off,
//!   - asks Elm for a frame ({"t":"frame","time":MS}) whenever the screen can show a
//!     new one (after the GPU's page flip, or 60 times a second on the CPU), and hands
//!     the triangles Elm sends back to the renderer in use,
//!   - carries out the rest of Elm's effects (effects.rs),
//!   - sends Elm what its System info app shows (stats.rs), and when the first frame was on
//!     screen, for the boot time.
//!
//! Set ELMOS_RENDERER=cpu on the kernel command line to skip the GPU, or
//! ELMOS_RENDERER=gpu to use Mesa even when it only has a software driver.
//!
//! Also sends Elm:
//!   {"t":"displays","displays":[...]}             first, to each Elm program (elm.rs)
//!   {"t":"renderer","gpu":true,"name":"...","hardwareCursor":true}   which renderer draws
//!   {"t":"system","kernel":K,"cpu":C,"commit":G}   for the about page
//!   {"t":"boot","initMs":I,"elmMs":E,"frameMs":F}   once, when the first frame is on screen

use common::atlas::{self, Tri};
use common::cursor::Picture;
use protocol::{Display, DisplayPlace, FrameTiming, PowerAction, ToElm};

use crate::display::CpuDisplay;
use crate::effects::{self, Effect, FromElm};
use crate::gpu::{self, Gpu};
use crate::hotplug::Hotplug;
use common::drm;
use crate::input::{Area, Inputs};
use crate::stats::Stats;
use crate::sys::{self, now};
use crate::files::{self, Request};
use crate::tls_socket;
use crate::microphone;
use crate::udp;
use crate::video::Videos;
use crate::websocket;
use common::raster;

use crate::{elm, error_screen, http, net, persist, sleep};

/// How long the boot times wait for sound to be ready after the first frame, in seconds.
const SOUND_READY_WITHIN: f64 = 1.0;
/// Elm draws only when asked.
///
/// On the GPU we ask when the renderer reports a page flip, so frames follow the
/// display's refresh (with several, one of them: common/src/pacing.rs), and Elm reads the mouse one refresh before its frame shows.
/// ELMOS_FRAMES_IN_FLIGHT=2 pipelines frames instead: we also ask as soon as a frame
/// has gone to the renderer, so Elm works on the next one while the current one
/// waits for its flip. That absorbs slow frames (no missed vsyncs) at the cost of
/// one more refresh of lag.
///
/// On the CPU we ask 1/60 s after the last ask. If Elm or the GPU goes quiet for a
/// second, ask again anyway.
const FRAME_INTERVAL: f64 = 1.0 / 60.0;
const FRAME_TIMEOUT: f64 = 1.0;

enum Renderer {
    Gpu(Gpu),
    Cpu(CpuDisplay),
    Nothing,
}

/// Each display's triangles, by display id.
type Scenes = Vec<(u32, Vec<Tri>)>;

struct Host {
    renderer: Renderer,
    /// Side by side in the space the mouse moves through.
    displays: Vec<Display>,
    /// Where Elm last put them (`Effect::ArrangeDisplays`).
    places: Vec<DisplayPlace>,
    software_cursor: bool,
    hw_cursor: bool,
    cursor_scale: usize,
    cursor_fill: u32,
    /// What Elm last asked for (Effect::Cursor); nothing until it does.
    cursor_picture: Picture,
    /// The pixel of `cursor_picture` that goes where the mouse is.
    cursor_hot: (i32, i32),
    /// The cursor didn't get to the renderer: draw it again even if it hasn't changed.
    cursor_stale: bool,
    asked_at: f64,
    /// Since the ask before `asked_at`.
    asked_interval: f64,
    awaiting_render: bool,
    /// The frames elmos-gpu has and hasn't said it is done with, oldest first: when
    /// each was asked for, and its timings so far (stats.rs sends them once done).
    frames_drawing: std::collections::VecDeque<(f64, FrameTiming)>,
    in_flight: u32,
    max_in_flight: u32,
    cpu_next_at: Option<f64>,
    gpu_progress_at: f64,
    stats: Stats,
    inputs: Inputs,
    /// When the first Elm program started, until it is sent the boot times.
    elm_started_at: Option<f64>,
    /// When its first frame was on screen.
    first_frame_at: Option<f64>,
    /// The Elm program the effects being run came from (elm::answer).
    program: u64,
    /// The texture atlas (common/src/atlas.rs), as Elm wrote it: the CPU renderer
    /// draws from it, and a GPU renderer that starts gets all of it.
    atlas: Vec<u8>,
    /// The videos on the screen, and the picture each shows.
    videos: Videos,
    /// The GPU renderer's atlas is the error screen's (atlas::for_error_screen), not
    /// Elm's, since it last drew one.
    gpu_has_error_atlas: bool,
    /// What was written into the atlas that the GPU renderer hasn't been sent yet.
    atlas_writes: Vec<atlas::Write>,
    /// The last few sleeps (`PowerAction::Sleep`), for the System info app.
    sleeps: std::collections::VecDeque<protocol::SleepReport>,
    /// When to tell Elm again that the lid is still closed, after a sleep that ended
    /// (or failed) at once, or that the alarm ended.
    sleep_retry: sleep::Retry,
    sleep_again_at: Option<f64>,
}

impl Host {
    fn open_cpu(&mut self) -> bool {
        let Some(mut d) = CpuDisplay::open() else { return false };
        self.hw_cursor = if self.software_cursor {
            log!("host", "ELMOS_CURSOR=software: Elm draws the cursor");
            false
        } else {
            let on_plane = d.cursor_init(&self.cursor_picture.plane_image(self.cursor_fill), self.cursor_picture.hot);
            log!(
                "host",
                "{}",
                if on_plane {
                    "cursor on the cursor plane"
                } else {
                    "no cursor plane; Elm draws the cursor"
                }
            );
            on_plane
        };
        self.displays = d
            .outputs
            .iter()
            .map(|o| display(&o.out))
            .collect();
        arrange(&mut self.displays, &self.places);
        self.renderer = Renderer::Cpu(d);
        true
    }

    fn send_renderer(&self) {
        let (gpu, name) = match &self.renderer {
            Renderer::Gpu(g) => (true, g.name.as_str()),
            _ => (false, "rasteriser in /init"),
        };
        elm::send(&ToElm::Renderer { gpu, name: name.to_owned(), hardware_cursor: self.hw_cursor });
    }

    fn gpu_pid(&self) -> Option<u32> {
        match &self.renderer {
            Renderer::Gpu(g) => Some(g.pid()),
            _ => None,
        }
    }

    fn area(&self) -> Area {
        if self.displays.is_empty() {
            return Area::single(640, 480);
        }
        Area { rects: self.displays.iter().map(|d| (d.x, d.y, d.w, d.h)).collect() }
    }

    fn cursor_move(&mut self) {
        if !self.hw_cursor {
            return;
        }
        let (x, y) = (self.inputs.mouse_x, self.inputs.mouse_y);
        let Some(i) = self.area().find(x, y) else { return };
        let d = &self.displays[i];
        let (id, lx, ly) = (d.id, x - d.x - self.cursor_hot.0, y - d.y - self.cursor_hot.1);
        match &mut self.renderer {
            Renderer::Gpu(g) => g.cursor_move(id, lx, ly),
            Renderer::Cpu(d) => d.cursor_move(i, lx, ly),
            Renderer::Nothing => {}
        }
    }

    fn cursor_redraw(&mut self) {
        if !self.hw_cursor {
            return;
        }
        let fill = self.cursor_fill;
        match &mut self.renderer {
            Renderer::Gpu(g) => self.cursor_stale = !g.cursor_redraw(fill, &self.cursor_picture),
            Renderer::Cpu(d) => {
                if !d.cursor_draw(&self.cursor_picture.plane_image(fill), self.cursor_picture.hot) {
                    self.hw_cursor = false;
                }
            }
            Renderer::Nothing => {}
        }
        // The hot spot may have moved.
        self.cursor_move();
    }

    fn ask_for_frame(&mut self) {
        let t = now();
        self.asked_interval = if self.asked_at > 0.0 { t - self.asked_at } else { -1.0 };
        self.asked_at = t;
        let ms = (self.asked_at * 1e6).round() / 1000.0;
        elm::send(&ToElm::frame_now(ms));
        self.awaiting_render = true;
        self.cpu_next_at = None;
    }

    /// Draws the scenes, sampling Elm's atlas, or the error screen's.
    fn draw(&mut self, scenes: &Scenes, error_screen: bool) {
        if let Renderer::Gpu(g) = &mut self.renderer {
            // Its texture gets all of the other atlas when that one is needed.
            if error_screen != self.gpu_has_error_atlas {
                let atlas: &[u8] = if error_screen { atlas::for_error_screen() } else { &self.atlas };
                self.atlas_writes = vec![atlas::Write::everything(atlas)];
                self.gpu_has_error_atlas = error_screen;
            } else if error_screen {
                // Elm's writes wait in `atlas` until the error screen is gone.
                self.atlas_writes.clear();
            }
            if g.send_frame(&self.atlas_writes, self.videos.shown(), scenes) {
                self.atlas_writes.clear();
                return;
            }
            self.atlas_writes.clear();
            log!("host", "GPU renderer stopped; drawing on the CPU");
            self.renderer = Renderer::Nothing; // stops it, so we can take the display
            let before = self.displays.clone();
            if !self.open_cpu() {
                return;
            }
            self.send_renderer();
            if self.displays != before {
                self.send_displays();
            }
        }
        if let Renderer::Cpu(d) = &mut self.renderer {
            let atlas: &[u8] = if error_screen { atlas::for_error_screen() } else { &self.atlas };
            let videos = self.videos.pictures();
            let textures = raster::Textures { atlas, videos: &videos };
            for i in 0..d.outputs.len() {
                let o = &mut d.outputs[i];
                o.back.fill(0);
                let (w, h) = (o.out.w(), o.out.h());
                for (_, tris) in scenes.iter().filter(|(id, _)| *id == o.out.connector) {
                    for t in tris {
                        raster::fill_triangle(&mut o.back, o.stride, w, h, textures, t);
                    }
                }
                d.present(i);
            }
        }
    }

    /// Keeps what Elm wrote into the atlas, and passes it on to the GPU renderer.
    fn write_atlas(&mut self, write: atlas::Write) {
        let Some(write) = write.clipped() else { return };
        write.apply(&mut self.atlas);
        if matches!(self.renderer, Renderer::Gpu(_)) {
            self.atlas_writes.push(write);
        }
    }

    /// An error screen (error_screen.rs) on every display, if one is up.
    fn error_scenes(&self) -> Option<Scenes> {
        self.displays
            .iter()
            .map(|d| Some((d.id, error_screen::current(d.w, d.h)?)))
            .collect()
    }

    /// Tells Elm the displays, and keeps the pointer on them.
    fn send_displays(&mut self) {
        elm::send(&ToElm::Displays { displays: self.displays.clone() });
        let area = self.area();
        (self.inputs.mouse_x, self.inputs.mouse_y) = area.clamp(self.inputs.mouse_x, self.inputs.mouse_y);
    }

    /// Puts the displays where Elm wants them, with the pointer where it was on its display.
    fn arrange_displays(&mut self, places: Vec<DisplayPlace>) {
        self.places = places;
        let before = self.displays.clone();
        let on = self.area().find(self.inputs.mouse_x, self.inputs.mouse_y);
        arrange(&mut self.displays, &self.places);
        if self.displays == before {
            return;
        }
        if let Some(i) = on {
            self.inputs.mouse_x += self.displays[i].x - before[i].x;
            self.inputs.mouse_y += self.displays[i].y - before[i].y;
        }
        for d in &self.displays {
            log!("host", "display {} now at {},{}", d.name, d.x, d.y);
        }
        elm::send(&ToElm::DisplaysChanged { displays: self.displays.clone() });
        elm::send(&ToElm::Mouse { x: self.inputs.mouse_x, y: self.inputs.mouse_y });
    }

    /// Starts the GPU renderer on the connected displays, or draws on the CPU if it
    /// can't. Without any display, Elm still lays out for a 640 x 480 one.
    fn open_renderer(&mut self) {
        self.displays.clear();
        if let Some(g) = Gpu::start(self.software_cursor) {
            // A new renderer has an empty atlas: it gets all of ours with its first
            // frame (just what was written, if nothing was before).
            self.atlas_writes.clear();
            if self.atlas.iter().any(|&b| b != 0) {
                self.atlas_writes.push(atlas::Write::everything(&self.atlas));
            }
            self.gpu_has_error_atlas = false;
            self.displays = g.displays.clone();
            arrange(&mut self.displays, &self.places);
            self.hw_cursor = g.cursor_plane;
            self.renderer = Renderer::Gpu(g);
            self.frames_drawing.clear();
        } else if !self.open_cpu() {
            log!("host", "no display; input only");
            self.hw_cursor = false;
        }
        sys::hide_console_text(!matches!(self.renderer, Renderer::Nothing));
        if self.displays.is_empty() {
            self.displays.push(Display {
                id: 0,
                name: "none".into(),
                x: 0,
                y: 0,
                w: 640,
                h: 480,
                width_mm: 0,
                height_mm: 0,
                refresh_hz: 60.0,
            });
        }
    }

    /// After a hotplug uevent: if the connected displays (or their modes) aren't the
    /// ones we drive, start the renderer again on the new ones and tell Elm. Elm's
    /// frames wait meanwhile; the GPU renderer takes a moment to load.
    fn check_displays(&mut self) {
        let now: Vec<(u32, u32, u32)> = (0..8)
            .filter_map(drm::open_card)
            .map(|card| drm::find_outputs(&card))
            .find(|outs| !outs.is_empty())
            .unwrap_or_default()
            .iter()
            .map(|o| (o.connector, o.w(), o.h()))
            .collect();
        let driving: Vec<(u32, u32, u32)> =
            self.displays.iter().filter(|d| d.id != 0).map(|d| (d.id, d.w, d.h)).collect();
        let (mut a, mut b) = (now.clone(), driving);
        a.sort();
        b.sort();
        if a == b {
            log!("host", "a display hotplug event; the displays are the same");
            return;
        }
        log!("host", "the displays changed: starting the renderer again");
        self.renderer = Renderer::Nothing; // stops the GPU renderer, or lets go of the CPU's buffers
        self.open_renderer();
        self.send_renderer();
        elm::send(&ToElm::DisplaysChanged { displays: self.displays.clone() });
        let area = self.area();
        (self.inputs.mouse_x, self.inputs.mouse_y) = area.clamp(self.inputs.mouse_x, self.inputs.mouse_y);
        elm::send(&ToElm::Mouse { x: self.inputs.mouse_x, y: self.inputs.mouse_y });
        self.cursor_redraw();
        self.cursor_move();
        // Whatever was in flight went with the old renderer.
        self.in_flight = 0;
        self.frames_drawing.clear();
        self.cpu_next_at = None;
        self.ask_for_frame();
    }

    /// Reads elmos-gpu's word on the frames it is done with, and sends their timings
    /// with the next stats. Gives how many it is done with.
    fn frame_acks(&mut self) -> u32 {
        let Renderer::Gpu(g) = &mut self.renderer else { return 0 };
        let acks = g.read_acks();
        for ack in &acks {
            // None for a frame drawn before the host started keeping track (a new renderer).
            let Some((asked, timing)) = self.frames_drawing.pop_front() else { continue };
            let since = |t: Option<f64>| t.map_or(-1.0, |t| ((t - asked) * 1000.0) as f32);
            self.stats.frame(match *ack {
                gpu::Ack::Shown { gpu_ms, got, queued, shown } => FrameTiming {
                    received: since(got),
                    queued: since(queued),
                    gpu: gpu_ms.map_or(-1.0, |ms| ms as f32),
                    shown: since(shown),
                    ..timing
                },
                gpu::Ack::Skipped => timing,
            });
        }
        acks.len() as u32
    }

    /// For the boot times: call when a frame is on screen. Elm plays the startup sound as
    /// soon as it gets them, so they wait for the sound card and the audio process, which
    /// usually are ready before the first frame, but not for long.
    fn frame_shown(&mut self) {
        let Some(elm_at) = self.elm_started_at else { return };
        let init = crate::init_started_at();
        let frame = match self.first_frame_at {
            Some(t) => t,
            None => {
                let t = now();
                log!("boot", "first frame {t:.2} s after the kernel started (/init {init:.2} s, Elm {elm_at:.2} s)");
                self.first_frame_at = Some(t);
                t
            }
        };
        let sound = crate::audio::ready();
        if !sound && now() - frame < SOUND_READY_WITHIN {
            return;
        }
        self.elm_started_at = None;
        if sound {
            log!("boot", "sound was ready {:.0} ms after the first frame", (now() - frame) * 1000.0);
        } else {
            log!("boot", "sound wasn't ready {SOUND_READY_WITHIN} s after the first frame");
        }
        // For the System info app, in milliseconds since the kernel started (the monotonic
        // clock's zero): when /init started, when Elm took its first message, and when
        // the first frame was on screen.
        let ms = |s: f64| (s * 1000.0).round();
        elm::send(&ToElm::Boot { init_ms: ms(init), elm_ms: ms(elm_at), frame_ms: ms(frame) });
    }

    /// After a scene went to the renderer.
    fn scene_drawn(&mut self) {
        self.awaiting_render = false;
        if matches!(self.renderer, Renderer::Gpu(_)) {
            if self.in_flight == 0 {
                self.gpu_progress_at = now();
            }
            self.in_flight += 1;
            if self.in_flight < self.max_in_flight {
                self.ask_for_frame();
            }
        } else {
            if matches!(self.renderer, Renderer::Cpu(..)) {
                self.frame_shown();
            }
            self.in_flight = 0;
            self.cpu_next_at = Some((self.asked_at + FRAME_INTERVAL).max(now()));
        }
    }

    /// `PowerAction::Sleep`: suspends the computer, here on the main loop, which carries
    /// on after waking. Elm asks when the lid closes (Main.elm), and to be woken at
    /// `wake_at` for a notification.
    fn sleep(&mut self, wake_at: Option<f64>) {
        if !sys::is_pid1() {
            return;
        }
        log!("host", "going to sleep, as Elm asked");
        self.sleep_again_at = None;
        // The message log and Elm's files, in case the battery runs out while asleep.
        persist::flush();
        let alarm = match sleep::plan(wake_at, protocol::wall_clock_ms()) {
            sleep::Plan::Sleep(alarm) => alarm,
            sleep::Plan::StayAwake(wait) => {
                log!("host", "staying awake for {wait:.0} s: the alarm is almost due");
                self.sleep_again_at = Some(now() + wait);
                return;
            }
        };
        let report = sleep::sleep(alarm);
        if report.error.is_empty() {
            self.inputs.woke();
        }
        // Still closed (woken by something else, or it couldn't sleep): no event says
        // so, as the switch didn't change. Tell Elm again, so it can sleep again: at
        // once after a good sleep, otherwise after a wait, so a computer that can't
        // stay asleep doesn't spin (sleep::Retry), or after a few seconds if the alarm
        // woke it, for the notification's sound. Staying awake with the lid closed
        // would empty the battery in a few hours.
        if self.inputs.lid_closed() == Some(true) {
            let wait = self.sleep_retry.after(&report);
            if wait > 0.0 {
                log!("host", "the lid is still closed: trying to sleep again in {wait:.0} s");
            }
            self.sleep_again_at = Some(now() + wait);
        }
        if self.sleeps.len() >= 5 {
            self.sleeps.pop_front();
        }
        self.sleeps.push_back(report);
        self.send_sleeps();
    }

    fn send_sleeps(&self) {
        elm::send(&ToElm::Sleeps {
            sleeps: self.sleeps.iter().cloned().collect(),
            no_driver: sleep::pci_without_driver(),
        });
    }

    /// When a sleep's retry is due: if the lid is still closed, tell Elm.
    fn sleep_again(&mut self) {
        self.sleep_again_at = None;
        if self.inputs.lid_closed() == Some(true) {
            elm::send(&ToElm::Lid { closed: true });
        } else {
            self.sleep_retry.reset();
        }
    }

    fn run_effects(&mut self) {
        let mut scene = None;
        let mut cursor_dirty = false;
        for sent in effects::take() {
            let effect = match sent {
                FromElm::Render(tris) => {
                    scene = Some(tris); // only the newest gets drawn
                    continue;
                }
                FromElm::Connected(program) => {
                    self.program = program;
                    // It sends the videos it shows from their start (VideoStream.elm).
                    self.videos.program_started();
                    // It hasn't captured the pointer.
                    self.inputs.captured = false;
                    if self.elm_started_at.is_none() && program == 1 {
                        self.elm_started_at = Some(now());
                        crate::audio::warm_up(elm::build());
                    }
                    // Whatever the last program was asked for, the new one draws
                    // next. elm.rs has already queued what it needs to know first.
                    self.awaiting_render = false;
                    if self.in_flight < self.max_in_flight {
                        self.ask_for_frame();
                    }
                    continue;
                }
                FromElm::Effect(effect) => effect,
            };
            match effect {
                // effects::take turns these into FromElm::Render.
                Effect::Render(_) => {}
                Effect::Cursor { rgba, scale, image } => {
                    let scale = scale.clamp(1, 4) as usize;
                    let spot = |[x, y]: [u32; 2]| [x as usize, y as usize];
                    let picture = Picture::from_atlas(
                        &self.atlas,
                        image.width as usize,
                        image.height as usize,
                        spot([image.hot_x, image.hot_y]),
                        spot(image.fill),
                        image.outline.map(spot),
                    );
                    let hot = (picture.hot[0] as i32, picture.hot[1] as i32);
                    // Elm sends it every frame: only redraw it when it changes.
                    if self.cursor_stale
                        || rgba != self.cursor_fill
                        || scale != self.cursor_scale
                        || hot != self.cursor_hot
                        || picture != self.cursor_picture
                    {
                        self.cursor_fill = rgba;
                        self.cursor_scale = scale;
                        self.cursor_picture = picture;
                        self.cursor_hot = hot;
                        self.inputs.scale = scale as f64;
                        cursor_dirty = true;
                    }
                }
                Effect::WifiScan => net::command(net::Command::Scan),
                Effect::WifiConnect { ssid, password } => net::command(net::Command::Connect { ssid, password }),
                Effect::WifiDisconnect => net::command(net::Command::Disconnect),
                Effect::Power { action: PowerAction::Sleep { wake_at } } => self.sleep(wake_at),
                Effect::Power { action } => {
                    let restart = action == PowerAction::Restart;
                    if sys::is_pid1() {
                        log!(
                            "host",
                            "{}, as Elm asked",
                            if restart { "restarting" } else { "powering off" }
                        );
                        sys::reboot(!restart);
                    }
                }
                Effect::Http(req) => http::request(req),
                Effect::ListDir { path } => files::request(self.program, Request::ListDir { path }),
                Effect::ReadFiles { id, paths } => files::request(self.program, Request::ReadFiles { id, paths }),
                Effect::ReadBytes { path, offset, length } => {
                    files::request(self.program, Request::ReadBytes { path, offset, length })
                }
                Effect::Sha256 { path, length } => files::request(self.program, Request::Sha256 { path, length }),
                Effect::ReadFile { path } => files::request(self.program, Request::ReadFile { path }),
                Effect::MountRemovable => files::request_after(
                    self.program,
                    crate::removable::mount_all,
                    Request::ListDir { path: crate::removable::MEDIA.to_string() },
                ),
                Effect::WriteSys { path, text } => files::write_sys(path, text),
                Effect::AppendFile { path, text } => persist::append_file(path, text),
                Effect::WriteFile { path, data } => persist::write_file(path, data),
                Effect::Log { text } => {
                    log!("elm", "{}", text);
                    elm::note_output(&format!("[elm] {text}"));
                }
                Effect::SwitchReady => elm::switch_ready(self.program),
                Effect::ReadSnapshot => persist::read_snapshot(self.program),
                Effect::WriteSnapshot { pieces, seq, large } => {
                    if !elm::while_running(self.program, || persist::write_snapshot(pieces, seq, large)) {
                        log!("host", "left out a snapshot from an Elm program that has gone");
                    }
                }
                Effect::ReplayLog { after } => elm::replay_log(self.program, after),
                Effect::WebSocketOpen { id, url, headers } => websocket::open(id, url, headers),
                Effect::WebSocketSend { id, data } => websocket::send(&id, data),
                Effect::WebSocketClose { id } => websocket::close(&id),
                Effect::TlsOpen { id, host, port } => tls_socket::open(id, host, port),
                Effect::TlsSend { id, data } => tls_socket::send(&id, data),
                Effect::TlsClose { id } => tls_socket::close(&id),
                Effect::PeerMessagesDone { id, count } => tls_socket::peer_messages_done(&id, count),
                Effect::JoinParts { id, parts } => crate::parts::join(id, parts),
                Effect::MakeCertificate { name } => tls_socket::make_certificate(&name),
                Effect::TlsOpenPeer { id, host, port, certificate, key, protocol } => {
                    tls_socket::open_peer(id, host, port, tls_socket::Peer { certificate, key, protocol })
                }
                Effect::UdpListen { port } => udp::listen(port),
                Effect::Microphone { on } => microphone::turn(on, crate::audio::clean),
                Effect::SoundDriver { older } => crate::audio::change_driver(older),
                Effect::ShowVideos { videos } => {
                    self.videos.show(&videos);
                }
                Effect::VideoData { video, restart, pictures } => self.videos.data(video, restart, pictures),
                Effect::WriteTexture { left, top, width, pixels } => {
                    self.write_atlas(atlas::Write { left, top, width, pixels });
                }
                Effect::Build { modules, running } => crate::build::request(modules, running),
                Effect::ListDisks => crate::install::list(),
                Effect::Install { disk, layout, target, keep_data } => {
                    crate::install::install(disk, layout, target, keep_data)
                }
                Effect::UpdateInstall { disk, layout } => crate::install::update(disk, layout),
                Effect::FollowDeployed => crate::update::follow_deployed(),
                Effect::CapturePointer { on } => self.inputs.captured = on,
                Effect::ArrangeDisplays { places } => self.arrange_displays(places),
                Effect::KeyboardLights { caps_lock } => self.inputs.set_caps_lock(caps_lock),
                Effect::Async { id, job } => {
                    let build = elm::build();
                    let spawn_build = build.clone();
                    crate::workers::run(
                        build.unwrap_or_default(),
                        std::sync::Arc::new(move || elm::spawn_worker(&spawn_build)),
                        id,
                        job,
                    );
                }
                // Only workers send it (workers.rs reads theirs).
                Effect::AsyncDone { .. } => log!("host", "the Elm program sent AsyncDone, which only workers send"),
                Effect::Audio { graph, sources } => crate::audio::graph(&elm::build(), graph, sources),
                // Only the audio process sends it (audio.rs reads its own).
                Effect::AudioSamples { .. } => log!("host", "the Elm program sent AudioSamples, which only the audio process sends"),
                Effect::MicrophoneCleaned { .. } => log!("host", "the Elm program sent MicrophoneCleaned, which only the audio process sends"),
            }
        }
        if cursor_dirty {
            self.cursor_redraw();
        }
        if let Some(mut scenes) = scene {
            // An error screen (error_screen.rs) is drawn in place of Elm's frames.
            let error = self.error_scenes();
            let error_screen = error.is_some();
            if let Some(error) = error {
                scenes = error;
            }
            let start = now();
            let asked = self.awaiting_render.then_some(self.asked_at);
            self.draw(&scenes, error_screen);
            if let Some(asked) = asked {
                let done = now();
                let ms = |s: f64| (s * 1000.0) as f32;
                let timing = FrameTiming {
                    interval: if self.asked_interval < 0.0 { -1.0 } else { ms(self.asked_interval) },
                    elm: ms(start - asked),
                    submit: ms(done - start),
                    received: -1.0,
                    queued: -1.0,
                    gpu: -1.0,
                    shown: -1.0,
                };
                match self.renderer {
                    // Done once elmos-gpu says it is on the screen (`frame_acks`).
                    Renderer::Gpu(_) => self.frames_drawing.push_back((asked, timing)),
                    _ => self.stats.frame(FrameTiming { shown: ms(done - asked), ..timing }),
                }
            }
            self.scene_drawn();
        }
    }
}

/// Moves the displays to these places, if there is one for each: when others are connected than the
/// places were chosen for, they stay side by side until Elm has chosen again.
fn arrange(displays: &mut [Display], places: &[DisplayPlace]) {
    let place = |id: u32| places.iter().find(|p| p.display == id);
    if displays.iter().all(|d| place(d.id).is_some()) {
        for d in displays {
            if let Some(p) = place(d.id) {
                (d.x, d.y) = (p.x, p.y);
            }
        }
    }
}

/// What Elm is told about a display the CPU renderer drives.
fn display(o: &common::drm::Output) -> Display {
    Display {
        id: o.connector,
        name: o.name.clone(),
        x: o.x,
        y: o.y,
        w: o.w(),
        h: o.h(),
        width_mm: o.mm_width,
        height_mm: o.mm_height,
        refresh_hz: o.mode.refresh_rate(),
    }
}

/// For Elm's about page: the kernel, the CPU, and which commit this is.
fn send_system() {
    // SAFETY: uname fills in the struct.
    let mut u: libc::utsname = unsafe { std::mem::zeroed() };
    unsafe { libc::uname(&mut u) };
    let field = |f: &[libc::c_char]| {
        let bytes: Vec<u8> = f.iter().take_while(|&&c| c != 0).map(|&c| c as u8).collect();
        String::from_utf8_lossy(&bytes).into_owned()
    };
    let cpu = std::fs::read_to_string("/proc/cpuinfo")
        .ok()
        .and_then(|s| {
            s.lines()
                .find(|l| l.starts_with("model name"))
                .and_then(|l| l.split_once(':'))
                .map(|(_, v)| v.trim().to_owned())
        })
        .unwrap_or_else(|| "unknown".into());
    elm::send(&ToElm::System {
        kernel: format!("{} {}", field(&u.sysname), field(&u.release)),
        cpu,
        // Written into the initramfs by the Makefile rather than compiled in, so a new
        // commit (or an uncommitted change) doesn't rebuild the Rust.
        commit: std::fs::read_to_string("/etc/elmos/commit")
            .map(|s| s.trim().to_owned())
            .unwrap_or_else(|_| "unknown".into()),
        build: String::new(),     // filled in for each program (elm.rs)
        restarts: Vec::new(), // the same
    });
}

/// When the host thread should panic, for ELMOS_TEST_PANIC=main (f64 bits; 0: never).
static PANIC_AT: std::sync::atomic::AtomicU64 = std::sync::atomic::AtomicU64::new(0);

pub fn panic_at(t: f64) {
    PANIC_AT.store(t.to_bits(), std::sync::atomic::Ordering::Relaxed);
}

pub fn run() -> ! {
    let software_cursor = std::env::var("ELMOS_CURSOR").as_deref() == Ok("software");
    let mut host = Host {
        renderer: Renderer::Nothing,
        displays: Vec::new(),
        places: Vec::new(),
        software_cursor,
        hw_cursor: false,
        cursor_scale: 1,
        cursor_fill: 0xffff_ffff,
        cursor_picture: Picture::default(),
        cursor_hot: (0, 0),
        cursor_stale: false,
        asked_at: 0.0,
        asked_interval: -1.0,
        frames_drawing: std::collections::VecDeque::new(),
        awaiting_render: false,
        in_flight: 0,
        max_in_flight: if std::env::var("ELMOS_FRAMES_IN_FLIGHT")
            .ok()
            .and_then(|v| v.parse::<u32>().ok())
            .unwrap_or(1)
            >= 2
        {
            2
        } else {
            1
        },
        cpu_next_at: None,
        gpu_progress_at: 0.0,
        stats: Stats::default(),
        inputs: Inputs::new(&Area::single(640, 480)),
        elm_started_at: None,
        first_frame_at: None,
        program: 0,
        videos: Videos::default(),
        atlas: atlas::empty(),
        gpu_has_error_atlas: false,
        atlas_writes: Vec::new(),
        sleeps: std::collections::VecDeque::new(),
        sleep_retry: sleep::Retry::new(),
        sleep_again_at: None,
    };
    // The cursor's size depends on the screen's, which we only know once a renderer is
    // up; both renderers draw the cursor themselves at start, so fix it up after.
    host.open_renderer();
    let hotplug = Hotplug::open();
    // When to look at the connectors again: hotplug events come in bursts.
    let mut check_displays_at: Option<f64> = None;
    // A guess until Elm sends its UI scale (Units.scaleFor) with the cursor colour.
    host.cursor_scale = if host.displays[0].w >= 2000 { 2 } else { 1 };
    host.cursor_redraw();

    // Each Elm program gets the displays first (elm.rs keeps them for the next one).
    host.inputs = Inputs::new(&host.area());
    host.send_displays();
    host.inputs.scale = host.cursor_scale as f64;
    host.inputs.scan();
    host.cursor_move();
    host.send_renderer();
    send_system();
    // The System info app lists the PCI devices without a driver before any sleep, too.
    host.send_sleeps();
    host.stats = Stats::new();
    host.stats.send(host.gpu_pid(), crate::memory::elm_usage(), crate::persist::disk_usage());
    let mut last_stats = now();
    let mut last_tick = now();
    // The first frame is asked for once the Elm program has started (FromElm::Connected).
    elm::start();
    let mut last_scan = now();
    // It moves the mouse, and mostly waits.
    common::priority::before_others();

    loop {
        let gpu_fd = match &host.renderer {
            Renderer::Gpu(g) => g.ack_fd(),
            _ => -1,
        };
        let input_fds = host.inputs.fds();
        let hotplug_fd = hotplug.as_ref().map_or(-1, |h| h.fd());
        let mut fds = vec![sys::pollfd(effects::wake_fd()), sys::pollfd(gpu_fd), sys::pollfd(hotplug_fd)];
        fds.extend(input_fds.iter().map(|&fd| sys::pollfd(fd)));

        // Sleep until the next thing that is due: an input device scan (about once a
        // second), stats, a tick, a tap's release, the CPU renderer's next frame, or the frame
        // timeout.
        let mut due = (last_scan + 1.0).min(last_stats + 0.5).min(last_tick + 1.0);
        if let Some(t) = check_displays_at {
            due = due.min(t);
        }
        if let Some(t) = host.inputs.tap_release_at {
            due = due.min(t);
        }
        if let Some(t) = host.cpu_next_at {
            due = due.min(t);
        }
        if let Some(t) = host.sleep_again_at {
            due = due.min(t);
        }
        if host.awaiting_render {
            due = due.min(host.asked_at + FRAME_TIMEOUT);
        }
        if host.in_flight > 0 {
            due = due.min(host.gpu_progress_at + FRAME_TIMEOUT);
        }
        sys::poll(&mut fds, sys::until(due));

        let t = now();
        let panic_at = f64::from_bits(PANIC_AT.load(std::sync::atomic::Ordering::Relaxed));
        if panic_at > 0.0 && t >= panic_at {
            panic!("ELMOS_TEST_PANIC=main asked for this panic");
        }
        host.inputs.release_tap(t);
        if host.sleep_again_at.is_some_and(|a| t >= a) {
            host.sleep_again();
        }
        if t - last_scan >= 1.0 {
            host.inputs.scan();
            last_scan = t;
        }
        if t - last_stats >= 0.5 {
            host.stats.send(host.gpu_pid(), crate::memory::elm_usage(), crate::persist::disk_usage());
            last_stats = t;
        }
        // The Elm program's clock (BootInfo's checks, and the wall clock it shows,
        // net/ntp.rs): from here rather than a Time.every or Time.now in Elm, so it is
        // in the message log like everything else.
        if t - last_tick >= 1.0 {
            elm::send(&ToElm::tick_now());
            last_tick = t;
        }
        if fds[0].revents != 0 {
            if error_screen::panicked() {
                // Elm's effects wait: the thread that panicked may hold their lock.
                effects::clear_wake();
            } else {
                host.run_effects();
            }
        }
        // An error screen shown or changed since the last turn (one hidden is replaced
        // by Elm's next frame).
        if error_screen::changed() == Some(true) {
            if let Some(scenes) = host.error_scenes() {
                host.draw(&scenes, true);
            }
        }
        if fds[2].revents != 0 && hotplug.as_ref().is_some_and(|h| h.read()) {
            check_displays_at = Some(now() + 0.3);
        }
        if check_displays_at.is_some_and(|t| now() >= t) {
            check_displays_at = None;
            host.check_displays();
        }
        if fds[1].revents != 0 {
            let done = host.frame_acks();
            if done > 0 {
                host.frame_shown();
                host.in_flight = host.in_flight.saturating_sub(done);
                host.gpu_progress_at = now();
                if !host.awaiting_render && host.in_flight < host.max_in_flight {
                    host.ask_for_frame();
                }
            }
        }
        let t = now();
        if host.cpu_next_at.is_some_and(|n| t >= n) || (host.awaiting_render && t >= host.asked_at + FRAME_TIMEOUT) {
            host.ask_for_frame();
        }
        if host.in_flight > 0 && t >= host.gpu_progress_at + FRAME_TIMEOUT {
            host.in_flight = 0;
            host.frames_drawing.clear();
            if !host.awaiting_render {
                host.ask_for_frame();
            }
        }
        // Backwards, because reading a device that has gone removes it from the list.
        let mut moved = false;
        let area = host.area();
        for i in (0..input_fds.len()).rev() {
            if fds[3 + i].revents != 0 {
                moved |= host.inputs.read(i, &area);
            }
        }
        if moved {
            host.cursor_move();
            elm::send(&ToElm::Mouse { x: host.inputs.mouse_x, y: host.inputs.mouse_y });
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn display(id: u32, x: i32) -> Display {
        Display {
            id,
            name: format!("Virtual-{id}"),
            x,
            y: 0,
            w: 1920,
            h: 1080,
            width_mm: 0,
            height_mm: 0,
            refresh_hz: 60.0,
        }
    }

    #[test]
    fn displays_go_where_elm_puts_them() {
        let places = [DisplayPlace { display: 2, x: 0, y: 0 }, DisplayPlace { display: 1, x: 100, y: 1080 }];
        let mut displays = vec![display(1, 0), display(2, 1920)];
        arrange(&mut displays, &places);
        assert_eq!(displays.iter().map(|d| (d.x, d.y)).collect::<Vec<_>>(), [(100, 1080), (0, 0)]);
        // Another one is plugged in: the places say nothing about where that goes.
        let side_by_side = vec![display(1, 0), display(2, 1920), display(3, 3840)];
        let mut displays = side_by_side.clone();
        arrange(&mut displays, &places);
        assert_eq!(displays, side_by_side);
    }
}
