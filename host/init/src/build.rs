//! Building the Elm program on this computer, from the sources the Code app sends
//! (Effect::Build, elm/src/Code.elm), and switching to the new build without a restart.
//!
//! The tools are on the USB stick's "Elm OS tools" partition (scripts/make-tools-fs.sh),
//! mounted read-only at /tools the first time a build is asked for:
//!
//!   /tools/eco/bin/eco         eco with Elm OS's patches, its glibc and libraries in
//!                              /tools/sysroot (it finds them itself: patchelf)
//!   /tools/eco/lib/eco-runtime eco's runtime and linker (ld.lld) for musl programs
//!   /tools/home/.eco           the Elm packages Elm OS uses, so nothing is downloaded
//!   /tools/wire-tool           tools/wire: the Model's codecs, and its shape
//!   /tools/elm.json            elm/elm.json
//!   /tools/link-args           ld.lld's arguments, one a line, with @ELM_O@ and @OUT@
//!   /tools/libelmos_link.a     host/link, whose arguments name it
//!   /tools/node                Node.js and its musl libraries, for the quick build
//!
//! A build goes the way `make` does it, in /run/elmos-build (in memory, so it starts
//! afresh at each boot), in two halves:
//!
//!   1. Write the sources (only the files that changed, so eco recompiles less).
//!   2. tools/wire into wire/src. It also writes wire/src/model-structure: the Model's
//!      version and the structure of its types (without their names, so a type can
//!      move to another module). Unless that is the running build's
//!      (/etc/elmos/model-structure, or its manifest's), or the sources' frozen versions
//!      (Evergreen, made elsewhere with `make migration`) go from the running build's
//!      version and types to theirs (migrates_by_versions), the Model needs a migration to
//!      be carried over: tools/wire's --freeze-local copies the running build's sources
//!      (which Elm sends, its SourceCode.elm) as Evergreen.Local and the new ones as
//!      Evergreen.LocalNew, and the migration between them is the sources'
//!      Evergreen/Migrate/Local.elm. Without one, or with `Unimplemented` holes left in
//!      it, the build stops with BuildStatus::MigrationNeeded: the migration to fill in
//!      (tools/wire's draft, or the one sent). Elm OS never commits these: they carry
//!      the Model over once. Either migration is compiled as a program of its own, which
//!      runs before the new build starts (migration.rs). The build's manifest says `typesChanged` when its types aren't
//!      its version's (Evergreen), so a deployed build couldn't read its Model (update.rs).
//!      A running build from before there were structures has only model-shape, the
//!      types with their names, which is compared then.
//!   3. The quick build: eco's JavaScript build (a second or two), put on the data disk
//!      as local-js-<SHA-256> and switched to (elm::switch_to, which carries the Model
//!      over and goes back if it fails). It runs in /tools/node with
//!      host/protocol/link.js standing in for host/link. Its Ints are JavaScript's
//!      (exact to 2^53, Bitwise on 32 bits). It becomes the build to start at boot
//!      too (programs::current mounts the tools partition for Node then): the build
//!      before it may not read its Model, and the native build may never come (too
//!      little memory, say).
//!   4. The native build, at idle priority while the quick build runs: eco make to an
//!      object file (about two minutes, 1.5 GB of memory at the most), linked with the
//!      runtime and host/link, put on the disk as local-<SHA-256> and switched to.
//!
//! A new request while a build is going waits for its quick half, and stops its native
//! half (it would be out of date), so the newest sources are built next.
//!
//! Elm hears how it goes from ToElm::Build. No shell is involved: each tool is started
//! directly, with only the environment it needs; the native build at idle priority so
//! Elm OS stays responsive meanwhile (see run).

use std::os::unix::process::CommandExt;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Mutex;
use std::time::Instant;

use protocol::{BuildStatus, ToElm};

pub use common::migration::{structure_line, structure_version};

use crate::{elm, migration, persist, programs};

pub const TOOLS: &str = "/tools";
const TOOLS_PARTITION: &str = crate::disks::TOOLS;
const WORK: &str = "/run/elmos-build";
/// Where the sources and eco's cache (wire/eco-stuff) go when the data disk has room:
/// kept across reboots, the first build after one takes seconds, not the 15 s or so of
/// compiling everything (eco's cache is only good in the same place, with the same files).
const KEPT: &str = "/data/build";
/// The room the data disk must have left, besides what's in KEPT, to keep the sources
/// there (about 40 MB): a USB stick's data partition may not.
const KEPT_IF_FREE: u64 = 300 << 20;

/// The stub that SourceCode.elm is in the repository; tools/wire fills it in.
const SOURCE_CODE_STUB: &str = "module SourceCode exposing (sourceCode)\n\nimport SeqDict exposing (SeqDict)\n\n\nsourceCode : SeqDict String String\nsourceCode =\n    SeqDict.empty\n";

/// The step the build going now is on, said again when another is asked for meanwhile.
static STEP: Mutex<String> = Mutex::new(String::new());

/// When the build going now started, and its step: each step's time goes in the log, to
/// see where a build's time goes.
static STARTED: Mutex<Option<(Instant, Instant)>> = Mutex::new(None);

/// Logs how long the step that just ended took, and since the build started.
fn log_step_time() {
    let now = Instant::now();
    let mut started = STARTED.lock().unwrap_or_else(|e| e.into_inner());
    if let Some((build, step)) = *started {
        let name = STEP.lock().unwrap_or_else(|e| e.into_inner()).clone();
        log!("build", "{name}: {:.1} s ({:.1} s since the build started)", (now - step).as_secs_f64(), (now - build).as_secs_f64());
        *started = Some((build, now));
    } else {
        *started = Some((now, now));
    }
}

/// Whether a build is going, and the sources of one asked for meanwhile, which goes
/// next (only the newest: each request carries every module).
struct Queue {
    building: bool,
    pending: Option<Request>,
}

/// What Effect::Build asks for: the sources to build, and the running build's.
struct Request {
    modules: Vec<(String, String)>,
    running: Vec<(String, String)>,
}

/// The migration from the running build's Model, in the sources, made on the computer.
const LOCAL_MIGRATION: &str = "Evergreen/Migrate/Local.elm";

/// The commit the sources say they were made from: the full hash in their BuildInfo.elm
/// (which the Code app writes: the running build's commit, or the one the Git app's
/// "Go to this commit" fetched), if it names one.
fn built_from(modules: &[(String, String)]) -> Option<String> {
    let (_, text) = modules.iter().find(|(p, _)| p == "BuildInfo.elm")?;
    let after = text.split("\ncommit =").nth(1)?;
    let quoted = after.trim_start().strip_prefix('"')?;
    let hash = &quoted[..quoted.find('"')?];
    (hash.len() == 40 && hash.chars().all(|c| c.is_ascii_hexdigit())).then(|| hash.to_owned())
}

/// Whether a source is one of the copies tools/wire's --freeze-local writes, which the
/// host writes again for each build rather than taking Elm's.
fn is_local_copy(path: &str) -> bool {
    path.starts_with("Evergreen/Local/") || path.starts_with("Evergreen/LocalNew/")
}

static QUEUE: Mutex<Queue> = Mutex::new(Queue { building: false, pending: None });

/// The tool running for the native half of a build (eco, ld.lld), which a newer
/// request stops: that build is out of date, and only its quick build mattered.
static NATIVE_TOOL: Mutex<Option<u32>> = Mutex::new(None);

/// Whether the native half of the build going now is running, so a newer request stops it.
static NATIVE: AtomicBool = AtomicBool::new(false);

