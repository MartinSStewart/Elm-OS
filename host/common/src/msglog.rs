//! The log of the messages the host sends the Elm program, on the data disk, and the
//! framing of the snapshot next to it. /init (persist.rs) and the dev runner both use
//! this; elm/src/Persist.elm explains how the two files work together.
//!
//! The host appends each message (protocol::is_logged) to the log before sending it, so
//! the Elm program doesn't have to encode anything to keep its Model: after a restart
//! it loads the snapshot and gets the messages after it again (`entries`). The program
//! writes a snapshot now and then, saying which message it has got up to, and the log
//! drops the messages up to there (`trim`).
//!
//! The log file: the 8 bytes `ELMOSLG1`, the number of the last message dropped (a
//! little-endian u64), then the entries, each its message's length (u32), the CRC-32
//! of what follows the CRC (u32), the message's number (u64) and the message: all
//! little-endian. Numbers go up by one from entry to entry. A power cut can leave the
//! last entry cut short: it, and anything after it, is ignored, and cut off when the
//! file is opened again, so that new entries follow the good ones.

use crate::pieces;
use std::fs::{File, OpenOptions};
use std::io::{self, Write};
use std::path::{Path, PathBuf};

const MAGIC: &[u8; 8] = b"ELMOSLG1";
const HEADER: usize = 16;
const ENTRY_HEADER: usize = 16;

pub struct MsgLog {
    path: PathBuf,
    file: File,
    /// The number of the last message in the log, or the last one dropped.
    last: u64,
    /// Bytes appended since the last fsync.
    unsynced: bool,
}

/// One entry of the log: a message's number and its bytes.
pub type Entry = (u64, Vec<u8>);

impl MsgLog {
    /// Opens the log at `path`, creating it, and cuts off anything after its last good
    /// entry. A file that isn't a log (an older Elm OS's text log) is started afresh.
    /// Returns the log and what it found, for the host's log.
    pub fn open(path: &Path) -> io::Result<(MsgLog, String)> {
        let data = match std::fs::read(path) {
            Ok(data) => data,
            Err(e) if e.kind() == io::ErrorKind::NotFound => Vec::new(),
            Err(e) => return Err(e),
        };
        let (base, entries, good) = parse(&data);
        let note;
        let last = match (base, entries.last()) {
            (Some(_), Some((n, _))) => *n,
            (Some(base), None) => base,
            (None, _) => 0,
        };
        if base.is_none() {
            note = if data.is_empty() {
                "a new message log".to_owned()
            } else {
                format!("the message log ({} bytes) wasn't one; starting it afresh", data.len())
            };
            write_atomically(path, &header(0))?;
        } else if good < data.len() {
            note = format!(
                "{} logged messages, up to number {last}; cut off {} bytes after them",
                entries.len(),
                data.len() - good
            );
            let f = OpenOptions::new().write(true).open(path)?;
            f.set_len(good as u64)?;
            f.sync_all()?;
        } else {
            note = format!("{} logged messages, up to number {last}", entries.len());
        }
        let file = OpenOptions::new().append(true).open(path)?;
        Ok((MsgLog { path: path.to_path_buf(), file, last, unsynced: false }, note))
    }

    /// The number the next message gets.
    pub fn next(&self) -> u64 {
        self.last + 1
    }

    /// The number of the last message logged.
    pub fn last(&self) -> u64 {
        self.last
    }

    /// Adds message number `seq`, which must be `next()`. Not fsynced: see `sync`.
    pub fn append(&mut self, seq: u64, message: &[u8]) -> io::Result<()> {
        if seq != self.next() {
            return Err(io::Error::new(
                io::ErrorKind::InvalidInput,
                format!("message number {seq} after {}", self.last),
            ));
        }
        self.file.write_all(&entry(seq, message))?;
        self.last = seq;
        self.unsynced = true;
        Ok(())
    }

    /// Whether there are appends that aren't fsynced yet.
    pub fn unsynced(&self) -> bool {
        self.unsynced
    }

    pub fn sync(&mut self) -> io::Result<()> {
        if self.unsynced {
            self.file.sync_data()?;
            self.unsynced = false;
        }
        Ok(())
    }

