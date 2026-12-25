//! Sound: the audio process, and the sound card it feeds.
//!
//! The program says what should be playing (Elm's Audio.elm: sounds, each with the
//! wall-clock time it started) and sends it when it changes, as `Effect::Audio`. The
//! samples are worked out in Elm too, but by the audio process: the same build as the
//! program, started again, which gets only the latest description
//! (`ToElm::AudioGraph`) and requests for the next samples (`ToElm::AudioNeed`), and
//! answers each with `Effect::AudioSamples`. So a slow frame or a garbage collection in
//! the program never keeps the sound card waiting. The host's part is only to copy the
//! samples to the card (alsa.rs).
//!
//! A thread of ours, `play`, keeps the card's buffer (four periods of 10 ms) topped up:
//! for each period it asks the audio process for the samples that will be heard then
//! (the wall-clock time of the period's first frame, counted on from the last one so
//! the sound is seamless) and waits for them until just before the buffer would run
//! out, and writes silence if they don't come in time. While nothing more will play
//! (the answer says so), the stream stops and the thread waits for a new description,
//! so an idle computer isn't woken a hundred times a second for nothing.
//!
//! It also takes the speakers' sound out of the microphone's, for calls (`clean`), as it is
//! the one with time for that.
//!
//! The audio process is started with the first program (`warm_up`), so the startup sound
//! doesn't have to wait for it, or at the first description, and again for a program of
//! another build (`program_started`), whose descriptions are in its own encoding. If it
//! ends (a crash), the program is told (`ToElm::AudioRestarted`) and sends everything
//! again, which starts another; after `MAX_CRASHES` in a minute, sound stays off until
//! the next build.

use std::collections::VecDeque;
use std::os::unix::net::UnixStream;
use std::process::Child;
use std::sync::mpsc::{self, Receiver, RecvTimeoutError, Sender};
use std::sync::{Condvar, Mutex, MutexGuard, OnceLock};
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

use protocol::{link, AudioSource, Effect, PlayedSound, ToElm};

use crate::alsa::{Pcm, CARDS_FOUND_BY};
use crate::programs::Build;
use crate::sound_driver;

const MAX_CRASHES: usize = 5;

/// How many pieces the card was given `State::played` has at most: half a second.
const MAX_PLAYED: usize = 50;

/// After this many unanswered pieces (half a second), the audio process isn't given more: it is
/// stuck, or of a build from before it could do this.
const MAX_UNANSWERED: usize = 25;

/// The audio process.
struct Process {
    build: String,
    child: Child,
    /// Our end of its socket, for writing; a thread of ours reads the other side.
    stream: UnixStream,
    /// Counts processes, so a reader thread knows whether its process is still the one.
    serial: u64,
}

#[derive(Default)]
struct State {
    process: Option<Process>,
    serial: u64,
    /// The thread writing to the sound card is running, or couldn't open it.
    playing_thread: bool,
    no_sound_card: bool,
    /// The audio process has worked out samples for the card: see `ready`.
    warm: bool,
    /// A description came since the stream stopped: start it again.
    woken: bool,
    /// The process ended by itself: the program needs telling.
    crashed: bool,
    /// The sound card is open, with nothing to play.
    idle: bool,
    crashes: VecDeque<Instant>,
    /// Too many crashes: no sound until a program of another build starts.
    gave_up: bool,
    /// What the card was given lately, for `clean`.
    played: VecDeque<PlayedSound>,
    /// How many pieces `clean` gave the audio process since its last answer to one.
    unanswered: usize,
    /// The answers the audio process sends (start_ms, samples, more to come).
    answers: Option<Sender<(f64, Vec<u8>, bool)>>,
}

struct Shared {
    state: Mutex<State>,
    wake: Condvar,
}

fn shared() -> &'static Shared {
    static SHARED: OnceLock<Shared> = OnceLock::new();
    SHARED.get_or_init(|| Shared { state: Mutex::new(State::default()), wake: Condvar::new() })
}

fn state() -> MutexGuard<'static, State> {
    shared().state.lock().unwrap_or_else(|e| e.into_inner())
}

