#!/bin/sh
# Boot Elm OS in a QEMU window. Kernel log and host messages go to this terminal.
# Close the window, or press Ctrl-A X in the terminal, to quit.
#
# By default the guest gets a virtio GPU with virgl, so the GPU renderer draws
# with your real graphics card. QEMU_GPU=0 gives it a plain framebuffer instead,
# and Elm OS falls back to drawing on the CPU.
#
# The screen is 1920 x 1080, the size Elm OS is designed for; QEMU_RES=3840x2160 makes it
# 4K, which gets the 2x UI (so the same 1920 x 1080 UI pixels). `make run QEMU_RES=...`
# works too. QEMU_HEADS=2 gives the
# virtio GPU two displays (QEMU shows the second in a window or tab of its own), which
# Elm OS puts side by side, the first on the left. The mouse is QEMU's tablet, which
# Elm OS spreads across both displays, so in QEMU's windows it lands in the wrong place;
# use the toolbar of the display the pointer is on.
#
# The guest gets two simulated wifi radios (mac80211_hwsim) and QEMU's user-mode
# network; Elm OS runs a test access point on one radio, bridged to that network
# ("Elm OS test network", password is "password"), and shows the other to Elm.
#
# build/data-qemu.img is its data disk (make run makes it), where Elm OS keeps its
# Model, so what you did comes back next time (elm/src/Persist.elm). Delete it to
# start afresh. QEMU_DATA=<file> uses another (make run does, for a draft build:
# see check-migration in the Makefile). The USB image has its own data partition, but --usb opens the image
# read-only, so there nothing is kept from one run to the next.
#
# build/tools-qemu.img (make run makes it) is the "Elm OS tools" disk, read-only, so the
# Code app's "Build and run" can compile Elm OS inside QEMU (host/init/src/build.rs). That
# needs the 4 GB of memory the guest gets; without KVM the compile takes many minutes.
#
# retain_initrd keeps the initramfs readable (/sys/firmware/initrd), so the debug
# overlay can show its SHA-256, to compare with `sha256sum build/initramfs-qemu.cpio`.
#
# Sound: an Intel HD Audio card, played through your desktop's sound server (PulseAudio,
# or PipeWire's PulseAudio socket), else ALSA. QEMU_AUDIO=pipewire|alsa|none picks.
#
# --usb boots build/elmos-usb.img instead, the way a PC boots the USB stick: UEFI
# firmware (OVMF), the image as a USB disk, USB keyboard and mouse, only the
# firmware's framebuffer for a display, and like a desktop, wired Ethernet (an Intel
# e1000e card on QEMU's user-mode network) and no wifi. The image is opened read-only.
#
# --install (make run-install) boots build/elmos-usb-draft.img the same way, next to an
# NVMe disk to install on, build/install-disk.img (16 GB, empty at first, kept). The
# firmware's variables are kept too (build/install-vars.fd), so the boot entry the
# installer adds is there next time. STICK=0 leaves the stick out, to boot that disk.
set -e
cd "$(dirname "$0")/.."
# eco builds for x86-64-v3 (AVX2), so the emulated CPU must have it.
ACCEL="-cpu max"
[ -w /dev/kvm ] && ACCEL="-enable-kvm -cpu host"
# QEMU's control socket, which `make paste` (scripts/qemu-paste.py) types through.
QMP="-qmp unix:build/qemu-qmp.sock,server=on,wait=off"
AUDIO_DRIVER="${QEMU_AUDIO:-}"
if [ -z "$AUDIO_DRIVER" ]; then
  if [ -S "${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/pulse/native" ]; then AUDIO_DRIVER=pa; else AUDIO_DRIVER=alsa; fi
fi
SOUND="-audiodev $AUDIO_DRIVER,id=snd0 -device intel-hda -device hda-output,audiodev=snd0"

RES="${QEMU_RES:-1920x1080}"
# The firmware takes its framebuffer's size from here (the display's EDID); OVMF falls
# back to 1280x800 for 4K, so --usb and --install can't try that.
VGA="VGA,xres=${RES%x*},yres=${RES#*x},vgamem_mb=64"

