#!/bin/sh
# Build a USB stick image that a PC's UEFI firmware can boot: a GPT disk with an
# EFI system partition (FAT32) holding EFI/BOOT/BOOTX64.EFI, then the "Elm OS data"
# partition (ext4, scripts/make-data-fs.sh), where Elm OS keeps what it saves, then
# the "Elm OS tools" partition (TOOLS.fs, scripts/make-tools-fs.sh: eco, to build
# the Elm program again from the Code app's edits). No root needed.
#
#   usage: scripts/make-usb-image.sh BOOTX64.EFI TOOLS.fs OUT.img
#
# Also writes OUT.img.map, the parts of the image a stick needs (scripts/usb-image-map.py),
# and OUT.img.sha256: the SHA-256 of the image up to the end of the EFI
# system partition, which is what the System info app shows (the data partition after
# it changes as soon as Elm OS runs).
set -eu
efi=$1 tools=$2 img=$3
tmp=$img.esp

# Room for the kernel plus some slack, and at least 36 MiB: FAT32 needs 65525
# clusters, which with 512-byte clusters is a little over 32 MiB.
efi_mib=$(( ($(stat -c %s "$efi") + 1048575) / 1048576 ))
esp_mib=$(( efi_mib + 4 ))
[ "$esp_mib" -lt 36 ] && esp_mib=36

# Same input, same image: the FAT volume ID and the GPT's disk and partition IDs come
# from the kernel's hash instead of being random, and file times are SOURCE_DATE_EPOCH
# (the commit's time, from the Makefile), which mkfs.vfat and mtools both honour.
hash=$(sha256sum "$efi" | cut -c1-64)
guid() { echo "$1" | sed 's/^\(.\{8\}\)\(.\{4\}\)\(.\{4\}\)\(.\{4\}\)\(.\{12\}\).*/\1-\2-\3-\4-\5/'; }
# FAT stores local times, so pin the time zone too.
export SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-0}" TZ=UTC

# Room for the Model, its log, saved files and two builds of the Elm program, of up to 2 GiB
# each (update.rs's MAX_PROGRAM; about 500 MiB in December 2026): an update downloads the new
# build beside the one running, and a Code app build sits beside the deployed one. An
# install starts as a copy of this, so it is also the least space one takes. The whole image
# has to fit a 16 GB stick. It is sparse, and scripts/write-usb.py skips the free space.
data_mib=8192
tools_mib=$(( ($(stat -c %s "$tools") + 1048575) / 1048576 ))

rm -f "$tmp" "$img" "$img.map"
mkfs.vfat -C -F 32 -S 512 -s 1 -n ELMOS --invariant -i "$(echo "$hash" | cut -c1-8)" \
    "$tmp" $(( esp_mib * 1024 )) >/dev/null
mmd -i "$tmp" ::/EFI ::/EFI/BOOT
mcopy -i "$tmp" "$efi" ::/EFI/BOOT/BOOTX64.EFI

# 1 MiB in front for the GPT, 1 MiB at the end for its backup copy.
truncate -s $(( esp_mib + data_mib + tools_mib + 2 ))M "$img"
sfdisk --quiet "$img" <<SFDISK
label: gpt
label-id: $(guid "$(echo "$hash" | cut -c1-32)")
start=2048, uuid=$(guid "$(echo "$hash" | cut -c33-64)"), size=$(( esp_mib * 2048 )), type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name="Elm OS"
start=$(( 2048 + esp_mib * 2048 )), uuid=6C6D6F73-6461-4000-8000-000000000002, size=$(( data_mib * 2048 )), type=0FC63DAF-8483-4772-8E79-3D69D8477DE4, name="Elm OS data"
start=$(( 2048 + (esp_mib + data_mib) * 2048 )), uuid=6C6D6F73-6461-4000-8000-000000000003, size=$(( tools_mib * 2048 )), type=0FC63DAF-8483-4772-8E79-3D69D8477DE4, name="Elm OS tools"
SFDISK
dd if="$tmp" of="$img" bs=1M seek=1 conv=notrunc,sparse status=none
rm -f "$tmp"
"$(dirname "$0")/make-data-fs.sh" "$tmp" "$data_mib"
dd if="$tmp" of="$img" bs=1M seek=$(( 1 + esp_mib )) conv=notrunc,sparse status=none
dd if="$tools" of="$img" bs=1M seek=$(( 1 + esp_mib + data_mib )) conv=notrunc,sparse status=none
# Which parts scripts/write-usb.py has to write: not the ext4 partitions' free blocks.
python3 -I "$(dirname "$0")/usb-image-map.py" "$img" "$img.map" \
    $(( (1 + esp_mib) * 1048576 )):"$tmp" $(( (1 + esp_mib + data_mib) * 1048576 )):"$tools"
rm -f "$tmp"
head -c $(( (1 + esp_mib) * 1048576 )) "$img" | sha256sum | cut -c1-64 > "$img.sha256"
echo "$img: $(( esp_mib + data_mib + tools_mib + 2 )) MiB, boot part sha256 $(cat "$img.sha256")"