/// Whether memory.rs stopped the native half of the build going now: the computer ran
/// low on memory, so the quick build stays.
static STOPPED_FOR_MEMORY: AtomicBool = AtomicBool::new(false);

/// The computer is low on memory (memory.rs): stops the native compile, if one is
/// going, rather than let it push the computer into swap or the OOM killer. The quick
/// build stays; the next build compiles natively again.
pub fn stop_native_for_memory() {
    if NATIVE.load(Ordering::SeqCst) {
        if let Some(pid) = *NATIVE_TOOL.lock().unwrap_or_else(|e| e.into_inner()) {
            log!("build", "low on memory: stopping the native build");
            STOPPED_FOR_MEMORY.store(true, Ordering::SeqCst);
            // SAFETY: a plain system call; the pid is our own child's, still waited for.
            unsafe { libc::kill(pid as i32, libc::SIGKILL) };
        }
    }
}

fn queue() -> std::sync::MutexGuard<'static, Queue> {
    QUEUE.lock().unwrap_or_else(|e| e.into_inner())
}

/// Whether a build is being made or switched to.
pub fn going() -> bool {
    queue().building
}

/// Does `f` unless a build is going, and keeps one from starting until it is done, so `f`
/// must be quick: update.rs removes old builds with this, which could be the one a build
/// has just put on the disk. Says whether it did it.
pub fn unless_going(f: impl FnOnce()) -> bool {
    let q = queue();
    if q.building {
        return false;
    }
    f();
    true
}

/// Starts a build on a thread of its own. One asked for while another is going waits
/// for it, except that it stops that one's native half (see the top).
pub fn request(modules: Vec<(String, String)>, running: Vec<(String, String)>) {
    let request = Request { modules, running };
    {
        let mut q = queue();
        if q.building {
            q.pending = Some(request);
            drop(q);
            if NATIVE.load(Ordering::SeqCst) {
                if let Some(pid) = *NATIVE_TOOL.lock().unwrap_or_else(|e| e.into_inner()) {
                    log!("build", "a newer build was asked for: stopping this one's native build");
                    // SAFETY: a plain system call; the pid is our own child's, still waited for.
                    unsafe { libc::kill(pid as i32, libc::SIGKILL) };
                }
            }
            status(BuildStatus::Running { step: "Waiting for the build going now".into() });
            return;
        }
        q.building = true;
    }
    let spawned = std::thread::Builder::new().name("build".into()).spawn(move || {
        let mut request = request;
        loop {
            build_and_switch(request);
            let mut q = queue();
            match q.pending.take() {
                Some(next) => request = next,
                None => {
                    q.building = false;
                    return;
                }
            }
        }
    });
    if spawned.is_err() {
        queue().building = false;
    }
}

/// Whether a newer build has been asked for, which makes the one going now out of date.
fn superseded() -> bool {
    queue().pending.is_some()
}

/// One build: the quick JavaScript build first, switched to, then the native one.
fn build_and_switch(request: Request) {
    *STARTED.lock().unwrap_or_else(|e| e.into_inner()) = None;
    let quick = quick_build(request);
    log_step_time();
    let js = match quick {
        Ok(js) => js,
        // Said already (BuildStatus::MigrationNeeded).
        Err((step, _)) if step.is_empty() => return,
        Err((step, output)) => {
            log!("build", "failed at {step}: {}", summary(&output));
            status(BuildStatus::Failed { step, output });
            return;
        }
    };
    if let Some(name) = &js.name {
        if !superseded() {
            switch(name, "Switching to the quick build");
        }
    }
    if superseded() {
        return;
    }
    NATIVE.store(true, Ordering::SeqCst);
    let native = native_build(&js);
    NATIVE.store(false, Ordering::SeqCst);
    log_step_time();
    if superseded() {
        log!("build", "stopped: a newer build was asked for");
        return;
    }
    match native {
        Ok(name) => switch(&name, "Switching to the new build"),
        Err((step, output)) => {
            log!("build", "failed at {step}: {}", summary(&output));
            status(BuildStatus::Failed { step, output });
        }
    }
}

/// Switches to build `name`, saying so (`step`), and says if that didn't work.
fn switch(name: &str, step: &str) {
    status(BuildStatus::Built { build: name.to_owned() });
    *STEP.lock().unwrap_or_else(|e| e.into_inner()) = step.into();
    let switched = elm::switch_to(name.to_owned());
    log_step_time();
    if !switched {
        log!("build", "couldn't switch to build {name}");
        status(BuildStatus::Failed {
            step: step.into(),
            output: format!("Build {name} was made, but switching to it didn't work: it crashed or drew nothing, or the running program wasn't ready. The program from before is running again. The serial console's log says more."),
        });
    }
}

fn status(status: BuildStatus) {
    elm::send(&ToElm::Build { status });
}

fn running(step: &str) {
    log_step_time();
    log!("build", "{step}");
    *STEP.lock().unwrap_or_else(|e| e.into_inner()) = step.to_owned();
    status(BuildStatus::Running { step: step.into() });
}

type Failure = (String, String);

fn fail(step: &str, output: impl Into<String>) -> Failure {
    (step.to_owned(), output.into())
}

/// The quick build: its name, and what its native build needs.
struct Quick {
    /// None when there's no quick build to switch to: the tools partition has no Node
    /// (one written before it had), or this quick build is running already.
    name: Option<String>,
    shape: Shape,
    /// The JavaScript's SHA-256 (in hex), also in the native build's manifest: when the
    /// running build has it, nothing changed.
    js_hash: String,
    /// The wire folder it was made in, which the native build compiles too.
    wire: PathBuf,
    /// Whether the Model's types aren't those of its version (a migration made here).
    types_changed: bool,
    /// The program that migrates the running build's Model to this one's types, when they differ.
    migration: Option<Vec<u8>>,
    /// The commit the sources' BuildInfo.elm names (the Code app's, see `built_from`).
    commit: Option<String>,
}

/// Steps 1 and 2, then eco's JavaScript build of the same sources (about 2 s), put on
/// the data disk as build local-js-<SHA-256> for Node to run (programs.rs).
/// Whether a migration still has holes tools/wire left in it (Generate.elm's `hole`):
/// `Unimplemented {- why -}`. Its comments name the word too, so the word alone isn't one.
fn has_holes(migration: &str) -> bool {
    migration.contains("Unimplemented {-")
}

/// The migration a build made from `sources` needs, as `step` of its build (None when it reads
/// the running build's Model as it is): that from the running build's version, or the one made on this
/// computer if `local`.
fn compile_migration(shape: &Shape, sources: &Path, wire: &Path, local: bool) -> Result<Option<Vec<u8>>, Failure> {
    let running_structure = programs::model_structure(&elm::running_build()).unwrap_or_default();
    let ours = shape.structure.as_deref().unwrap_or_default();
    let from = if local {
        common::migration::From::Local
    } else if structure_line(&running_structure) == structure_line(ours) {
        return Ok(None);
    } else {
        // migrates_by_versions: same_types said the types are those of its version.
        match structure_version(&running_structure) {
            Some(version) => common::migration::From::Version(version),
            None => return Ok(None),
        }
    };
    let step = "Compiling the migration of your saved data";
    running(step);
    migration::compile(from, sources, &wire.join("src/version-structures")).map(Some).map_err(|e| fail(step, e))
}

