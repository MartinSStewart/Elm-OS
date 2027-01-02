//! The Elm program, as a process of its own that the host starts and looks after.
//!
//! /init is the host alone. It starts the Elm program (/usr/lib/elmos/elm, built with
//! host/link) with one end of a Unix socket, and talks to it over that
//! (protocol/src/link.rs has the format). When the program exits or crashes, the host
//! starts it again, after a pause that grows while it keeps failing. The host keeps
//! the screen, the network, the data disk and the requests it is working on
//! meanwhile, so a new program (later: a newer build of it) carries on where the old
//! one stopped:
//!
//!   - The newest of each message that describes how things are (the screen, the
//!     renderer, wifi, the data disk, the mouse...) is sent to each program as it
//!     starts, before anything else.
//!   - Events (keys, buttons, HTTP answers) wait in a queue while no program is
//!     running, and go to the next one.
//!   - Frame requests and stats are dropped while no program is running, and so are
//!     answers to reads (files.rs) an old program asked for.
//!   - The data disk message lists the HTTP requests the host is still working on, or
//!     has an answer for that it hasn't delivered: their answers are coming, so
//!     Persist.elm doesn't report them as cut off.
//!   - Each message (protocol::is_logged) is appended to the message log on the data
//!     disk (persist.rs) as it goes out, and carries its number there. A new program
//!     asks for the logged messages earlier programs got after its snapshot
//!     (Effect::ReplayLog): those numbered up to `replay_upto`, the last one logged
//!     before it started.
//!
//! Which build runs is up to programs.rs: the one in the initramfs, or one on the data
//! disk. `switch_to` replaces the running program with another build without
//! restarting the computer:
//!
//!   1. It sends the program {"t":"switching","to":NAME}. The program writes a
//!      snapshot and answers {"t":"switchReady"} (Persist.elm), and shows "Upgrade
//!      to NAME in progress" on the one more frame it gets. Everything else waits.
//!   2. It stops the program, keeps a copy of its snapshot, migrates the snapshot if the new
//!      build's Model is of newer types (migration.rs), and starts that build.
//!   3. Once the new build has drawn a frame, it is the current one (programs/current).
//!      If the migration fails, it exits first, or draws nothing for 90 seconds, the snapshot copy is put
//!      back and the old build started again.
//!
//! A build on the data disk that fails to draw its first frame three times running
//! is given up on until the next boot, for the built-in one, which saves nothing
//! (persist::stop_saving): it may not read the newer build's Model, and mustn't save over it.
//!
//! A program that leaves a frame unanswered for 30 seconds (ELMOS_HANG_SECS) has hung,
//! and is stopped like one that crashed. Its first frame can take 5 minutes: it reads the
//! Model and the logged messages before it draws, and that isn't a hang however much there
//! is. One that takes longer isn't tried again by itself, as it would do the same. A program that hangs or crashes after drawing
//! most likely did so on one of the messages it got since its last frame (a click that
//! sets off an endless loop, say), and would do it again on the replay, then again for
//! ever: those messages are left out of every replay from then on (persist::skip), so
//! the next program carries on from the Model just before them. A build that crashes or hangs five times
//! running, each time within 30 seconds of starting or before drawing a frame, isn't
//! started again: the host shows how it exited and the last lines it wrote
//! (error_screen.rs) until Enter is pressed. Everything the program writes on stderr goes through the host for that,
//! line by line, to the console as before.

use std::collections::VecDeque;
use std::io::Write;
use std::os::unix::io::AsRawFd;
use std::os::unix::net::UnixStream;
use std::os::unix::process::{CommandExt, ExitStatusExt};
use std::process::{Command, Stdio};
use std::sync::{Arc, Condvar, Mutex, MutexGuard, OnceLock};
use std::time::{Duration, Instant};

use protocol::{link, ToElm};

use crate::programs::{self, Build};
/// Events kept for a program that isn't running, at most.
const MAX_QUEUE: usize = 10_000;
/// A program that ran this long before exiting counts as having worked.
const RAN_WELL: Duration = Duration::from_secs(30);
/// How long the save's migration to a new build's types can take (migration.rs), until that build starts.
const MIGRATED_WITHIN: Duration = Duration::from_secs(300);
/// How long a new build has to draw its first frame: it may be hundreds of MB, read from a
/// USB stick, and replays the log. Node also compiles a JavaScript build (build.rs's quick
/// build) first. One that exits goes back to the old build at once.
const FIRST_FRAME_WITHIN: Duration = Duration::from_secs(90);
/// How long a program has to answer "switching". The watchdog is off meanwhile, so this is
/// also when a hung one is stopped; one that is only busy (drawing slow frames, say) must
/// get to answer, as stopping it leaves what it was last sent out of the replay.
const SWITCH_READY_WITHIN: Duration = Duration::from_secs(30);
/// The most messages kept as suspects for a hang or crash (see `SentSince`): if frames
/// stopped being answered one for one, the oldest are forgotten rather than skipped.
const MAX_SUSPECTS: usize = 200;
/// How long a frame can go unanswered before what the program got since its last frame
/// is kept on the disk as suspects (persist::note_suspects), in case the computer goes
/// off before the watchdog stops it.
const SUSPECT_AFTER: Duration = Duration::from_secs(5);
/// Quick exits in a row (each within RAN_WELL, or before drawing a frame) that make a
/// crash loop.
const CRASH_LOOP: u32 = 5;
/// A program that ends without a frame after this long isn't started again by itself.
const SLOW_START: Duration = Duration::from_secs(60);
/// Lines of the program's output kept for the error screen.
const OUTPUT_LINES: usize = 15;
/// How long pointer motion and scrolling wait for the program to answer a frame
/// (see `coalesces`), at most.
const HOLD_INPUT_MAX: Duration = Duration::from_millis(100);

/// How long a frame can go unanswered before the program counts as hung: longer for its
/// first one, before which it reads what it saved.
fn hang_after(drawn: bool) -> Duration {
    static SET: OnceLock<Option<u64>> = OnceLock::new();
    let set = *SET.get_or_init(|| std::env::var("ELMOS_HANG_SECS").ok().and_then(|v| v.parse::<u64>().ok()));
    Duration::from_secs(set.unwrap_or(if drawn { 30 } else { 300 }).max(1))
}

/// The messages that describe how things are, of which only the newest matters, in
/// the order a new program gets them: the displays first, as Elm expects.
const LATEST_KINDS: usize = 15;

