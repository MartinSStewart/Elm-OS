//! Builds of the Elm program on the data disk, so that a newer build can replace the
//! one in the initramfs without flashing a new USB stick (elm.rs switches to them):
//!
//!   /data/programs/<name>/elm   a build (name: letters, digits, '.', '-', '_')
//!   /data/programs/<name>/elm.js  or the JavaScript build of one, which Node runs
//!                               (build.rs makes these as a quick stand-in while it makes
//!                               the native build; Node is on the tools partition, which
//!                               `current` mounts at boot for one)
//!   /data/programs/current      the name of the build to run; without it, the
//!                               initramfs's /usr/lib/elmos/elm
//!   /data/programs/next         the name of a build to switch to once the current one
//!                               has drawn its first frame (for now the tests put it
//!                               there; later the host's updater will)
//!
//!   /data/programs/<name>/migration.js  the program that turns the save of the build before
//!                               it into one it can read, if their types differ (migration.rs)
//!
//! Only the host writes here: Elm's files are directly in /data (persist.rs).

use std::io::{Read, Write};
use std::path::{Path, PathBuf};

use crate::persist;

/// The Elm program in the initramfs.
pub const BUILT_IN: &str = "/usr/lib/elmos/elm";

/// Which build a program is: one on the data disk by name, or the built-in one.
pub type Build = Option<String>;

pub fn describe(build: &Build) -> String {
    match build {
        Some(name) => format!("build {name}"),
        None => "the built-in build".to_owned(),
    }
}

pub fn valid_name(name: &str) -> bool {
    !name.is_empty()
        && !name.starts_with('.')
        && name.len() <= 64
        && name.chars().all(|c| c.is_ascii_alphanumeric() || matches!(c, '.' | '-' | '_'))
}

pub fn path(build: &Build) -> PathBuf {
    match build {
        Some(name) if is_js(build) => persist::Disk::path(&format!("programs/{name}/elm.js")),
        Some(name) => persist::Disk::path(&format!("programs/{name}/elm")),
        // ELMOS_ELM (kernel command line) runs another program as the built-in build:
        // for scripts/test-errors.py, or to try a program by hand.
        None => PathBuf::from(std::env::var("ELMOS_ELM").unwrap_or_else(|_| BUILT_IN.to_owned())),
    }
}

/// Whether `build` is a JavaScript build (elm.js), which Node runs.
pub fn is_js(build: &Build) -> bool {
    match build {
        Some(name) => valid_name(name) && persist::Disk::path(&format!("programs/{name}/elm.js")).is_file(),
        None => false,
    }
}

pub fn exists(name: &str) -> bool {
    valid_name(name) && path(&Some(name.to_owned())).is_file()
}

/// The build `current` names, if it is there.
pub fn current() -> Build {
    let name = persist::on_disk(|d| d.read("programs/current"))??;
    let name = name.trim().to_owned();
    if is_js(&Some(name.clone())) {
        // A quick build whose native build didn't come (too little memory, say): the
        // build before it may not read its Model, so Node runs it again.
        match crate::build::mount_tools() {
            Ok(()) if std::path::Path::new(crate::elm::NODE).is_file() => Some(name),
            Ok(()) => {
                log!("host", "programs/current names {name:?}, a JavaScript build, but the tools partition has no Node; running the built-in build");
                None
            }
            Err(e) => {
                log!("host", "programs/current names {name:?}, a JavaScript build, but {e}; running the built-in build");
                None
            }
        }
    } else if exists(&name) {
        Some(name)
    } else {
        log!("host", "programs/current names {name:?}, which isn't there; running the built-in build");
        None
    }
}

/// Makes `build` the one to run from now on, at boot too.
pub fn set_current(build: &Build) -> bool {
    let build = build.clone();
    persist::on_disk(move |d| match &build {
        Some(name) => d.write("programs/current", &format!("{name}\n")),
        None => {
            d.remove("programs/current");
            true
        }
    })
    .unwrap_or(false)
}

/// The build `next` names, removing `next`, so that a build that fails isn't tried
/// again at every boot.
pub fn take_next() -> Option<String> {
    let name = persist::on_disk(|d| {
        let name = d.read("programs/next");
        if name.is_some() {
            d.remove("programs/next");
        }
        name
    })??;
    let name = name.trim().to_owned();
    if exists(&name) {
        Some(name)
    } else {
        log!("host", "programs/next names {name:?}, which isn't there");
        None
    }
}