fn quick_build(request: Request) -> Result<Quick, Failure> {
    // The copies a migration made here needs are written below, not taken from Elm (a
    // build made with one has them among its sources), and its migration only if needed.
    // Not the running build's own, though, which an older Code app sends among the modules
    // after a build made with one: that one is from the types before the running build's,
    // and the migration needed now is from the running build's.
    let own = request.running.iter().find(|(p, _)| p == LOCAL_MIGRATION).map(|(_, t)| t);
    let migration =
        request.modules.iter().find(|(p, _)| p == LOCAL_MIGRATION).map(|(_, t)| t).filter(|t| Some(*t) != own).cloned();
    let modules: Vec<(String, String)> =
        request.modules.into_iter().filter(|(p, _)| p != LOCAL_MIGRATION && !is_local_copy(p)).collect();
    let commit = built_from(&modules);
    running("Getting the tools ready");
    if !persist::wait_mounted() {
        return Err(fail("Getting the tools ready", "There's no data disk to put the new build on."));
    }
    mount_tools().map_err(|e| fail("Getting the tools ready", e))?;
    let work = Path::new(WORK);
    let kept = sources_dir();
    let src = kept.join("src");
    let wire = kept.join("wire");
    std::fs::create_dir_all(work).map_err(|e| fail("Getting the tools ready", format!("{WORK}: {e}")))?;

    running("Writing the sources");
    write_sources(&src, &modules).map_err(|e| fail("Writing the sources", e))?;
    std::fs::create_dir_all(&wire).map_err(|e| fail("Writing the sources", e.to_string()))?;
    // Only when it changed: eco compiles everything again when elm.json is newer.
    let elm_json = std::fs::read(Path::new(TOOLS).join("elm.json"))
        .map_err(|e| fail("Writing the sources", format!("{TOOLS}/elm.json: {e}")))?;
    if std::fs::read(wire.join("elm.json")).ok().as_deref() != Some(elm_json.as_slice()) {
        std::fs::write(wire.join("elm.json"), &elm_json).map_err(|e| fail("Writing the sources", format!("elm.json: {e}")))?;
    }

    let cache = wire_cache(&kept);
    // --debug no: a build made here is for everyday use, so it can't have Debug.
    let wire_tool = |extra: &[&str]| {
        let mut command = Command::new(Path::new(TOOLS).join("wire-tool"));
        command
            .args(["--src", &path_str(&src), "--out", &path_str(&wire.join("src"))])
            .args(["--cache", &path_str(&cache)])
            .args(["--debug", "no"])
            .args(["--runtime", &path_str(&src.join("Wire.elm"))])
            .args(["--entry", "ElmOs", "--config", "Main.persistConfig", "--model", "Main.Model", "--msg", "Main.Msg"])
            .args(extra);
        command
    };
    let read_shape = || -> Result<Shape, Failure> {
        Ok(Shape {
            named: std::fs::read_to_string(wire.join("src/model-shape"))
                .map_err(|e| fail("Writing the Model's codecs", format!("tools/wire wrote no model-shape: {e}")))?,
            structure: std::fs::read_to_string(wire.join("src/model-structure")).ok(),
            versions: std::fs::read_to_string(wire.join("src/version-structures")).ok(),
        })
    };
    running("Writing the Model's codecs");
    run("Writing the Model's codecs", &mut wire_tool(&["--draft", "yes"]))?;
    let mut shape = read_shape()?;
    let needs_local = !same_types(&shape)?;
    if needs_local {
        // The running build's types, frozen, and a migration from them (see the top).
        let step = "Writing the migration from the running build's types";
        running(step);
        let running_src = work.join("running");
        let _ = std::fs::remove_dir_all(&running_src);
        write_sources(&running_src, &request.running).map_err(|e| fail(step, e))?;
        if let Some(text) = &migration {
            std::fs::write(src.join(LOCAL_MIGRATION), text).map_err(|e| fail(step, e.to_string()))?;
        }
        run(step, &mut wire_tool(&["--freeze-local", &path_str(&running_src)]))?;
        let _ = std::fs::remove_dir_all(&running_src);
        // The Code app type checks the migration against these, so they must be this
        // build's: the running build's own copies (in its SourceCode) are of other types.
        status(BuildStatus::LocalTypes { modules: local_copies(&src) });
        let text = std::fs::read_to_string(src.join(LOCAL_MIGRATION)).map_err(|e| fail(step, e.to_string()))?;
        if migration.is_none() || has_holes(&text) {
            let running_shape = programs::model_shape(&elm::running_build()).unwrap_or_default();
            let changes = describe_differences(&running_shape, &shape.named);
            log!("build", "the Model's types changed: a migration is needed");
            status(BuildStatus::MigrationNeeded {
                path: LOCAL_MIGRATION.into(),
                // As sent when there was one: tools/wire may have renamed modules in it.
                text: migration.unwrap_or(text),
                changes: if changes.is_empty() { "how the types are put together".into() } else { changes.join("; ") },
            });
            return Err(fail("", ""));
        }
        running("Writing the Model's codecs");
        run("Writing the Model's codecs", &mut wire_tool(&["--draft", "yes"]))?;
        shape = read_shape()?;
        let local = std::fs::read_to_string(wire.join("src/local-structure")).unwrap_or_default();
        let running_structure = programs::model_structure(&elm::running_build()).unwrap_or_default();
        if structure_line(&local) != structure_line(&running_structure) || structure_line(&local).is_none() {
            return Err(fail(step, "tools/wire froze the running build's types, but not as the running build has them."));
        }
    }
    // Against the newest frozen version, not the running build: a build on top of one
    // with types of its own has the same types as it, so needs no migration, but no
    // version's build can read its Model either.
    let types_changed = own_types(&shape);
    let migration = compile_migration(&shape, &src, &wire, needs_local)?;

    if !Path::new(elm::NODE).exists() {
        log!("build", "no {}: an older tools partition, so no quick build", elm::NODE);
        return Ok(Quick { name: None, shape, js_hash: String::new(), wire, types_changed, migration, commit });
    }
    running("Compiling the quick build");
    let js = work.join("elm.js");
    let _ = std::fs::remove_file(&js);
    // --optimize halves the time a frame takes (and refuses Debug, as tools/wire has). At
    // normal priority: it takes seconds, and the change shows once it's done.
    let mut eco = eco_command(&wire);
    eco.args(["make", "src/ElmOs.elm", &format!("--output={}", path_str(&js)), "--optimize"]);
    run_tool("Compiling the quick build", &mut eco, false)?;

    running("Installing the quick build");
    let bytes = std::fs::read(&js).map_err(|e| fail("Installing the quick build", e.to_string()))?;
    let js_hash = sha256_hex(&bytes);
    let running_build = elm::running_build();
    if programs::manifest_value(&running_build, "jsHash").as_deref() == Some(js_hash.as_str()) {
        if programs::is_js(&running_build) {
            // This quick build is running already (its native build was stopped, say):
            // only the native build is left to do.
            return Ok(Quick { name: None, shape, js_hash, wire, types_changed, migration, commit });
        }
        return Err(fail("Installing the quick build", "This build is the one running already: nothing changed."));
    }
    let name = format!("local-js-{}", &js_hash[..12]);
    let manifest = manifest(&shape, &js_hash, types_changed, commit.as_deref());
    if !(programs::exists(&name) && running_build.as_deref() == Some(name.as_str())) {
        // The running build's assets: the sources' Assets modules are its (tools/wire stops
        // a build whose assets' types changed, which only a computer's `make` can remake).
        programs::copy_assets(&running_build, &name).map_err(|e| fail("Installing the quick build", format!("copying the assets: {e}")))?;
        give_pictures(&name).map_err(|e| fail("Installing the quick build", format!("copying the pictures: {e}")))?;
        programs::set_migration(&name, migration.as_deref())
            .map_err(|e| fail("Installing the quick build", format!("saving the migration: {e}")))?;
        programs::install_js(&name, &bytes, &manifest.to_string()).map_err(|e| fail("Installing the quick build", e.to_string()))?;
    }
    Ok(Quick { name: Some(name), shape, js_hash, wire, types_changed, migration, commit })
}