/// Opens the sound card and starts the audio process before there is anything to play, by
/// playing an empty description (AudioMix.decodeGraph can't read it, so plays nothing).
/// On a thread, as the first frame shouldn't wait for it.
pub fn warm_up(build: Build) {
    let started = std::thread::Builder::new().name("audio warm up".into()).spawn(move || graph(&build, Vec::new(), Vec::new()));
    if let Err(e) = started {
        log!("audio", "couldn't start a thread to get sound ready: {e}");
    }
}

/// Whether a sound would be heard as soon as a program asks for it, or never will be.
pub fn ready() -> bool {
    let s = state();
    s.warm || s.no_sound_card || s.gave_up
}

/// Effect::Audio, from a program of `build`.
pub fn graph(build: &Build, graph: Vec<u8>, sources: Vec<AudioSource>) {
    let build_name = build.clone().unwrap_or_default();
    let mut s = state();
    if s.no_sound_card || s.gave_up {
        return;
    }
    if !s.playing_thread {
        let (tx, rx) = mpsc::channel();
        s.answers = Some(tx);
        s.playing_thread = true;
        if let Err(e) = std::thread::Builder::new().name("audio".into()).spawn(move || play(rx)) {
            log!("audio", "couldn't start the thread for the sound card: {e}");
            s.playing_thread = false;
            return;
        }
    }
    if s.process.as_ref().is_some_and(|p| p.build != build_name) {
        stop(&mut s);
    }
    if s.process.is_none() {
        match crate::elm::spawn_audio(build) {
            Ok((child, stream)) => {
                s.serial += 1;
                let serial = s.serial;
                match stream.try_clone() {
                    Ok(reading) => {
                        let answers = s.answers.clone();
                        let started = std::thread::Builder::new()
                            .name("audio process".into())
                            .spawn(move || read_answers(reading, serial, answers));
                        if let Err(e) = started {
                            log!("audio", "couldn't start a thread for the audio process: {e}");
                        }
                    }
                    Err(e) => log!("audio", "couldn't read from the audio process: {e}"),
                }
                s.unanswered = 0;
                s.process = Some(Process { build: build_name, child, stream, serial });
            }
            Err(e) => {
                log!("audio", "couldn't start the audio process: {e}");
                return;
            }
        }
    }
    let message = ToElm::AudioGraph { graph, sources }.to_bytes();
    if let Some(p) = s.process.as_mut() {
        if let Err(e) = link::write_message(&mut p.stream, link::FROM_HOST, &protocol::from_host_payload(None, &message)) {
            log!("audio", "couldn't send the audio process what to play: {e}");
        }
    }
    s.woken = true;
    drop(s);
    shared().wake.notify_all();
}

/// Has the audio process take what the speakers play out of a piece the microphone heard
/// (microphone.rs), which then goes to the program. Gives the samples back when there is no
/// process: it is there once anything plays, and until then there is nothing to take out.
pub fn clean(sample_rate: u32, start_ms: f64, samples: Vec<u8>) -> Option<Vec<u8>> {
    let mut s = state();
    if s.unanswered >= MAX_UNANSWERED || s.process.is_none() {
        return Some(samples);
    }
    let played = s.played.drain(..).collect();
    let message = ToElm::MicrophoneHeard { sample_rate, start_ms, samples: samples.clone(), played }.to_bytes();
    let sent = s.process.as_mut().is_some_and(|p| {
        link::write_message(&mut p.stream, link::FROM_HOST, &protocol::from_host_payload(None, &message)).is_ok()
    });
    if !sent {
        return Some(samples);
    }
    s.unanswered += 1;
    if s.unanswered == MAX_UNANSWERED {
        log!("audio", "the audio process doesn't take echoes out of the microphone's sound: it goes on with them");
    }
    None
}

/// A program of `build` has started (elm.rs): an audio process of another build is
/// stopped, as the new program's descriptions are in its own encoding (it sends one
/// if it has anything to play). Its build gets a fresh count of crashes.
pub fn program_started(build: &Build) {
    let build_name = build.clone().unwrap_or_default();
    let mut s = state();
    if s.process.as_ref().is_some_and(|p| p.build != build_name) {
        stop(&mut s);
        s.crashed = false;
        s.crashes.clear();
        s.gave_up = false;
    }
}