fn latest_slot(msg: &ToElm) -> Option<usize> {
    Some(match msg {
        ToElm::Displays { .. } | ToElm::DisplaysChanged { .. } => 0,
        ToElm::Renderer { .. } => 1,
        ToElm::System { .. } => 2,
        ToElm::Boot { .. } => 3,
        ToElm::WifiDevice { .. } => 4,
        ToElm::WifiStatus { .. } => 5,
        ToElm::WifiScan { .. } => 6,
        ToElm::Wired { .. } => 7,
        ToElm::NetConfig { .. } => 8,
        ToElm::DataDisk { .. } => 9,
        ToElm::Mouse { .. } => 10,
        ToElm::Sleeps { .. } => 11,
        ToElm::MidiDevices { .. } => 12,
        ToElm::Memory { .. } => 13,
        ToElm::Storage { .. } => 14,
        ToElm::Frame { .. }
        | ToElm::Button { .. }
        | ToElm::Wheel { .. }
        | ToElm::Scroll { .. }
        | ToElm::Gesture { .. }
        | ToElm::ScrollMomentum { .. }
        | ToElm::Key { .. }
        | ToElm::Stats { .. }
        | ToElm::HttpResponse { .. }
        | ToElm::HttpError { .. }
        | ToElm::Dir { .. }
        | ToElm::Files { .. }
        | ToElm::Bytes { .. }
        | ToElm::Sha256 { .. }
        | ToElm::Switching { .. }
        | ToElm::ReflashNeeded { .. }
        | ToElm::Tick { .. }
        | ToElm::Snapshot { .. }
        | ToElm::ReplayDone { .. }
        | ToElm::WebSocketOpened { .. }
        | ToElm::WebSocketMessage { .. }
        | ToElm::WebSocketClosed { .. }
        | ToElm::TlsOpened { .. }
        | ToElm::TlsData { .. }
        | ToElm::TlsClosed { .. }
        | ToElm::Build { .. }
        | ToElm::Disks { .. }
        | ToElm::Install { .. }
        | ToElm::Lid { .. }
        | ToElm::AsyncJob { .. }
        | ToElm::AsyncAnswer { .. }
        | ToElm::AsyncFailed { .. }
        | ToElm::AsyncOutOfMemory { .. }
        | ToElm::AudioGraph { .. }
        | ToElm::AudioNeed { .. }
        | ToElm::AudioRestarted
        | ToElm::Midi { .. }
        | ToElm::File { .. }
        | ToElm::Certificate { .. }
        | ToElm::TlsPeerOpened { .. }
        | ToElm::UdpPacket { .. }
        | ToElm::MicrophoneSound { .. }
        | ToElm::MicrophoneFailed { .. }
        | ToElm::MicrophoneUsed { .. }
        | ToElm::MicrophoneHeard { .. }
        | ToElm::PeerMessage { .. }
        | ToElm::PartsJoined { .. }
        | ToElm::MouseMotion { .. }
        | ToElm::UpdateRefused { .. } => return None,
    })
}

/// Only worth sending to the program running now.
fn only_now(msg: &ToElm) -> bool {
    // AudioRestarted too: a program that starts later sends what it plays anyway. Snapshot and
    // ReplayDone answer what this one asked: the next asks again, and after a switch that
    // failed it needs the snapshot that was put back, not the one migrated for this program.
    matches!(
        msg,
        ToElm::Snapshot { .. } | ToElm::ReplayDone { .. } | ToElm::Frame { .. } | ToElm::Stats { .. } | ToElm::Switching { .. } | ToElm::Tick { .. } | ToElm::AudioRestarted | ToElm::MicrophoneSound { .. }
    )
}

/// Pointer motion and touchpad scrolling come faster than the screen refreshes (a
/// touchpad reports 100 times a second or more, a mouse up to 1000), and the program
/// works out what is under the pointer for each (a whole layout). While it is still
/// busy with a frame they wait here, and later ones join them: the newest position
/// replaces the one waiting, scrolling adds up. So the program gets at most one of
/// each per frame, however slow its frames are. Before this, scrolling with frames a
/// little slower than 60 a second queued more work than the program could do, and
/// everything froze until the fingers lifted.
fn coalesces(msg: &ToElm) -> bool {
    matches!(msg, ToElm::Mouse { .. } | ToElm::MouseMotion { .. } | ToElm::Gesture { .. })
}

/// Joins `msg` to the same kind of message waiting at the end of the queue (only
/// ticks and stats after it), if there is one: whether it did.
fn coalesce(queue: &mut VecDeque<Queued>, msg: &ToElm) -> bool {
    let waiting = queue
        .iter_mut()
        .rev()
        .take_while(|q| q.fresh)
        .find(|q| !matches!(q.msg, ToElm::Tick { .. } | ToElm::Stats { .. }));
    let Some(q) = waiting else { return false };
    match (&mut q.msg, msg) {
        (ToElm::Gesture { dx, dy, pinch }, ToElm::Gesture { dx: more_x, dy: more_y, pinch: more_pinch }) => {
            *dx += more_x;
            *dy += more_y;
            *pinch *= more_pinch;
        }
        (ToElm::MouseMotion { dx, dy }, ToElm::MouseMotion { dx: more_x, dy: more_y }) => {
            *dx += more_x;
            *dy += more_y;
        }
        (ToElm::Mouse { x, y }, ToElm::Mouse { x: x2, y: y2 }) => (*x, *y) = (*x2, *y2),
        _ => return false,
    }
    true
}

fn http_answer(msg: &ToElm) -> Option<&str> {
    match msg {
        ToElm::HttpResponse { id, .. }
        | ToElm::HttpError { id, .. }
        | ToElm::AsyncAnswer { id, .. }
        | ToElm::AsyncFailed { id, .. }
        | ToElm::AsyncOutOfMemory { id } => Some(id),
        _ => None,
    }
}

/// A message waiting to go to the program: its number in the log once it has one (it
/// is logged the first time it goes out, or is one being replayed), and whether it
/// still needs logging.
struct Queued {
    msg: ToElm,
    seq: Option<u64>,
    fresh: bool,
}

impl Queued {
    fn new(msg: ToElm) -> Queued {
        Queued { msg, seq: None, fresh: true }
    }
}

/// A message that went to the program running now since the last frame it drew: a
/// frame request, or another message, with its number in the log if it was logged when
/// it went (not one being replayed).
struct SentSince {
    frame: bool,
    seq: Option<u64>,
}

#[derive(Default)]
struct State {
    /// The socket to the program running now.
    to_elm: Option<Arc<UnixStream>>,
    /// Counts the programs started; answers carry the one that asked.
    program: u64,
    pid: Option<u32>,
    latest: [Option<ToElm>; LATEST_KINDS],
    queue: VecDeque<Queued>,
    /// The last message logged before the program running now started.
    replay_upto: u64,
    /// Requests started and not yet answered to a program, by id.
    http_in_flight: Vec<String>,
    dropped: usize,
    /// The build running now, or to start next.
    build: Build,
    /// Whether the program running now has drawn a frame.
    drawn: bool,
    /// Frames it has drawn, for the switch to wait on.
    renders: u64,
    switch: Option<Switch>,
    /// While switching: only frames go to the program.
    holding: bool,
    /// Since when a frame has gone to the program running now with nothing heard from
    /// it after (for spotting a hang).
    unanswered_since: Option<Instant>,
    /// The program (its number) the watchdog stopped for hanging.
    hung: Option<u64>,
    /// Whether the messages it got since its last frame are in /data/suspects now.
    suspects_noted: bool,
    /// Since when a frame has gone to the program running now without it drawing
    /// one: pointer motion and scrolling wait meanwhile (`coalesces`).
    frame_out: Option<Instant>,
    /// What went to the program running now since the frame it last drew, oldest first.
    /// It handles messages in order and answers each frame request with one frame, so
    /// these are the ones it may not have got through: if it hangs or crashes, one of
    /// them is the likely cause (see the top).
    sent_since: VecDeque<SentSince>,
    /// The programs that hung or crashed since boot, the last few, for `ToElm::System`.
    restarts: VecDeque<protocol::Restart>,
}

struct Switch {
    from: Build,
    to: String,
    /// The program answered "switching" (its number).
    ready: Option<u64>,
    /// The new build has been started.
    started: bool,
}