/// Before starting a new build: keeps a copy of the snapshot the old one wrote,
/// for `roll_back`.
pub fn keep_snapshot() -> bool {
    persist::on_disk(|d| match d.read_bytes("snapshot") {
        Some(data) => d.write_bytes("snapshot-before-switch", &data),
        None => {
            d.remove("snapshot-before-switch");
            true
        }
    })
    .unwrap_or(false)
}

/// The new build failed: puts back the snapshot from before it started (which it may
/// have migrated and rewritten), and empties the message log, which may hold messages
/// only the new build got.
pub fn roll_back() -> bool {
    persist::on_disk(|d| {
        let ok = match d.read_bytes("snapshot-before-switch") {
            Some(data) => d.write_bytes("snapshot", &data),
            None => {
                d.remove("snapshot");
                true
            }
        } && d.empty_log();
        d.remove("snapshot-before-switch");
        ok
    })
    .unwrap_or(false)
}

/// The new build works: the copy isn't needed.
pub fn drop_kept_snapshot() {
    persist::on_disk(|d| d.remove("snapshot-before-switch"));
}

/// The version of the Model's types a build saves (elm/src/Evergreen): for the built-in
/// one from the initramfs, for one on the disk from the manifest it came with.
pub fn model_version(build: &Build) -> Option<u64> {
    match build {
        None => std::fs::read_to_string("/etc/elmos/model-version").ok()?.trim().parse().ok(),
        Some(name) => {
            let text = std::fs::read_to_string(persist::Disk::path(&format!("programs/{name}/manifest.json"))).ok()?;
            serde_json::from_str::<serde_json::Value>(&text).ok()?.get("modelVersion")?.as_u64()
        }
    }
}

/// The version and shape of the Model's types a build saves (tools/wire's model-shape):
/// for the built-in one from the initramfs, for one on the disk from its manifest. A
/// build made on this computer (build.rs) must have the running build's.
pub fn model_shape(build: &Build) -> Option<String> {
    match build {
        None => std::fs::read_to_string("/etc/elmos/model-shape").ok(),
        Some(name) => {
            let text = std::fs::read_to_string(persist::Disk::path(&format!("programs/{name}/manifest.json"))).ok()?;
            Some(serde_json::from_str::<serde_json::Value>(&text).ok()?.get("modelShape")?.as_str()?.to_owned())
        }
    }
}

/// The version and structure of the Model's types a build saves (tools/wire's
/// model-structure: its types without their names, so a type moved to another module
/// keeps it), as model_shape finds it. None for a build made before there was one.
pub fn model_structure(build: &Build) -> Option<String> {
    match build {
        None => std::fs::read_to_string("/etc/elmos/model-structure").ok(),
        Some(_) => manifest_value(build, "modelStructure"),
    }
}

/// A text field of a disk build's manifest (none for the built-in build).
pub fn manifest_value(build: &Build, field: &str) -> Option<String> {
    let name = build.as_ref()?;
    let text = std::fs::read_to_string(persist::Disk::path(&format!("programs/{name}/manifest.json"))).ok()?;
    Some(serde_json::from_str::<serde_json::Value>(&text).ok()?.get(field)?.as_str()?.to_owned())
}

/// The commit a build was made from, as far as known: a disk build's name is the
/// first 12 digits of its commit; the built-in one says in /etc/elmos/commit (with
/// "-dirty" if it had uncommitted changes).
pub fn commit(build: &Build) -> Option<String> {
    match build {
        Some(name) => Some(name.clone()),
        None => Some(std::fs::read_to_string("/etc/elmos/commit").ok()?.trim().to_owned()),
    }
}

/// Puts a downloaded build on the disk as programs/<name>/elm, with its manifest.
/// Written to a temporary file and renamed, so a power cut never leaves half a build.
pub fn install(name: &str, program: &[u8], manifest: &str) -> std::io::Result<()> {
    install_as(name, "elm", program, manifest)
}

/// Puts a JavaScript build on the disk as programs/<name>/elm.js, as `install` does.
pub fn install_js(name: &str, program: &[u8], manifest: &str) -> std::io::Result<()> {
    install_as(name, "elm.js", program, manifest)
}

