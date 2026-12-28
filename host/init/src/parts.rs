//! Parts of files that Syncthing devices send (bep.rs), on their way to being whole files. They
//! can add up to far more than fits in memory, so each is a file of its own until
//! `Effect::JoinParts` puts them together in the LargeData directory, as `http::stored` does with
//! a big body, for Elm to keep as a LargeData Bytes.
//!
//! The parts are next to that directory, and aren't synced to the disk: none outlives the
//! connection it came from, or a restart. Without a data disk they, and the files, are in memory.

use std::path::{Path, PathBuf};
use std::sync::{Mutex, MutexGuard, OnceLock};

use protocol::{Body, FilePart, Joined, ToElm};

/// The directory with the parts, emptied the first time.
fn dir() -> &'static Path {
    static DIR: OnceLock<PathBuf> = OnceLock::new();
    DIR.get_or_init(|| {
        let dir = match crate::large_data_dir() {
            Some(large) => large.with_file_name("parts"),
            None => std::env::temp_dir().join(format!("elmos-parts-{}", std::process::id())),
        };
        let _ = std::fs::remove_dir_all(&dir);
        if let Err(e) = std::fs::create_dir_all(&dir) {
            log!("parts", "making {}: {e}", dir.display());
        }
        dir
    })
}

struct Part {
    connection: String,
    name: String,
}

/// The parts that no `join` has taken.
fn waiting() -> MutexGuard<'static, Vec<Part>> {
    static WAITING: Mutex<Vec<Part>> = Mutex::new(Vec::new());
    WAITING.lock().unwrap_or_else(|e| e.into_inner())
}

/// Keeps a part that came from this connection, and gives it a name.
pub fn keep(connection: &str, data: &[u8]) -> std::io::Result<String> {
    static COUNT: std::sync::atomic::AtomicU64 = std::sync::atomic::AtomicU64::new(0);
    let name = format!("part-{}", COUNT.fetch_add(1, std::sync::atomic::Ordering::Relaxed));
    std::fs::write(dir().join(&name), data)?;
    waiting().push(Part { connection: connection.to_owned(), name: name.clone() });
    Ok(name)
}

/// This connection is gone: its parts that weren't taken won't be.
pub fn connection_closed(connection: &str) {
    waiting().retain(|part| {
        let dropped = part.connection == connection;
        if dropped {
            let _ = std::fs::remove_file(dir().join(&part.name));
        }
        !dropped
    });
}

/// Effect::JoinParts.
pub fn join(id: String, parts: Vec<FilePart>) {
    // Taken now, so that they stay if their connection closes meanwhile. A name that isn't
    // there (from before a restart, say) can't be any other file's.
    let names: Vec<String> = parts.iter().map(|part| part.name.clone()).collect();
    let mut all_there = true;
    {
        let mut waiting = waiting();
        for name in &names {
            match waiting.iter().position(|w| w.name == *name) {
                Some(i) => drop(waiting.swap_remove(i)),
                None => all_there = false,
            }
        }
    }
    let run = move || {
        let result = if all_there { joined(dir(), &parts) } else { Err("a part of it is gone".to_owned()) };
        if all_there {
            for name in &names {
                let _ = std::fs::remove_file(dir().join(name));
            }
        }
        let result = match result {
            Ok(body) => Joined::File(body),
            Err(message) => {
                log!("parts", "putting {id} together: {message}");
                Joined::Failed { message }
            }
        };
        crate::elm::send(&ToElm::PartsJoined { id, result });
    };
    if let Err(e) = std::thread::Builder::new().name("join parts".into()).spawn(run) {
        log!("parts", "couldn't start a thread: {e}");
    }
}

fn joined(dir: &Path, parts: &[FilePart]) -> Result<Body, String> {
    let read = |part: &FilePart| {
        let data = std::fs::read(dir.join(&part.name)).map_err(|e| e.to_string())?;
        if ring::digest::digest(&ring::digest::SHA256, &data).as_ref() != part.sha256 {
            return Err("a part of it isn't what it should be".to_owned());
        }
        Ok(data)
    };
    let Some(large) = crate::large_data_dir() else {
        let data = parts.iter().map(read).collect::<Result<Vec<_>, _>>()?;
        return Ok(Body::Inline(data.concat()));
    };
    let mut length = 0;
    for part in parts {
        length += std::fs::metadata(dir.join(&part.name)).map_err(|e| e.to_string())?.len();
    }
    let key = crate::http::store_parts(&large, length, parts.iter().map(read))?;
    Ok(Body::Stored { key })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn joined_file(id: &str) -> Joined {
        for _ in 0..200 {
            for msg in crate::elm::take_queued() {
                if let ToElm::PartsJoined { id: done, result } = msg {
                    assert_eq!(done, id);
                    return result;
                }
            }
            std::thread::sleep(std::time::Duration::from_millis(10));
        }
        panic!("no answer")
    }

    fn part(name: &str, holds: &[u8]) -> FilePart {
        FilePart { name: name.to_owned(), sha256: ring::digest::digest(&ring::digest::SHA256, holds).as_ref().to_vec() }
    }

    /// Without a data disk, as in a test, the file comes in the message.
    #[test]
    fn puts_parts_together_and_deletes_them() {
        let (b, a) = (keep("one", b"def").unwrap(), keep("one", b"abc").unwrap());
        join("file".into(), vec![part(&a, b"abc"), part(&b, b"def")]);
        // Its parts were taken already.
        connection_closed("one");
        assert_eq!(joined_file("file"), Joined::File(Body::Inline(b"abcdef".to_vec())));
        assert!(!dir().join(&a).exists() && !dir().join(&b).exists());

        // Not what it should be.
        let c = keep("two", b"abc").unwrap();
        join("broken".into(), vec![part(&c, b"abd")]);
        assert!(matches!(joined_file("broken"), Joined::Failed { .. }));

        // Its connection closed before it was taken.
        let d = keep("two", b"abc").unwrap();
        connection_closed("two");
        assert!(!dir().join(&d).exists());
        join("late".into(), vec![part(&d, b"abc")]);
        assert!(matches!(joined_file("late"), Joined::Failed { .. }));
    }
}