struct Link {
    state: Mutex<State>,
    ready: Condvar,
}

fn link() -> &'static Link {
    static LINK: OnceLock<Link> = OnceLock::new();
    LINK.get_or_init(|| Link { state: Mutex::new(State::default()), ready: Condvar::new() })
}

fn state() -> MutexGuard<'static, State> {
    link().state.lock().unwrap_or_else(|e| e.into_inner())
}

/// Sends `msg` to the Elm program, now or when one is running (see the top).
pub fn send(msg: &ToElm) {
    if crate::error_screen::intercept(msg) {
        return;
    }
    let mut s = state();
    if let Some(slot) = latest_slot(msg) {
        s.latest[slot] = Some(match msg {
            // A new program starts from the displays as they are now.
            ToElm::DisplaysChanged { displays } => ToElm::Displays { displays: displays.clone() },
            _ => msg.clone(),
        });
        if s.to_elm.is_none() {
            return; // the next program gets it when it starts
        }
    } else if s.to_elm.is_none() && only_now(msg) {
        return;
    }
    if coalesces(msg) && coalesce(&mut s.queue, msg) {
        return;
    }
    if dropped(s.queue.len(), msg) {
        s.dropped += 1;
        if s.dropped == 1 {
            log!("host", "the Elm program isn't taking messages; dropping them");
        }
        return;
    }
    s.queue.push_back(Queued::new(msg.clone()));
    drop(s);
    link().ready.notify_all();
}

/// Whether `msg` is dropped, with `waiting` messages already queued. Never dropped: an
/// HTTP answer, a Syncthing device's messages (few wait at a time, tls_socket.rs) and files, and the answers that start a program up (the snapshot, ReplayDone). A
/// replay can fill the queue by itself (a long log after the snapshot), and without
/// its ReplayDone the program waits for it for ever.
fn dropped(waiting: usize, msg: &ToElm) -> bool {
    waiting >= MAX_QUEUE
        && http_answer(msg).is_none()
        && !matches!(msg, ToElm::PeerMessage { .. } | ToElm::PartsJoined { .. })
        && (protocol::is_logged(msg) || matches!(msg, ToElm::MicrophoneSound { .. }))
}

/// The messages waiting for a program, taken off the queue: for tests.
#[cfg(test)]
pub fn take_queued() -> Vec<ToElm> {
    state().queue.drain(..).map(|q| q.msg).collect()
}

/// A logged message that program number `program` asked to have again
/// (Effect::ReplayLog, persist.rs), with its number: not logged again.
pub fn replayed(program: u64, seq: u64, msg: ToElm) {
    let mut s = state();
    if s.program != program || s.to_elm.is_none() {
        return;
    }
    s.queue.push_back(Queued { msg, seq: Some(seq), fresh: false });
    drop(s);
    link().ready.notify_all();
}

/// Effect::ReplayLog from program number `program`.
pub fn replay_log(program: u64, after: u64) {
    let upto = state().replay_upto;
    crate::persist::replay_log(program, after, upto);
}

/// Sends an answer to a request that Elm program number `program` made (the number
/// effects::FromElm::Connected carried), or drops it if that program has gone.
pub fn answer(program: u64, msg: &ToElm) {
    let s = state();
    if s.program != program || s.to_elm.is_none() {
        if crate::sys::debug() {
            log!("host", "dropping an answer for an Elm program that has gone");
        }
        return;
    }
    drop(s);
    send(msg);
}

/// Runs `f` if Elm program number `program` is still running (false if not), before it can be
/// known to have gone. For its snapshots: its effects can wait here, while the host draws, until after it
/// was stopped. In a switch that failed, one written then would replace the snapshot that
/// programs::roll_back put back, with one the build before can't read.
pub fn while_running(program: u64, f: impl FnOnce()) -> bool {
    let s = state();
    let running = s.program == program && s.to_elm.is_some();
    if running {
        f();
    }
    running
}

/// The Elm program's process, while there is one, for the stats.
pub fn pid() -> Option<u32> {
    state().pid
}

/// The build running now, or to start next: workers.rs runs the same.
pub fn build() -> Build {
    state().build.clone()
}

/// An HTTP request (or a job for a worker, workers.rs) has started: until its answer
/// reaches a program, each new program is told it's on its way.
pub fn http_started(id: &str) {
    state().http_in_flight.push(id.to_owned());
}

/// What goes on the socket for `msg`: the data disk message gets the requests in flight,
/// and the system one the build running.
fn encode(s: &State, msg: &ToElm) -> Vec<u8> {
    match msg {
        ToElm::DataDisk { path, .. } => ToElm::DataDisk {
            path: path.clone(),
            http_in_flight: s.http_in_flight.clone(),
            web_sockets_open: crate::websocket::open_ids(),
        }
        .to_bytes(),
        // Sent once, but each program is told which build it is.
        ToElm::System { kernel, cpu, commit, .. } => ToElm::System {
            kernel: kernel.clone(),
            cpu: cpu.clone(),
            commit: commit.clone(),
            build: s.build.clone().unwrap_or_default(),
            restarts: s.restarts.iter().cloned().collect(),
        }
        .to_bytes(),
        msg => msg.to_bytes(),
    }
}

/// Writes the queue to the program running now, in order.
fn writer() {
    loop {
        let mut s = state();
        let next = loop {
            // Pointer motion or scrolling first in line, while a frame is out: wait for
            // the program to draw it (or for HOLD_INPUT_MAX), so more can join it.
            let mut hold_for = None;
            if s.to_elm.is_some() {
                let found = if s.holding {
                    s.queue.iter().position(|m| matches!(m.msg, ToElm::Frame { .. }))
                } else if s.queue.is_empty() {
                    None
                } else {
                    let waited = s.frame_out.map_or(HOLD_INPUT_MAX, |t| t.elapsed());
                    if coalesces(&s.queue[0].msg) && s.queue[0].fresh && waited < HOLD_INPUT_MAX {
                        hold_for = Some(HOLD_INPUT_MAX - waited);
                        None
                    } else {
                        Some(0)
                    }
                };
                if let Some(i) = found {
                    break i;
                }
            }
            s = match hold_for {
                Some(d) => link().ready.wait_timeout(s, d).map(|(s, _)| s).unwrap_or_else(|e| e.into_inner().0),
                None => link().ready.wait(s).unwrap_or_else(|e| e.into_inner()),
            };
        };
        let stream = s.to_elm.clone().unwrap();
        let program = s.program;
        let Queued { msg, mut seq, fresh } = s.queue.remove(next).unwrap();
        let message = encode(&s, &msg);
        if fresh && protocol::is_logged(&msg) {
            // With the state locked, so a program starting now sees it in replay_upto.
            seq = crate::persist::log_message(&message);
        }
        drop(s);
        let bytes = protocol::from_host_payload(seq, &message);

        if crate::sys::debug() && !matches!(msg, ToElm::Frame { .. }) {
            log!("host", "-> Elm {:.300}", format!("{msg:?}"));
        }
        let written = link::write_message(&mut &*stream, link::FROM_HOST, &bytes)
            .and_then(|_| (&*stream).flush());
        let mut s = state();
        match written {
            Ok(()) => {
                if s.program == program {
                    if s.sent_since.len() >= MAX_SUSPECTS {
                        s.sent_since.pop_front();
                    }
                    let frame = matches!(msg, ToElm::Frame { .. });
                    s.sent_since.push_back(SentSince { frame, seq: if fresh { seq } else { None } });
                }
                if matches!(msg, ToElm::Frame { .. }) && s.program == program {
                    if s.unanswered_since.is_none() {
                        s.unanswered_since = Some(Instant::now());
                    }
                    if s.frame_out.is_none() {
                        s.frame_out = Some(Instant::now());
                    }
                }
                if let Some(id) = http_answer(&msg) {
                    if let Some(i) = s.http_in_flight.iter().position(|x| x == id) {
                        s.http_in_flight.remove(i);
                    }
                }
            }
            Err(_) => {
                // The program has gone (the reader notices too): keep the message for
                // the next one, unless only this one wanted it.
                if s.program == program {
                    s.to_elm = None;
                }
                if !only_now(&msg) && latest_slot(&msg).is_none() {
                    // Not logged again: Persist.elm skips a number it has had.
                    s.queue.push_front(Queued { msg, seq, fresh: false });
                }
            }
        }
    }
}

