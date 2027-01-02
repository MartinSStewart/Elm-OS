//! Migrating the saved Model before a build of newer types starts (common::migration): the
//! program itself can only read its own.
//!
//! `before_start` does it, for every program elm.rs starts on the data disk's save: nothing
//! for a save of the build's own types, which is nearly always. Otherwise it runs the
//! migration that came with the build, compiled before the switch to it, while the old program
//! still ran:
//!
//!   - a downloaded build's by update.rs, from the release's evergreen.gz;
//!   - one made on this computer's by build.rs, from its own sources;
//!
//! and both put it beside the program (programs::MIGRATION). For the image's own build, after
//! the USB stick was flashed or the installed Elm OS updated, it is compiled there and then,
//! from the tools partition's evergreen.gz. That takes about 10 seconds. An update of an
//! installed disk (install.rs) has run it already, before it wrote anything.
//!
//! The new save replaces the old one in one step (/data/snapshot), and a switch keeps a copy of
//! the old one until the new build has drawn a frame (programs::keep_snapshot). The log of
//! messages since the save carries on: its messages are the host's.

use std::path::{Path, PathBuf};
use std::process::Command;
use std::sync::atomic::{AtomicU64, Ordering};

use common::migration::{self, From, LargeData, Tools};
use common::msglog;

use crate::programs::{self, Build};
use crate::{build, elm, persist};

/// The sources of the frozen versions, zipped (tools/pack.py), on the tools partition.
const SOURCES: &str = "/tools/evergreen.gz";

/// The most such an archive may unzip to (it was 12 MB on 2027-01-02).
const MAX_SOURCES: u64 = 512 << 20;

/// A directory for one compile or run, in memory.
fn work_dir() -> PathBuf {
    static COUNT: AtomicU64 = AtomicU64::new(0);
    PathBuf::from(format!("/run/elmos-migration-{}", COUNT.fetch_add(1, Ordering::SeqCst)))
}

/// Compiles the migration `from` of the sources in `sources`.
pub fn compile(from: From, sources: &Path, structures: &Path) -> Result<Vec<u8>, String> {
    build::mount_tools()?;
    let tools = Path::new(build::TOOLS);
    let tools = Tools {
        eco: tools.join("eco/bin/eco"),
        home: Some(tools.join("home")),
        wire_tool: tools.join("wire-tool"),
        elm_json: tools.join("elm.json"),
    };
    let started = std::time::Instant::now();
    let js = migration::compile(&tools, sources, structures, from, &work_dir(), &|_: &mut Command| {})?;
    log!("migration", "compiled the migration from {from:?} in {:.1} s ({} bytes)", started.elapsed().as_secs_f64(), js.len());
    Ok(js)
}

/// Compiles the migration from version `version` with the sources in an evergreen.gz.
pub fn compile_archive(version: u64, gz: &[u8]) -> Result<Vec<u8>, String> {
    use std::io::Read;
    let dir = work_dir();
    let result = (|| {
        let mut data = Vec::new();
        flate2::read::GzDecoder::new(gz)
            .take(MAX_SOURCES)
            .read_to_end(&mut data)
            .and_then(|_| migration::unpack_to(&data, &dir))
            .map_err(|e| format!("unpacking the old versions' sources: {e}"))?;
        drop(data);
        compile(From::Version(version), &dir, &dir.join("version-structures"))
    })();
    let _ = std::fs::remove_dir_all(&dir);
    result
}

/// Runs a migration program on the save `data`, and gives the snapshot file to put in its place.
fn run(js: &Path, data: &[u8], large: &LargeData) -> Result<Vec<u8>, String> {
    build::mount_tools()?;
    let started = std::time::Instant::now();
    let migrated = migration::run(Path::new(elm::NODE), js, data, large, &work_dir())?;
    log!(
        "migration",
        "migrated the saved Model in {:.1} s: {} bytes, {} before",
        started.elapsed().as_secs_f64(),
        migrated.data.len(),
        data.len()
    );
    Ok(msglog::frame_snapshot_with_large(&migrated.data, &migrated.large))
}