/// Gives build `name` the files of the pictures saved in Paint and the Vector editor that
/// its sources draw (elm/src/Assets/Drawings.elm, which the Code app writes: Drawing.elm). Until a
/// commit puts them in elm/assets they are only the Model's LargeData files, which go once
/// the Model no longer holds them (a picture deleted), and a build that drew one then
/// would stop. So it gets its own link to each.
fn give_pictures(name: &str) -> std::io::Result<()> {
    let drawings = match std::fs::read_to_string(sources_dir().join("src").join("Assets").join("Drawings.elm")) {
        Ok(text) => text,
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => return Ok(()),
        Err(e) => return Err(e),
    };
    programs::add_assets(name, &persist::large_data_dir(), &picture_files(&drawings))
}

/// The files the pictures in Assets.Drawings are read from: each picture's key is
/// `"<SHA-256 in hex>-u-0"` (Drawing.elm), and its file is named by the SHA-256.
fn picture_files(drawings: &str) -> Vec<String> {
    drawings
        .split('"')
        .filter_map(|part| part.strip_suffix("-u-0"))
        .filter(|sha| sha.len() == 64 && sha.bytes().all(|b| b.is_ascii_digit() || (b'a'..=b'f').contains(&b)))
        .map(str::to_owned)
        .collect()
}

/// Makes `to` hold what `from` holds (but eco-stuff), under `rel`: files whose bytes are
/// the same are left alone, so eco's cache still counts them as unchanged.
fn mirror(from: &Path, to: &Path, rel: &Path) -> std::io::Result<()> {
    let (src, dst) = (from.join(rel), to.join(rel));
    std::fs::create_dir_all(&dst)?;
    let mut wanted = Vec::new();
    for entry in std::fs::read_dir(&src)? {
        let entry = entry?;
        let name = entry.file_name();
        if rel.as_os_str().is_empty() && name == "eco-stuff" {
            continue;
        }
        wanted.push(name.clone());
        if entry.file_type()?.is_dir() {
            mirror(from, to, &rel.join(&name))?;
        } else {
            let bytes = std::fs::read(entry.path())?;
            if std::fs::read(dst.join(&name)).ok().as_deref() != Some(bytes.as_slice()) {
                std::fs::write(dst.join(&name), &bytes)?;
            }
        }
    }
    for entry in std::fs::read_dir(&dst)? {
        let entry = entry?;
        let name = entry.file_name();
        if wanted.contains(&name) || (rel.as_os_str().is_empty() && name == "eco-stuff") {
            continue;
        }
        if entry.file_type()?.is_dir() {
            std::fs::remove_dir_all(entry.path())?;
        } else {
            std::fs::remove_file(entry.path())?;
        }
    }
    Ok(())
}

/// Where tools/wire keeps what it parsed (its --cache), so it parses only the modules that
/// changed since the last build. Named after the wire-tool it's for, as another one (after
/// an update) may not make the same of a module; others are deleted.
fn wire_cache(kept: &Path) -> PathBuf {
    let stamp = std::fs::metadata(Path::new(TOOLS).join("wire-tool"))
        .map(|m| {
            let modified = m.modified().ok().and_then(|t| t.duration_since(std::time::UNIX_EPOCH).ok()).map_or(0, |d| d.as_secs());
            format!("{}-{modified}", m.len())
        })
        .unwrap_or_default();
    let name = format!("wire-cache-{stamp}");
    if let Ok(entries) = std::fs::read_dir(kept) {
        for entry in entries.flatten() {
            let other = entry.file_name().to_string_lossy().into_owned();
            if other.starts_with("wire-cache-") && other != name {
                let _ = std::fs::remove_file(entry.path());
            }
        }
    }
    kept.join(name)
}

/// Where the sources and the wire folder go (KEPT, or WORK when the data disk is short
/// of room, which also removes KEPT).
fn sources_dir() -> PathBuf {
    let kept = Path::new(KEPT);
    let used = dir_size(kept);
    match free_bytes(Path::new(KEPT).parent().unwrap_or(Path::new("/"))) {
        // As if KEPT weren't there: it can't be what leaves no room.
        Some(free) if free + used >= KEPT_IF_FREE => kept.to_path_buf(),
        _ => {
            if kept.exists() {
                log!("build", "the data disk is short of room: not keeping the sources there");
                let _ = std::fs::remove_dir_all(kept);
            }
            PathBuf::from(WORK)
        }
    }
}

fn free_bytes(path: &Path) -> Option<u64> {
    common::disk::disk_space(path).map(|space| space.free)
}

fn dir_size(path: &Path) -> u64 {
    let Ok(entries) = std::fs::read_dir(path) else { return 0 };
    entries
        .flatten()
        .map(|e| match e.file_type() {
            Ok(t) if t.is_dir() => dir_size(&e.path()),
            Ok(_) => e.metadata().map(|m| m.len()).unwrap_or(0),
            Err(_) => 0,
        })
        .sum()
}

/// eco, as build.rs runs it, in `dir`.
fn eco_command(dir: &Path) -> Command {
    let mut command = Command::new(Path::new(TOOLS).join("eco/bin/eco"));
    command.current_dir(dir).env("HOME", Path::new(TOOLS).join("home"));
    command
}

fn sha256_hex(bytes: &[u8]) -> String {
    let digest = ring::digest::digest(&ring::digest::SHA256, bytes);
    digest.as_ref().iter().map(|b| format!("{b:02x}")).collect()
}

/// The manifest of a build made here (programs.rs reads it).
fn manifest(shape: &Shape, js_hash: &str, types_changed: bool, commit: Option<&str>) -> serde_json::Value {
    let base = match commit {
        Some(commit) => commit.to_owned(),
        None => programs::commit(&elm::running_build()).unwrap_or_default(),
    };
    let base = base.strip_suffix("-local").unwrap_or(&base).to_owned();
    serde_json::json!({
        "commit": format!("{base}-local"),
        // The image's own build, so a newer image makes this one out of date (programs.rs).
        "builtIn": std::fs::read_to_string("/etc/elmos/commit").unwrap_or_default().trim(),
        "hostVersion": std::fs::read_to_string("/etc/elmos/host-version").unwrap_or_default().trim(),
        "modelVersion": shape.named.lines().next().and_then(|v| v.parse::<u64>().ok()).unwrap_or(0),
        "modelShape": shape.named,
        "modelStructure": shape.structure,
        "jsHash": js_hash,
        // Its Model's types aren't its version's: no build but one made here from this
        // build's types can read its Model (update.rs).
        "typesChanged": types_changed,
    })
}

