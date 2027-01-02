//! The data disk, where Elm keeps its Model across restarts (elm/src/Persist.elm
//! decides what goes in the files; this only finds the disk and reads and writes them).
//!
//! At start a thread looks for a partition named "Elm OS data" (its GPT name) on the
//! disk Elm OS booted from (disks.rs): the USB stick, a disk it was installed on, or,
//! in QEMU, a virtual disk (scripts/make-data-image.sh). It waits up to
//! ELMOS_DATA_WAIT seconds (5 by default) for it, because a USB stick shows up a
//! second or two after the kernel starts. It mounts it (ext4) at /data and tells Elm:
//!
//!   {"t":"dataDisk","path":"/data"}     or "path":null without one
//!
//! Once it is mounted, every message elm.rs sends the program (protocol::is_logged)
//! is first appended to /data/log (common::msglog has the format), numbered. Elm keeps
//! its Model with
//!
//!   readSnapshot             the last snapshot written, as ToElm::Snapshot, once its
//!                            checksums check out (msglog::read_snapshot)
//!   writeSnapshot(P, N)      replaces the snapshot with the pieces P, of which it
//!                            writes only the new ones (common::pieces: /data/snapshot
//!                            and /data/pieces), then drops the log's messages up to
//!                            number N
//!   replayLog(N)             the logged messages after N that earlier programs got
//!
//! Messages that a program hung or crashed on (elm.rs, `skip_suspects`) are listed in
//! /data/skipped, one number a line, and left out of every replay, so the next program
//! doesn't do it again. Numbers the log no longer has are dropped from it. While a
//! program is stuck (a frame unanswered for a few seconds), the messages it may be stuck
//! on are kept in /data/suspects (`note_suspects`) until it answers: if the computer is
//! turned off first (the program had filled the memory, say, or the person gave up), the
//! next boot adds them to /data/skipped, rather than replaying them into the same hang.
//!
//! and other files with readFiles (files.rs), appendFile and writeFile:
//!
//!   {"t":"appendFile","path":P,"text":T}   adds T to the end of P (creating it)
//!   {"t":"writeFile","path":P,"text":T}    replaces P with T, atomically
//!
//! P must be a file directly in /data. One thread does the writes, in the order they
//! were asked for. writeFile (and writeSnapshot) writes P.new, fsyncs it, renames it
//! over P and fsyncs the directory, so after a power cut P has either its old text or
//! the new. Appends (and the log) are only written; the file is fsynced a second after
//! the first write since the last fsync (a USB stick is slow to fsync and wears out),
//! and at `shutdown`, before the computer powers off or restarts. So a power cut loses
//! at most the last second of messages, and the log can tell where they stop (each
//! entry has its length and a checksum).
//!
//! If a write fails (the disk is full, or the stick was pulled out), nothing more is
//! written until the next boot, so what is on the disk stays a consistent earlier
//! state rather than, say, a log emptied after its snapshot failed. The same happens
//! when elm.rs falls back to the built-in build because the one on the disk didn't
//! start (`stop_saving`): that older build may not read the Model the newer one saved,
//! and would start afresh and save over it (and, with it, the list of LargeData files
//! the Model needs, so the next boot would delete them).
//!
//! Every 5 seconds a thread looks at how much of the disk is free and tells Elm
//! (ToElm::Storage) when that runs low, and when nothing is being written: Elm shows
//! both at the top of the System info app.

use common::disk::{disk_space, DiskSpace};
use common::msglog::{self, MsgLog};
use common::pieces::Pieces;
use protocol::{SnapshotPiece, ToElm};
use std::collections::{BTreeSet, HashMap};
use std::ffi::CString;
use std::fs::{File, OpenOptions};
use std::io::Write;
use std::path::{Path, PathBuf};
use std::sync::mpsc::{self, Receiver, RecvTimeoutError, Sender};
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::sync::{Mutex, OnceLock};
use std::time::{Duration, Instant};

use crate::elm;

const PARTITION_NAME: &str = crate::disks::DATA;
pub const MOUNT_POINT: &str = "/data";
const SYNC_DELAY: Duration = Duration::from_secs(1);
/// The list of logged messages that replays leave out.
const SKIPPED: &str = "skipped";
/// The logged messages a program was stuck on when the computer went off (`note_suspects`).
const SUSPECTS: &str = "suspects";
/// How often `watch_storage` looks at the free space.
const STORAGE_EVERY: Duration = Duration::from_secs(5);

