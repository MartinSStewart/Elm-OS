//! The snapshot of the Elm program's Model on the data disk, in pieces, so that writing one
//! costs about what changed since the one before (elm/src/Pieces.elm makes the pieces;
//! elm/src/Persist.elm explains snapshots). /init (persist.rs) and the dev runner both use this.
//!
//! The snapshot file, the root, lists the snapshot's pieces in order. A small piece is in the
//! root itself. A big one is a file in the `pieces` directory next to it, named by its SHA-256,
//! so a file never changes, and a piece that comes back is the same file.
//!
//! `Pieces::write` writes the files of the new pieces and waits for them to be on the disk,
//! and only then replaces the root, atomically (msglog::write_atomically). So after a power cut
//! the root is the old one or the new one, and every file it names is there and whole. The files
//! that nothing names any more are deleted after that (`clean`), which a power cut can put off
//! until the next time.
//!
//! The root: the 8 bytes `ELMOSSN1`, the length of the rest (a little-endian u64), the rest's
//! CRC-32 (u32), and the rest, a `Root` in postcard.

use crate::msglog::{crc32, write_atomically};
use protocol::SnapshotPiece;
use serde::{Deserialize, Serialize};
use std::collections::{HashMap, HashSet};
use std::fs::File;
use std::io::{self, Write};
use std::os::fd::AsRawFd;
use std::path::{Path, PathBuf};

const MAGIC: &[u8; 8] = b"ELMOSSN1";
const HEADER: usize = 20;

/// The directory of the pieces' files, next to the snapshot file.
pub const DIR: &str = "pieces";

/// A piece of at least this many bytes gets a file.
const FILE_MIN: usize = 32 * 1024;

/// The files in the data directory that can be a root: the snapshot, the one kept before a
/// switch to another build, and an unreadable one.
const ROOTS: [&str; 3] = ["snapshot", "snapshot-before-switch", "snapshot-unreadable"];

#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
pub struct Root {
    pub pieces: Vec<Stored>,
    /// The LargeData files the snapshot needs (Effect::WriteSnapshot's `large`).
    pub large: Vec<String>,
}

/// Where a piece is.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
pub enum Stored {
    Inline(#[serde(with = "serde_bytes")] Vec<u8>),
    File { sha: [u8; 32], length: u64 },
}

/// What a `Pieces::write` did.
#[derive(Debug, PartialEq)]
pub struct Written {
    /// The whole snapshot's bytes, and those written for it: new files and the root.
    pub bytes: u64,
    pub written: u64,
    pub deleted: usize,
}

/// The pieces of the last snapshot written, by the program's numbers for them.
#[derive(Default)]
pub struct Pieces {
    last: HashMap<u64, Stored>,
}

impl Pieces {
    /// Replaces the snapshot in the directory `data`. When this fails, the snapshot there is
    /// still the one before.
    pub fn write(&mut self, data: &Path, pieces: Vec<SnapshotPiece>, large: Vec<String>) -> io::Result<Written> {
        let dir = data.join(DIR);
        std::fs::create_dir_all(&dir)?;
        let mut now = HashMap::with_capacity(pieces.len());
        let mut root = Root { pieces: Vec::with_capacity(pieces.len()), large };
        let mut new_files = NewFiles::new(&dir);
        for piece in pieces {
            let (id, stored) = match piece {
                SnapshotPiece::New { id, data } if data.len() < FILE_MIN => (id, Stored::Inline(data)),
                SnapshotPiece::New { id, data } => {
                    let sha = sha256(&data);
                    new_files.add(&sha, &data)?;
                    (id, Stored::File { sha, length: data.len() as u64 })
                }
                SnapshotPiece::Again { id } => {
                    let stored = self.last.get(&id).ok_or_else(|| {
                        io::Error::new(io::ErrorKind::InvalidData, format!("piece {id} isn't one of the snapshot before"))
                    })?;
                    (id, stored.clone())
                }
            };
            root.pieces.push(stored.clone());
            now.insert(id, stored);
        }
        let mut written = new_files.finish()?;
        let file = root_file(&root)?;
        write_atomically(&data.join("snapshot"), &file)?;
        written += file.len() as u64;
        self.last = now;
        let bytes = root.pieces.iter().map(Stored::len).sum();
        // The snapshot is written: a file too many does no harm.
        let deleted = clean(data).unwrap_or(0);
        Ok(Written { bytes, written, deleted })
    }
}

impl Stored {
    fn len(&self) -> u64 {
        match self {
            Stored::Inline(data) => data.len() as u64,
            Stored::File { length, .. } => *length,
        }
    }
}

/// Files being added to the pieces' directory: written as NAME.new, and given their names once
/// they are all on the disk.
struct NewFiles<'a> {
    dir: &'a Path,
    files: Vec<(File, PathBuf)>,
    names: HashSet<[u8; 32]>,
    bytes: u64,
}