    /// How long the file is now.
    pub fn len(&self) -> u64 {
        self.file.metadata().map(|m| m.len()).unwrap_or(0)
    }

    /// The messages numbered after `after` and up to `upto`, in order.
    pub fn entries(&self, after: u64, upto: u64) -> io::Result<Vec<Entry>> {
        let data = std::fs::read(&self.path)?;
        let (_, entries, _) = parse(&data);
        Ok(entries.into_iter().filter(|(n, _)| *n > after && *n <= upto).collect())
    }

    /// Drops the messages up to number `upto` (a snapshot has them), keeping the ones
    /// after it, atomically.
    pub fn trim(&mut self, upto: u64) -> io::Result<()> {
        self.sync()?;
        let kept = self.entries(upto, u64::MAX)?;
        let base = upto.min(self.last);
        let mut data = header(base);
        for (n, message) in &kept {
            data.extend(entry(*n, message));
        }
        write_atomically(&self.path, &data)?;
        self.file = OpenOptions::new().append(true).open(&self.path)?;
        Ok(())
    }
}

fn header(base: u64) -> Vec<u8> {
    let mut h = MAGIC.to_vec();
    h.extend_from_slice(&base.to_le_bytes());
    h
}

fn entry(seq: u64, message: &[u8]) -> Vec<u8> {
    let mut body = seq.to_le_bytes().to_vec();
    body.extend_from_slice(message);
    let mut e = Vec::with_capacity(8 + body.len());
    e.extend_from_slice(&(message.len() as u32).to_le_bytes());
    e.extend_from_slice(&crc32(&body).to_le_bytes());
    e.extend(body);
    e
}

/// The header's number (None if it isn't a log), the good entries, and where they end.
fn parse(data: &[u8]) -> (Option<u64>, Vec<Entry>, usize) {
    if data.len() < HEADER || &data[..8] != MAGIC {
        return (None, Vec::new(), 0);
    }
    let base = u64::from_le_bytes(data[8..16].try_into().unwrap());
    let mut entries = Vec::new();
    let mut at = HEADER;
    let mut expected = base + 1;
    while data.len() >= at + ENTRY_HEADER {
        let len = u32::from_le_bytes(data[at..at + 4].try_into().unwrap()) as usize;
        let crc = u32::from_le_bytes(data[at + 4..at + 8].try_into().unwrap());
        let end = at + ENTRY_HEADER + len;
        if end > data.len() || crc32(&data[at + 8..end]) != crc {
            break;
        }
        let seq = u64::from_le_bytes(data[at + 8..at + 16].try_into().unwrap());
        if seq != expected {
            break;
        }
        entries.push((seq, data[at + ENTRY_HEADER..end].to_vec()));
        expected += 1;
        at = end;
    }
    (Some(base), entries, at)
}

/// Writes `path.new`, fsyncs it, renames it over `path` and fsyncs the directory.
pub fn write_atomically(path: &Path, data: &[u8]) -> io::Result<()> {
    let tmp = PathBuf::from(format!("{}.new", path.display()));
    let mut f = File::create(&tmp)?;
    f.write_all(data)?;
    f.sync_all()?;
    std::fs::rename(&tmp, path)?;
    File::open(path.parent().unwrap_or(Path::new("/")))?.sync_all()
}

/// The snapshot file as it was before snapshots were in pieces (pieces.rs), which is still
/// read: `LENGTH CRC32 DATA\n`, the length (of DATA, in
/// bytes) and the CRC-32 in ASCII, as decimal and 8 lower-case hex digits
/// (`unframe_snapshot` reads it).
pub fn frame_snapshot(data: &[u8]) -> Vec<u8> {
    let mut out = format!("{} {:08x} ", data.len(), crc32(data)).into_bytes();
    out.extend_from_slice(data);
    out.push(b'\n');
    out
}