/// Puts a downloaded build on the disk, as `install` does, from `program` as it is read: it needn't
/// fit in memory. Fails, leaving no program there, if it is over `limit` bytes or its SHA-256
/// isn't `sha256`.
pub fn install_download(name: &str, mut program: impl Read, limit: u64, sha256: &str, manifest: &str) -> std::io::Result<()> {
    install_with(name, "elm", manifest, |f| copy_checked(&mut program, f, limit, sha256))
}

/// Copies `from` to `to`, and fails if it is over `limit` bytes or its SHA-256 isn't `sha256`.
fn copy_checked(from: &mut impl Read, to: &mut impl Write, limit: u64, sha256: &str) -> std::io::Result<()> {
    let mut hash = ring::digest::Context::new(&ring::digest::SHA256);
    let mut buffer = vec![0; 1 << 20];
    let mut size = 0;
    loop {
        let n = match from.read(&mut buffer) {
            Ok(0) => break,
            Ok(n) => n,
            Err(e) if e.kind() == std::io::ErrorKind::Interrupted => continue,
            Err(e) => return Err(e),
        };
        size += n as u64;
        if size > limit {
            return Err(std::io::Error::other(format!("the program is over {} MiB", limit >> 20)));
        }
        hash.update(&buffer[..n]);
        to.write_all(&buffer[..n])?;
    }
    let found: String = hash.finish().as_ref().iter().map(|b| format!("{b:02x}")).collect();
    if found != sha256 {
        return Err(std::io::Error::other("the program doesn't match its manifest's SHA-256"));
    }
    Ok(())
}

/// Where a build's migration is (migration.rs).
pub fn migration(name: &str) -> PathBuf {
    persist::Disk::path(&format!("programs/{name}/migration.js"))
}

/// Gives build `name` the migration to run before it starts, or none, before `install` puts its
/// program there: one of an earlier build of that name would be from other types.
pub fn set_migration(name: &str, js: Option<&[u8]>) -> std::io::Result<()> {
    if !valid_name(name) {
        return Err(std::io::Error::other(format!("{name:?} isn't a build name")));
    }
    let path = migration(name);
    match js {
        Some(js) => {
            std::fs::create_dir_all(path.parent().unwrap_or(Path::new(persist::MOUNT_POINT)))?;
            common::msglog::write_atomically(&path, js)
        }
        None => match std::fs::remove_file(&path) {
            Err(e) if e.kind() != std::io::ErrorKind::NotFound => Err(e),
            _ => Ok(()),
        },
    }
}

fn install_as(name: &str, file: &str, program: &[u8], manifest: &str) -> std::io::Result<()> {
    install_with(name, file, manifest, |f| f.write_all(program))
}

fn install_with(
    name: &str,
    file: &str,
    manifest: &str,
    write: impl FnOnce(&mut std::fs::File) -> std::io::Result<()>,
) -> std::io::Result<()> {
    use std::os::unix::fs::PermissionsExt;
    if !valid_name(name) {
        return Err(std::io::Error::other(format!("{name:?} isn't a build name")));
    }
    let dir = persist::Disk::path(&format!("programs/{name}"));
    std::fs::create_dir_all(&dir)?;
    std::fs::write(dir.join("manifest.json"), manifest)?;
    let part = dir.join(format!("{file}.part"));
    let mut f = std::fs::File::create(&part)?;
    if let Err(e) = write(&mut f) {
        // A full disk, say: don't keep it full.
        let _ = std::fs::remove_file(&part);
        return Err(e);
    }
    f.set_permissions(std::fs::Permissions::from_mode(0o755))?;
    f.sync_all()?;
    std::fs::rename(&part, dir.join(file))?;
    std::fs::File::open(&dir)?.sync_all()
}

/// The build's assets (elm/assets, made when it was built, see elm/src/WireGen/Generate.elm):
/// the `assets` directory beside its program, where eco's LargeData kernel reads them
/// (ECO_LARGE_DATA_ASSETS, elm.rs). A value of one that the Model keeps is copied to
/// /data/large by the snapshot that first reaches it, so a later build needn't have it.
pub fn assets_dir(build: &Build) -> PathBuf {
    path(build).parent().map(|dir| dir.join("assets")).unwrap_or_else(|| PathBuf::from("assets"))
}