enum Op {
    Append { path: PathBuf, text: String },
    Write { path: PathBuf, data: Vec<u8> },
    Log { seq: u64, message: Vec<u8> },
    WriteSnapshot { pieces: Vec<SnapshotPiece>, seq: u64, large: Vec<String> },
    Flush(Sender<()>),
    Run(Box<dyn FnOnce(&mut Writer) + Send>),
}

fn queue() -> &'static Mutex<Option<Sender<Op>>> {
    static QUEUE: OnceLock<Mutex<Option<Sender<Op>>>> = OnceLock::new();
    QUEUE.get_or_init(|| Mutex::new(None))
}

pub fn start() {
    std::thread::Builder::new()
        .name("persist".into())
        .spawn(|| {
            let mounted = find_partition().is_some_and(|dev| mount(&dev));
            let rx = mounted.then(|| {
                let (tx, rx) = mpsc::channel();
                *queue().lock().unwrap_or_else(|e| e.into_inner()) = Some(tx);
                rx
            });
            let mut writer = Writer::default();
            if mounted {
                let _ = std::fs::create_dir(large_data_dir());
                match MsgLog::open(&Disk::path("log")) {
                    Ok((log, note)) => {
                        log!("persist", "{note}");
                        NEXT_SEQ.store(log.next(), Ordering::SeqCst);
                        LOGGING.store(true, Ordering::SeqCst);
                        writer.skipped = read_skipped();
                        let suspects = read_numbers(SUSPECTS);
                        if !suspects.is_empty() {
                            log!("persist", "the last boot ended while the Elm program was stuck on logged messages {suspects:?}; replays leave them out");
                            writer.skipped.extend(suspects);
                            writer.write_skipped();
                            Disk(&mut writer).remove(SUSPECTS);
                        }
                        if !writer.skipped.is_empty() {
                            log!("persist", "replays leave out logged messages {:?}", writer.skipped);
                        }
                        clean_large_data(&log);
                        writer.log = Some(log);
                    }
                    Err(err) => log!("persist", "can't open the message log: {err}; not logging messages"),
                }
            }
            set_mounted(mounted);
            if mounted {
                let spawned = std::thread::Builder::new().name("storage".into()).spawn(watch_storage);
                if let Err(e) = spawned {
                    log!("persist", "couldn't start watching the free space: {e}");
                }
            }
            // elm.rs fills in the HTTP requests in flight for each program it sends this to.
            elm::send(&ToElm::DataDisk { path: mounted.then(|| MOUNT_POINT.to_owned()), http_in_flight: Vec::new(), web_sockets_open: Vec::new() });
            if let Some(rx) = rx {
                writer.run(rx);
            }
        })
        .expect("start the persist thread");
}

/// The LargeData directory (protocol::LARGE_DATA_DIR): eco's LargeData kernel keeps
/// values there that the Model holds (ECO_LARGE_DATA_DIR, set for the program by elm.rs),
/// each a file named by the SHA-256 of what it holds, and http.rs writes big bodies
/// there before logging their message.
pub fn large_data_dir() -> PathBuf {
    Disk::path(protocol::LARGE_DATA_DIR)
}

/// Deletes the LargeData files nothing needs (msglog::clean_large_data), at start, before
/// any program runs.
fn clean_large_data(log: &MsgLog) {
    let dir = large_data_dir();
    match msglog::clean_large_data(Path::new(MOUNT_POINT), &dir, log, stored_files) {
        Ok(Some((removed, bytes, kept))) if removed > 0 => {
            log!("persist", "deleted {removed} LargeData files nothing needs ({bytes} bytes); {kept} kept")
        }
        Ok(_) => {}
        Err(err) => log!("persist", "cleaning {}: {err}; kept every file", dir.display()),
    }
}

/// The LargeData files a logged message names (protocol::stored_files).
fn stored_files(message: &[u8]) -> Vec<String> {
    ToElm::from_bytes(message).map_or(Vec::new(), |msg| protocol::stored_files(&msg))
}

/// Whether the data disk is mounted, once the persist thread knows: waits for it.
pub fn wait_mounted() -> bool {
    let (lock, ready) = mounted_state();
    let mut known = lock.lock().unwrap_or_else(|e| e.into_inner());
    while known.is_none() {
        known = ready.wait(known).unwrap_or_else(|e| e.into_inner());
    }
    known.unwrap()
}