pub fn start() {
    link();
    std::thread::Builder::new()
        .name("to elm".into())
        .spawn(writer)
        .expect("start the thread that writes to Elm");
    std::thread::Builder::new()
        .name("elm".into())
        .spawn(supervise)
        .expect("start the thread that runs Elm");
    std::thread::Builder::new()
        .name("elm watchdog".into())
        .spawn(watchdog)
        .expect("start the thread that watches Elm");
}

/// Stops a program that has left a frame unanswered for hang_after (not while
/// switching, which has time limits of its own).
fn watchdog() {
    loop {
        std::thread::sleep(Duration::from_secs(1));
        let mut s = state();
        let Some(since) = s.unanswered_since else { continue };
        if s.switch.is_some() || s.to_elm.is_none() {
            continue;
        }
        if !s.suspects_noted && s.drawn && since.elapsed() >= SUSPECT_AFTER.min(hang_after(true)) {
            // As skip_suspects would leave out if it hangs; if the computer goes off
            // first, the next boot does (persist.rs).
            let seqs: Vec<u64> = s.sent_since.iter().filter_map(|m| m.seq).collect();
            if !seqs.is_empty() {
                log!("host", "the Elm program hasn't answered a frame for {} s; keeping the {} logged messages it got since its last frame as suspects", since.elapsed().as_secs(), seqs.len());
                s.suspects_noted = true;
                crate::persist::note_suspects(seqs);
            }
        }
        let limit = hang_after(s.drawn);
        if since.elapsed() < limit {
            continue;
        }
        log!("host", "the Elm program hasn't answered a frame for {} s; stopping it", limit.as_secs());
        s.hung = Some(s.program);
        s.unanswered_since = None;
        stop(&s);
    }
}

/// The last lines the Elm program wrote (stderr, and its Effect.Log lines), for the
/// error screen.
fn output() -> MutexGuard<'static, VecDeque<String>> {
    static OUTPUT: Mutex<VecDeque<String>> = Mutex::new(VecDeque::new());
    OUTPUT.lock().unwrap_or_else(|e| e.into_inner())
}

pub fn note_output(line: &str) {
    let mut out = output();
    if out.len() >= OUTPUT_LINES {
        out.pop_front();
    }
    out.push_back(line.chars().take(500).collect());
}

/// Copies what the program writes on stderr to ours, a line at a time (one write each,
/// see log!), keeping the last lines. Says on `done` when it reaches the end.
fn forward_stderr(stderr: std::process::ChildStderr, done: std::sync::mpsc::Sender<()>) {
    use std::io::BufRead;
    let mut reader = std::io::BufReader::new(stderr);
    let mut line = Vec::new();
    loop {
        line.clear();
        match reader.read_until(b'\n', &mut line) {
            Ok(0) | Err(_) => break,
            Ok(_) => {
                let text = String::from_utf8_lossy(&line);
                let text = text.trim_end_matches(['\n', '\r']);
                crate::sys::log_line(&format!("{text}\n"));
                note_output(text);
            }
        }
    }
    let _ = done.send(());
}

/// How a program ended, in words.
fn describe_exit(status: &std::io::Result<std::process::ExitStatus>, hung: bool, drawn: bool) -> String {
    if hung {
        return format!("hung (no answer to a frame for {} s), so stopped", hang_after(drawn).as_secs());
    }
    match status {
        Ok(s) => match (s.code(), s.signal()) {
            (Some(c), _) => format!("exit status {c}"),
            (_, Some(sig)) => {
                let name = match sig {
                    libc::SIGILL => " (SIGILL, illegal instruction)",
                    libc::SIGABRT => " (SIGABRT, aborted)",
                    libc::SIGBUS => " (SIGBUS, bus error)",
                    libc::SIGFPE => " (SIGFPE, arithmetic error)",
                    libc::SIGKILL => " (SIGKILL, killed)",
                    libc::SIGSEGV => " (SIGSEGV, segmentation fault)",
                    libc::SIGTERM => " (SIGTERM)",
                    _ => "",
                };
                format!("signal {sig}{name}")
            }
            _ => format!("{s}"),
        },
        Err(e) => e.to_string(),
    }
}

/// Shows `screen` and waits for Enter.
fn show_and_wait(screen: crate::error_screen::Screen) {
    crate::error_screen::take_enter();
    crate::error_screen::show(screen);
    while !crate::error_screen::take_enter() {
        std::thread::sleep(Duration::from_millis(100));
    }
}

/// If /init panicked last boot, shows the message (error_screen::panic_hook saved it)
/// until Enter, before any Elm program starts.
fn show_last_panic() {
    let name = crate::error_screen::PANIC_FILE;
    let Some(message) = crate::persist::on_disk(move |disk| {
        let text = disk.read(name);
        if text.is_some() {
            disk.remove(name);
        }
        text
    })
    .flatten() else {
        return;
    };
    log!("host", "/init panicked during the last boot; showing it");
    show_and_wait(crate::error_screen::Screen {
        title: "Elm OS's host (/init) crashed during the last boot".to_owned(),
        body: vec![
            message,
            String::new(),
            "It restarted the computer after saving this message.".to_owned(),
        ],
        hint: "Press Enter to carry on.".to_owned(),
        on_enter: crate::error_screen::OnEnter::Continue,
    });
}