/// The save in `data_dir` (a data partition, this Elm OS's or one being updated) as the image's own
/// build wants it, if it must be migrated for that.
pub fn for_the_image(data: &[u8], data_dir: &Path) -> Result<Option<Vec<u8>>, String> {
    let (Some(target), Ok(versions)) =
        (programs::model_structure(&None), std::fs::read_to_string("/etc/elmos/version-structures"))
    else {
        return Ok(None);
    };
    let Some(version) = migration::version_to_migrate(data, &target, &versions) else { return Ok(None) };
    log!("migration", "the saved Model is version {version}'s: compiling its migration");
    build::mount_tools()?;
    let gz = std::fs::read(SOURCES).map_err(|e| format!("{SOURCES}: {e}"))?;
    let js = compile_archive(version, &gz)?;
    let dir = work_dir();
    let program = dir.join("migration.js");
    let migrated = std::fs::create_dir_all(&dir)
        .and_then(|()| std::fs::write(&program, js))
        .map_err(|e| format!("{}: {e}", program.display()))
        .and_then(|()| {
            let large = LargeData { dir: &data_dir.join(protocol::LARGE_DATA_DIR), assets: &programs::assets_dir(&None) };
            run(&program, data, &large)
        });
    let _ = std::fs::remove_dir_all(&dir);
    migrated.map(Some)
}

/// Makes the save on the data disk one `build` can read, if a migration does that. Err when it
/// should have and didn't: then the build mustn't start on it, as it would start afresh.
pub fn before_start(build: &Build) -> Result<(), String> {
    let Some(target) = programs::model_structure(build) else { return Ok(()) };
    let saved = |name: &'static str| persist::on_disk(move |_| msglog::peek_snapshot(&persist::Disk::path(name))).flatten().flatten();
    // A missing or damaged one is the program's to say (Persist.elm).
    let Some(data) = saved("snapshot") else { return Ok(()) };
    if migration::is_of(&data, &target) != Some(false) {
        return Ok(());
    }
    if saved("snapshot-before-switch").is_some_and(|kept| migration::is_of(&kept, &target) == Some(true)) {
        // The power went between migrating the save for another build and that one's first
        // frame, so this build is still the one to run.
        log!("migration", "putting back the save from before a switch that didn't finish");
        return if programs::roll_back() { Ok(()) } else { Err("the save from before the last switch couldn't be put back".into()) };
    }
    let program = build.as_ref().map(|name| programs::migration(name)).filter(|program| program.is_file());
    let migrated = match (program, build) {
        (Some(program), _) => {
            Some(run(&program, &data, &LargeData { dir: &persist::large_data_dir(), assets: &programs::assets_dir(build) })?)
        }
        (None, None) => {
            let _screen = Screen::show();
            for_the_image(&data, Path::new(persist::MOUNT_POINT))?
        }
        (None, Some(_)) => None,
    };
    match migrated {
        Some(file) => {
            const NEW: &str = "snapshot-migrated";
            msglog::write_atomically(&persist::Disk::path(NEW), &file).map_err(|e| format!("writing the migrated save: {e}"))?;
            if persist::on_disk(|d| d.replace(NEW, "snapshot")) == Some(true) {
                Ok(())
            } else {
                Err("the migrated save couldn't be put in place".into())
            }
        }
        // Types no version has, or the newest version's for a draft build: Persist.elm decides.
        None => Ok(()),
    }
}

/// Says on the displays what is going on, as no program draws meanwhile.
struct Screen;

impl Screen {
    fn show() -> Screen {
        crate::error_screen::show(crate::error_screen::Screen {
            title: "Getting your saved data ready".to_owned(),
            body: vec!["This Elm OS is newer than the one that saved it. This takes about half a minute, once.".to_owned()],
            hint: String::new(),
            on_enter: crate::error_screen::OnEnter::Nothing,
        });
        Screen
    }
}

impl Drop for Screen {
    fn drop(&mut self) {
        crate::error_screen::hide();
    }
}