/// What a snapshot file (`frame_snapshot`) holds, or None if it is cut short, its CRC-32
/// doesn't match, or it isn't one. Anything after the first entry is left alone.
pub fn unframe_snapshot(file: &[u8]) -> Option<&[u8]> {
    let field = |from: usize| -> Option<(&str, usize)> {
        let len = file.get(from..)?.iter().take(21).position(|&b| b == b' ')?;
        Some((std::str::from_utf8(&file[from..from + len]).ok()?, from + len + 1))
    };
    let (length, at) = field(0)?;
    let (crc, at) = field(at)?;
    if length.is_empty() || !length.bytes().all(|b| b.is_ascii_digit()) || crc.len() != 8 {
        return None;
    }
    let length: usize = length.parse().ok()?;
    let crc = u32::from_str_radix(crc, 16).ok()?;
    let data = file.get(at..at.checked_add(length)?)?;
    (file.get(at + length) == Some(&b'\n') && crc32(data) == crc).then_some(data)
}

/// A snapshot file with the LargeData files the snapshot needs (Effect::WriteSnapshot's
/// `large`): `frame_snapshot` of the data, then of their names, one a line. A host from
/// before reads only the first.
pub fn frame_snapshot_with_large(data: &[u8], large: &[String]) -> Vec<u8> {
    let mut out = frame_snapshot(data);
    out.extend_from_slice(&frame_snapshot(large.join("\n").as_bytes()));
    out
}

/// The LargeData files a snapshot file (`frame_snapshot_with_large`) says its snapshot
/// needs; None if it doesn't say, or isn't intact.
pub fn snapshot_large(file: &[u8]) -> Option<Vec<String>> {
    if pieces::is_root(file) {
        return pieces::read_root(file).map(|root| root.large);
    }
    let data = unframe_snapshot(file)?;
    // The second entry starts after the first one's header (two fields, each ending in
    // a space), data and newline.
    let header = file.iter().position(|&b| b == b' ')? + 1;
    let header = header + file[header..].iter().position(|&b| b == b' ')? + 1;
    let names = unframe_snapshot(file.get(header + data.len() + 1..)?)?;
    let names = std::str::from_utf8(names).ok()?;
    Some(names.lines().filter(|l| !l.is_empty()).map(str::to_owned).collect())
}

/// Deletes the files in `dir`, the LargeData directory, that nothing needs: those no
/// snapshot file in `data` names (`snapshot_large`: the snapshot, the one kept before a
/// switch and an unreadable one), no message in `log` names (`names_file` says which files
/// a message names: a big HTTP body's, say), and half-written ones. Only while no program is
/// writing one. Nothing is deleted when one of those snapshot files doesn't say which
/// files it needs: one written by an older build, or an unreadable one that Elm kept as
/// it was (Persist.elm writes just the snapshot, without the list). Gives how many files it deleted, their bytes and how
/// many it kept, or None when it deleted nothing on purpose.
pub fn clean_large_data(
    data: &Path,
    dir: &Path,
    log: &MsgLog,
    names_file: impl Fn(&[u8]) -> Vec<String>,
) -> io::Result<Option<(usize, u64, usize)>> {
    let listing = match std::fs::read_dir(dir) {
        Ok(listing) => listing,
        Err(e) if e.kind() == io::ErrorKind::NotFound => return Ok(None),
        Err(e) => return Err(e),
    };
    let mut keep = std::collections::HashSet::new();
    for name in ["snapshot", "snapshot-before-switch", "snapshot-unreadable"] {
        let Ok(file) = std::fs::read(data.join(name)) else { continue };
        match snapshot_large(&file) {
            Some(files) => keep.extend(files),
            None if !file.is_empty() => return Ok(None),
            None => {}
        }
    }
    for (_, message) in log.entries(0, log.last())? {
        keep.extend(names_file(&message));
    }
    let (mut removed, mut bytes) = (0, 0u64);
    for entry in listing.flatten() {
        let name = entry.file_name().to_string_lossy().into_owned();
        if keep.contains(&name) {
            continue;
        }
        let len = entry.metadata().map(|m| m.len()).unwrap_or(0);
        if std::fs::remove_file(entry.path()).is_ok() {
            removed += 1;
            bytes += len;
        }
    }
    if removed > 0 {
        File::open(dir)?.sync_all()?;
    }
    Ok(Some((removed, bytes, keep.len())))
}

