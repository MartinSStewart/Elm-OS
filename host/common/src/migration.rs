//! Turning the Model that one build saved into one that a newer build, whose types are others,
//! can read. The Elm program has no migrations: most of its compile would be theirs, and each is
//! needed once. Instead, before a build starts on a save of older types, the host compiles a small
//! program of only the migrations that save needs (tools/wire's `--migration-from`, then eco's
//! JavaScript build, about 10 seconds), runs it in Node on the save, and puts its answer in the
//! save's place. elm/src/Snapshot.elm has the Elm side.
//!
//! Only the Model goes through it. The files of its LargeData stay as they are: the program reads
//! an older one when it first needs it, as there may be far too many to rewrite (Wire.decodeLargeData).
//!
//! Elm OS does this with the tools partition (host/init/src/migration.rs), the dev runner with the
//! build machine's tools (host/dev).

use std::io;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

use crate::msglog::crc32;

/// What compiling a migration takes.
pub struct Tools {
    pub eco: PathBuf,
    /// eco's HOME, which has the packages, if it isn't ours.
    pub home: Option<PathBuf>,
    pub wire_tool: PathBuf,
    pub elm_json: PathBuf,
}

/// The types a migration is from.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum From {
    /// Those of a frozen version (Evergreen.V<n>), to the newest one's.
    Version(u64),
    /// The running build's, frozen on this computer (Evergreen.Local), to the sources'.
    Local,
}

/// The version in a model-structure file: its first line (a draft's is one past the
/// newest frozen version, which a later commit may freeze with other types).
pub fn structure_version(text: &str) -> Option<u64> {
    text.lines().next().and_then(|l| l.trim().parse::<u64>().ok())
}

/// The structure in a model-structure file (or local-structure): its line that starts
/// with "structure;", without the version line before it.
pub fn structure_line(text: &str) -> Option<&str> {
    text.lines().find(|l| l.starts_with("structure;"))
}

/// The versions in a version-structures file ("<k> structure;..." a line), each with the structure
/// it was frozen with.
pub fn frozen_structures(versions: &str) -> impl Iterator<Item = (u64, &str)> {
    versions.lines().filter_map(|l| {
        let (k, structure) = l.split_once(' ')?;
        Some((k.parse::<u64>().ok()?, structure.trim()))
    })
}

/// A structure's hash, as a snapshot ends with (Snapshot.elm).
fn structure_hash(structure: &str) -> String {
    format!("{:08x}", crc32(structure.as_bytes()))
}

/// Whether the snapshot `data` is of the types of model-structure `structure`. None when it doesn't say.
pub fn is_of(data: &[u8], structure: &str) -> Option<bool> {
    let hash = data.get(data.len().checked_sub(8)?..)?;
    if !hash.iter().all(|b| b.is_ascii_digit() || (b'a'..=b'f').contains(b)) {
        return None;
    }
    Some(hash == structure_hash(structure_line(structure)?).as_bytes())
}

/// The version the snapshot `data` must be migrated from for a build with model-structure `target`
/// whose frozen versions are `versions`: None when it is of the build's own types already, of the
/// newest version's (a draft build tries those as they are) or of types no version has.
pub fn version_to_migrate(data: &[u8], target: &str, versions: &str) -> Option<u64> {
    if is_of(data, target)? {
        return None;
    }
    let (newest, _) = frozen_structures(versions).max_by_key(|(k, _)| *k)?;
    let (version, _) = frozen_structures(versions).filter(|(_, s)| is_of(data, s) == Some(true)).max_by_key(|(k, _)| *k)?;
    (version < newest).then_some(version)
}

/// Compiles the migration `from` of the sources in `sources`, whose version-structures file is
/// `structures`, in the directory `work` (made, and removed after). Gives its JavaScript. `prepare`
/// has each tool's last word, on its priority say.
pub fn compile(
    tools: &Tools,
    sources: &Path,
    structures: &Path,
    from: From,
    work: &Path,
    prepare: &dyn Fn(&mut Command),
) -> Result<Vec<u8>, String> {
    let _ = std::fs::remove_dir_all(work);
    let made = compile_in(tools, sources, structures, from, work, prepare);
    let _ = std::fs::remove_dir_all(work);
    made
}

