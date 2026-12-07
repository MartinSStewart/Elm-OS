//! USB sticks plugged in, for Elm to read files from (the MIDI app opens .mid files on
//! one): each partition of a USB disk (or the whole disk, without partitions) that
//! holds FAT, exFAT or ext4 is mounted read-only under /media, at its kernel name
//! (/media/sdb1). Nothing is ever written to a stick, so pulling one out loses nothing;
//! its mount is taken away the next time Elm asks.
//!
//! The disk Elm OS booted from is left alone: the host mounts its partitions itself.
//!
//! Elm asks with `Effect::MountRemovable`, and is answered with `ToElm::Dir` for
//! /media, then lists and reads what it wants with the usual file effects.

use std::ffi::CString;
use std::path::Path;

pub const MEDIA: &str = "/media";

/// Mounts the USB sticks' partitions that aren't mounted yet, and unmounts those whose
/// stick has gone.
pub fn mount_all() {
    let _ = std::fs::create_dir_all(MEDIA);
    let mounted = mounted_here();
    for name in &mounted {
        if !Path::new(&format!("/sys/class/block/{name}")).exists() {
            let dir = format!("{MEDIA}/{name}");
            let c = CString::new(dir.clone()).unwrap();
            // SAFETY: a plain C string. MNT_DETACH: the stick has gone, so nothing
            // could be flushed to it anyway.
            unsafe { libc::umount2(c.as_ptr(), libc::MNT_DETACH) };
            let _ = std::fs::remove_dir(&dir);
            log!("removable", "{name} was taken out");
        }
    }
    let boot = crate::disks::boot_disk();
    for disk in crate::disks::disks() {
        if !disk.usb || Some(disk.name.as_str()) == boot {
            continue;
        }
        for part in partitions(&disk.name) {
            if !mounted.contains(&part) {
                mount(&part);
            }
        }
    }
}

/// The disk's partitions (sdb1, sdb2...), or the disk itself when it has none.
fn partitions(disk: &str) -> Vec<String> {
    let mut parts: Vec<String> = std::fs::read_dir(format!("/sys/block/{disk}"))
        .map(|d| {
            d.flatten()
                .map(|e| e.file_name().to_string_lossy().into_owned())
                .filter(|n| n.starts_with(disk) && Path::new(&format!("/sys/block/{disk}/{n}/partition")).exists())
                .collect()
        })
        .unwrap_or_default();
    parts.sort();
    if parts.is_empty() {
        vec![disk.to_string()]
    } else {
        parts
    }
}

/// What is mounted under /media now, by the name of its directory there.
fn mounted_here() -> Vec<String> {
    let prefix = format!("{MEDIA}/");
    std::fs::read_to_string("/proc/mounts")
        .unwrap_or_default()
        .lines()
        .filter_map(|line| line.split(' ').nth(1))
        .filter_map(|dir| dir.strip_prefix(&prefix))
        .map(|name| name.to_string())
        .collect()
}

fn mount(part: &str) {
    let dir = format!("{MEDIA}/{part}");
    let _ = std::fs::create_dir_all(&dir);
    let (src, target) = (CString::new(format!("/dev/{part}")).unwrap(), CString::new(dir.clone()).unwrap());
    let flags = libc::MS_RDONLY | libc::MS_NOATIME | libc::MS_NODEV | libc::MS_NOSUID | libc::MS_NOEXEC;
    for (fs, options) in [("vfat", "iocharset=utf8,shortname=mixed"), ("exfat", "iocharset=utf8"), ("ext4", "")] {
        let (fs_c, options_c) = (CString::new(fs).unwrap(), CString::new(options).unwrap());
        // SAFETY: plain C strings.
        let r = unsafe {
            libc::mount(src.as_ptr(), target.as_ptr(), fs_c.as_ptr(), flags, options_c.as_ptr() as *const libc::c_void)
        };
        if r == 0 {
            log!("removable", "mounted {part} ({fs}) read-only at {dir}");
            return;
        }
    }
    log!("removable", "{part}: not FAT, exFAT or ext4 (or unreadable), so not mounted");
    let _ = std::fs::remove_dir(&dir);
}