/// Steps 3 to 5 for the sources the quick build `quick` was made from, at idle priority.
fn native_build(quick: &Quick) -> Result<String, Failure> {
    let work = Path::new(WORK);
    running("Compiling natively (about 2 minutes; the quick build runs meanwhile)");
    // In a copy of the quick build's folder: eco's cache there is for JavaScript, and a
    // native compile in the same place (or one stopped half way) makes the next quick
    // build compile everything again.
    let wire = quick.wire.with_file_name("wire-native");
    mirror(&quick.wire, &wire, Path::new("")).map_err(|e| fail("Compiling", format!("copying the sources: {e}")))?;
    let tmp = work.join("tmp");
    std::fs::create_dir_all(&tmp).map_err(|e| fail("Compiling", e.to_string()))?;
    let object = work.join("elm.o");
    let _ = std::fs::remove_file(&object);
    let mut workers = codegen_workers()?;
    STOPPED_FOR_MEMORY.store(false, Ordering::SeqCst);
    let heap = work.join("eco-heap.json");
    std::fs::write(&heap, ECO_HEAP).map_err(|e| fail("Compiling", e.to_string()))?;
    check_types(&wire, &heap)?;
    loop {
        let compiled = run(
            "Compiling",
            eco_command(&wire)
                // The program in sixteen pieces, as the Makefile splits it (ECO_SPLIT_CODEGEN
                // there; with another count the bytes differ, which only changes the build's
                // name), and as many compiled at once as memory allows, which doesn't change them.
                .env("ECO_SPLIT_CODEGEN", "16")
                .env("ECO_SPLIT_MAX_WORKERS", workers.to_string())
                // eco's dev optimization tier at O1, as the Makefile builds: faster to build,
                // and as fast to run.
                .env("ECO_PARALLEL_OPT", "dev")
                .env("ECO_OPT_LEVEL", "1")
                .env("ECO_HEAP_CONFIG", &heap)
                // eco writes the pieces to temporary files first, and Elm OS has no /tmp.
                .env("TMPDIR", &tmp)
                .args(["make", "src/ElmOs.elm", &format!("--output={}", path_str(&object))]),
        );
        match compiled {
            Ok(()) => break,
            // Killed, and not for a newer build: the kernel ran out of memory (the compile
            // is what it kills first, see set_idle), the estimate in codegen_workers being
            // short. One piece at a time takes the least.
            Err(_) if STOPPED_FOR_MEMORY.load(Ordering::SeqCst) => return Err(stopped_for_memory()),
            Err(failure) if was_killed(&failure.1) && !superseded() => {
                if workers > 1 {
                    log!("build", "the native compile ran out of memory with {workers} pieces at once: again with 1");
                    workers = 1;
                    let _ = std::fs::remove_file(&object);
                    continue;
                }
                return Err(fail(
                    "Compiling",
                    "Compiling natively ran out of memory, even one piece at a time, so the quick build stays.",
                ));
            }
            Err(failure) => return Err(failure),
        }
    }

    if superseded() {
        return Err(fail("Compiling", "A newer build was asked for."));
    }
    running("Linking");
    let program = work.join("elm");
    let args = std::fs::read_to_string(Path::new(TOOLS).join("link-args"))
        .map_err(|e| fail("Linking", format!("{TOOLS}/link-args: {e}")))?;
    let args: Vec<String> = args
        .lines()
        .filter(|l| !l.is_empty())
        .map(|l| l.replace("@ELM_O@", &path_str(&object)).replace("@OUT@", &path_str(&program)))
        .collect();
    run("Linking", Command::new(Path::new(TOOLS).join("eco/lib/eco-runtime/ld.lld")).args(&args))?;

    running("Installing the build");
    let bytes = std::fs::read(&program).map_err(|e| fail("Installing the build", e.to_string()))?;
    let name = format!("local-{}", &sha256_hex(&bytes)[..12]);
    if programs::exists(&name) && elm::running_build().as_deref() == Some(name.as_str()) {
        return Err(fail("Installing the build", "This build is the one running already: nothing changed."));
    }
    let manifest = manifest(&quick.shape, &quick.js_hash, quick.types_changed, quick.commit.as_deref());
    programs::copy_assets(&elm::running_build(), &name).map_err(|e| fail("Installing the build", format!("copying the assets: {e}")))?;
    give_pictures(&name).map_err(|e| fail("Installing the build", format!("copying the pictures: {e}")))?;
    // For when the quick build couldn't be switched to: then the Model is still the older types'.
    programs::set_migration(&name, quick.migration.as_deref())
        .map_err(|e| fail("Installing the build", format!("saving the migration: {e}")))?;
    programs::install(&name, &bytes, &manifest.to_string()).map_err(|e| fail("Installing the build", e.to_string()))?;
    Ok(name)
}

/// eco's garbage collector settings (ECO_HEAP_CONFIG) for the native build: by default it
/// lets garbage grow to three times what is in use before it collects it. This takes a
/// gigabyte off the peak, for about 30 seconds more.
const ECO_HEAP: &str =
    r#"{"major_gc_live_budget":0.05,"major_gc_garbage_fraction":0.3,"major_gc_target_utilization":0.8}"#;

/// Has eco check the program's types, which it keeps on disk, in a process of its own. The
/// compile then starts from those, without the gigabytes checking them leaves in use: 5.3 GB
/// at the peak rather than 7. eco has no option for this, so it is asked to compile a
/// module that imports the program and has no `main`: it checks everything, then says that and
/// stops. Any other failure comes up again in the compile, which reports it.
fn check_types(wire: &Path, heap: &Path) -> Result<(), Failure> {
    const MODULE: &str = "module CheckTypes exposing (codecs)\n\nimport ElmOs\n\n\ncodecs =\n    ElmOs.codecs\n";
    std::fs::write(wire.join("src/CheckTypes.elm"), MODULE).map_err(|e| fail("Compiling", e.to_string()))?;
    let _ = run(
        "Compiling",
        eco_command(wire).env("ECO_HEAP_CONFIG", heap).args(["make", "src/CheckTypes.elm", "--output=check-types.mlir"]),
    );
    if STOPPED_FOR_MEMORY.load(Ordering::SeqCst) {
        return Err(stopped_for_memory());
    }
    if superseded() {
        return Err(fail("Compiling", "A newer build was asked for."));
    }
    Ok(())
}

fn stopped_for_memory() -> Failure {
    fail("Compiling", "The computer ran low on memory, so the native compile was stopped and the quick build stays.")
}

/// How many pieces eco can compile at once in the memory that's free now, the quick
/// build's included. Measured on Elm OS itself (2026-12-22, eco 8a6c82a, sixteen pieces, four
/// at once, its types checked beforehand, see check_types): 5.3 GB at the peak, which is the
/// front end's, before the pieces; those then take 4.5 GB, 0.1 GB of it for each one at once.
/// The peak grows with the program (the same day's new apps added 4 GB before the code
/// they are saved with was made smaller), so measure it again now and then: too low here, and
/// the compile first slows everything down (there's no swap), the quick build too, and is
/// then killed. One killed anyway is tried again with one piece at a time.
fn codegen_workers() -> Result<usize, Failure> {
    const FRONT_END_MB: u64 = 5350;
    const PIECES_MB: u64 = 4000;
    const PER_PIECE_MB: u64 = 200;
    const SPARE_MB: u64 = 500;
    let available_mb = std::fs::read_to_string("/proc/meminfo")
        .ok()
        .and_then(|text| {
            let line = text.lines().find(|l| l.starts_with("MemAvailable:"))?;
            line.split_whitespace().nth(1)?.parse::<u64>().ok()
        })
        .map(|kb| kb / 1024)
        .ok_or_else(|| fail("Compiling", "Couldn't read how much memory is free (/proc/meminfo)."))?;
    let workers = available_mb.saturating_sub(PIECES_MB + SPARE_MB) / PER_PIECE_MB;
    if workers == 0 || available_mb < FRONT_END_MB + SPARE_MB {
        return Err(fail(
            "Compiling",
            format!(
                "Compiling natively takes about {:.2} GiB of memory, and only {:.2} GiB is free, so the quick build stays.",
                (FRONT_END_MB + SPARE_MB) as f64 / 1024.0,
                available_mb as f64 / 1024.0
            ),
        ));
    }
    let workers = workers.min(4) as usize;
    log!("build", "{available_mb} MB of memory free: compiling {workers} piece(s) at once");
    Ok(workers)
}

