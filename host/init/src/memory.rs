//! Running low on memory.
//!
//! At start, `start` sets up swap in compressed RAM (zram): pages the programs haven't
//! touched for a while are squeezed, usually to a third or less, rather than the
//! computer running out. No swap on a disk: a USB stick or SSD would wear, and paging
//! to one thrashes.
//!
//! Then, every second, it reads /proc/meminfo, and tells the Elm program
//! (`ToElm::Memory`) when memory runs low and again when it no longer is: Elm shows a
//! warning. Running low also stops a native compile (build.rs), the biggest thing
//! Elm OS runs; the quick build stays. A worker the OOM killer kills anyway is
//! workers.rs's `AsyncOutOfMemory`.

use std::time::Duration;

use protocol::ToElm;

use crate::elm;

/// How much of the RAM the zram swap can hold, uncompressed.
const ZRAM_SHARE: u64 = 2;

/// /proc/meminfo's numbers, in kB.
#[derive(Default, Debug, Clone, Copy, PartialEq)]
struct MemInfo {
    total: u64,
    available: u64,
    swap_total: u64,
    swap_free: u64,
}

fn read_meminfo() -> Option<MemInfo> {
    let text = std::fs::read_to_string("/proc/meminfo").ok()?;
    Some(parse_meminfo(&text))
}

fn parse_meminfo(text: &str) -> MemInfo {
    let mut info = MemInfo::default();
    for line in text.lines() {
        let mut parts = line.split_whitespace();
        let (Some(name), Some(value)) = (parts.next(), parts.next().and_then(|v| v.parse().ok())) else {
            continue;
        };
        match name {
            "MemTotal:" => info.total = value,
            "MemAvailable:" => info.available = value,
            "SwapTotal:" => info.swap_total = value,
            "SwapFree:" => info.swap_free = value,
            _ => {}
        }
    }
    info
}

/// Whether memory is low: under a tenth of the RAM available, and the swap (if any)
/// three quarters full. Once low, it stays so until a fifth is available or the swap
/// is half empty, so the warning doesn't flicker.
fn is_low(info: MemInfo, was_low: bool) -> bool {
    if info.total == 0 {
        return false;
    }
    let (ram_share, swap_share) = if was_low { (5, 2) } else { (10, 4) };
    let ram_low = info.available < info.total / ram_share;
    let swap_low = info.swap_total == 0 || info.swap_free < info.swap_total / swap_share;
    ram_low && swap_low
}

/// How many bytes of LargeData values the Elm program may keep in memory
/// (ECO_LARGE_DATA_RAM; the rest wait in their files): a quarter of the RAM, at least
/// 64 MiB. Generous, because when memory runs low Elm drops them all
/// (`LargeData.evict`, on `ToElm::Memory`).
pub fn large_data_ram() -> u64 {
    let total_kb = read_meminfo().map_or(0, |i| i.total);
    (total_kb * 1024 / 4).max(64 << 20)
}

/// Sets up the zram swap and starts watching memory, on a thread of its own.
pub fn start() {
    if !crate::sys::is_pid1() {
        // Not the computer's /init (a test run): its swap isn't ours to set up.
    } else if let Err(e) = zram_swap() {
        log!("memory", "no zram swap: {e}");
    }
    let spawned = std::thread::Builder::new().name("memory".into()).spawn(|| {
        let mut low = false;
        elm::send(&ToElm::Memory { low });
        loop {
            std::thread::sleep(Duration::from_secs(1));
            let Some(info) = read_meminfo() else { continue };
            let now = is_low(info, low);
            if now != low {
                low = now;
                log!(
                    "memory",
                    "{}: {} MiB of {} available, swap {} of {} MiB free",
                    if low { "low" } else { "no longer low" },
                    info.available / 1024,
                    info.total / 1024,
                    info.swap_free / 1024,
                    info.swap_total / 1024
                );
                elm::send(&ToElm::Memory { low });
                if low {
                    crate::build::stop_native_for_memory();
                }
            }
        }
    });
    if let Err(e) = spawned {
        log!("memory", "couldn't start watching memory: {e}");
    }
}