/// Whether the data disk is mounted, without waiting (false while not yet known).
pub fn is_mounted() -> bool {
    mounted_state().0.try_lock().map(|m| *m == Some(true)).unwrap_or(false)
}

fn mounted_state() -> &'static (Mutex<Option<bool>>, std::sync::Condvar) {
    static MOUNTED: OnceLock<(Mutex<Option<bool>>, std::sync::Condvar)> = OnceLock::new();
    MOUNTED.get_or_init(|| (Mutex::new(None), std::sync::Condvar::new()))
}

fn set_mounted(mounted: bool) {
    let (lock, ready) = mounted_state();
    *lock.lock().unwrap_or_else(|e| e.into_inner()) = Some(mounted);
    ready.notify_all();
}

/// Runs `f` on the writing thread, after the writes queued before it and with them
/// all fsynced, so it sees the disk as Elm left it. None without a data disk, or if
/// it takes over 10 seconds.
pub fn on_disk<R: Send + 'static>(f: impl FnOnce(&mut Disk) -> R + Send + 'static) -> Option<R> {
    let (tx, rx) = mpsc::channel();
    let op = Op::Run(Box::new(move |w: &mut Writer| {
        w.sync();
        let _ = tx.send(f(&mut Disk(w)));
    }));
    if !send(op) {
        return None;
    }
    rx.recv_timeout(Duration::from_secs(10)).ok()
}

/// The data disk, for the host's own files (programs.rs, elm.rs): paths relative to /data.
pub struct Disk<'a>(&'a mut Writer);

impl Disk<'_> {
    pub fn path(name: &str) -> PathBuf {
        Path::new(MOUNT_POINT).join(name)
    }
    pub fn read(&self, name: &str) -> Option<String> {
        std::fs::read_to_string(Self::path(name)).ok()
    }
    /// For files that aren't text, such as the snapshot.
    pub fn read_bytes(&self, name: &str) -> Option<Vec<u8>> {
        std::fs::read(Self::path(name)).ok()
    }
    /// Replaces the file atomically, as writeFile does. False if it failed, after which
    /// nothing more is written until the next boot.
    pub fn write(&mut self, name: &str, text: &str) -> bool {
        self.write_bytes(name, text.as_bytes())
    }
    pub fn write_bytes(&mut self, name: &str, data: &[u8]) -> bool {
        if !self.0.failed {
            self.0.write(&Self::path(name), data);
        }
        !self.0.failed
    }
    /// Puts the file `from`, whole and fsynced, in `to`'s place. For one too big to write on
    /// this thread.
    pub fn replace(&mut self, from: &str, to: &str) -> bool {
        if !self.0.failed {
            let done = std::fs::rename(Self::path(from), Self::path(to)).and_then(|()| File::open(MOUNT_POINT)?.sync_all());
            if let Err(err) = done {
                self.0.fail(format!("replacing {to}: {err}"));
            }
        }
        !self.0.failed
    }
    /// Drops every logged message (the numbers carry on).
    pub fn empty_log(&mut self) -> bool {
        if let Some(log) = &mut self.0.log {
            let last = log.last();
            if let Err(err) = log.trim(last) {
                self.0.fail(format!("emptying the message log: {err}"));
            }
        }
        !self.0.failed
    }

    pub fn remove(&mut self, name: &str) {
        let path = Self::path(name);
        if let Some(f) = self.0.open.remove(&path) {
            let _ = f.sync_data();
        }
        if std::fs::remove_file(&path).is_ok() {
            if let Some(dir) = path.parent() {
                let _ = File::open(dir).and_then(|d| d.sync_all());
            }
        }
    }
}

/// Whether messages are being logged, and the number the next one gets.
static LOGGING: AtomicBool = AtomicBool::new(false);
static NEXT_SEQ: AtomicU64 = AtomicU64::new(1);
/// Why nothing is written to the data disk until the next boot (`Writer::fail`), for
/// ToElm::Storage; None while writing.
static NOT_SAVING: Mutex<Option<String>> = Mutex::new(None);

/// Writes nothing more to the data disk until the next boot (elm.rs, when it falls back
/// to the built-in build): no messages logged, no snapshot, no files. Writes asked for
/// before this still happen. `why` is shown in the System info app.
pub fn stop_saving(why: String) {
    LOGGING.store(false, Ordering::SeqCst);
    *NOT_SAVING.lock().unwrap_or_else(|e| e.into_inner()) = Some(why.clone());
    send(Op::Run(Box::new(move |w: &mut Writer| w.fail(why))));
}

