//! The microphone (`Effect::Microphone`), for calls: 20 ms of sound at a time goes to Elm
//! (`ToElm::MicrophoneSound`), which makes it louder, compresses it and sends it on
//! (Microphone.elm, AtChat.elm).
//!
//! A thread of ours reads it from the sound card (alsa.rs) while it is on. If the device goes
//! away (a USB one pulled out), the next best is tried once, and with none left Elm is told
//! (`ToElm::MicrophoneFailed`).
//!
//! ELMOS_MICROPHONE_FILE=PATH (kernel command line, or the dev runner's environment) reads PATH
//! instead, over and over: 16-bit little-endian samples of one channel, 48000 a second.

use std::sync::atomic::{AtomicU64, Ordering};
use std::time::{Duration, Instant};

use protocol::ToElm;

use crate::alsa::Microphone;

/// Pieces in a second.
const PIECES: u32 = 50;

/// Counts the times it was turned on or off: a thread goes on while it is the number it began with.
static TURNS: AtomicU64 = AtomicU64::new(0);

pub fn turn(on: bool) {
    let turn = TURNS.fetch_add(1, Ordering::SeqCst) + 1;
    if !on {
        return;
    }
    let started = std::thread::Builder::new().name("microphone".into()).spawn(move || {
        let is_on = || TURNS.load(Ordering::SeqCst) == turn;
        let ended = match std::env::var("ELMOS_MICROPHONE_FILE").ok().filter(|path| !path.is_empty()) {
            Some(path) => play_file(&path, is_on),
            None => record(is_on).or_else(|e| {
                log!("microphone", "it stopped: {e}");
                record(is_on)
            }),
        };
        if let Err(e) = ended {
            log!("microphone", "{e}");
            if is_on() {
                crate::elm::send(&ToElm::MicrophoneFailed { reason: e.to_string() });
            }
        }
    });
    if let Err(e) = started {
        crate::elm::send(&ToElm::MicrophoneFailed { reason: e.to_string() });
    }
}

fn send(sample_rate: u32, samples: &[i16]) {
    crate::elm::send(&ToElm::MicrophoneSound { sample_rate, samples: samples.iter().flat_map(|s| s.to_le_bytes()).collect() });
}

fn record(is_on: impl Fn() -> bool) -> std::io::Result<()> {
    if !is_on() {
        return Ok(());
    }
    let microphone = Microphone::open()?;
    log!("microphone", "recording from {} at {} Hz", microphone.name, microphone.rate);
    while is_on() {
        let samples = microphone.read((microphone.rate / PIECES) as usize)?;
        if is_on() {
            send(microphone.rate, &samples);
        }
    }
    log!("microphone", "off");
    Ok(())
}

fn play_file(path: &str, is_on: impl Fn() -> bool) -> std::io::Result<()> {
    let samples: Vec<i16> = std::fs::read(path)?.chunks_exact(2).map(|b| i16::from_le_bytes([b[0], b[1]])).collect();
    let start = Instant::now();
    for (i, piece) in samples.chunks_exact(48000 / PIECES as usize).cycle().enumerate() {
        std::thread::sleep((start + Duration::from_secs(1) / PIECES * i as u32).saturating_duration_since(Instant::now()));
        if !is_on() {
            break;
        }
        send(48000, piece);
    }
    Ok(())
}