/// Starts the Elm program, reads what it sends until it exits, and starts it again.
fn supervise() {
    // Which build runs depends on the data disk, and the program waits for it anyway.
    let mounted = crate::persist::wait_mounted();
    if mounted {
        show_last_panic();
        programs::drop_stale_local_build();
        state().build = programs::current();
    }
    let mut failures = 0u32;
    let mut undrawn = 0u32;
    // How the last programs ended, newest last, for the error screen.
    let mut exits: VecDeque<String> = VecDeque::new();
    loop {
        let build = state().build.clone();
        let started = Instant::now();
        let mut drawn = false;
        output().clear();
        let oom_kills = crate::memory::elm_oom_kills();
        // A save of older types, so that the program can read it (migration.rs).
        let migrated = if crate::persist::is_saving() { crate::migration::before_start(&build) } else { Ok(()) };
        if let Err(why) = &migrated {
            log!("host", "the saved Model couldn't be migrated for {}: {why}", programs::describe(&build));
        }
        // In a switch it goes back to the build before, which reads the save as it is.
        let give_up = migrated.is_err() && state().switch.is_some();
        if migrated.is_err() && !give_up {
            crate::persist::stop_saving(format!(
                "the data saved before couldn't be migrated for {}, and it mustn't save over it",
                programs::describe(&build)
            ));
        }
        let spawned = if give_up { Err(std::io::Error::other("no save it can read")) } else { spawn(&build) };
        let ended = match spawned {
            Ok((mut child, stream)) => {
                let (done_tx, done_rx) = std::sync::mpsc::channel();
                if let Some(stderr) = child.stderr.take() {
                    let _ = std::thread::Builder::new()
                        .name("elm stderr".into())
                        .spawn(move || forward_stderr(stderr, done_tx));
                }
                let program = connect(&stream, child.id());
                log!("host", "running {}", programs::describe(&build));
                read(stream, program);
                drawn = disconnect(program);
                let status = child.wait();
                let ran = started.elapsed().as_secs_f64();
                // Its last lines, before saying how it ended.
                let _ = done_rx.recv_timeout(Duration::from_secs(2));
                let hung = {
                    let mut s = state();
                    s.hung.take() == Some(program)
                };
                let out_of_memory = !hung
                    && status.as_ref().is_ok_and(|s| s.signal() == Some(libc::SIGKILL))
                    && crate::memory::elm_oom_kills() > oom_kills;
                let how = if out_of_memory {
                    let limit = crate::memory::elm_limit_mib().map_or(String::new(), |m| format!(" of {m} MiB"));
                    format!("ran out of memory (its limit{limit}), so the kernel stopped it")
                } else {
                    describe_exit(&status, hung, drawn)
                };
                log!("host", "the Elm program exited ({how}) after {ran:.1} s");
                note_restart(&how, ran, hung || !status.as_ref().is_ok_and(|s| s.success()));
                skip_suspects(drawn, hung || !status.as_ref().is_ok_and(|s| s.success()));
                if !crate::sys::is_pid1() {
                    // Not Elm OS's /init (a test on a build machine): don't loop.
                    std::process::exit(status.ok().and_then(|s| s.code()).unwrap_or(1));
                }
                format!("{how} after {ran:.1} s{}", if drawn { "" } else { ", before drawing a frame" })
            }
            Err(e) => {
                log!("host", "couldn't start {} ({}): {e}", programs::describe(&build), programs::path(&build).display());
                format!("couldn't start {}: {e}", programs::path(&build).display())
            }
        };
        if exits.len() >= CRASH_LOOP as usize {
            exits.pop_front();
        }
        exits.push_back(ended);
        if after_switch(&build, drawn) {
            failures = 0;
            undrawn = 0;
            continue; // start the other build at once
        }
        // It had minutes to draw its first frame: another try would only take as long.
        let too_slow = !drawn && started.elapsed() >= SLOW_START;
        undrawn = if drawn { 0 } else { undrawn + 1 };
        if (undrawn >= 3 || too_slow) && build.is_some() {
            log!("host", "{} didn't draw a frame, three times running or for minutes; running the built-in build until the next boot", programs::describe(&build));
            // The built-in build is older: it may not read the Model that build saved, and
            // would start afresh and save over it, so nothing is saved until the next boot.
            crate::persist::stop_saving(format!(
                "the built-in build is running because {} didn't start, and it mustn't save over that build's Model",
                programs::describe(&build)
            ));
            state().build = None;
            undrawn = 0;
            failures = 0;
            exits.clear();
            continue;
        }
        // One that never drew a frame failed however long it ran: a hang at start (a
        // log replay longer than the hang limit, say) would otherwise restart for ever.
        failures = if drawn && started.elapsed() >= RAN_WELL { 0 } else { failures + 1 };
        if failures >= CRASH_LOOP || too_slow {
            log!("host", "{} crashed {failures} times running; not starting it again until Enter is pressed", programs::describe(&build));
            show_and_wait(crash_loop_screen(&build, &exits));
            log!("host", "Enter pressed: starting {} again", programs::describe(&build));
            failures = 0;
            exits.clear();
            continue;
        }
        // 0.1 s, doubling while it keeps failing, up to 10 s.
        let pause = Duration::from_millis(100 << failures.min(7)).min(Duration::from_secs(10));
        if failures > 0 {
            log!("host", "starting it again in {:.1} s", pause.as_secs_f64());
        }
        std::thread::sleep(pause);
    }
}

/// A frame came: the program got through everything up to the frame request it answers.
fn drop_answered(sent: &mut VecDeque<SentSince>) {
    while let Some(m) = sent.pop_front() {
        if m.frame {
            break;
        }
    }
}

/// After a program that had drawn hung or crashed (`failed`), outside a switch: the
/// logged messages it got since its last frame are left out of replays (see the top).
/// One that never drew failed on its start or its replay, not on something it was sent
/// live, so nothing is skipped for it.
/// Keeps a program that hung or crashed (`failed`, and not stopped for a switch) for the
/// next programs' `ToElm::System`.
fn note_restart(how: &str, ran: f64, failed: bool) {
    const KEPT: usize = 5;
    let mut s = state();
    if !failed || s.switch.is_some() {
        return;
    }
    if s.restarts.len() >= KEPT {
        s.restarts.pop_front();
    }
    s.restarts.push_back(protocol::Restart { at: protocol::wall_clock_ms(), why: format!("{how}, after {ran:.0} s") });
}

fn skip_suspects(drawn: bool, failed: bool) {
    let (seqs, noted): (Vec<u64>, bool) = {
        let mut s = state();
        let noted = std::mem::take(&mut s.suspects_noted);
        let sent = std::mem::take(&mut s.sent_since);
        if !drawn || !failed || s.switch.is_some() {
            (Vec::new(), noted)
        } else {
            (sent.into_iter().filter_map(|m| m.seq).collect(), noted)
        }
    };
    if !seqs.is_empty() {
        log!("host", "leaving the {} logged messages it got since its last frame out of replays: {:?}", seqs.len(), seqs);
        crate::persist::skip(seqs);
    }
    // After `skip` (persist does these in order): they are in /data/skipped by then, or
    // weren't what it stopped on.
    if noted {
        crate::persist::clear_suspects();
    }
}

/// After a program of `build` exited: true if that was part of a switch, and the
/// next build (state.build) should start now.
fn after_switch(build: &Build, drawn: bool) -> bool {
    let mut s = state();
    let Some(switch) = &s.switch else { return false };
    if !switch.started {
        if s.build == *build {
            return false; // it exited by itself while being asked
        }
        // The old program, stopped by switch_to, which set state.build to the new
        // build: wait while it keeps a copy of the snapshot (or gives up and sets
        // state.build back), so the new build can't rewrite it first.
        drop(s);
        wait_until(Duration::from_secs(20), |s| match &s.switch {
            Some(w) if !w.started => None,
            _ => Some(()),
        });
        return true;
    }
    if drawn {
        return false; // the switch was done; this is an ordinary exit
    }
    // The new build failed before its first frame: back to the old one, as it was.
    let switch = s.switch.take().unwrap();
    s.build = switch.from.clone();
    s.holding = false;
    drop(s);
    log!("host", "build {} failed before drawing a frame; going back to {}", switch.to, programs::describe(&switch.from));
    if !programs::roll_back() {
        log!("host", "couldn't put back the snapshot from before the switch");
    }
    true
}