/// Whether what the program saves reaches the data disk (see `stop_saving`).
pub fn is_saving() -> bool {
    is_mounted() && NOT_SAVING.lock().unwrap_or_else(|e| e.into_inner()).is_none()
}

/// Tells Elm how full the data disk is and whether it is written to (ToElm::Storage):
/// at start, and whenever that changes.
fn watch_storage() {
    let mut low = false;
    let mut sent: Option<(bool, u64, Option<String>)> = None;
    loop {
        if let Some(DiskSpace { free, total, .. }) = disk_space(Path::new(MOUNT_POINT)) {
            let was_low = low;
            low = storage_low(free, total, low);
            let free_mib = free >> 20;
            let not_saving = NOT_SAVING.lock().unwrap_or_else(|e| e.into_inner()).clone();
            // While it isn't low, how much is free isn't news; while it is, each 8 MiB is.
            let state = (low, if low { free_mib / 8 } else { 0 }, not_saving.clone());
            if sent.as_ref() != Some(&state) {
                if low != was_low || sent.is_none() && low {
                    log!("persist", "{}: {free_mib} MiB of {} MiB free", if low { "the data disk is low on space" } else { "the data disk is no longer low on space" }, total >> 20);
                }
                elm::send(&ToElm::Storage { low, free_mib, not_saving });
                sent = Some(state);
            }
        }
        std::thread::sleep(STORAGE_EVERY);
    }
}

/// Whether the data disk is low on space: under a tenth of it free. Once low, it stays so
/// until an eighth is free, so the warning doesn't flicker.
fn storage_low(free: u64, total: u64, was_low: bool) -> bool {
    total > 0 && free < total / if was_low { 8 } else { 10 }
}

/// How full the data disk is, for the System info app; None without one.
pub fn disk_usage() -> Option<protocol::Usage> {
    if !is_mounted() {
        return None;
    }
    disk_space(Path::new(MOUNT_POINT)).map(DiskSpace::usage)
}

/// Logs a message for the Elm program (its bytes, ToElm::to_bytes) before it is sent,
/// and gives its number; None without a log. elm.rs calls this with its state locked,
/// so the numbers go in the order the messages go out.
pub fn log_message(message: &[u8]) -> Option<u64> {
    if !LOGGING.load(Ordering::SeqCst) {
        return None;
    }
    let seq = NEXT_SEQ.fetch_add(1, Ordering::SeqCst);
    send(Op::Log { seq, message: message.to_vec() }).then_some(seq)
}

/// The number of the last message logged (0 for none). Still that after logging
/// stopped (`stop_saving`, a failed write), so a program started then replays what was
/// logged before.
pub fn last_logged() -> u64 {
    NEXT_SEQ.load(Ordering::SeqCst) - 1
}

/// Leaves these logged messages out of every replay from now on (elm.rs, after a
/// program hung or crashed on one of them).
pub fn skip(seqs: Vec<u64>) {
    send(Op::Run(Box::new(move |w: &mut Writer| {
        w.skipped.extend(seqs);
        w.write_skipped();
    })));
}

/// The Elm program has left a frame unanswered for a while, and these logged messages
/// went to it since the last frame it drew (elm.rs): kept in /data/suspects until
/// `clear_suspects`, so that if the computer goes off before the program answers or the
/// watchdog stops it, the next boot leaves them out of replays (`start`).
pub fn note_suspects(seqs: Vec<u64>) {
    send(Op::Run(Box::new(move |w: &mut Writer| {
        if w.failed || seqs.is_empty() {
            return;
        }
        // The log first, so the numbers are in it before this names them.
        w.sync();
        let text: String = seqs.iter().map(|seq| format!("{seq}\n")).collect();
        w.write(&Disk::path(SUSPECTS), text.as_bytes());
    })));
}

/// The program answered after all (or the suspects went to `skip`).
pub fn clear_suspects() {
    send(Op::Run(Box::new(|w: &mut Writer| {
        if !w.failed {
            Disk(w).remove(SUSPECTS);
        }
    })));
}

/// /data/skipped, as `skip` wrote it.
fn read_skipped() -> BTreeSet<u64> {
    read_numbers(SKIPPED)
}