fn stop(s: &mut State) {
    if let Some(mut p) = s.process.take() {
        let _ = p.stream.shutdown(std::net::Shutdown::Both);
        let _ = p.child.kill();
        let _ = p.child.wait();
    }
}

/// Reads the audio process's effects until it ends.
fn read_answers(mut stream: UnixStream, serial: u64, answers: Option<Sender<(f64, Vec<u8>, bool)>>) {
    loop {
        match link::read_message(&mut stream) {
            Ok((link::TO_HOST, payload)) => match protocol::read_effects(&payload) {
                Ok(effects) => {
                    for effect in effects {
                        match effect {
                            Effect::AudioSamples { start_ms, samples, more } => {
                                if let Some(tx) = &answers {
                                    let _ = tx.send((start_ms, samples, more));
                                }
                            }
                            Effect::MicrophoneCleaned { samples } => {
                                state().unanswered = 0;
                                crate::elm::send(&ToElm::MicrophoneSound { sample_rate: 48000, samples });
                            }
                            Effect::Log { text } => log!("elm audio", "{text}"),
                            other => log!("audio", "the audio process sent {}; ignored", protocol::effect_name(&other)),
                        }
                    }
                }
                Err(e) => log!("audio", "couldn't read the audio process's effects ({e})"),
            },
            Ok((kind, _)) => log!("audio", "a message of kind {kind} from the audio process"),
            Err(_) => break,
        }
    }
    let mut s = state();
    if s.process.as_ref().is_some_and(|p| p.serial == serial) {
        let mut p = s.process.take().expect("checked");
        let status = p.child.wait().map(|st| st.to_string()).unwrap_or_else(|e| e.to_string());
        log!("audio", "the audio process ended ({status})");
        let now = Instant::now();
        s.crashes.push_back(now);
        while s.crashes.front().is_some_and(|t| now.duration_since(*t) > Duration::from_secs(60)) {
            s.crashes.pop_front();
        }
        if s.crashes.len() >= MAX_CRASHES {
            log!("audio", "the audio process ended {MAX_CRASHES} times in a minute: no sound until another build runs");
            s.gave_up = true;
        } else {
            s.crashed = true;
        }
        drop(s);
        shared().wake.notify_all();
    }
}

fn wall_clock_ms() -> f64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map_or(0.0, |d| d.as_secs_f64() * 1000.0)
}

/// On a thread, as it may take a second: `play` goes on with the card that comes.
pub fn change_driver(older: bool) {
    let started = std::thread::Builder::new().name("sound driver".into()).spawn(move || {
        if !older {
            // Changing it stops what is playing, such as the sound at power on, just after this
            // was asked for. The other way there may be nothing to hear anyway.
            for _ in 0..20 {
                std::thread::sleep(Duration::from_secs(1));
                let s = state();
                if s.idle || s.no_sound_card {
                    break;
                }
            }
        }
        let done = std::sync::atomic::AtomicBool::new(false);
        let changed = std::thread::scope(|scope| {
            // It waits for `play` to close the card, which only finds out that it is gone when it plays.
            scope.spawn(|| {
                while !done.load(std::sync::atomic::Ordering::SeqCst) {
                    state().woken = true;
                    shared().wake.notify_all();
                    std::thread::sleep(Duration::from_millis(100));
                }
            });
            let changed = sound_driver::use_older(older);
            done.store(true, std::sync::atomic::Ordering::SeqCst);
            changed
        });
        if changed {
            // If no card worked before, this one may.
            let mut s = state();
            if s.no_sound_card {
                s.no_sound_card = false;
                s.playing_thread = false;
            }
        }
    });
    if let Err(e) = started {
        log!("audio", "couldn't start a thread to change the sound driver: {e}");
    }
}

/// How many times in a row SOF's sound card may fail before the older driver gets it.
const SOF_FAILURES: u32 = 3;

