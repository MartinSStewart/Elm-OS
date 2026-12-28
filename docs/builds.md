# Builds: versions, reproducibility and the USB stick

## Staying up to date

Nothing updates by itself: the kernel tag and the `wpa_supplicant`/`hostapd` release are
pinned in `versions.mk`, Alpine packages (Mesa, libnl, firmware) in `alpine.lock`, and Rust
crates (rustls and its CA list, `webpki-roots`, included) in `host/Cargo.lock`.
`make refresh` moves all of them to the newest versions (newest 6.12.x kernel, newest hostap
release with its checksum, newest Alpine builds, `cargo update`); the next `make` rebuilds what
changed. `make` warns when the last refresh was more than 30 days ago. Commit `versions.mk`,
`alpine.lock` and `host/Cargo.lock` after a refresh that still passes `make test`.

Alpine keeps only the newest build of each package, so after Alpine updates one, a fresh
checkout of an older commit can't download its pinned version any more and the build asks for
`make refresh`. Machines that already have the files cached keep working.

## Reproducible builds

Every build of a commit gives the same bytes on the same machine: timestamps come from the
commit's date (`SOURCE_DATE_EPOCH`; the kernel's from `REFRESHED` in `versions.mk`, so a new
commit doesn't recompile it), the kernel's build user and host are fixed, the cpio
archives have fixed owners, modes and inode numbers, the USB image's FAT and GPT IDs come from
the kernel's hash, and paths to the checkout don't end up in the output. If the commit has
uncommitted changes, the initramfs records it as `-dirty` (in `/etc/elmos/commit`), so commit
before comparing builds.

Across machines the compilers have to match too (gcc for the kernel and wpa_supplicant, Rust,
eco). `make docker` builds inside a pinned environment (`tools/build-env/Dockerfile`: Ubuntu
packages from a dated snapshot, Rust from `host/rust-toolchain.toml`, eco checked against its
SHA-256), leaving the image in `build-docker/elmos-usb.img` and printing its SHA-256. Two
machines building the same commit with `make docker` should print the same hash.

The System info app shows the start of that hash for the build that booted: on a USB stick, the
SHA-256 of the image up to the end of its boot partition, leaving out the data partition, which
changes as Elm OS saves things. `make usb` writes it to `build/elmos-usb.img.sha256` (and
`make docker` prints it). In QEMU (`make run`) it is the initramfs's, matching
`sha256sum build/initramfs-qemu.cpio`; the kernel isn't covered there.

## Booting a real PC

`make usb` builds `build/elmos-usb.img`, a UEFI image of about 10 GB, for a stick of 16 GB or
more: the boot partition, then an 8 GiB ext4 partition named "Elm OS data" where Elm OS saves its state, then a read-only
partition named "Elm OS tools" (about 600 MB) holding eco and its libraries, so the Code app
can build Elm OS again on the computer itself (host/init/src/build.rs). The kernel is its own
EFI program with the initramfs built in, so there is no bootloader, and Elm OS runs entirely
from RAM without touching the computer's disk. It needs `sfdisk`, `mkfs.vfat`, `mtools`,
`mkfs.ext4`, `patchelf` and `zstd`. The image is mostly free space, which takes no room on the
computer and isn't written to the stick. Writing the image again erases what was saved on the stick.
`make test-usb` boots the image in QEMU under UEFI (needs `ovmf`) as a check.

1. **Write the stick (this erases it).** Run `make usb-write` to list USB disks, then
   `make usb-write DEV=/dev/sdX`. The script refuses anything that isn't a whole USB disk and
   asks you to confirm the name before writing with `sudo`. It writes only what the stick
   needs (scripts/write-usb.py): not the ext4 partitions' free blocks, and not what is already
   on the stick, which it reads first. So writing a new build over an older one takes seconds,
   and the progress it shows is what has really reached the stick. What was saved before is
   gone from the new data partition, though its old bytes may stay in free blocks.
2. **Turn Secure Boot off** in the firmware setup, because the kernel isn't signed. If the
   machine uses BitLocker, have its recovery key ready first.
3. **Boot from the stick** with the one-time boot menu (F12 on Dell, Lenovo and Acer, F9 on HP,
   Esc or F8 on ASUS) and pick the `UEFI` USB entry. Press the power button to power off.

Hardware support: Intel graphics (i915) and NVIDIA graphics (nouveau, with NVIDIA's firmware for
GTX 900 to RTX 20 series cards), with the firmware framebuffer as a fallback; USB and PS/2
keyboards and mice; I2C and PS/2 touchpads; Intel wifi (AX201 firmware included, others via
`WIFI_FIRMWARE` in the `Makefile`); wired Ethernet on Intel (e1000e, igc) and Realtek (r8169)
chips. The CPU must be Haswell or newer. One image serves every machine: drivers for hardware
that isn't there just don't start. Tested on an Intel Tiger Lake laptop; `make test-usb` also
boots it as a desktop with wired Ethernet and no wifi. Extra kernel options can be baked in with `USB_CMDLINE`, for example
`make usb USB_CMDLINE="console=tty0 loglevel=7 ELMOS_RENDERER=cpu"`.