fn compile_in(
    tools: &Tools,
    sources: &Path,
    structures: &Path,
    from: From,
    work: &Path,
    prepare: &dyn Fn(&mut Command),
) -> Result<Vec<u8>, String> {
    std::fs::create_dir_all(work).map_err(|e| format!("{}: {e}", work.display()))?;
    std::fs::copy(&tools.elm_json, work.join("elm.json")).map_err(|e| format!("{}: {e}", tools.elm_json.display()))?;
    let mut wire = Command::new(&tools.wire_tool);
    wire.arg("--src").arg(sources);
    wire.arg("--out").arg(work.join("src"));
    wire.arg("--runtime").arg(sources.join("Wire.elm"));
    wire.args(["--entry", "ElmOs", "--config", "Main.persistConfig", "--model", "Main.Model", "--msg", "Main.Msg"]);
    wire.arg("--structures").arg(structures);
    wire.arg("--migration-from").arg(match from {
        From::Version(version) => version.to_string(),
        From::Local => "local".to_owned(),
    });
    prepare(&mut wire);
    output(&mut wire)?;
    let mut eco = Command::new(&tools.eco);
    eco.current_dir(work).args(["make", "src/Migration.elm", "--output=migration.js", "--optimize"]);
    if let Some(home) = &tools.home {
        eco.env("HOME", home);
    }
    prepare(&mut eco);
    output(&mut eco)?;
    std::fs::read(work.join("migration.js")).map_err(|e| format!("migration.js: {e}"))
}

/// Where the program a migration is for keeps its LargeData files, and its build's assets
/// (a migration can make a LargeData, or pass an asset on).
pub struct LargeData<'a> {
    pub dir: &'a Path,
    pub assets: &'a Path,
}

/// A snapshot as the build wants it.
#[derive(Debug, PartialEq)]
pub struct Migrated {
    pub data: Vec<u8>,
    /// The LargeData files it needs, as in Effect::WriteSnapshot.
    pub large: Vec<String>,
}

/// Runs the migration program `js` with Node (`node`) on the snapshot `data`. `work` is a directory
/// for it alone, made, and removed after.
pub fn run(node: &Path, js: &Path, data: &[u8], large: &LargeData, work: &Path) -> Result<Migrated, String> {
    let _ = std::fs::remove_dir_all(work);
    let answer = (|| {
        let (input, answer) = (work.join("snapshot"), work.join("answer"));
        std::fs::create_dir_all(work)
            .and_then(|()| std::fs::write(&input, data))
            .map_err(|e| format!("{}: {e}", work.display()))?;
        output(
            Command::new(node)
                .arg("-e")
                .arg(include_str!("migrate.js"))
                .args([js, &input, &answer])
                .env("ECO_LARGE_DATA_DIR", large.dir)
                .env("ECO_LARGE_DATA_ASSETS", large.assets),
        )?;
        std::fs::read(&answer).map_err(|_| "it ended without an answer".to_owned())
    })();
    let _ = std::fs::remove_dir_all(work);
    read_answer(&answer?)
}

/// What Snapshot.answer gave.
fn read_answer(answer: &[u8]) -> Result<Migrated, String> {
    let cut = || "its answer is cut short".to_owned();
    match answer.split_first().ok_or_else(cut)? {
        (1, rest) => {
            let (length, rest) = rest.split_at_checked(4).ok_or_else(cut)?;
            let length = u32::from_be_bytes(length.try_into().unwrap_or_default()) as usize;
            let (names, data) = rest.split_at_checked(length).ok_or_else(cut)?;
            // Each after a byte with its length, 64.
            let large = names
                .chunks(65)
                .map(|name| match name {
                    [64, letters @ ..] if letters.len() == 64 => String::from_utf8(letters.to_vec()).ok(),
                    _ => None,
                })
                .collect::<Option<Vec<_>>>()
                .ok_or("its answer has something else than file names in their place")?;
            Ok(Migrated { data: data.to_vec(), large })
        }
        (_, why) => Err(String::from_utf8_lossy(why).into_owned()),
    }
}

/// Runs a tool, giving what it wrote if it fails.
fn output(command: &mut Command) -> Result<(), String> {
    let name = command.get_program().to_string_lossy().into_owned();
    let output = command
        .env_remove("LD_LIBRARY_PATH")
        .stdin(Stdio::null())
        .output()
        .map_err(|e| format!("couldn't start {name}: {e}"))?;
    if output.status.success() {
        return Ok(());
    }
    let text = [output.stderr, output.stdout].concat();
    Err(format!("{}\n({name}: {})", String::from_utf8_lossy(&text).trim(), output.status))
}