/// Keeps the sound card's buffer topped up with the audio process's samples. When the card fails
/// or goes away (its driver is changed), it opens one again; and if SOF's (sound_driver.rs) can't
/// be used, it has the older driver take over.
fn play(answers: Receiver<(f64, Vec<u8>, bool)>) {
    // SAFETY: setpriority on this thread (a tid is a pid to it), with no pointers.
    unsafe { libc::setpriority(libc::PRIO_PROCESS, libc::gettid() as libc::id_t, -15) };
    let mut cards_found_by = CARDS_FOUND_BY;
    let mut failures = 0;
    let mut can_change = true;
    loop {
        let opened = Pcm::open(cards_found_by);
        let works = failures < SOF_FAILURES && opened.as_ref().is_ok_and(|pcm| !pcm.is_hdmi());
        if !works && can_change && sound_driver::can_use_older() {
            log!("audio", "sound doesn't work with SOF: {}", opened.err().map_or("no speakers, or they stopped".into(), |e| e.to_string()));
            // `opened` is closed by now, which the driver waits for.
            can_change = sound_driver::use_older(true);
            failures = 0;
        } else {
            match opened {
                Ok(pcm) => failures = if play_on(pcm, &answers) { 1 } else { failures + 1 },
                Err(e) => {
                    log!("audio", "no sound: {e}");
                    let mut s = state();
                    s.no_sound_card = true;
                    stop(&mut s);
                    return;
                }
            }
            std::thread::sleep(Duration::from_millis(100 * failures.min(20) as u64));
        }
        // A driver that was just given the card needs a moment.
        cards_found_by = crate::sys::now() + CARDS_FOUND_BY;
    }
}