if [ "$1" = --install ]; then
  shift
  CODE=""
  for f in /usr/share/OVMF/OVMF_CODE_4M.fd /usr/share/OVMF/OVMF_CODE.fd /usr/share/edk2/x64/OVMF_CODE.4m.fd /usr/share/edk2/x64/OVMF_CODE.fd; do
    [ -f "$f" ] && CODE=$f && break
  done
  [ -n "$CODE" ] || { echo "No UEFI firmware (OVMF_CODE) for QEMU found. Install it with: sudo apt install ovmf"; exit 1; }
  VARS=$(echo "$CODE" | sed 's/CODE/VARS/')
  [ -f build/install-vars.fd ] || cp "$VARS" build/install-vars.fd
  [ -f build/install-disk.img ] || truncate -s 16G build/install-disk.img
  STICK_OPTS=""
  [ "${STICK:-1}" = 1 ] && STICK_OPTS="-drive if=none,id=stick,format=raw,file=build/elmos-usb-draft.img,snapshot=on -device usb-storage,bus=xhci.0,drive=stick,bootindex=0"
  # No bootindex on the disk: OVMF would put QEMU's order ahead of the installer's boot entry.
  exec qemu-system-x86_64 $ACCEL -machine q35 -m 4G -smp 4 \
    -drive if=pflash,format=raw,readonly=on,file="$CODE" -drive if=pflash,format=raw,file=build/install-vars.fd \
    -device qemu-xhci,id=xhci $STICK_OPTS \
    -drive if=none,id=disk,format=raw,file=build/install-disk.img -device nvme,serial=elmos-disk,drive=disk \
    -device usb-kbd -device usb-tablet -vga none -device "$VGA" -nic user,model=e1000e \
    $SOUND -display "${QEMU_DISPLAY:-gtk}" -serial mon:stdio -no-reboot $QMP "$@"
fi
if [ "$1" = --usb ]; then
  shift
  OVMF=""
  for f in /usr/share/ovmf/OVMF.fd /usr/share/qemu/OVMF.fd /usr/share/edk2/x64/OVMF.fd /usr/share/edk2-ovmf/x64/OVMF.fd; do
    [ -f "$f" ] && OVMF=$f && break
  done
  [ -n "$OVMF" ] || { echo "No UEFI firmware for QEMU found. Install it with: sudo apt install ovmf"; exit 1; }
  exec qemu-system-x86_64 $ACCEL -machine q35 -m 2G -smp 2 -bios "$OVMF" \
    -drive if=none,id=stick,format=raw,file=build/elmos-usb.img,snapshot=on \
    -device qemu-xhci -device usb-storage,drive=stick,bootindex=0 \
    -device usb-kbd -device usb-tablet -vga none -device "$VGA" -nic user,model=e1000e \
    $SOUND -display "${QEMU_DISPLAY:-gtk}" -serial mon:stdio -no-reboot $QMP "$@"
fi
XRES="xres=${RES%x*},yres=${RES#*x},max_outputs=${QEMU_HEADS:-1}"
if [ "${QEMU_GPU:-1}" = 1 ]; then
  GPU="-device virtio-gpu-gl-pci,$XRES"
  # SDL rather than GTK: QEMU's GTK window stays black with virgl on NVIDIA's driver.
  DISPLAY_OPT="${QEMU_DISPLAY:-sdl,gl=on}"
else
  GPU="-device virtio-gpu-pci,$XRES"
  DISPLAY_OPT="${QEMU_DISPLAY:-gtk}"
fi
TOOLS=
[ -f build/tools-qemu.img ] && TOOLS="-drive if=virtio,format=raw,readonly=on,file=build/tools-qemu.img"
exec qemu-system-x86_64 $ACCEL -m 4G -smp 4 \
  -kernel build/bzImage -initrd build/initramfs-qemu.cpio \
  -nic user,model=virtio-net-pci \
  -drive if=virtio,format=raw,file="${QEMU_DATA:-build/data-qemu.img}" $TOOLS \
  -append "console=ttyS0 quiet retain_initrd" \
  -vga none $GPU -device virtio-keyboard-pci -device virtio-tablet-pci \
  $SOUND -display "$DISPLAY_OPT" -serial mon:stdio -no-reboot $QMP "$@"