/// Whether a tool's output (from `run`) ends with it having been killed (SIGKILL).
fn was_killed(output: &str) -> bool {
    output.trim_end().ends_with("(signal: 9 (SIGKILL))")
}

/// A failure's first line, and its last when that's another (where a tool's exit status
/// goes, such as being killed for memory).
fn summary(output: &str) -> String {
    let mut lines = output.lines().map(str::trim).filter(|l| !l.is_empty());
    let first = lines.next().unwrap_or("");
    match lines.last() {
        Some(last) => format!("{first} ... {last}"),
        None => first.to_string(),
    }
}

fn path_str(p: &Path) -> String {
    p.to_string_lossy().into_owned()
}

/// What tools/wire says the Model's types are: model-shape (version, then the types
/// with their names) and model-structure (version, then the types without their names),
/// which tools/wire from before there were structures doesn't write.
struct Shape {
    named: String,
    structure: Option<String>,
    /// version-structures: each frozen version's number and structure, a line each,
    /// which tools/wire from before 2026-12-07 doesn't write.
    versions: Option<String>,
}

/// Whether a build's Model is of the running build's types, so it carries the Model over
/// as it is. They are compared by structure, which a type moved to another module keeps,
/// as it keeps the bytes the Model is saved as (Persist.elm compares snapshots the same
/// way). Only when either build has no structure are they compared by name.
fn same_types(shape: &Shape) -> Result<bool, Failure> {
    let step = "Checking the Model's types";
    running(step);
    let running_build = elm::running_build();
    let Some(running_shape) = programs::model_shape(&running_build) else {
        return Err(fail(
            step,
            "The running build doesn't say what its Model's types are (it was made before builds kept that), so there's no telling whether this one could carry its Model over.",
        ));
    };
    match (programs::model_structure(&running_build), &shape.structure) {
        (Some(running), Some(ours)) => Ok(running.trim() == ours.trim()
            || (structure_line(&running).is_some() && structure_line(&running) == structure_line(ours))
            || migrates_by_versions(&running, ours, shape.versions.as_deref().unwrap_or(""))),
        _ if running_shape.trim() == shape.named.trim() => Ok(true),
        _ => Err(fail(
            step,
            "The running build was made before builds kept the types' structure, so it can't tell whether the Model's types changed, and can't make a migration from them. Update to a newer build first.",
        )),
    }
}

/// Whether the frozen versions' own migrations (Evergreen.Migrate.V<n>, made with
/// `make migration` elsewhere and committed) carry the running build's Model over: the
/// running build's types are those of its version as these sources froze it, and this
/// build's types are those of its newer version. The migration program (migration.rs) is then
/// made of that chain, so no migration made on the computer is needed. Not when the running
/// build's types are its own (a build made on the computer with a local migration), nor
/// when these sources changed the types again after their newest version.
fn migrates_by_versions(running: &str, ours: &str, versions: &str) -> bool {
    match (structure_version(running), structure_version(ours), structure_line(running), structure_line(ours)) {
        (Some(from), Some(to), Some(running_structure), Some(our_structure)) => {
            from < to && frozen_structure(versions, from) == Some(running_structure) && frozen_structure(versions, to) == Some(our_structure)
        }
        _ => false,
    }
}

/// Whether a build's Model types (`shape`) aren't those of the newest version frozen in
/// its sources: a migration made on this computer, or a draft built on top of one. No
/// build of any version can read its Model then, only one with these very types.
fn own_types(shape: &Shape) -> bool {
    let (Some(structure), Some(versions)) = (shape.structure.as_deref().and_then(structure_line), shape.versions.as_deref()) else {
        return true;
    };
    let newest = versions.lines().filter_map(|l| l.split_once(' ')?.0.parse::<u64>().ok()).max();
    newest.and_then(|v| frozen_structure(versions, v)) != Some(structure)
}

/// The structure version `v` was frozen with, from a version-structures file.
pub fn frozen_structure(versions: &str, v: u64) -> Option<&str> {
    common::migration::frozen_structures(versions).find(|(k, _)| *k == v).map(|(_, structure)| structure)
}

/// Whether a build with model-structure `reader`, and version-structures `versions`,
/// reads the Model a build with model-structure `saved` saved, once migrated if need be: of
/// the very same types, or of the types a version up to its own was frozen with (the
/// chain of migrations). A draft's or a local build's Model, whose version number
/// claims types it hasn't got, isn't.
pub fn reads_model_of(reader: &str, versions: &str, saved: &str) -> bool {
    let Some(saved_structure) = structure_line(saved) else { return false };
    if structure_line(reader) == Some(saved_structure) {
        return true;
    }
    match (structure_version(reader), structure_version(saved)) {
        (Some(ours), Some(theirs)) => theirs <= ours && frozen_structure(versions, theirs) == Some(saved_structure),
        _ => false,
    }
}

/// The differences between two model-shape files, a line each, for people: types
/// that only moved to another module are left out (two types are the same if their
/// names and definitions are, with the modules taken out), and for a type in both
/// only the fields or variants that differ are shown.
fn describe_differences(before: &str, now: &str) -> Vec<String> {
    let (before_version, before_types) = parse_shape(before);
    let (now_version, now_types) = parse_shape(now);
    let mut lines = Vec::new();
    if before_version != now_version {
        lines.push(format!("  The Model's version: {now_version} now, {before_version} before."));
    }
    let unqualified = |types: &[(String, String)]| -> Vec<(String, String)> {
        types.iter().map(|(n, s)| (unqualify(n), unqualify(s))).collect()
    };
    let (before_plain, now_plain) = (unqualified(&before_types), unqualified(&now_types));
    let mut before_left: Vec<&(String, String)> =
        before_types.iter().zip(&before_plain).filter(|(_, p)| !now_plain.contains(p)).map(|(t, _)| t).collect();
    let mut now_left: Vec<&(String, String)> =
        now_types.iter().zip(&now_plain).filter(|(_, p)| !before_plain.contains(p)).map(|(t, _)| t).collect();
    // Pair each type left with the one before of the same name, or failing that, the
    // only one of the same name without its module.
    let now_plain_left: Vec<String> = now_left.iter().map(|t| unqualify(&t.0)).collect();
    let mut pairs = Vec::new();
    now_left.retain(|now_type| {
        let same_name = |b: &&(String, String)| b.0 == now_type.0;
        let same_plain = |b: &&(String, String)| unqualify(&b.0) == unqualify(&now_type.0);
        let found = before_left.iter().position(same_name).or_else(|| {
            let matching: Vec<usize> = before_left.iter().enumerate().filter(|(_, b)| same_plain(b)).map(|(i, _)| i).collect();
            let now_matching = now_plain_left.iter().filter(|n| **n == unqualify(&now_type.0)).count();
            (matching.len() == 1 && now_matching == 1).then(|| matching[0])
        });
        match found {
            Some(i) => {
                pairs.push((before_left.remove(i), *now_type));
                false
            }
            None => true,
        }
    });
    for (before_type, now_type) in pairs {
        if before_type.0 == now_type.0 {
            lines.push(format!("  {} changed:", now_type.0));
        } else {
            lines.push(format!("  {} (now {}) changed:", before_type.0, now_type.0));
        }
        let (before_parts, now_parts) = (parts(&before_type.1), parts(&now_type.1));
        let plain = |ps: &[String]| ps.iter().map(|p| unqualify(p)).collect::<Vec<_>>();
        let (before_plain, now_plain) = (plain(&before_parts), plain(&now_parts));
        for (p, q) in now_parts.iter().zip(&now_plain) {
            if !before_plain.contains(q) {
                lines.push(format!("    now:    {p}"));
            }
        }
        for (p, q) in before_parts.iter().zip(&before_plain) {
            if !now_plain.contains(q) {
                lines.push(format!("    before: {p}"));
            }
        }
    }
    for (name, shape) in now_left {
        lines.push(format!("  New type {name} = {shape}"));
    }
    for (name, shape) in before_left {
        lines.push(format!("  Gone: type {name} = {shape}"));
    }
    lines
}