/// Plays until the card fails: whether it played anything before that.
fn play_on(pcm: Pcm, answers: &Receiver<(f64, Vec<u8>, bool)>) -> bool {
    log!("audio", "playing on {} at {} Hz, {} frames a period, {} in the buffer", pcm.name, pcm.rate, pcm.period, pcm.buffer);
    if let Err(e) = crate::alsa::unmute(pcm.card) {
        log!("audio", "couldn't turn the sound card's volume up: {e}");
    }
    let period = pcm.period as usize;
    let ms_per_frame = 1000.0 / pcm.rate as f64;
    let silence = vec![0u8; period * 4];
    let mut played = false;
    loop {
        // Wait for something to play.
        {
            let mut s = state();
            while !s.woken && !s.crashed {
                s.idle = true;
                s = shared().wake.wait(s).unwrap_or_else(|e| e.into_inner());
            }
            s.idle = false;
            s.woken = false;
        }
        while answers.try_recv().is_ok() {}
        // Start with a buffer of silence but one period, so the first answer has time.
        let _ = pcm.prepare();
        let lead = (pcm.buffer as usize).saturating_sub(period) / period * period;
        let _ = pcm.write(&vec![0u8; lead * 4]);
        let mut next_ms = wall_clock_ms() + pcm.delay().unwrap_or(lead as i64) as f64 * ms_per_frame;
        let mut periods: u64 = 0;
        let mut late: u64 = 0;
        loop {
            let crashed = {
                let mut s = state();
                std::mem::take(&mut s.crashed)
            };
            if crashed {
                // It sends everything again, which starts another audio process.
                crate::elm::send(&ToElm::AudioRestarted);
            }
            let asked = {
                let mut s = state();
                // This request covers any description that came since the last.
                s.woken = false;
                let need = ToElm::AudioNeed { start_ms: next_ms, frames: pcm.period, sample_rate: pcm.rate }.to_bytes();
                match s.process.as_mut() {
                    Some(p) => link::write_message(&mut p.stream, link::FROM_HOST, &protocol::from_host_payload(None, &need)).is_ok(),
                    None => false,
                }
            };
            // Until the buffer is down to one period.
            let queued = pcm.delay().unwrap_or(0).max(0) as f64;
            let wait_ms = ((queued - period as f64) * ms_per_frame).max(1.0);
            let deadline = Instant::now() + Duration::from_secs_f64(wait_ms / 1000.0);
            let mut more = asked;
            let mut got = None;
            while asked {
                match answers.recv_timeout(deadline.saturating_duration_since(Instant::now())) {
                    Ok((start_ms, samples, more_to_come)) if start_ms == next_ms => {
                        more = more_to_come;
                        if samples.len() == period * 4 {
                            if more {
                                state().warm = true; // otherwise once the stream stops
                            }
                            got = Some(samples);
                        }
                        break;
                    }
                    Ok(_) => continue, // a late answer, to an earlier request
                    Err(RecvTimeoutError::Timeout) => {
                        // Silence instead (counted, and said once the sound stops).
                        late += 1;
                        break;
                    }
                    Err(RecvTimeoutError::Disconnected) => break,
                }
            }
            let samples = got.as_deref().unwrap_or(&silence);
            match pcm.write(samples) {
                Ok(slipped) => {
                    if let Ok(queued) = pcm.delay() {
                        // Not `next_ms`, which may be up to 20 ms off.
                        let start_ms = wall_clock_ms() + (queued - period as i64) as f64 * ms_per_frame;
                        let mut s = state();
                        if s.played.len() >= MAX_PLAYED {
                            s.played.pop_front();
                        }
                        s.played.push_back(PlayedSound { sample_rate: pcm.rate, start_ms, samples: samples.to_vec() });
                    }
                    next_ms += period as f64 * ms_per_frame;
                    periods += 1;
                    // More than its buffer holds, so it does play.
                    played = played || periods > 20;
                    // Now and then, and after an underrun: is the card's clock where
                    // ours says? If not by more than 20 ms (it drifts, the wall clock
                    // was set, the computer slept), carry on from where it is.
                    if slipped || periods % 100 == 0 {
                        let heard_next = wall_clock_ms() + pcm.delay().unwrap_or(0) as f64 * ms_per_frame;
                        if (heard_next - next_ms).abs() > 20.0 {
                            if !slipped {
                                log!("audio", "{:.1} ms out from the wall clock; catching up", heard_next - next_ms);
                            }
                            next_ms = heard_next;
                        }
                    }
                }
                Err(e) => {
                    log!("audio", "couldn't write to the sound card: {e}");
                    // What it was playing goes on with the next card.
                    state().woken = true;
                    return played;
                }
            }
            if !more {
                // Nothing more to play: let what's buffered play out, then stop.
                let left = pcm.delay().unwrap_or(0).max(0) as f64 * ms_per_frame;
                std::thread::sleep(Duration::from_secs_f64(left / 1000.0));
                let _ = pcm.drop_buffered();
                state().warm = true;
                log!("audio", "stopped after {periods} periods; the audio process was late with {late}");
                break;
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// The one test here, as they share `state()`.
    #[test]
    fn microphone_pieces_go_to_the_audio_process() {
        assert_eq!(clean(48000, 5.0, vec![1, 0]), Some(vec![1, 0]), "there is no audio process");

        let (ours, mut theirs) = UnixStream::pair().unwrap();
        let child = std::process::Command::new("true").spawn().unwrap();
        let played = PlayedSound { sample_rate: 44100, start_ms: 4.0, samples: vec![7, 0, 8, 0] };
        {
            let mut s = state();
            s.process = Some(Process { build: String::new(), child, stream: ours, serial: 1 });
            s.played.push_back(played.clone());
        }
        let mut heard = || {
            let (kind, payload) = link::read_message(&mut theirs).unwrap();
            assert_eq!(kind, link::FROM_HOST);
            protocol::read_from_host_payload(&payload).unwrap().1.to_vec()
        };
        let sent = |played| ToElm::MicrophoneHeard { sample_rate: 48000, start_ms: 5.0, samples: vec![1, 0], played }.to_bytes();
        assert_eq!(clean(48000, 5.0, vec![1, 0]), None);
        assert_eq!(heard(), sent(vec![played]));
        // What was played goes only once.
        assert_eq!(clean(48000, 5.0, vec![1, 0]), None);
        assert_eq!(heard(), sent(vec![]));

        for _ in 2..MAX_UNANSWERED {
            assert_eq!(clean(48000, 5.0, vec![1, 0]), None);
        }
        assert_eq!(clean(48000, 5.0, vec![1, 0]), Some(vec![1, 0]), "it doesn't answer");
        stop(&mut state());
    }
}