/// What Effect::ReadSnapshot finds in the snapshot file.
pub enum SnapshotFile {
    Missing,
    /// What it holds: its length and CRC-32 check out.
    Intact(Vec<u8>),
    /// Cut short, not its checksum, or without one of its pieces: moved to
    /// snapshot-unreadable (`kept`), to look into.
    Damaged { kept: io::Result<()> },
}

/// Reads the snapshot at `path` (`pieces::Pieces::write`, or an older one's
/// `frame_snapshot`); a damaged one is moved to
/// `unreadable`, next to it.
pub fn read_snapshot(path: &Path, unreadable: &Path) -> SnapshotFile {
    match peek_snapshot(path) {
        None => SnapshotFile::Missing,
        Some(Some(data)) => SnapshotFile::Intact(data),
        Some(None) => SnapshotFile::Damaged { kept: std::fs::rename(path, unreadable) },
    }
}

/// What the snapshot at `path` holds, if there is one; Some(None) if it is damaged, which is left as it is.
pub fn peek_snapshot(path: &Path) -> Option<Option<Vec<u8>>> {
    let file = std::fs::read(path).ok().filter(|file| !file.is_empty())?;
    // One from before snapshots were in pieces has all of it in the one file.
    Some(if pieces::is_root(&file) {
        pieces::join(&file, &path.with_file_name(pieces::DIR))
    } else {
        unframe_snapshot(&file).map(<[u8]>::to_vec)
    })
}

impl SnapshotFile {
    /// ToElm::Snapshot's `data` and `damaged`.
    pub fn answer(self) -> (Option<Vec<u8>>, bool) {
        match self {
            SnapshotFile::Missing => (None, false),
            SnapshotFile::Intact(data) => (Some(data), false),
            SnapshotFile::Damaged { .. } => (None, true),
        }
    }
}

/// CRC-32 as zlib and PNG have it (crc32fast: about 20 times as fast as a byte at a
/// time, which took 0.2 s for a 50 MB snapshot).
pub fn crc32(data: &[u8]) -> u32 {
    crc32fast::hash(data)
}

#[cfg(test)]
mod tests {
    #[test]
    fn snapshot_with_large_files() {
        let large = vec!["ab".to_owned(), "cd".to_owned()];
        let file = super::frame_snapshot_with_large(b"some data", &large);
        assert_eq!(super::unframe_snapshot(&file), Some(&b"some data"[..]));
        assert_eq!(super::snapshot_large(&file), Some(large));
        assert_eq!(super::snapshot_large(&super::frame_snapshot(b"x")), None);
        assert_eq!(super::snapshot_large(&super::frame_snapshot_with_large(b"", &[])), Some(vec![]));
    }

    use super::*;