/// A file in /data of one number a line.
fn read_numbers(name: &str) -> BTreeSet<u64> {
    std::fs::read_to_string(Disk::path(name))
        .map(|text| text.lines().filter_map(|line| line.trim().parse().ok()).collect())
        .unwrap_or_default()
}

/// Effect::WriteSnapshot.
pub fn write_snapshot(pieces: Vec<SnapshotPiece>, seq: u64, large: Vec<String>) {
    send(Op::WriteSnapshot { pieces, seq, large });
}

/// Effect::ReadSnapshot, for program number `program`: after the writes before it.
pub fn read_snapshot(program: u64) {
    let sent = send(Op::Run(Box::new(move |_| {
        let file = msglog::read_snapshot(&Disk::path("snapshot"), &Disk::path("snapshot-unreadable"));
        if let msglog::SnapshotFile::Damaged { kept } = &file {
            match kept {
                Ok(()) => log!("host", "/data/snapshot is cut short, not its checksum or lacks a piece; kept as snapshot-unreadable"),
                Err(e) => log!("host", "/data/snapshot is cut short, not its checksum or lacks a piece, and couldn't be kept: {e}"),
            }
        }
        let (data, damaged) = file.answer();
        elm::answer(program, &ToElm::Snapshot { data, damaged });
    })));
    if !sent {
        elm::answer(program, &ToElm::Snapshot { data: None, damaged: false });
    }
}

/// Effect::ReplayLog, for program number `program`: the logged messages numbered
/// after `after` and up to `upto` (the last one an earlier program got), then
/// ReplayDone.
pub fn replay_log(program: u64, after: u64, upto: u64) {
    let sent = send(Op::Run(Box::new(move |w: &mut Writer| {
        let entries = match &w.log {
            Some(log) => log.entries(after, upto).unwrap_or_else(|err| {
                log!("persist", "reading the message log: {err}");
                Vec::new()
            }),
            None => Vec::new(),
        };
        if crate::sys::debug() {
            log!("persist", "replaying {} logged messages after number {after}", entries.len());
        }
        for (seq, bytes) in entries {
            if w.skipped.contains(&seq) {
                log!("persist", "leaving logged message {seq} out of the replay (an earlier program hung or crashed on it)");
                continue;
            }
            match ToElm::from_bytes(&bytes) {
                Some(msg) => elm::replayed(program, seq, msg),
                None => log!("persist", "logged message {seq} doesn't read; skipping it"),
            }
        }
        elm::answer(program, &ToElm::ReplayDone { upto });
    })));
    if !sent {
        elm::answer(program, &ToElm::ReplayDone { upto });
    }
}

pub fn append_file(path: String, text: String) {
    if let Some(path) = checked(&path) {
        send(Op::Append { path, text });
    }
}

pub fn write_file(path: String, data: Vec<u8>) {
    if let Some(path) = checked(&path) {
        send(Op::Write { path, data });
    }
}

/// Waits (up to 5 seconds) for the writes asked for so far to reach the disk.
pub fn flush() {
    let (tx, rx) = mpsc::channel();
    if send(Op::Flush(tx)) && rx.recv_timeout(Duration::from_secs(5)).is_err() {
        log!("persist", "the data disk didn't finish writing in time");
    }
}

/// Before powering off or restarting: waits (up to 5 seconds) for the writes Elm has
/// asked for to reach the disk, then unmounts it.
pub fn shutdown() {
    let (tx, rx) = mpsc::channel();
    if send(Op::Flush(tx)) && rx.recv_timeout(Duration::from_secs(5)).is_err() {
        log!("persist", "the data disk didn't finish writing in time");
    }
    let dir = CString::new(MOUNT_POINT).unwrap();
    // SAFETY: a plain C string. Fails harmlessly when nothing is mounted there.
    unsafe {
        libc::sync();
        libc::umount2(dir.as_ptr(), libc::MNT_DETACH);
    }
}

fn send(op: Op) -> bool {
    match &*queue().lock().unwrap_or_else(|e| e.into_inner()) {
        Some(tx) => tx.send(op).is_ok(),
        None => false,
    }
}