/// Replaces the running program with build `name` (see the top). Returns once the new
/// build has drawn its first frame (true), or the old one is back (false).
pub fn switch_to(name: String) -> bool {
    switch(None, name)
}

/// `switch_to`, but only if the program running is still build `running`: false, with
/// nothing done, if it was replaced meanwhile.
pub fn switch_from(running: &Build, name: String) -> bool {
    switch(Some(running), name)
}

fn switch(expected: Option<&Build>, name: String) -> bool {
    let (from, asked) = {
        let mut s = state();
        if expected.is_some_and(|build| *build != s.build) {
            log!("host", "not switching to build {name}: another build runs now");
            return false;
        }
        if s.switch.is_some() || s.to_elm.is_none() || !s.drawn {
            log!("host", "not switching to build {name}: the running program isn't ready for it");
            return false;
        }
        if !programs::exists(&name) {
            log!("host", "not switching to build {name}: it isn't in /data/programs");
            return false;
        }
        s.switch = Some(Switch { from: s.build.clone(), to: name.clone(), ready: None, started: false });
        (s.build.clone(), s.program)
    };
    log!("host", "switching from {} to build {name}", programs::describe(&from));
    send(&ToElm::Switching { to: name.clone() });

    // 1. The snapshot, then one more frame for the notice.
    let old = wait_until(SWITCH_READY_WITHIN, |s| {
        if s.program != asked || s.to_elm.is_none() {
            Some(None) // it exited by itself; the supervisor starts it again
        } else {
            s.switch.as_ref().and_then(|w| w.ready).map(Some)
        }
    });
    if old == Some(None) {
        log!("host", "the program exited before it answered \"switching\"; not switching");
        state().switch = None;
        return false;
    }
    let Some(old) = old.flatten() else {
        log!("host", "the program didn't answer \"switching\"; starting it again instead");
        let mut s = state();
        s.switch = None;
        stop(&s);
        return false;
    };
    let renders = {
        let mut s = state();
        s.holding = true;
        s.renders
    };
    link().ready.notify_all();
    wait_until(Duration::from_secs(1), |s| (s.renders > renders || s.program != old).then_some(()));

    // 2. Stop it, keep its snapshot, and start the new build.
    {
        let mut s = state();
        s.build = Some(name.clone());
        stop(&s);
    }
    wait_until(Duration::from_secs(10), |s| (s.program != old || s.to_elm.is_none()).then_some(()));
    if !programs::keep_snapshot() {
        log!("host", "couldn't keep a copy of the snapshot; not switching");
        let mut s = state();
        s.build = from;
        s.switch = None;
        s.holding = false;
        return false; // the supervisor starts the old build again
    }
    state().switch.as_mut().unwrap().started = true;
    link().ready.notify_all();

    // 3. Its first frame, or back to the old build (after_switch).
    //    Before it starts, its migration runs, if it needs one.
    let new = wait_until(MIGRATED_WITHIN, |s| {
        if s.switch.is_none() {
            Some(None) // rolled back
        } else {
            (s.program != old && s.to_elm.is_some()).then_some(Some(s.program))
        }
    })
    .flatten();
    let drawn = wait_until(FIRST_FRAME_WITHIN, |s| {
        if s.switch.is_none() {
            Some(false) // rolled back
        } else if new.is_some_and(|n| s.program == n) && s.drawn {
            Some(true)
        } else {
            None
        }
    });
    match drawn {
        Some(true) if programs::is_js(&Some(name.clone())) => {
            // A JavaScript build stands in until its native build is made, at boot too:
            // the build before it may not read its Model (its types changed), and the
            // native build may never come (too little memory).
            state().switch = None;
            let saved = programs::set_current(&Some(name.clone()));
            programs::drop_kept_snapshot();
            programs::remove_all_but(&Some(name.clone()));
            // Last, as test-switch.py cuts the power once it says so.
            if saved {
                log!("host", "switched to build {name}, for now");
            } else {
                log!("host", "switched to build {name}, for now, but couldn't save that; the next boot runs {}", programs::describe(&from));
            }
            true
        }
        Some(true) => {
            state().switch = None;
            let saved = programs::set_current(&Some(name.clone()));
            programs::drop_kept_snapshot();
            programs::remove_all_but(&Some(name.clone()));
            // Last, as test-switch.py cuts the power once it says so.
            if saved {
                log!("host", "switched to build {name}");
            } else {
                log!("host", "switched to build {name}, but couldn't save that; the next boot runs {}", programs::describe(&from));
            }
            true
        }
        Some(false) => false,
        None => {
            log!("host", "build {name} drew nothing for {} s; stopping it", FIRST_FRAME_WITHIN.as_secs());
            stop(&state()); // after_switch rolls back
            false
        }
    }
}

/// Waits for `f` to give something, up to `limit`.
fn wait_until<T>(limit: Duration, f: impl Fn(&State) -> Option<T>) -> Option<T> {
    let until = Instant::now() + limit;
    let mut s = state();
    loop {
        if let Some(t) = f(&s) {
            return Some(t);
        }
        let left = until.saturating_duration_since(Instant::now());
        if left.is_zero() {
            return None;
        }
        s = link().ready.wait_timeout(s, left.min(Duration::from_millis(100))).unwrap_or_else(|e| e.into_inner()).0;
    }
}

/// The build running now (or about to start again).
pub fn running_build() -> Build {
    state().build.clone()
}

fn capitalized(s: &str) -> String {
    let mut chars = s.chars();
    chars.next().map(|c| c.to_uppercase().chain(chars).collect()).unwrap_or_default()
}

fn crash_loop_screen(build: &Build, exits: &VecDeque<String>) -> crate::error_screen::Screen {
    let mut body = vec![
        format!(
            "{} ended {}, each time within {} s of starting or before drawing anything, so the host stopped starting it.",
            capitalized(&programs::describe(build)),
            if exits.len() == 1 { "once".to_owned() } else { format!("{} times in a row", exits.len()) },
            RAN_WELL.as_secs()
        ),
        String::new(),
        "How it ended, oldest first:".to_owned(),
    ];
    body.extend(exits.iter().map(|e| format!("  {e}")));
    body.push(String::new());
    let out = output();
    if out.is_empty() {
        body.push("It wrote nothing on stderr the last time.".to_owned());
    } else {
        body.push("The last lines it wrote, the last time:".to_owned());
        body.extend(out.iter().map(|l| format!("  {l}")));
    }
    drop(out);
    body.push(String::new());
    body.push(
        "If it crashes while reading what it saved, the Model in /data/snapshot and /data/log may be the cause. The serial console has the full log."
            .to_owned(),
    );
    crate::error_screen::Screen {
        title: "The Elm program keeps crashing".to_owned(),
        body,
        hint: "Press Enter to start it again.".to_owned(),
        on_enter: crate::error_screen::OnEnter::Continue,
    }
}

/// Kills the program running now; the supervisor notices.
fn stop(s: &State) {
    if let Some(pid) = s.pid {
        // SAFETY: a signal to our own child.
        unsafe { libc::kill(pid as i32, libc::SIGKILL) };
    }
}

/// Program number `program` answered "switching": its snapshot is on its way to the disk.
pub fn switch_ready(program: u64) {
    let mut s = state();
    if let Some(switch) = s.switch.as_mut() {
        switch.ready = Some(program);
    }
    drop(s);
    link().ready.notify_all();
}

