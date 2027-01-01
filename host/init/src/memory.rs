//! Running low on memory.
//!
//! At start, `start` sets up swap in compressed RAM (zram): pages the programs haven't
//! touched for a while are squeezed, usually to a third or less, rather than the
//! computer running out. No swap on a disk: a USB stick or SSD would wear, and paging
//! to one thrashes.
//!
//! The Elm program, its workers and its audio process run in a memory cgroup of their
//! own (`ELM_CGROUP`), limited to most of the RAM and some of the swap. A loop that
//! keeps allocating (eco's native code can take over a gigabyte a second) is then
//! stopped by the kernel within seconds, as if it crashed (elm.rs restarts it and leaves
//! out the messages it was on). Without the limit it filled the RAM and the swap, and
//! the whole computer stalled, /init's hang watchdog included, until it was turned off.
//!
//! Then, every second, it reads /proc/meminfo and the Elm cgroup's memory use, and tells
//! the Elm program (`ToElm::Memory`) when memory runs low and again when it no longer
//! is: Elm shows a warning and drops its LargeData values. Low is either the whole
//! computer short (`is_low`) or the Elm cgroup near its own limit (`elm_cgroup_low`),
//! which comes first when the Elm program is what grows. The computer running low also
//! stops a native compile (build.rs), the biggest thing Elm OS runs; the quick build
//! stays. The Elm cgroup alone doesn't: the compile runs outside it. A worker the OOM killer kills anyway is
//! workers.rs's `AsyncOutOfMemory`.

use std::time::Duration;

use protocol::ToElm;

use crate::elm;

/// How much of the RAM the zram swap can hold, uncompressed.
const ZRAM_SHARE: u64 = 2;

/// The cgroup (v2) the Elm program and the processes it asks for run in (elm.rs puts
/// them there): memory.max and memory.swap.max are set at start (`elm_cgroup`).
pub const ELM_CGROUP: &str = "/sys/fs/cgroup/elm";
/// The share of the RAM the Elm cgroup may have in memory: the rest is the kernel's,
/// /init's (Mesa included), the native compile's, and the compressed swap's.
const ELM_RAM: (u64, u64) = (5, 8);
/// The share of the RAM's size the Elm cgroup may have in the swap (uncompressed).
const ELM_SWAP: (u64, u64) = (1, 4);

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

/// What the Elm cgroup uses and may use, in bytes. `used` leaves out cached files, which the
/// kernel drops when it needs the room.
#[derive(Debug, Clone, Copy, PartialEq)]
struct ElmMemory {
    used: u64,
    max: u64,
    swap_used: u64,
    swap_max: u64,
}

/// Whether the Elm cgroup is near its limit: under a tenth of its RAM left, and more than
/// half its swap in use. Once low, it stays so until a fifth is left or under a quarter of
/// the swap is used. The kernel stops its processes once both are full, so this fires well
/// before that, while dropping LargeData can still help.
///
/// The swap alone says nothing: what was swapped out in a tight moment (a native compile)
/// stays there until a program reads it again, however much RAM is free since.
fn elm_cgroup_low(memory: ElmMemory, was_low: bool) -> bool {
    let (ram_share, swap_share) = if was_low { (5, 4) } else { (10, 2) };
    let ram_low = memory.max.saturating_sub(memory.used) < memory.max / ram_share;
    let swap_low = memory.swap_max == 0 || memory.swap_used > memory.swap_max / swap_share;
    ram_low && swap_low
}

/// `ELM_CGROUP`'s memory; None without it or without its limits.
fn read_elm_memory() -> Option<ElmMemory> {
    let dir = std::path::Path::new(ELM_CGROUP);
    // A limit reads "max" when there is none: no parse.
    let read = |name: &str| -> Option<u64> { std::fs::read_to_string(dir.join(name)).ok()?.trim().parse().ok() };
    let cached = cached_files(&std::fs::read_to_string(dir.join("memory.stat")).ok()?);
    Some(ElmMemory {
        used: read("memory.current")?.saturating_sub(cached),
        max: read("memory.max")?,
        // Not there without swap support.
        swap_used: read("memory.swap.current").unwrap_or(0),
        swap_max: read("memory.swap.max").unwrap_or(0),
    })
}

/// The bytes of files kept in memory that a cgroup's memory.stat reports.
fn cached_files(stat: &str) -> u64 {
    stat.lines()
        .filter_map(|line| line.strip_prefix("active_file ").or_else(|| line.strip_prefix("inactive_file ")))
        .filter_map(|bytes| bytes.trim().parse::<u64>().ok())
        .sum()
}

/// For the System info app: the RAM the Elm program and its processes use, and may use.
pub fn elm_usage() -> Option<protocol::Usage> {
    read_elm_memory().map(|m| protocol::Usage { used: m.used >> 20, total: m.max >> 20 })
}

