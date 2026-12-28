//! Worker processes, for `Effect::Async`: a slow pure Elm function run beside the
//! program, so its frames keep coming meanwhile.
//!
//! A worker is the same build as the program, started again (elm.rs's `spawn_worker`)
//! and given only jobs:
//!
//!   Effect::Async { id, job }       from the program
//!   -> ToElm::AsyncJob { id, job }  to a worker, which runs it (Persist.elm) and answers
//!   <- Effect::AsyncDone { id, answer, large }
//!   -> ToElm::AsyncAnswer { id, answer, large }   to the program, logged like any answer
//!   or ToElm::AsyncFailed { id, message }  if the worker crashed or couldn't start
//!   or ToElm::AsyncOutOfMemory { id }      if the OOM killer killed it
//!
//! `job` and `answer` are the program's own encoding (Elm's Workers.Job and
//! Workers.Answer, in Wire3): only the program and its workers read them. A worker
//! never gets the data disk message, so it never reads the snapshot or runs the app.
//!
//! Up to `max_workers` jobs run at once, one per worker, each worker on a thread of
//! ours that waits for its answer. The rest wait in order. A worker that has nothing
//! to do for `IDLE_EXIT` is stopped; one is also replaced when the next job is for
//! another build, as a job's bytes are its own build's. There is no time limit: a job
//! is slow on purpose.
//!
//! The program keeps the jobs it is waiting for in its Model (Main.asyncJobs), and
//! Persist.elm starts again the ones the host isn't running when a program starts:
//! after a restart or a power cut, none. An id counts as a request in flight (elm.rs's
//! `http_started`) until its answer reaches a program, so a program started meanwhile
//! (after a crash) waits for it instead. When a program of another build starts (an
//! update, or a build from the Code app), `program_started` drops the old build's jobs
//! and their answers, and the new program starts them again from its migrated Model:
//! so every answer a program gets is from its own build.
//!
//! host/dev compiles this in as it is, with its own elm.rs.

use std::collections::VecDeque;
use std::os::unix::net::UnixStream;
use std::process::Child;
use std::sync::{Arc, Condvar, Mutex, MutexGuard, OnceLock};
use std::time::Duration;

use protocol::{link, Effect, ToElm};

/// Starts a worker: the process, and our end of its socket.
pub type Spawn = Arc<dyn Fn() -> std::io::Result<(Child, UnixStream)> + Send + Sync>;

/// A worker with nothing to do for this long is stopped.
const IDLE_EXIT: Duration = Duration::from_secs(60);

struct Job {
    /// Which build the job is for: a worker runs only its own build's jobs.
    build: String,
    spawn: Spawn,
    id: String,
    job: Vec<u8>,
}

/// A job a worker is running.
struct Running {
    id: String,
    build: String,
    pid: u32,
    /// Its build was replaced (`program_started`): its answer is dropped.
    cancelled: bool,
}

#[derive(Default)]
struct Pool {
    queue: VecDeque<Job>,
    running: Vec<Running>,
    /// The build of the program started last.
    program_build: Option<String>,
    /// Threads with a worker (or about to start one).
    threads: usize,
    /// Of those, the ones waiting for a job.
    idle: usize,
}

struct Shared {
    pool: Mutex<Pool>,
    ready: Condvar,
}

fn shared() -> &'static Shared {
    static SHARED: OnceLock<Shared> = OnceLock::new();
    SHARED.get_or_init(|| Shared { pool: Mutex::new(Pool::default()), ready: Condvar::new() })
}

fn pool() -> MutexGuard<'static, Pool> {
    shared().pool.lock().unwrap_or_else(|e| e.into_inner())
}

/// How many jobs run at once: a core is left for the program and the host. Each worker
/// is a whole Elm program, with a heap of its own, so not too many either.
fn max_workers() -> usize {
    let cores = std::thread::available_parallelism().map_or(2, |n| n.get());
    cores.saturating_sub(1).clamp(1, 4)
}

/// Effect::Async: runs `job` on a worker of `build`, which `spawn` starts.
pub fn run(build: String, spawn: Spawn, id: String, job: Vec<u8>) {
    crate::elm::http_started(&id);
    let mut p = pool();
    p.queue.push_back(Job { build, spawn, id, job });
    if p.idle == 0 && p.threads < max_workers() {
        p.threads += 1;
        let started = std::thread::Builder::new().name("elm worker".into()).spawn(worker_thread);
        if let Err(e) = started {
            p.threads -= 1;
            log!("workers", "couldn't start a thread for a worker: {e}");
        }
    }
    drop(p);
    shared().ready.notify_all();
}

/// A worker process, and our end of its socket.
struct Worker {
    build: String,
    child: Child,
    stream: UnixStream,
}

impl Worker {
    /// Closing the socket ends the program (host/link); the kill is for one that is stuck.
    fn stop(mut self) {
        let _ = self.stream.shutdown(std::net::Shutdown::Both);
        drop(self.stream);
        let _ = self.child.kill();
        let _ = self.child.wait();
    }
}