    fn dir(name: &str) -> PathBuf {
        let d = std::env::temp_dir().join(format!("msglog-test-{name}-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&d);
        std::fs::create_dir_all(&d).unwrap();
        d
    }

    #[test]
    fn crc32_is_zlibs() {
        assert_eq!(crc32(b"123456789"), 0xcbf4_3926);
        assert_eq!(frame_snapshot(b"[1]"), b"3 4c2f32b8 [1]\n");
    }

    #[test]
    fn snapshots_read_back() {
        for data in [&b"[1,2]"[..], &[10, 0, 255], b"", &[b' '; 300]] {
            assert_eq!(unframe_snapshot(&frame_snapshot(data)), Some(data));
        }
        // Only the first entry.
        let two = [frame_snapshot(b"[1,2]"), frame_snapshot(b"[3,4]")].concat();
        assert_eq!(unframe_snapshot(&two), Some(&b"[1,2]"[..]));
    }

    #[test]
    fn damaged_snapshots_are_refused() {
        let file = frame_snapshot(b"[1,2]");
        for n in 0..file.len() {
            assert_eq!(unframe_snapshot(&file[..n]), None, "cut short to {n} bytes");
        }
        for n in 0..file.len() {
            let mut changed = file.clone();
            changed[n] ^= 0x04;
            assert_eq!(unframe_snapshot(&changed), None, "byte {n} changed");
        }
        assert_eq!(unframe_snapshot(b"[\"elmos-persist-5\",1]"), None);
        assert_eq!(unframe_snapshot(b""), None);
    }


    #[test]
    fn large_data_files_stay_while_a_kept_snapshot_has_no_list() {
        let data = dir("clean");
        let large = data.join("large");
        std::fs::create_dir_all(&large).unwrap();
        for name in ["needed", "old", "junk"] {
            std::fs::write(large.join(name), name).unwrap();
        }
        let (log, _) = MsgLog::open(&data.join("log")).unwrap();
        std::fs::write(data.join("snapshot"), frame_snapshot_with_large(b"new", &["needed".to_owned()])).unwrap();
        // The Model a build couldn't read, as Persist.elm keeps it: no list of its files,
        // so nothing is deleted (it needs "old", but nothing says so).
        std::fs::write(data.join("snapshot-unreadable"), b"the newer build's Model").unwrap();
        assert_eq!(clean_large_data(&data, &large, &log, |_| Vec::new()).unwrap(), None);
        assert!(large.join("old").exists() && large.join("junk").exists());
        // With every kept snapshot listing its files, the rest go.
        std::fs::write(data.join("snapshot-unreadable"), frame_snapshot_with_large(b"older", &["old".to_owned()])).unwrap();
        assert_eq!(clean_large_data(&data, &large, &log, |_| Vec::new()).unwrap(), Some((1, 4, 2)));
        assert!(large.join("needed").exists() && large.join("old").exists() && !large.join("junk").exists());
    }

    #[test]
    fn appends_read_back_and_trim_keeps_the_rest() {
        let path = dir("trim").join("log");
        let (mut log, _) = MsgLog::open(&path).unwrap();
        assert_eq!(log.next(), 1);
        for n in 1..=5 {
            log.append(n, &[n as u8; 3]).unwrap();
        }
        assert!(log.append(9, b"x").is_err());
        assert_eq!(log.entries(2, 4).unwrap(), vec![(3, vec![3; 3]), (4, vec![4; 3])]);
        log.trim(3).unwrap();
        assert_eq!(log.entries(0, u64::MAX).unwrap(), vec![(4, vec![4; 3]), (5, vec![5; 3])]);
        log.append(6, b"six").unwrap();
        // Opened again (a restart), it carries on from where it was.
        let (log, _) = MsgLog::open(&path).unwrap();
        assert_eq!(log.next(), 7);
        // Everything dropped: the numbers still carry on.
        let (mut log, _) = MsgLog::open(&path).unwrap();
        log.trim(6).unwrap();
        let (log, _) = MsgLog::open(&path).unwrap();
        assert_eq!((log.next(), log.entries(0, u64::MAX).unwrap()), (7, vec![]));
    }

    #[test]
    fn an_entry_cut_short_is_cut_off() {
        let path = dir("torn").join("log");
        let (mut log, _) = MsgLog::open(&path).unwrap();
        log.append(1, b"one").unwrap();
        log.append(2, b"two").unwrap();
        drop(log);
        let data = std::fs::read(&path).unwrap();
        std::fs::write(&path, &data[..data.len() - 2]).unwrap();
        let (mut log, note) = MsgLog::open(&path).unwrap();
        assert!(note.contains("cut off"), "{note}");
        assert_eq!(log.next(), 2);
        log.append(2, b"again").unwrap();
        let (log, _) = MsgLog::open(&path).unwrap();
        assert_eq!(log.entries(0, 9).unwrap(), vec![(1, b"one".to_vec()), (2, b"again".to_vec())]);
    }

    #[test]
    fn an_old_text_log_is_started_afresh() {
        let path = dir("old").join("log");
        std::fs::write(&path, "5 12345678 [0,1]\n").unwrap();
        let (log, note) = MsgLog::open(&path).unwrap();
        assert!(note.contains("afresh"), "{note}");
        assert_eq!((log.next(), log.entries(0, 9).unwrap()), (1, vec![]));
    }
}