/// How many bytes of LargeData values the Elm program may keep in memory
/// (ECO_LARGE_DATA_RAM; the rest wait in their files): a quarter of the RAM, at least
/// 64 MiB. Generous, because when memory runs low Elm drops them all
/// (`LargeData.evict`, on `ToElm::Memory`).
pub fn large_data_ram() -> u64 {
    let total_kb = read_meminfo().map_or(0, |i| i.total);
    (total_kb * 1024 / 4).max(64 << 20)
}

/// Where the Elm program's garbage collector settings are, if `elm_cgroup` could write them
/// (ECO_HEAP_CONFIG, set by elm.rs).
pub const ELM_HEAP_CONFIG: &str = "/run/elm-heap.json";

/// eco's settings for a program that may use `ram` bytes of memory and `swap` bytes of swap.
///
/// By default eco takes it that the program has 20 GiB for the values that lived for a while,
/// and lets garbage among them grow until about 70% of them are new. The Elm program then went
/// over its limit, into the swap, with most of what it had there being garbage. So eco is told
/// the limit, and looks for that garbage whenever they take half of `ram`. A program that needs
/// more still gets it: eco stops one that needs more than its maximum, so that is all the kernel
/// lets it have.
fn heap_config(ram: u64, swap: u64) -> String {
    let mib = |bytes: u64| bytes >> 20 << 20; // eco wants whole pages
    // eco doesn't start with less than some hundred MiB for new values, so at least 1 GiB each.
    let old = mib(ram + swap).max(1 << 30);
    // Address space for new values, only reserved. eco wants at most half of the total; 4 GiB is its default.
    let nursery = old.min(4 << 30);
    format!(
        r#"{{"max_heap_size":{},"nursery_region_bytes":{nursery},"major_gc_global_pressure_fraction":{:.3}}}"#,
        old + nursery,
        (ram / 2) as f64 / old as f64
    )
}

/// Sets up the zram swap and starts watching memory, on a thread of its own.
pub fn start() {
    if !crate::sys::is_pid1() {
        // Not the computer's /init (a test run): its swap isn't ours to set up.
    } else {
        if let Err(e) = zram_swap() {
            log!("memory", "no zram swap: {e}");
        }
        if let Err(e) = elm_cgroup() {
            log!("memory", "no memory limit for the Elm program: {e}");
        }
    }
    let spawned = std::thread::Builder::new().name("memory".into()).spawn(|| {
        // The whole computer, and the Elm cgroup, each with its own hysteresis.
        let mut computer_low = false;
        let mut cgroup_low = false;
        elm::send(&ToElm::Memory { low: false });
        loop {
            std::thread::sleep(Duration::from_secs(1));
            let Some(info) = read_meminfo() else { continue };
            let was_low = computer_low || cgroup_low;
            let computer_now = is_low(info, computer_low);
            let elm_memory = read_elm_memory();
            cgroup_low = elm_memory.is_some_and(|m| elm_cgroup_low(m, cgroup_low));
            if computer_now && !computer_low {
                // Only the computer running low: the compile is outside the Elm cgroup.
                crate::build::stop_native_for_memory();
            }
            computer_low = computer_now;
            let low = computer_low || cgroup_low;
            if low != was_low {
                log!(
                    "memory",
                    "{}{}: {} MiB of {} available, swap {} of {} MiB free{}",
                    if low { "low" } else { "no longer low" },
                    if cgroup_low && !computer_low { " (the Elm program near its limit)" } else { "" },
                    info.available / 1024,
                    info.total / 1024,
                    info.swap_free / 1024,
                    info.swap_total / 1024,
                    elm_memory.map_or(String::new(), |m| format!(
                        "; the Elm program uses {} of {} MiB and {} of {} MiB of swap",
                        m.used >> 20,
                        m.max >> 20,
                        m.swap_used >> 20,
                        m.swap_max >> 20
                    ))
                );
                elm::send(&ToElm::Memory { low });
            }
        }
    });
    if let Err(e) = spawned {
        log!("memory", "couldn't start watching memory: {e}");
    }
}