/// Only files directly in /data, so Elm can't write anywhere else.
fn checked(path: &str) -> Option<PathBuf> {
    let p = Path::new(path);
    let ok = p.parent() == Some(Path::new(MOUNT_POINT))
        && p.file_name().and_then(|n| n.to_str()).is_some_and(|n| !n.starts_with('.') && !n.ends_with(".new"));
    if !ok {
        log!("persist", "not writing {path}: only files in {MOUNT_POINT} can be written");
    }
    ok.then(|| p.to_path_buf())
}

/// The block device of the partition named "Elm OS data" on the disk Elm OS booted
/// from, e.g. /dev/sda2 (disks.rs waits for it to show up).
fn find_partition() -> Option<String> {
    let dev = crate::disks::find_partition(PARTITION_NAME);
    if dev.is_none() {
        log!("persist", "no \"{PARTITION_NAME}\" partition: nothing will be saved");
    }
    dev
}

fn mount(dev: &str) -> bool {
    let _ = std::fs::create_dir(MOUNT_POINT);
    let (src, dir, fs) = (
        CString::new(dev).unwrap(),
        CString::new(MOUNT_POINT).unwrap(),
        CString::new("ext4").unwrap(),
    );
    // Not noexec: the Elm programs the host installs are in /data/programs (programs.rs).
    // Elm's own files can't be run: it writes text, without the executable bit.
    let flags = libc::MS_NOATIME | libc::MS_NODEV | libc::MS_NOSUID;
    // SAFETY: plain C strings. ext4 replays its journal here if the power went last time.
    let ok = unsafe { libc::mount(src.as_ptr(), dir.as_ptr(), fs.as_ptr(), flags, std::ptr::null()) } == 0;
    if ok {
        log!("persist", "mounted {dev} at {MOUNT_POINT}");
    } else {
        log!("persist", "couldn't mount {dev}: {}", std::io::Error::last_os_error());
    }
    ok
}

/// The writing thread's state: files open for appending, and which of them have
/// writes that aren't fsynced yet.
#[derive(Default)]
struct Writer {
    open: HashMap<PathBuf, File>,
    log: Option<MsgLog>,
    /// The last snapshot's.
    pieces: Pieces,
    sync_due: Option<Instant>,
    failed: bool,
    /// The logged messages replays leave out (`skip`).
    skipped: BTreeSet<u64>,
}

impl Writer {
    fn run(mut self, rx: Receiver<Op>) {
        loop {
            let op = match self.sync_due {
                Some(due) => match rx.recv_timeout(due.saturating_duration_since(Instant::now())) {
                    Ok(op) => Some(op),
                    Err(RecvTimeoutError::Timeout) => None,
                    Err(RecvTimeoutError::Disconnected) => return,
                },
                None => match rx.recv() {
                    Ok(op) => Some(op),
                    Err(_) => return,
                },
            };
            match op {
                Some(Op::Append { .. } | Op::Write { .. } | Op::Log { .. } | Op::WriteSnapshot { .. }) if self.failed => {}
                Some(Op::Append { path, text }) => self.append(path, &text),
                Some(Op::Write { path, data }) => self.write(&path, &data),
                Some(Op::Log { seq, message }) => self.log(seq, &message),
                Some(Op::WriteSnapshot { pieces, seq, large }) => {
                    self.write_snapshot(pieces, large);
                    if !self.failed {
                        if let Some(log) = &mut self.log {
                            if let Err(err) = log.trim(seq) {
                                self.fail(format!("dropping logged messages up to {seq}: {err}"));
                            } else if crate::sys::debug() {
                                // scripts/test-persist.py reads this.
                                log!("persist", "wrote /data/log ({} bytes)", log.len());
                            }
                        }
                        // The log no longer has these, so no replay will.
                        if self.skipped.first().is_some_and(|&first| first <= seq) {
                            self.skipped.retain(|&s| s > seq);
                            self.write_skipped();
                        }
                    }
                }
                Some(Op::Flush(done)) => {
                    self.sync();
                    let _ = done.send(());
                }
                Some(Op::Run(f)) => f(&mut self),
                None => {}
            }
            if self.sync_due.is_some_and(|due| Instant::now() >= due) {
                self.sync();
            }
        }
    }