/// Node, on the tools partition (scripts/make-tools-fs.sh), for JavaScript builds.
pub const NODE: &str = "/tools/node/bin/node";

/// The JavaScript build's end of the link (what host/link is to the native build).
const LINK_JS: &str = include_str!("../../protocol/link.js");

/// Starts a worker (workers.rs): the build again, as `spawn` starts it, but at a lower
/// priority than the program (nice 10), so its frames come first, and the first thing
/// the kernel kills when memory runs out. Its stderr is ours.
pub fn spawn_worker(build: &Build) -> std::io::Result<(std::process::Child, UnixStream)> {
    spawn_with(build, Kind::Worker)
}

/// Starts the audio process (audio.rs): the build again, at a high priority, as the
/// sound card can't wait for it.
pub fn spawn_audio(build: &Build) -> std::io::Result<(std::process::Child, UnixStream)> {
    spawn_with(build, Kind::Audio)
}

#[derive(Clone, Copy, PartialEq)]
enum Kind {
    Program,
    Worker,
    Audio,
}

/// Starts the program with its end of a new socket as fd 3 (ELMOS_HOST_FD).
fn spawn(build: &Build) -> std::io::Result<(std::process::Child, UnixStream)> {
    spawn_with(build, Kind::Program)
}

fn spawn_with(build: &Build, kind: Kind) -> std::io::Result<(std::process::Child, UnixStream)> {
    // Both ends are close-on-exec, so no other child of ours gets one.
    let (ours, theirs) = UnixStream::pair()?;
    let fd = theirs.as_raw_fd();
    let mut command = if programs::is_js(build) {
        // A JavaScript build (build.rs): Node runs it, with link.js as its end of the link.
        let mut node = Command::new(NODE);
        node.arg("-e").arg(LINK_JS).arg(programs::path(build));
        node
    } else {
        Command::new(programs::path(build))
    };
    command.env("ELMOS_HOST_FD", "3");
    // Where eco's LargeData kernel keeps the Model's big values (persist::large_data_dir);
    // a worker reads the ones its job names there too. Without a data disk nothing is
    // written: Persist takes no snapshot.
    command.env("ECO_LARGE_DATA_DIR", crate::persist::large_data_dir());
    // The build's assets (programs::assets_dir), values made when it was built.
    command.env("ECO_LARGE_DATA_ASSETS", programs::assets_dir(build));
    command.env("ECO_LARGE_DATA_RAM", crate::memory::large_data_ram().to_string());
    if std::path::Path::new(crate::memory::ELM_HEAP_CONFIG).exists() {
        command.env("ECO_HEAP_CONFIG", crate::memory::ELM_HEAP_CONFIG);
    }
    if kind == Kind::Program {
        command.stderr(Stdio::piped()); // forward_stderr
    }
    // Into the Elm cgroup, with its memory limit (memory.rs), if there is one.
    let cgroup_procs = std::ffi::CString::new(format!("{}/cgroup.procs", crate::memory::ELM_CGROUP))
        .ok()
        .filter(|p| std::path::Path::new(p.to_str().unwrap_or("")).exists());
    // SAFETY: only async-signal-safe calls between fork and exec.
    unsafe {
        command.pre_exec(move || {
            if let Some(procs) = &cgroup_procs {
                // "0" is the process writing it.
                let f = libc::open(procs.as_ptr(), libc::O_WRONLY);
                if f >= 0 {
                    libc::write(f, b"0".as_ptr().cast(), 1);
                    libc::close(f);
                }
            }
            let ok = if fd == 3 {
                libc::fcntl(3, libc::F_SETFD, 0) // keep it across exec
            } else {
                libc::dup2(fd, 3) // the copy isn't close-on-exec
            };
            if ok < 0 {
                return Err(std::io::Error::last_os_error());
            }
            if kind == Kind::Audio {
                libc::setpriority(libc::PRIO_PROCESS, 0, -15);
            }
            if kind == Kind::Worker {
                libc::setpriority(libc::PRIO_PROCESS, 0, 10);
                let oom = libc::open(c"/proc/self/oom_score_adj".as_ptr(), libc::O_WRONLY);
                if oom >= 0 {
                    libc::write(oom, b"800".as_ptr().cast(), 3);
                    libc::close(oom);
                }
            }
            Ok(())
        });
    }
    let child = command.spawn()?;
    drop(theirs);
    Ok((child, ours))
}

/// A program has started: what it should know first goes at the front of the queue.
fn connect(stream: &UnixStream, pid: u32) -> u64 {
    let mut s = state();
    s.program += 1;
    s.pid = Some(pid);
    s.to_elm = Some(Arc::new(stream.try_clone().expect("clone the socket to Elm")));
    s.dropped = 0;
    s.drawn = false;
    s.holding = false;
    s.unanswered_since = None;
    s.frame_out = None;
    s.hung = None;
    s.suspects_noted = false;
    s.sent_since.clear();
    // Messages an earlier program got (logged) come again in the replay instead.
    s.queue.retain(|m| !only_now(&m.msg) && (m.fresh || m.seq.is_none()));
    // After a switch to another build, the old build's jobs for workers are dropped, with
    // their answers: the new program starts them again from its Model (workers.rs).
    crate::audio::program_started(&s.build);
    let (switched, dropped) = crate::workers::program_started(s.build.as_deref().unwrap_or_default());
    if switched {
        let mut dropped = dropped;
        s.queue.retain(|m| match &m.msg {
            ToElm::AsyncAnswer { id, .. } | ToElm::AsyncFailed { id, .. } | ToElm::AsyncOutOfMemory { id } => {
                dropped.push(id.clone());
                false
            }
            _ => true,
        });
        s.http_in_flight.retain(|id| !dropped.contains(id));
    }
    s.replay_upto = crate::persist::last_logged();
    let latest: Vec<ToElm> = s.latest.iter().flatten().cloned().collect();
    for msg in latest.into_iter().rev() {
        s.queue.push_front(Queued::new(msg));
    }
    let program = s.program;
    drop(s);
    link().ready.notify_all();
    crate::effects::connected(program);
    program
}

/// Whether it drew a frame.
fn disconnect(program: u64) -> bool {
    let mut s = state();
    if s.program == program {
        s.to_elm = None;
        s.pid = None;
    }
    let drawn = s.drawn;
    drop(s);
    link().ready.notify_all();
    drawn
}

/// The program drew a frame (input held back for it can go): on the first one of the
/// first program, the switch to a build waiting in programs/next starts.
fn first_frame(program: u64) {
    let mut s = state();
    s.renders += 1;
    if s.program == program {
        drop_answered(&mut s.sent_since);
        if s.frame_out.take().is_some() {
            link().ready.notify_all(); // what was held back can go
        }
    }
    if s.drawn || s.program != program {
        return;
    }
    s.drawn = true;
    let boot = program == 1;
    drop(s);
    link().ready.notify_all();
    if boot {
        std::thread::Builder::new()
            .name("switch".into())
            .spawn(|| {
                if let Some(name) = programs::take_next() {
                    switch_to(name);
                }
                crate::update::start();
            })
            .ok();
    }
}