/// The cgroup v2 hierarchy at /sys/fs/cgroup with the memory controller on, and in it
/// `ELM_CGROUP`, with its limits.
fn elm_cgroup() -> Result<(), String> {
    let root = std::path::Path::new("/sys/fs/cgroup");
    if !root.join("cgroup.controllers").exists() {
        let _ = std::fs::create_dir_all(root);
        // SAFETY: plain C strings.
        let r = unsafe {
            libc::mount(c"cgroup2".as_ptr(), c"/sys/fs/cgroup".as_ptr(), c"cgroup2".as_ptr(), 0, std::ptr::null())
        };
        if r != 0 {
            return Err(format!("mounting cgroup2: {}", std::io::Error::last_os_error()));
        }
    }
    std::fs::write(root.join("cgroup.subtree_control"), "+memory").map_err(|e| format!("turning on the memory controller: {e}"))?;
    let dir = std::path::Path::new(ELM_CGROUP);
    if !dir.exists() {
        std::fs::create_dir(dir).map_err(|e| format!("making {ELM_CGROUP}: {e}"))?;
    }
    let total = read_meminfo().map_or(0, |i| i.total) * 1024;
    if total == 0 {
        return Err("couldn't read the RAM's size".into());
    }
    let (ram, swap) = elm_limits(total);
    std::fs::write(dir.join("memory.max"), ram.to_string()).map_err(|e| format!("memory.max: {e}"))?;
    // Not there without swap support; the limit above holds anyway.
    let _ = std::fs::write(dir.join("memory.swap.max"), swap.to_string());
    let _ = std::fs::create_dir_all("/run");
    std::fs::write(ELM_HEAP_CONFIG, heap_config(ram, swap)).map_err(|e| format!("{ELM_HEAP_CONFIG}: {e}"))?;
    log!("memory", "the Elm program may use {} MiB of the RAM and {} MiB of swap", ram >> 20, swap >> 20);
    Ok(())
}

/// The Elm cgroup's memory.max and memory.swap.max for `total` bytes of RAM.
fn elm_limits(total: u64) -> (u64, u64) {
    (total / ELM_RAM.1 * ELM_RAM.0, total / ELM_SWAP.1 * ELM_SWAP.0)
}

/// How often the kernel has stopped a process of the Elm cgroup for going over its limit
/// (memory.events' oom_kill); None without the cgroup.
pub fn elm_oom_kills() -> Option<u64> {
    let text = std::fs::read_to_string(std::path::Path::new(ELM_CGROUP).join("memory.events")).ok()?;
    text.lines().find_map(|line| line.strip_prefix("oom_kill ")?.trim().parse().ok())
}

/// The Elm cgroup's memory limit in MiB, for saying why a program was stopped.
pub fn elm_limit_mib() -> Option<u64> {
    let text = std::fs::read_to_string(std::path::Path::new(ELM_CGROUP).join("memory.max")).ok()?;
    Some(text.trim().parse::<u64>().ok()? >> 20)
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
    fn elm_cgroup_is_low_when_both_its_ram_and_swap_are_short() {
        let memory = |used, swap_used| ElmMemory { used, max: 1000, swap_used, swap_max: 400 };
        assert!(!elm_cgroup_low(memory(950, 200), false));
        assert!(elm_cgroup_low(memory(950, 201), false));
        // Left in the swap from before, with RAM to spare.
        assert!(!elm_cgroup_low(memory(700, 400), false));
        assert!(!elm_cgroup_low(memory(700, 400), true));
        // Once low, it takes more to stop being so.
        assert!(elm_cgroup_low(memory(850, 150), true));
        assert!(!elm_cgroup_low(memory(850, 150), false));
        assert!(!elm_cgroup_low(memory(950, 100), true));
        // No swap: RAM alone decides.
        assert!(elm_cgroup_low(ElmMemory { used: 950, max: 1000, swap_used: 0, swap_max: 0 }, false));
    }

    #[test]
    fn cached_files_are_read() {
        assert_eq!(cached_files("anon 500\nfile 70\ninactive_anon 9\ninactive_file 40\nactive_file 20\n"), 60);
    }

    #[test]
    fn the_elm_program_gets_most_of_the_ram() {
        let gib = 1u64 << 30;
        assert_eq!(elm_limits(8 * gib), (5 * gib, 2 * gib));
    }

    #[test]
    fn heap_config_collects_at_half_the_limit() {
        let gib = 1 << 30;
        assert_eq!(
            heap_config(5 * gib, 2 * gib),
            r#"{"max_heap_size":11811160064,"nursery_region_bytes":4294967296,"major_gc_global_pressure_fraction":0.357}"#
        );
        // On a computer with 512 MiB of RAM, room enough for eco to start.
        assert_eq!(
            heap_config(320 << 20, 128 << 20),
            r#"{"max_heap_size":2147483648,"nursery_region_bytes":1073741824,"major_gc_global_pressure_fraction":0.156}"#
        );
    }

    #[test]
    fn swap_header_is_mkswaps() {
        let h = swap_header(64 << 20);
        assert_eq!(&h[4086..], b"SWAPSPACE2");
        assert_eq!(u32::from_ne_bytes(h[1024..1028].try_into().unwrap()), 1);
        assert_eq!(u32::from_ne_bytes(h[1028..1032].try_into().unwrap()), 16383);
    }
}
