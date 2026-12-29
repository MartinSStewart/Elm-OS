//! Which of the kernel's two drivers a laptop's sound goes through.
//!
//! Tiger Lake laptops with built-in (digital) microphones need SOF for those: a driver that runs
//! firmware of Intel's on the sound chip, which then also plays all sound. The older driver,
//! snd_hda_intel, plays on them too, only without the microphones.
//!
//! The kernel always starts with the older one (snd_hda_intel.dmic_detect=0, in the Makefile).
//! The host moves the chip to SOF when the program says so (`Effect::SoundDriver`), and back when
//! SOF doesn't get sound to work (audio.rs) or the program says that. It takes no restart. Every
//! other computer stays with the older driver.

use std::io;
use std::path::Path;

/// Tiger Lake's sound chips, as PCI knows them (vendor, device): of laptops, and of larger ones.
const SOF_CHIPS: [(&str, &str); 2] = [("0x8086", "0xa0c8"), ("0x8086", "0x43c8")];
const SOF: &str = "sof-audio-pci-intel-tgl";
const OLDER: &str = "snd_hda_intel";

/// Whether there is a sound chip that the older driver could take over.
pub fn can_use_older() -> bool {
    chip().is_some_and(|(_, driver)| driver.as_deref() != Some(OLDER))
}

/// The PCI address of a sound chip that SOF is for, and the driver that has it.
fn chip() -> Option<(String, Option<String>)> {
    std::fs::read_dir("/sys/bus/pci/devices").ok()?.flatten().find_map(|entry| {
        let read = |name: &str| std::fs::read_to_string(entry.path().join(name)).unwrap_or_default();
        let id = (read("vendor"), read("device"));
        if !SOF_CHIPS.contains(&(id.0.trim(), id.1.trim())) {
            return None;
        }
        let driver = std::fs::read_link(entry.path().join("driver")).ok();
        let driver = driver.and_then(|d| Some(d.file_name()?.to_str()?.to_string()));
        Some((entry.file_name().into_string().ok()?, driver))
    })
}

/// Moves the sound chip to the older driver, or to SOF. False if it has that one already, there is
/// no such chip, or it failed; if SOF refuses the chip, the older driver has it again.
pub fn use_older(older: bool) -> bool {
    let (to, other) = if older { (OLDER, SOF) } else { (SOF, OLDER) };
    let (chip, from) = match chip() {
        Some((chip, from)) if from.as_deref() != Some(to) => (chip, from),
        _ => return false,
    };
    log!("audio", "moving the sound chip {chip} to {to}");
    // Taking it from its driver waits until nothing has its files open, which ends by itself:
    // reading and writing them fails from then on.
    let result = from.map_or(Ok(()), |from| tell(&from, "unbind", &chip)).and_then(|()| tell(to, "bind", &chip));
    let Err(e) = result else { return true };
    // SOF only takes the chip if the computer says that it has such microphones.
    log!("audio", "{to} didn't take the sound chip: {e}");
    if !older {
        if let Err(e) = tell(other, "bind", &chip) {
            log!("audio", "{other} didn't take the sound chip back: {e}");
        }
    }
    false
}

fn tell(driver: &str, what: &str, chip: &str) -> io::Result<()> {
    std::fs::write(Path::new("/sys/bus/pci/drivers").join(driver).join(what), chip)
}