    fn append(&mut self, path: PathBuf, text: &str) {
        let file = match self.open.entry(path.clone()) {
            std::collections::hash_map::Entry::Occupied(e) => e.into_mut(),
            std::collections::hash_map::Entry::Vacant(e) => {
                match OpenOptions::new().append(true).create(true).open(&path) {
                    Ok(f) => e.insert(f),
                    Err(err) => {
                        self.fail(format!("opening {}: {err}", path.display()));
                        return;
                    }
                }
            }
        };
        if let Err(err) = file.write_all(text.as_bytes()) {
            self.fail(format!("appending to {}: {err}", path.display()));
            return;
        }
        if self.sync_due.is_none() {
            self.sync_due = Some(Instant::now() + SYNC_DELAY);
        }
    }

    fn log(&mut self, seq: u64, message: &[u8]) {
        let Some(log) = &mut self.log else { return };
        if let Err(err) = log.append(seq, message) {
            self.fail(format!("logging message {seq}: {err}"));
            return;
        }
        if self.sync_due.is_none() {
            self.sync_due = Some(Instant::now() + SYNC_DELAY);
        }
    }

    fn write(&mut self, path: &Path, data: &[u8]) {
        // A file we were appending to is about to be replaced; finish with it first.
        if let Some(f) = self.open.remove(path) {
            let _ = f.sync_data();
        }
        let tmp = PathBuf::from(format!("{}.new", path.display()));
        let result = (|| -> std::io::Result<()> {
            let mut f = File::create(&tmp)?;
            f.write_all(data)?;
            f.sync_all()?;
            std::fs::rename(&tmp, path)?;
            File::open(path.parent().unwrap_or(Path::new(MOUNT_POINT)))?.sync_all()
        })();
        match result {
            Ok(()) => {
                if crate::sys::debug() {
                    log!("persist", "wrote {} ({} bytes)", path.display(), data.len());
                }
            }
            Err(err) => self.fail(format!("writing {}: {err}", path.display())),
        }
    }

    fn write_snapshot(&mut self, pieces: Vec<SnapshotPiece>, large: Vec<String>) {
        let count = pieces.len();
        match self.pieces.write(Path::new(MOUNT_POINT), pieces, large) {
            Ok(done) => {
                if crate::sys::debug() {
                    // scripts/test-persist.py reads this.
                    log!(
                        "persist",
                        "wrote /data/snapshot ({} bytes, {} of them now, in {count} pieces; {} old ones deleted)",
                        done.bytes,
                        done.written,
                        done.deleted
                    );
                }
            }
            Err(err) => self.fail(format!("writing /data/snapshot: {err}")),
        }
    }

    /// Writes /data/skipped (removes it when it would be empty).
    fn write_skipped(&mut self) {
        if self.failed {
            return;
        }
        if self.skipped.is_empty() {
            Disk(self).remove(SKIPPED);
        } else {
            let text: String = self.skipped.iter().map(|seq| format!("{seq}\n")).collect();
            self.write(&Disk::path(SKIPPED), text.as_bytes());
        }
    }

    fn fail(&mut self, why: String) {
        log!("persist", "{why}; not writing to the data disk again until the next boot");
        self.failed = true;
        LOGGING.store(false, Ordering::SeqCst);
        let mut not_saving = NOT_SAVING.lock().unwrap_or_else(|e| e.into_inner());
        if not_saving.is_none() {
            *not_saving = Some(why);
        }
    }

    fn sync(&mut self) {
        let mut failed = None;
        for (path, f) in &self.open {
            if let Err(err) = f.sync_data() {
                failed = Some(format!("fsync {}: {err}", path.display()));
            } else if crate::sys::debug() {
                // scripts/test-persist.py reads this: everything up to here survives a power cut.
                let bytes = f.metadata().map(|m| m.len()).unwrap_or(0);
                log!("persist", "synced {} ({bytes} bytes)", path.display());
            }
        }
        if let Some(log) = &mut self.log {
            if log.unsynced() {
                if let Err(err) = log.sync() {
                    failed = Some(format!("fsync /data/log: {err}"));
                } else if crate::sys::debug() {
                    // scripts/test-persist.py reads this: everything up to here survives a power cut.
                    log!("persist", "synced /data/log ({} bytes)", log.len());
                }
            }
        }
        if let Some(why) = failed {
            self.fail(why);
        }
        self.sync_due = None;
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn storage_is_low_under_a_tenth_until_an_eighth() {
        let total = 1000;
        assert!(!storage_low(101, total, false));
        assert!(storage_low(99, total, false));
        assert!(storage_low(120, total, true));
        assert!(!storage_low(126, total, true));
        assert!(!storage_low(0, 0, false));
    }
}