/// A model-shape file's version, and each type (but the root) as name and shape.
fn parse_shape(text: &str) -> (String, Vec<(String, String)>) {
    let mut lines = text.trim().lines();
    let version = lines.next().unwrap_or("").trim().to_owned();
    let types = lines
        .collect::<Vec<_>>()
        .join("\n")
        .split(';')
        .filter(|t| !t.starts_with("root="))
        .filter_map(|t| t.split_once('=').map(|(n, s)| (n.to_owned(), s.to_owned())))
        .collect();
    (version, types)
}

/// A type's shape in parts: a record's fields, or a custom type's variants.
fn parts(shape: &str) -> Vec<String> {
    let (inner, separator) = match shape.strip_prefix('{').and_then(|s| s.strip_suffix('}')) {
        Some(fields) => (fields, ','),
        None => (shape, '|'),
    };
    let mut out = Vec::new();
    let mut depth = 0i32;
    let mut current = String::new();
    for c in inner.chars() {
        match c {
            '(' | '{' => depth += 1,
            ')' | '}' => depth -= 1,
            _ => {}
        }
        if c == separator && depth == 0 {
            out.push(std::mem::take(&mut current));
        } else {
            current.push(c);
        }
    }
    out.push(current);
    out
}

/// `text` with every name's module taken out: `History.Types.Model` is `Model`.
fn unqualify(text: &str) -> String {
    let mut out = String::new();
    let mut word = String::new();
    let flush = |word: &mut String, out: &mut String| {
        out.push_str(word.rsplit('.').next().unwrap_or(""));
        word.clear();
    };
    for c in text.chars() {
        if c.is_alphanumeric() || c == '_' || c == '.' {
            word.push(c);
        } else {
            flush(&mut word, &mut out);
            out.push(c);
        }
    }
    flush(&mut word, &mut out);
    out
}

/// Runs a tool, giving what it wrote if it fails.
///
/// The tools run at idle priority (SCHED_IDLE): eco keeps every core busy for over a
/// minute while it generates code, and at the same priority as the Elm program, the host
/// and elmos-gpu, each step of drawing a frame waited its turn behind it, so Elm OS was
/// laggy throughout. At idle priority whatever else wants a core gets it at once, and
/// the build still has every core the moment nothing else does, so it isn't slower when
/// Elm OS is idle (rather than leaving a core unused, which would be). It isn't starved
/// either: idle tasks still get a small share, so a busy app slows a build but can't stop it.
fn run(step: &str, command: &mut Command) -> Result<(), Failure> {
    run_tool(step, command, true)
}

/// Runs a tool as `run` does, at idle priority if `idle`.
fn run_tool(step: &str, command: &mut Command, idle: bool) -> Result<(), Failure> {
    if idle {
        set_idle(command);
    }
    let child = command
        .env_remove("LD_LIBRARY_PATH")
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .map_err(|e| fail(step, format!("couldn't start {:?}: {e}", command.get_program())))?;
    if NATIVE.load(Ordering::SeqCst) {
        *NATIVE_TOOL.lock().unwrap_or_else(|e| e.into_inner()) = Some(child.id());
    }
    let output = child.wait_with_output();
    *NATIVE_TOOL.lock().unwrap_or_else(|e| e.into_inner()) = None;
    let output = output.map_err(|e| fail(step, format!("{:?}: {e}", command.get_program())))?;
    if output.status.success() {
        return Ok(());
    }
    let mut text = String::from_utf8_lossy(&output.stderr).into_owned();
    text.push_str(&String::from_utf8_lossy(&output.stdout));
    // eco redraws its progress line with carriage returns.
    let text: String = text
        .lines()
        .map(|l| l.rsplit('\r').next().unwrap_or(l))
        .filter(|l| !l.starts_with("Compiling ("))
        .collect::<Vec<_>>()
        .join("\n");
    Err(fail(step, format!("{}\n\n({})", text.trim(), output.status)))
}

/// Makes `command` run at idle priority (see `run`), and the first thing the kernel
/// kills when memory runs out: the native compile can take gigabytes while the quick
/// build runs in Node beside it, and losing the compile is better than losing the
/// running program.
fn set_idle(command: &mut Command) {
    // SAFETY: only system calls between fork and exec. musl's sched_setscheduler does
    // nothing (it's per-process in POSIX), so it's the system call itself. eco's threads
    // inherit the policy from its first.
    unsafe {
        command.pre_exec(|| {
            let fd = libc::open(c"/proc/self/oom_score_adj".as_ptr(), libc::O_WRONLY);
            if fd >= 0 {
                libc::write(fd, b"1000".as_ptr().cast(), 4);
                libc::close(fd);
            }
            // Priority 0, the only one SCHED_IDLE has (musl's struct has more fields).
            let param: libc::sched_param = std::mem::zeroed();
            if libc::syscall(libc::SYS_sched_setscheduler, 0, libc::SCHED_IDLE, &param) != 0 {
                return Err(std::io::Error::last_os_error());
            }
            Ok(())
        });
    }
}

/// Writes each module under `src`, leaving files whose text is the same alone, and
/// removes .elm files that aren't among them.
fn write_sources(src: &Path, modules: &[(String, String)]) -> Result<(), String> {
    let mut wanted: Vec<PathBuf> = Vec::new();
    let mut files: Vec<(String, &str)> = modules.iter().map(|(p, t)| (p.clone(), t.as_str())).collect();
    files.push(("SourceCode.elm".into(), SOURCE_CODE_STUB));
    for (path, text) in files {
        let ok = path.ends_with(".elm")
            && !path.starts_with('/')
            && path.split('/').all(|part| !part.is_empty() && part != "." && part != "..");
        if !ok {
            return Err(format!("{path:?} isn't a module's path"));
        }
        let file = src.join(&path);
        if std::fs::read_to_string(&file).ok().as_deref() != Some(text) {
            if let Some(dir) = file.parent() {
                std::fs::create_dir_all(dir).map_err(|e| format!("{}: {e}", dir.display()))?;
            }
            std::fs::write(&file, text).map_err(|e| format!("{}: {e}", file.display()))?;
        }
        wanted.push(file);
    }
    remove_others(src, &wanted);
    Ok(())
}