/// Gives build `name` its assets, before `install` puts its program there: `files`, each
/// a name and its bytes, in programs/<name>/assets (written whole, then renamed).
pub fn install_assets(name: &str, files: &[(String, Vec<u8>)]) -> std::io::Result<()> {
    install_assets_with(name, |part| {
        for (file, bytes) in files {
            if file.is_empty() || file.starts_with('.') || file.contains('/') {
                return Err(std::io::Error::other(format!("{file:?} isn't an asset's name")));
            }
            let mut f = std::fs::File::create(part.join(file))?;
            std::io::Write::write_all(&mut f, bytes)?;
            f.sync_all()?;
        }
        Ok(())
    })
}

/// Gives build `name` the assets of build `from` (a build made on this computer has the
/// running build's, build.rs), unless it is `from`: linked where they are on the same
/// disk, copied otherwise (the built-in build's are in the initramfs).
pub fn copy_assets(from: &Build, name: &str) -> std::io::Result<()> {
    if from.as_deref() == Some(name) {
        return Ok(());
    }
    let source = assets_dir(from);
    install_assets_with(name, |part| {
        let entries = match std::fs::read_dir(&source) {
            Ok(entries) => entries,
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => return Ok(()),
            Err(e) => return Err(e),
        };
        for entry in entries {
            let entry = entry?;
            if !entry.file_type()?.is_file() {
                continue;
            }
            let to = part.join(entry.file_name());
            if std::fs::hard_link(entry.path(), &to).is_err() {
                std::fs::copy(entry.path(), &to)?;
                std::fs::File::open(&to)?.sync_all()?;
            }
        }
        Ok(())
    })
}

/// Adds to build `name`'s assets the files of directory `from` named in `names` that they
/// haven't got (pictures saved here that the build's sources draw, build.rs): linked, or
/// copied where that fails. A name `from` hasn't got is left out.
pub fn add_assets(name: &str, from: &Path, names: &[String]) -> std::io::Result<()> {
    if !valid_name(name) {
        return Err(std::io::Error::other(format!("{name:?} isn't a build name")));
    }
    let dir = persist::Disk::path(&format!("programs/{name}")).join("assets");
    std::fs::create_dir_all(&dir)?;
    let mut added = false;
    for file in names {
        if file.is_empty() || file.starts_with('.') || file.contains('/') {
            return Err(std::io::Error::other(format!("{file:?} isn't an asset's name")));
        }
        let (source, to) = (from.join(file), dir.join(file));
        if to.exists() || !source.is_file() {
            continue;
        }
        if std::fs::hard_link(&source, &to).is_err() {
            let part = dir.join(format!("{file}.part"));
            std::fs::copy(&source, &part)?;
            std::fs::File::open(&part)?.sync_all()?;
            std::fs::rename(&part, &to)?;
        }
        added = true;
    }
    if added {
        std::fs::File::open(&dir)?.sync_all()?;
    }
    Ok(())
}

fn install_assets_with(name: &str, fill: impl FnOnce(&std::path::Path) -> std::io::Result<()>) -> std::io::Result<()> {
    if !valid_name(name) {
        return Err(std::io::Error::other(format!("{name:?} isn't a build name")));
    }
    let dir = persist::Disk::path(&format!("programs/{name}"));
    let part = dir.join("assets.part");
    let _ = std::fs::remove_dir_all(&part);
    std::fs::create_dir_all(&part)?;
    fill(&part)?;
    std::fs::File::open(&part)?.sync_all()?;
    let _ = std::fs::remove_dir_all(dir.join("assets"));
    std::fs::rename(&part, dir.join("assets"))?;
    std::fs::File::open(&dir)?.sync_all()
}

/// Removes every build on the disk but `keep` (a build is hundreds of
/// MiB). The built-in one is in the initramfs, so it's always there.
pub fn remove_all_but(keep: &Build) {
    remove_all_but_these(std::slice::from_ref(keep));
}