/// zram0, half the RAM's size, made swap and turned on.
fn zram_swap() -> Result<(), String> {
    let block = std::path::Path::new("/sys/block/zram0");
    if !block.exists() {
        return Err("the kernel has no zram0".into());
    }
    let total_kb = read_meminfo().map_or(0, |i| i.total);
    if total_kb == 0 {
        return Err("couldn't read the RAM's size".into());
    }
    // lz4 is fast; without it the kernel's default (lzo-rle) does.
    let _ = std::fs::write(block.join("comp_algorithm"), "lz4");
    let bytes = total_kb * 1024 / ZRAM_SHARE;
    std::fs::write(block.join("disksize"), bytes.to_string()).map_err(|e| format!("disksize: {e}"))?;
    write_swap_header("/dev/zram0", bytes).map_err(|e| format!("mkswap: {e}"))?;
    // SAFETY: a plain system call with a NUL-terminated path.
    let r = unsafe { libc::syscall(libc::SYS_swapon, c"/dev/zram0".as_ptr(), 0) };
    if r != 0 {
        return Err(format!("swapon: {}", std::io::Error::last_os_error()));
    }
    // Swapping to RAM is cheap, so the kernel may as well do it as readily as it drops
    // file pages. Without sysctl in /proc it keeps its default (60).
    let _ = std::fs::write("/proc/sys/vm/swappiness", "100");
    log!("memory", "zram swap on: {} MiB", bytes >> 20);
    Ok(())
}

/// What mkswap writes: a swap header (version 1) in the first page of a device of
/// `bytes`.
fn swap_header(bytes: u64) -> Vec<u8> {
    let page = 4096usize;
    let mut header = vec![0u8; page];
    let last_page = (bytes / page as u64).saturating_sub(1).min(u32::MAX as u64) as u32;
    header[1024..1028].copy_from_slice(&1u32.to_ne_bytes()); // version
    header[1028..1032].copy_from_slice(&last_page.to_ne_bytes());
    // nr_badpages, uuid and volume name stay 0.
    header[page - 10..].copy_from_slice(b"SWAPSPACE2");
    header
}

fn write_swap_header(path: &str, bytes: u64) -> std::io::Result<()> {
    use std::io::Write;
    let mut device = std::fs::OpenOptions::new().write(true).open(path)?;
    device.write_all(&swap_header(bytes))?;
    device.sync_all()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn meminfo_is_read() {
        let info = parse_meminfo("MemTotal:  8000000 kB\nMemFree: 1 kB\nMemAvailable: 700000 kB\nSwapTotal: 4000000 kB\nSwapFree: 900000 kB\n");
        assert_eq!(info, MemInfo { total: 8_000_000, available: 700_000, swap_total: 4_000_000, swap_free: 900_000 });
    }

    #[test]
    fn low_needs_both_ram_and_swap_short() {
        let info = |available, swap_free| MemInfo { total: 1000, available, swap_total: 400, swap_free };
        assert!(!is_low(info(500, 0), false));
        assert!(!is_low(info(50, 300), false));
        assert!(is_low(info(50, 50), false));
        // Once low, it takes more to stop being so.
        assert!(is_low(info(150, 50), true));
        assert!(!is_low(info(150, 50), false));
        assert!(!is_low(info(250, 50), true));
        // No swap: RAM alone decides.
        assert!(is_low(MemInfo { total: 1000, available: 50, swap_total: 0, swap_free: 0 }, false));
    }

    #[test]
    fn swap_header_is_mkswaps() {
        let h = swap_header(64 << 20);
        assert_eq!(&h[4086..], b"SWAPSPACE2");
        assert_eq!(u32::from_ne_bytes(h[1024..1028].try_into().unwrap()), 1);
        assert_eq!(u32::from_ne_bytes(h[1028..1032].try_into().unwrap()), 16383);
    }
}