/// The copies tools/wire's --freeze-local wrote into `src` (`is_local_copy`), by path
/// under it, in order.
fn local_copies(src: &Path) -> Vec<(String, String)> {
    fn walk(dir: &Path, rel: &str, into: &mut Vec<(String, String)>) {
        let Ok(entries) = std::fs::read_dir(dir) else { return };
        for entry in entries.flatten() {
            let name = entry.file_name().to_string_lossy().into_owned();
            let path = format!("{rel}/{name}");
            if entry.path().is_dir() {
                walk(&entry.path(), &path, into);
            } else if name.ends_with(".elm") {
                if let Ok(text) = std::fs::read_to_string(entry.path()) {
                    into.push((path, text));
                }
            }
        }
    }
    let mut copies = Vec::new();
    for folder in ["Evergreen/Local", "Evergreen/LocalNew"] {
        walk(&src.join(folder), folder, &mut copies);
    }
    copies.sort();
    copies
}

fn remove_others(dir: &Path, wanted: &[PathBuf]) {
    let Ok(entries) = std::fs::read_dir(dir) else { return };
    for entry in entries.flatten() {
        let path = entry.path();
        if path.is_dir() {
            remove_others(&path, wanted);
        } else if path.extension().is_some_and(|e| e == "elm") && !wanted.contains(&path) {
            let _ = std::fs::remove_file(&path);
        }
    }
}

/// Mounts the tools partition at /tools, read-only, once.
pub fn mount_tools() -> Result<(), String> {
    if Path::new(TOOLS).join("eco/bin/eco").is_file() {
        return Ok(());
    }
    let dev = crate::disks::find_partition_any_disk(TOOLS_PARTITION).ok_or_else(|| {
        format!("There's no \"{TOOLS_PARTITION}\" partition, which has the compiler on it. Flash the USB stick with a newer image (make usb), or give QEMU build/tools-qemu.img.")
    })?;
    let _ = std::fs::create_dir_all(TOOLS);
    let src = std::ffi::CString::new(dev.clone()).unwrap();
    let dir = std::ffi::CString::new(TOOLS).unwrap();
    let fs = std::ffi::CString::new("ext4").unwrap();
    let flags = libc::MS_RDONLY | libc::MS_NOATIME | libc::MS_NODEV | libc::MS_NOSUID;
    // SAFETY: plain C strings.
    if unsafe { libc::mount(src.as_ptr(), dir.as_ptr(), fs.as_ptr(), flags, std::ptr::null()) } != 0 {
        return Err(format!("couldn't mount {dev} at {TOOLS}: {}", std::io::Error::last_os_error()));
    }
    log!("build", "mounted {dev} at {TOOLS}");
    Ok(())
}


#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn picture_files_are_the_keys_in_drawings() {
        let sha = "0123456789abcdef".repeat(4);
        let drawings = format!(
            "sprite_a =\n    Drawing.painted \"{sha}-u-0\"\n\n\nsprite_c =\n    Drawing.vectorFile \"{}-u-0\"\n\n\nsprite_x =\n    Drawing.vectorFile \"x-u-0\"\n",
            sha.to_uppercase()
        );
        assert_eq!(picture_files(&drawings), vec![sha]);
    }

    #[test]
    fn killed_tools_are_told_apart() {
        assert!(was_killed("Dependencies ready!\nSuccess! Compiled 360 modules.\n\n(signal: 9 (SIGKILL))"));
        assert!(!was_killed("-- MISSING PATTERNS --\n\n(exit status: 1)"));
    }

    #[test]
    fn holes_are_found_but_not_the_word_in_comments() {
        let filled = "{-| ... it wrote `Unimplemented`, which doesn't compile: replace each one.\n-}\nmodel old = old\n";
        assert!(!has_holes(filled));
        assert!(has_holes("int = Unimplemented {- was Int, is Float -}\n"));
    }

    #[test]
    fn committed_migrations_carry_the_model_over() {
        let versions = "40 structure;0=a\n41 structure;0=b\n42 structure;0=c\n";
        assert!(migrates_by_versions("41\nstructure;0=b\n", "42\nstructure;0=c\n", versions));
        assert!(migrates_by_versions("40\nstructure;0=a\n", "42\nstructure;0=c\n", versions));
        // The running build's types are its own (a local migration), not version 41's.
        assert!(!migrates_by_versions("41\nstructure;0=x\n", "42\nstructure;0=c\n", versions));
        // Types changed again after version 42 (a draft version 43).
        assert!(!migrates_by_versions("41\nstructure;0=b\n", "43\nstructure;0=d\n", versions));
        assert!(!migrates_by_versions("42\nstructure;0=c\n", "42\nstructure;0=c\n", ""));
        assert!(!migrates_by_versions("41\nstructure;0=b\n", "42\nstructure;0=c\n", ""));
    }

    #[test]
    fn own_types_are_against_the_newest_version_not_the_running_build() {
        let shape = |structure: &str| Shape {
            named: String::new(),
            structure: Some(structure.into()),
            versions: Some("53 structure;0=a\n54 structure;0=b\n".into()),
        };
        assert!(!own_types(&shape("54\nstructure;0=b\n")));
        // A draft (version 55) on top of version 54, which a later commit may freeze with
        // other types: what happened 2026-12-21 (7ab6af4, a build made on top of a build
        // with the same types of its own, said typesChanged false).
        assert!(own_types(&shape("55\nstructure;0=x\n")));
        assert!(own_types(&Shape { versions: None, ..shape("54\nstructure;0=b\n") }));
    }

    #[test]
    fn a_model_is_read_by_its_types_not_its_version_number() {
        let versions = "53 structure;0=a\n54 structure;0=b\n";
        let reader = "54\nstructure;0=b\n";
        assert!(reads_model_of(reader, versions, "54\nstructure;0=b\n"));
        assert!(reads_model_of(reader, versions, "53\nstructure;0=a\n"));
        // Its own types, whatever version it says.
        assert!(reads_model_of("54\nstructure;0=x\n", versions, "53\nstructure;0=x\n"));
        // A draft 54 (or a local build of 53) whose types the real 54 doesn't have.
        assert!(!reads_model_of(reader, versions, "54\nstructure;0=x\n"));
        assert!(!reads_model_of(reader, versions, "53\nstructure;0=x\n"));
        // Newer than the reader.
        assert!(!reads_model_of(reader, "55 structure;0=c\n", "55\nstructure;0=c\n"));
        assert!(!reads_model_of(reader, versions, "no version\n"));
    }

    #[test]
    fn moved_types_are_left_out() {
        let before = "29\nroot=Main.Model;History.Head={name:String.String};History.Model={heads:List.List(History.Head),n:Basics.Int};Main.Model={history:History.Model}\n";
        let now = "29\nroot=Main.Model;History.Types.Head={name:String.String};History.Types.Model={heads:List.List(History.Types.Head),n:Basics.Int};Main.Model={history:History.Types.Model}\n";
        assert_eq!(describe_differences(before, now), Vec::<String>::new());
    }

    #[test]
    fn only_what_changed_is_shown() {
        let before = "29\nroot=Main.Model;History.Model={heads:List.List(String.String),n:Basics.Int};Main.Model={history:History.Model}\n";
        let now = "30\nroot=Main.Model;History.Types.Model={heads:List.List(String.String),n:Basics.Float};Main.Model={history:History.Types.Model};X.Y=A|B Basics.Int\n";
        assert_eq!(
            describe_differences(before, now),
            vec![
                "  The Model's version: 30 now, 29 before.",
                "  History.Model (now History.Types.Model) changed:",
                "    now:    n:Basics.Float",
                "    before: n:Basics.Int",
                "  New type X.Y = A|B Basics.Int",
            ]
        );
    }
}