/// Removes every build on the disk but those in `keep`.
pub fn remove_all_but_these(keep: &[Build]) {
    let Ok(entries) = std::fs::read_dir(persist::Disk::path("programs")) else { return };
    for entry in entries.flatten() {
        let name = entry.file_name().to_string_lossy().into_owned();
        if !entry.path().is_dir() || keep.iter().any(|k| k.as_deref() == Some(name.as_str())) {
            continue;
        }
        match std::fs::remove_dir_all(entry.path()) {
            Ok(()) => log!("host", "removed build {name} from the disk"),
            Err(e) => log!("host", "couldn't remove build {name}: {e}"),
        }
    }
    let _ = std::fs::File::open(persist::Disk::path("programs")).and_then(|d| d.sync_all());
}

/// The built-in build's commit, as a build made on this computer records it.
fn built_in_commit() -> String {
    std::fs::read_to_string("/etc/elmos/commit").unwrap_or_default().trim().to_owned()
}

/// Whether `current` names a build made on this computer (build.rs) while the built-in
/// build was another commit than now: a new image came since, so the build is out of
/// date and would hide it. Builds made before the manifest said which built-in build
/// they were made beside are judged by the commit they were made on top of.
fn stale_local_build() -> Option<String> {
    let name = persist::on_disk(|d| d.read("programs/current"))??.trim().to_owned();
    if !name.starts_with("local-") {
        return None;
    }
    let text = std::fs::read_to_string(persist::Disk::path(&format!("programs/{name}/manifest.json"))).ok()?;
    let manifest: serde_json::Value = serde_json::from_str(&text).ok()?;
    let now = built_in_commit();
    if now.is_empty() {
        return None;
    }
    let made_beside = match manifest.get("builtIn").and_then(|v| v.as_str()) {
        Some(commit) => commit.to_owned(),
        None => {
            let commit = manifest.get("commit")?.as_str()?;
            commit.strip_suffix("-local").unwrap_or(commit).to_owned()
        }
    };
    if made_beside == now {
        return None;
    }
    // Its Model's types are its own (a migration made here, or a draft, build.rs): the
    // image's build couldn't read its Model, so it stays while this host can run it.
    let host = std::fs::read_to_string("/etc/elmos/host-version").unwrap_or_default();
    if !image_reads_model_of(&manifest)
        && manifest.get("hostVersion").and_then(|v| v.as_str()) == Some(host.trim())
    {
        log!("host", "build {name} was made beside an older image, but its Model's types are its own: still running it");
        return None;
    }
    Some(name)
}

/// Whether the image's built-in build reads the Model the build with `manifest` saved: by
/// the frozen versions' structures (build::reads_model_of), or by its typesChanged when
/// either side doesn't say (that flag was false for a build made on top of one with types
/// of its own until 2026-12-21).
fn image_reads_model_of(manifest: &serde_json::Value) -> bool {
    let image = std::fs::read_to_string("/etc/elmos/model-structure").ok();
    let versions = std::fs::read_to_string("/etc/elmos/version-structures").ok();
    match (image, versions, manifest.get("modelStructure").and_then(|v| v.as_str())) {
        (Some(image), Some(versions), Some(saved)) => crate::build::reads_model_of(&image, &versions, saved),
        _ => manifest.get("typesChanged").and_then(|v| v.as_bool()) != Some(true),
    }
}

/// At boot: forgets a build made on this computer that a newer image has outdated, so
/// the image's build runs (the edits in the Code app's Model are untouched).
pub fn drop_stale_local_build() {
    if let Some(name) = stale_local_build() {
        log!("host", "build {name} was made beside an older image; running the image's build instead");
        if set_current(&None) {
            remove_all_but(&None);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_download_is_checked_as_it_is_written() {
        let program = vec![7; 3 << 20];
        let digest = ring::digest::digest(&ring::digest::SHA256, &program);
        let sha: String = digest.as_ref().iter().map(|b| format!("{b:02x}")).collect();
        let copy = |limit: u64, sha: &str| {
            let mut to = Vec::new();
            copy_checked(&mut &program[..], &mut to, limit, sha).map(|()| to).map_err(|e| e.to_string())
        };
        assert!(copy(3 << 20, &sha) == Ok(program.clone()));
        assert!(copy(2 << 20, &sha).unwrap_err().contains("over 2 MiB"));
        assert!(copy(3 << 20, "00").unwrap_err().contains("SHA-256"));
    }
}