/// The files in an archive that tools/pack.py made (once unzipped): each its name's length (4 bytes,
/// big-endian), its name, its length (8 bytes) and its bytes.
pub fn unpack(data: &[u8]) -> Result<Vec<(String, &[u8])>, String> {
    let mut files = Vec::new();
    let mut rest = data;
    let mut take = |n: u64| -> Result<&[u8], String> {
        let (head, tail) = usize::try_from(n).ok().and_then(|n| rest.split_at_checked(n)).ok_or("cut short")?;
        rest = tail;
        Ok(head)
    };
    let mut left = data.len() as u64;
    while left > 0 {
        let length = u32::from_be_bytes(take(4)?.try_into().unwrap_or_default()) as u64;
        let name = String::from_utf8(take(length)?.to_vec()).map_err(|_| "a name isn't text")?;
        let size = u64::from_be_bytes(take(8)?.try_into().unwrap_or_default());
        files.push((name, take(size)?));
        left -= 12 + length + size;
    }
    Ok(files)
}

/// Writes the files of such an archive under `dir`.
pub fn unpack_to(data: &[u8], dir: &Path) -> io::Result<()> {
    for (name, bytes) in unpack(data).map_err(io::Error::other)? {
        if name.split('/').any(|part| part.is_empty() || part.starts_with('.')) {
            return Err(io::Error::other(format!("{name:?} isn't a file's name")));
        }
        let path = dir.join(&name);
        std::fs::create_dir_all(path.parent().unwrap_or(dir))?;
        std::fs::write(path, bytes)?;
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    const VERSIONS: &str = "12 structure;a\n13 structure;b\n14 structure;c\n";

    fn saved(structure: &str) -> Vec<u8> {
        [b"the Model\x10", structure_hash(structure).as_bytes()].concat()
    }

    #[test]
    fn a_save_says_what_it_is_migrated_from() {
        let migrate = |saved: &[u8], target: &str| version_to_migrate(saved, target, VERSIONS);
        assert_eq!(migrate(&saved("structure;a"), "14\nstructure;c\n"), Some(12));
        assert_eq!(migrate(&saved("structure;b"), "14\nstructure;c\n"), Some(13));
        assert_eq!(migrate(&saved("structure;c"), "14\nstructure;c\n"), None);
        // A draft, for which the newest version's is as good as it gets.
        assert_eq!(migrate(&saved("structure;b"), "15\nstructure;draft\n"), Some(13));
        assert_eq!(migrate(&saved("structure;c"), "15\nstructure;draft\n"), None);
        assert_eq!(migrate(&saved("structure;draft"), "15\nstructure;draft\n"), None);
        // Types no version has, and a save that doesn't say.
        assert_eq!(migrate(&saved("structure;other"), "14\nstructure;c\n"), None);
        assert_eq!(migrate(b"the Model\0", "14\nstructure;c\n"), None);
        assert_eq!(migrate(b"", "14\nstructure;c\n"), None);
    }

    #[test]
    fn the_answer_has_the_files_and_the_snapshot() {
        let name = "0123456789abcdef".repeat(4);
        let answer = [&[1, 0, 0, 0, 65, 64], name.as_bytes(), b"new"].concat();
        assert_eq!(read_answer(&answer), Ok(Migrated { data: b"new".to_vec(), large: vec![name] }));
        assert_eq!(read_answer(b"\0why"), Err("why".to_owned()));
        assert!(read_answer(&answer[..20]).is_err());
        assert!(read_answer(b"").is_err());
    }

    #[test]
    fn archives_unpack() {
        let archive = [&[0, 0, 0, 3][..], b"a/b", &[0, 0, 0, 0, 0, 0, 0, 2], b"hi", &[0, 0, 0, 1], b"c", &[0; 8]].concat();
        assert_eq!(unpack(&archive), Ok(vec![("a/b".to_owned(), &b"hi"[..]), ("c".to_owned(), &b""[..])]));
        assert!(unpack(&archive[..archive.len() - 1]).is_err());
        let up = [&[0, 0, 0, 4][..], b"../b", &[0; 8]].concat();
        assert!(unpack_to(&up, Path::new("/nonexistent")).is_err());
    }
}