/// Runs jobs, one at a time, on a worker it starts and keeps while there are jobs.
fn worker_thread() {
    let mut worker: Option<Worker> = None;
    loop {
        let Some(job) = next_job(worker.as_ref().map(|w| w.build.as_str())) else {
            if let Some(w) = worker.take() {
                w.stop();
            }
            return;
        };
        if worker.as_ref().is_some_and(|w| w.build != job.build) {
            if let Some(w) = worker.take() {
                w.stop();
            }
        }
        let w = match worker.take() {
            Some(w) => w,
            None => match (job.spawn)() {
                Ok((child, stream)) => Worker { build: job.build.clone(), child, stream },
                Err(e) => {
                    log!("workers", "couldn't start a worker: {e}");
                    answer(ToElm::AsyncFailed { id: job.id, message: format!("couldn't start a worker: {e}") });
                    continue;
                }
            },
        };
        pool().running.push(Running { id: job.id.clone(), build: job.build.clone(), pid: w.child.id(), cancelled: false });
        let (msg, worker_after) = run_on(w, &job.id, job.job);
        let cancelled = {
            let mut p = pool();
            let i = p.running.iter().position(|r| r.id == job.id && r.build == job.build);
            i.map(|i| p.running.remove(i)).is_some_and(|r| r.cancelled)
        };
        if !cancelled {
            answer(msg);
        }
        worker = worker_after;
    }
}

/// The next job, preferring one for `build` (the worker's): waits for one, but gives
/// up after IDLE_EXIT, and then this thread ends.
fn next_job(build: Option<&str>) -> Option<Job> {
    let mut p = pool();
    loop {
        let found = build
            .and_then(|b| p.queue.iter().position(|j| j.build == b))
            .or(if p.queue.is_empty() { None } else { Some(0) });
        if let Some(i) = found {
            return p.queue.remove(i);
        }
        p.idle += 1;
        let (back, timeout) = shared()
            .ready
            .wait_timeout(p, IDLE_EXIT)
            .unwrap_or_else(|e| e.into_inner());
        p = back;
        p.idle -= 1;
        if timeout.timed_out() && p.queue.is_empty() {
            p.threads -= 1;
            return None;
        }
    }
}

/// Gives `worker` the job and waits for its answer: the message for the program, and
/// the worker if it is still there.
fn run_on(mut worker: Worker, id: &str, job: Vec<u8>) -> (ToElm, Option<Worker>) {
    let message = ToElm::AsyncJob { id: id.to_owned(), job }.to_bytes();
    let payload = protocol::from_host_payload(None, &message);
    if let Err(e) = link::write_message(&mut worker.stream, link::FROM_HOST, &payload) {
        return (failed(id, worker, &format!("couldn't send it the job ({e})"), false), None);
    }
    loop {
        match link::read_message(&mut worker.stream) {
            Ok((link::TO_HOST, payload)) => match protocol::read_effects(&payload) {
                Ok(effects) => {
                    for effect in effects {
                        match effect {
                            Effect::AsyncDone { id: done, answer, large } if done == id => {
                                // A big answer goes in a LargeData file, like a big HTTP body.
                                let answer = crate::http::stored(answer);
                                return (ToElm::AsyncAnswer { id: done, answer, large }, Some(worker));
                            }
                            Effect::Log { text } => log!("elm worker", "{text}"),
                            other => log!("workers", "a worker sent {}; ignored", protocol::effect_name(&other)),
                        }
                    }
                }
                Err(e) => log!("workers", "couldn't read a worker's effects ({e})"),
            },
            Ok((kind, _)) => log!("workers", "a message of kind {kind} from a worker"),
            Err(_) => return (failed(id, worker, "it stopped", true), None),
        }
    }
}

/// The worker ended without answering: says how. Killed by SIGKILL, which only the
/// kernel's OOM killer sends it (`program_started`'s kills are of jobs whose answers
/// are dropped anyway), it ran out of memory: the program asks whether to run it again.
fn failed(id: &str, mut worker: Worker, what: &str, ended: bool) -> ToElm {
    use std::os::unix::process::ExitStatusExt;
    // A worker whose socket closed is ending by itself: wait for it, as our own kill
    // would look like the OOM killer's. One that is still there is killed.
    if !ended {
        let _ = worker.child.kill();
    }
    let how = match worker.child.wait() {
        Ok(status) => match (status.code(), status.signal()) {
            (Some(code), _) => format!("exit status {code}"),
            (_, Some(libc::SIGKILL)) if ended => {
                log!("workers", "job {id}: the worker was killed: out of memory");
                return ToElm::AsyncOutOfMemory { id: id.to_owned() };
            }
            (_, Some(libc::SIGSEGV)) => "crashed (SIGSEGV)".to_owned(),
            (_, Some(sig)) => format!("signal {sig}"),
            (None, None) => "unknown".to_owned(),
        },
        Err(e) => e.to_string(),
    };
    let message = format!("the worker didn't answer: {what}, {how}");
    log!("workers", "job {id}: {message}");
    ToElm::AsyncFailed { id: id.to_owned(), message }
}

/// A program of `build` has started (elm.rs, before it is sent anything): whether its
/// build isn't the last one's, and if so the ids of the other builds' jobs, which are
/// dropped (their workers stopped) and are no longer in flight. The caller drops their
/// answers waiting to go out, too.
pub fn program_started(build: &str) -> (bool, Vec<String>) {
    let mut p = pool();
    let switched = p.program_build.as_deref().is_some_and(|b| b != build);
    p.program_build = Some(build.to_owned());
    if !switched {
        return (false, Vec::new());
    }
    let mut ids = Vec::new();
    p.queue.retain(|j| {
        if j.build == build {
            true
        } else {
            ids.push(j.id.clone());
            false
        }
    });
    for r in p.running.iter_mut().filter(|r| r.build != build && !r.cancelled) {
        r.cancelled = true;
        ids.push(r.id.clone());
        // SAFETY: a signal to our own child, which its thread waits for (run_on sees the
        // socket close).
        unsafe { libc::kill(r.pid as i32, libc::SIGKILL) };
    }
    if !ids.is_empty() {
        log!("workers", "a program of another build started: dropped {} job(s) of the old one", ids.len());
    }
    (true, ids)
}

fn answer(msg: ToElm) {
    crate::elm::send(&msg);
}