impl<'a> NewFiles<'a> {
    fn new(dir: &'a Path) -> NewFiles<'a> {
        NewFiles { dir, files: Vec::new(), names: HashSet::new(), bytes: 0 }
    }

    fn add(&mut self, sha: &[u8; 32], data: &[u8]) -> io::Result<()> {
        let path = self.dir.join(hex(sha));
        // One that is there is whole (`finish`), unless the disk went bad: written again if it
        // isn't even its length.
        let there = std::fs::metadata(&path).is_ok_and(|m| m.len() == data.len() as u64);
        if there || !self.names.insert(*sha) {
            return Ok(());
        }
        let mut file = File::create(new_name(&path))?;
        file.write_all(data)?;
        self.files.push((file, path));
        self.bytes += data.len() as u64;
        Ok(())
    }

    fn finish(self) -> io::Result<u64> {
        if self.files.is_empty() {
            return Ok(0);
        }
        // An fsync each is slow for hundreds of files (each waits for the file system's
        // journal), so many of them are synced with all else on the file system, at once.
        if self.files.len() > 8 {
            let dir = File::open(self.dir)?;
            // SAFETY: a file descriptor that is open during the call.
            if unsafe { libc::syncfs(dir.as_raw_fd()) } != 0 {
                return Err(io::Error::last_os_error());
            }
        } else {
            for (file, _) in &self.files {
                file.sync_all()?;
            }
        }
        for (_, path) in &self.files {
            std::fs::rename(new_name(path), path)?;
        }
        File::open(self.dir)?.sync_all()?;
        Ok(self.bytes)
    }
}

fn new_name(path: &Path) -> PathBuf {
    path.with_extension("new")
}

/// Deletes the pieces' files that no root in the directory `data` names, and half-written ones,
/// and gives how many. Only while no snapshot is being written.
pub fn clean(data: &Path) -> io::Result<usize> {
    let dir = data.join(DIR);
    let listing = match std::fs::read_dir(&dir) {
        Ok(listing) => listing,
        Err(e) if e.kind() == io::ErrorKind::NotFound => return Ok(0),
        Err(e) => return Err(e),
    };
    let mut keep = HashSet::new();
    for name in ROOTS {
        let path = data.join(name);
        let file = match read_if_root(&path) {
            Ok(Some(file)) => file,
            Ok(None) => continue,
            Err(e) if e.kind() == io::ErrorKind::NotFound => continue,
            Err(e) => return Err(e),
        };
        // A damaged root can't say which files it needs: keep them all.
        let Some(root) = read_root(&file) else { return Ok(0) };
        keep.extend(root.pieces.iter().filter_map(|piece| match piece {
            Stored::Inline(_) => None,
            Stored::File { sha, .. } => Some(hex(sha)),
        }));
    }
    let mut deleted = 0;
    for entry in listing {
        let entry = entry?;
        if !entry.file_name().to_str().is_some_and(|name| keep.contains(name)) {
            std::fs::remove_file(entry.path())?;
            deleted += 1;
        }
    }
    Ok(deleted)
}

/// The file at `path` if it is a root; None if it is something else, such as a snapshot from
/// before there were pieces, which can be big and isn't read.
fn read_if_root(path: &Path) -> io::Result<Option<Vec<u8>>> {
    use std::io::Read;
    let mut file = File::open(path)?;
    let mut data = Vec::new();
    (&mut file).take(MAGIC.len() as u64).read_to_end(&mut data)?;
    if !is_root(&data) {
        return Ok(None);
    }
    file.read_to_end(&mut data)?;
    Ok(Some(data))
}

/// Whether a snapshot file is a root, or starts as one.
pub fn is_root(file: &[u8]) -> bool {
    file.starts_with(MAGIC)
}

fn root_file(root: &Root) -> io::Result<Vec<u8>> {
    let body = postcard::to_allocvec(root).map_err(|e| io::Error::new(io::ErrorKind::InvalidData, e.to_string()))?;
    let mut file = Vec::with_capacity(HEADER + body.len());
    file.extend_from_slice(MAGIC);
    file.extend_from_slice(&(body.len() as u64).to_le_bytes());
    file.extend_from_slice(&crc32(&body).to_le_bytes());
    file.extend_from_slice(&body);
    Ok(file)
}

/// What a root lists, or None if it is cut short, isn't its CRC-32, or isn't one.
pub fn read_root(file: &[u8]) -> Option<Root> {
    if !is_root(file) || file.len() < HEADER {
        return None;
    }
    let length = u64::from_le_bytes(file[8..16].try_into().ok()?);
    let crc = u32::from_le_bytes(file[16..20].try_into().ok()?);
    let body = &file[HEADER..];
    if body.len() as u64 != length || crc32(body) != crc {
        return None;
    }
    postcard::from_bytes(body).ok()
}

/// The snapshot a root lists, joined up from it and the files in `dir`, or None if the root is
/// damaged, or a file is or isn't there.
pub fn join(root: &[u8], dir: &Path) -> Option<Vec<u8>> {
    let root = read_root(root)?;
    let mut data = Vec::new();
    for piece in &root.pieces {
        match piece {
            Stored::Inline(bytes) => data.extend_from_slice(bytes),
            Stored::File { sha, length } => {
                let bytes = std::fs::read(dir.join(hex(sha))).ok()?;
                if bytes.len() as u64 != *length || sha256(&bytes) != *sha {
                    return None;
                }
                data.extend_from_slice(&bytes);
            }
        }
    }
    Some(data)
}

fn sha256(data: &[u8]) -> [u8; 32] {
    let digest = ring::digest::digest(&ring::digest::SHA256, data);
    digest.as_ref().try_into().expect("a SHA-256 is 32 bytes")
}

fn hex(sha: &[u8; 32]) -> String {
    sha.iter().map(|byte| format!("{byte:02x}")).collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::msglog::{frame_snapshot_with_large, read_snapshot, SnapshotFile};

    fn dir(name: &str) -> PathBuf {
        let d = std::env::temp_dir().join(format!("pieces-test-{name}-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&d);
        std::fs::create_dir_all(&d).unwrap();
        d
    }

    fn new(id: u64, byte: u8, length: usize) -> SnapshotPiece {
        SnapshotPiece::New { id, data: vec![byte; length] }
    }

    fn again(id: u64) -> SnapshotPiece {
        SnapshotPiece::Again { id }
    }

    fn read(data: &Path) -> Option<Vec<u8>> {
        match read_snapshot(&data.join("snapshot"), &data.join("snapshot-unreadable")) {
            SnapshotFile::Intact(bytes) => Some(bytes),
            SnapshotFile::Missing | SnapshotFile::Damaged { .. } => None,
        }
    }

    fn files(data: &Path) -> usize {
        std::fs::read_dir(data.join(DIR)).unwrap().count()
    }

    const BIG: usize = FILE_MIN + 1;

    #[test]
    fn only_new_pieces_are_written() {
        let data = dir("new");
        let mut pieces = Pieces::default();
        let first = pieces.write(&data, vec![new(0, 1, 10), new(1, 2, BIG), new(2, 3, BIG)], vec![]).unwrap();
        assert!(first.written > 2 * BIG as u64);
        assert_eq!(read(&data).unwrap(), [vec![1; 10], vec![2; BIG], vec![3; BIG]].concat());
        // Piece 1 goes, piece 2 is first now, and the small piece is there twice.
        let second = pieces.write(&data, vec![again(2), again(0), new(3, 4, 5), again(0)], vec!["ab".into()]).unwrap();
        assert!(second.written < 200, "{second:?}");
        assert_eq!((second.bytes, second.deleted), (BIG as u64 + 25, 1));
        assert_eq!(read(&data).unwrap(), [vec![3; BIG], vec![1; 10], vec![4; 5], vec![1; 10]].concat());
        assert_eq!(files(&data), 1);
        let root = std::fs::read(data.join("snapshot")).unwrap();
        assert_eq!(crate::msglog::snapshot_large(&root), Some(vec!["ab".to_owned()]));
    }

    #[test]
    fn a_program_started_again_writes_no_file_twice() {
        let data = dir("restart");
        let many = |from: u64| (0..20).map(|n| new(from + n, n as u8, BIG)).collect::<Vec<_>>();
        Pieces::default().write(&data, many(0), vec![]).unwrap();
        assert_eq!(files(&data), 20);
        // Another program, with numbers of its own.
        let again = Pieces::default().write(&data, many(100), vec![]).unwrap();
        assert!(again.written < 2000, "{again:?}");
        assert_eq!((files(&data), again.deleted), (20, 0));
    }

    #[test]
    fn a_piece_the_host_does_not_have_leaves_the_snapshot_as_it_was() {
        let data = dir("unknown");
        let mut pieces = Pieces::default();
        pieces.write(&data, vec![new(0, 1, BIG)], vec![]).unwrap();
        assert!(pieces.write(&data, vec![new(1, 2, BIG), again(7)], vec![]).is_err());
        assert_eq!(read(&data).unwrap(), vec![1; BIG]);
        // What was before still counts.
        pieces.write(&data, vec![again(0), new(2, 3, 1)], vec![]).unwrap();
        assert_eq!(read(&data).unwrap().len(), BIG + 1);
        assert_eq!(files(&data), 1);
    }

    #[test]
    fn a_kept_snapshot_keeps_its_files() {
        let data = dir("kept");
        let mut pieces = Pieces::default();
        pieces.write(&data, vec![new(0, 1, BIG)], vec![]).unwrap();
        std::fs::copy(data.join("snapshot"), data.join("snapshot-before-switch")).unwrap();
        pieces.write(&data, vec![new(1, 2, BIG)], vec![]).unwrap();
        assert_eq!(files(&data), 2);
        // Going back to it.
        std::fs::rename(data.join("snapshot-before-switch"), data.join("snapshot")).unwrap();
        assert_eq!(read(&data).unwrap(), vec![1; BIG]);
        std::fs::write(data.join(DIR).join("half.new"), b"half").unwrap();
        assert_eq!(clean(&data).unwrap(), 2);
        assert_eq!(read(&data).unwrap(), vec![1; BIG]);
    }

    #[test]
    fn damage_is_noticed_and_nothing_is_deleted_for_it() {
        let data = dir("damage");
        let mut pieces = Pieces::default();
        pieces.write(&data, vec![new(0, 1, 9), new(1, 2, BIG)], vec![]).unwrap();
        let root = std::fs::read(data.join("snapshot")).unwrap();
        for n in 0..root.len() {
            assert_eq!(read_root(&root[..n]), None, "cut short to {n} bytes");
            let mut changed = root.clone();
            changed[n] ^= 0x04;
            assert_eq!(read_root(&changed), None, "byte {n} changed");
        }
        // A damaged piece.
        let piece = std::fs::read_dir(data.join(DIR)).unwrap().next().unwrap().unwrap().path();
        let whole = std::fs::read(&piece).unwrap();
        let mut changed = whole.clone();
        changed[100] ^= 1;
        std::fs::write(&piece, &changed).unwrap();
        assert_eq!(read(&data), None);
        // The root is snapshot-unreadable now, and its files stay.
        assert_eq!(clean(&data).unwrap(), 0);
        pieces.write(&data, vec![new(2, 5, BIG)], vec![]).unwrap();
        assert_eq!(files(&data), 2);
        // A damaged root: which files it needs is unknown.
        std::fs::write(data.join("snapshot-unreadable"), &root[..root.len() - 1]).unwrap();
        pieces.write(&data, vec![new(3, 6, BIG)], vec![]).unwrap();
        assert_eq!(files(&data), 3);
    }

    #[test]
    fn a_missing_piece_is_damage() {
        let data = dir("missing");
        Pieces::default().write(&data, vec![new(0, 1, BIG)], vec![]).unwrap();
        std::fs::remove_dir_all(data.join(DIR)).unwrap();
        assert_eq!(read(&data), None);
        assert!(data.join("snapshot-unreadable").exists());
    }

    #[test]
    fn a_snapshot_from_before_pieces_is_read_and_replaced() {
        let data = dir("old");
        std::fs::write(data.join("snapshot"), frame_snapshot_with_large(b"old", &[])).unwrap();
        assert_eq!(read(&data).unwrap(), b"old");
        Pieces::default().write(&data, vec![new(0, 1, BIG)], vec![]).unwrap();
        assert_eq!(read(&data).unwrap(), vec![1; BIG]);
    }
}