/// The program sent something: it isn't hung.
fn heard(program: u64) {
    let mut s = state();
    if s.program == program {
        s.unanswered_since = None;
        if std::mem::take(&mut s.suspects_noted) {
            drop(s);
            log!("host", "the Elm program answered after all");
            crate::persist::clear_suspects();
        }
    }
}

/// Hands what the program sends to the host thread (effects.rs) until it closes.
fn read(mut stream: UnixStream, program: u64) {
    loop {
        match link::read_message(&mut stream) {
            Ok((kind, payload)) => {
                heard(program);
                if crate::effects::from_elm(kind, payload) {
                    first_frame(program);
                }
            }
            Err(e) => {
                // A crash resets the connection rather than closing it.
                if !matches!(e.kind(), std::io::ErrorKind::UnexpectedEof | std::io::ErrorKind::ConnectionReset) {
                    log!("host", "reading from the Elm program: {e}");
                }
                return;
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn queue(msgs: &[ToElm]) -> VecDeque<Queued> {
        msgs.iter().cloned().map(Queued::new).collect()
    }

    #[test]
    fn a_program_never_gets_the_snapshot_another_asked_for() {
        assert!(only_now(&ToElm::Snapshot { data: None, damaged: false }));
        assert!(only_now(&ToElm::ReplayDone { upto: 1 }));
    }

    fn joined(q: &mut VecDeque<Queued>, msg: ToElm) -> Vec<ToElm> {
        if !coalesce(q, &msg) {
            q.push_back(Queued::new(msg));
        }
        q.iter().map(|q| q.msg.clone()).collect()
    }

    #[test]
    fn the_suspects_are_what_went_since_the_frame_it_answered() {
        let sent = |frame, seq| SentSince { frame, seq };
        let mut q: VecDeque<SentSince> =
            [sent(false, Some(5)), sent(true, Some(6)), sent(false, Some(7)), sent(false, None), sent(true, Some(9))].into();
        drop_answered(&mut q);
        assert_eq!(q.iter().filter_map(|m| m.seq).collect::<Vec<_>>(), vec![7, 9]);
        drop_answered(&mut q);
        assert!(q.is_empty());
    }

    #[test]
    fn scrolling_adds_up_while_it_waits() {
        let mut q = queue(&[ToElm::Gesture { dx: 1.0, dy: 2.0, pinch: 2.0 }, ToElm::tick_now()]);
        let msgs = joined(&mut q, ToElm::Gesture { dx: 0.5, dy: 3.5, pinch: 1.5 });
        assert_eq!(msgs.len(), 2);
        assert!(matches!(msgs[0], ToElm::Gesture { dx, dy, pinch } if dx == 1.5 && dy == 5.5 && pinch == 3.0));
    }

    #[test]
    fn the_newest_pointer_position_replaces_the_waiting_one() {
        let mut q = queue(&[ToElm::Mouse { x: 1, y: 2 }]);
        let msgs = joined(&mut q, ToElm::Mouse { x: 5, y: 6 });
        assert!(matches!(msgs[..], [ToElm::Mouse { x: 5, y: 6 }]));
    }

    #[test]
    fn nothing_joins_across_a_click() {
        // The click must land where the pointer was when it happened.
        let mut q = queue(&[ToElm::Mouse { x: 1, y: 2 }, ToElm::Button { b: 0, down: true }]);
        let msgs = joined(&mut q, ToElm::Mouse { x: 5, y: 6 });
        assert_eq!(msgs.len(), 3);
        let mut q = queue(&[ToElm::Gesture { dx: 0.0, dy: 1.0, pinch: 1.0 }, ToElm::Mouse { x: 0, y: 0 }]);
        assert_eq!(joined(&mut q, ToElm::Gesture { dx: 0.0, dy: 1.0, pinch: 1.0 }).len(), 3);
    }

    /// A program whose frames take 20 ms (50 a second) and which spends 10 ms on each
    /// scroll (finding what's under the pointer), with two fingers reporting 125 times
    /// a second for 2 s: without holding scrolling back that is more work than there
    /// is time, and the program falls further behind until the fingers lift (it was
    /// 0.7 s behind and drawing 5 frames a second at the end). Ignored because it runs the real writer on the shared
    /// queue, which the other tests use: `cargo test -p elmos-host -- --ignored`.
    #[test]
    #[ignore]
    fn scrolling_keeps_up_with_slow_frames() {
        use std::sync::mpsc;
        let (ours, theirs) = UnixStream::pair().unwrap();
        std::thread::spawn(writer);
        let program = connect(&ours, 0);
        let (rendered, renders) = mpsc::channel();
        let elm = std::thread::spawn(move || {
            let mut stream = theirs;
            let (mut scrolled, mut scrolls, mut frames) = (0.0, 0, 0);
            loop {
                let (_, payload) = link::read_message(&mut stream).unwrap();
                let (_, message) = protocol::read_from_host_payload(&payload).unwrap();
                match ToElm::from_bytes(message).unwrap() {
                    ToElm::Gesture { dy, .. } => {
                        std::thread::sleep(Duration::from_millis(10));
                        scrolled += dy;
                        scrolls += 1;
                    }
                    ToElm::Frame { .. } => {
                        std::thread::sleep(Duration::from_millis(20));
                        frames += 1;
                        first_frame(program);
                        let _ = rendered.send(());
                    }
                    ToElm::Key { code: 0xffff, .. } => return (Instant::now(), scrolled, scrolls, frames),
                    _ => {}
                }
            }
        });
        // The host asks for the next frame once one is drawn.
        std::thread::spawn(move || loop {
            send(&ToElm::frame_now(0.0));
            if renders.recv().is_err() {
                return;
            }
        });
        for _ in 0..250 {
            send(&ToElm::Gesture { dx: 0.0, dy: 1.0, pinch: 1.0 });
            std::thread::sleep(Duration::from_millis(8));
        }
        let lifted = Instant::now();
        send(&ToElm::Key { code: 0xffff, down: true, repeat: false });
        let (caught_up, scrolled, scrolls, frames) = elm.join().unwrap();
        let behind = caught_up - lifted;
        eprintln!("{scrolls} scrolls, {frames} frames, {} ms behind as the fingers lifted", behind.as_millis());
        disconnect(program);
        assert_eq!(scrolled, 250.0, "no scrolling is lost");
        assert!(behind < Duration::from_millis(100));
    }

    /// Martin's QEMU data disk: 10,456 logged messages after the snapshot, replayed
    /// all at once, filled the queue, so ReplayDone was dropped and the program hung.
    #[test]
    fn a_full_queue_still_takes_the_startup_answers() {
        assert!(dropped(MAX_QUEUE, &ToElm::Mouse { x: 0, y: 0 }));
        assert!(!dropped(MAX_QUEUE - 1, &ToElm::Mouse { x: 0, y: 0 }));
        assert!(!dropped(MAX_QUEUE + 456, &ToElm::ReplayDone { upto: 189_920 }));
        assert!(!dropped(MAX_QUEUE, &ToElm::Snapshot { data: None, damaged: false }));
    }

    #[test]
    fn what_has_been_logged_is_left_alone() {
        let mut q = queue(&[ToElm::Gesture { dx: 0.0, dy: 1.0, pinch: 1.0 }]);
        q[0].fresh = false;
        assert_eq!(joined(&mut q, ToElm::Gesture { dx: 0.0, dy: 1.0, pinch: 1.0 }).len(), 2);
    }
}
