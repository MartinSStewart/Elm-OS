//! How full a file system is.
use std::ffi::CString;
use std::path::Path;

/// In bytes.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct DiskSpace {
    /// For a program that isn't root: the file system keeps some back.
    pub free: u64,
    pub used: u64,
    pub total: u64,
}

impl DiskSpace {
    /// In MiB, of what programs can have: without what the file system keeps back, as df
    /// counts it.
    pub fn usage(self) -> protocol::Usage {
        protocol::Usage { used: self.used >> 20, total: (self.used + self.free) >> 20 }
    }
}

/// The file system that `path` is on.
pub fn disk_space(path: &Path) -> Option<DiskSpace> {
    let c = CString::new(path.as_os_str().as_encoded_bytes()).ok()?;
    // SAFETY: a zeroed statvfs is a valid out parameter, and `c` is a C string.
    let mut st: libc::statvfs = unsafe { std::mem::zeroed() };
    // SAFETY: as above.
    if unsafe { libc::statvfs(c.as_ptr(), &mut st) } != 0 {
        return None;
    }
    let block = st.f_frsize as u64;
    Some(DiskSpace {
        free: st.f_bavail as u64 * block,
        used: (st.f_blocks as u64).saturating_sub(st.f_bfree as u64) * block,
        total: st.f_blocks as u64 * block,
    })
}
