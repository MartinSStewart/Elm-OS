#!/usr/bin/env python3
"""Installs Elm OS from the USB image onto a disk with Linux Mint on it, in QEMU, and
boots the disk without the stick (make test-install; host/init/src/install.rs).

The disk is a 16 GiB NVMe drive laid out like a dual-boot laptop's: an EFI system
partition with GRUB's files, an ext4 "Mint" partition, and free space after them. The
test opens the Install app, picks the free space, installs (taking the data along), and
checks:

  - the EFI and Mint partitions are byte for byte what they were, and so is the free
    space's neighbourhood outside the three new partitions
  - the disk has "Elm OS", "Elm OS tools" and "Elm OS data" partitions, whose ext4 file
    system was grown to fill its partition and holds the stick's snapshot and log
  - UEFI has an "Elm OS" boot entry (the firmware's variables are kept in a file)
  - with the stick gone, the firmware starts Elm OS from the disk, which uses the disk's
    data partition and says it booted from the disk's EFI partition
  - from the stick again, "Update the Elm OS on it, keeping its data" rewrites the disk's kernel and tools
    (the test spoils both first), keeps its data, migrating the save there (of version 72 of the
    Model's types, scripts/save-v72.bin), and drops its own builds of the Elm
    program; the disk then starts without the stick again
  - from the stick, picking that Elm OS in the list replaces its three partitions, in the
    same place and with none of its data; the disk starts without the stick once more

    usage: scripts/test-install.py USB-IMAGE   (a USB image whose kernel command line
           has ELMOS_TEST=1 and console=ttyS0 last, which make test-install builds)
"""

import hashlib
import json
import os
import re
import shutil
import socket
import subprocess
import sys
import tempfile
import time
import zlib

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from testfacts import Facts  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
image = sys.argv[1]
tmp = tempfile.mkdtemp(prefix="elmos-install-")
MIB = 1 << 20
disk = os.path.join(tmp, "disk.img")
qemu = None
serial_path = None


def fail(msg):
    print("FAIL:", msg)
    if serial_path and os.path.exists(serial_path):
        print("---- serial log ----")
        print(open(serial_path, errors="replace").read()[-5000:])
    if qemu and qemu.poll() is None:
        qemu.kill()
    print("(files in", tmp + ")")
    sys.exit(1)


def run(*args, **kw):
    return subprocess.run(args, check=True, capture_output=True, text=True, **kw).stdout


# ---- the disk: EFI (GRUB's files), Mint (ext4), free space

ESP = (1 * MIB, 512 * MIB)
MINT = (513 * MIB, 3 * 1024 * MIB)
with open(disk, "wb") as f:
    f.truncate(16 << 30)
run("sfdisk", "--quiet", disk, input=f"""label: gpt
start={ESP[0] // 512}, size={ESP[1] // 512}, type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name="EFI System Partition"
start={MINT[0] // 512}, size={MINT[1] // 512}, type=0FC63DAF-8483-4772-8E79-3D69D8477DE4, name="Mint"
""")
part = os.path.join(tmp, "part.img")
run("mkfs.vfat", "-C", "-F", "32", part, str(ESP[1] // 1024))
grub = os.path.join(tmp, "grubx64.efi")
open(grub, "wb").write(os.urandom(200_000))
run("mmd", "-i", part, "::/EFI", "::/EFI/ubuntu")
run("mcopy", "-i", part, grub, "::/EFI/ubuntu/grubx64.efi")
run("dd", f"if={part}", f"of={disk}", "bs=1M", f"seek={ESP[0] // MIB}", "conv=notrunc", "status=none")
os.remove(part)
home = os.path.join(tmp, "mint")
os.makedirs(os.path.join(home, "home/martin"))
open(os.path.join(home, "home/martin/notes.txt"), "w").write("Mint's files\n")
run("mkfs.ext4", "-q", "-F", "-L", "mint", "-d", home, part, f"{MINT[1] // MIB}M")
run("dd", f"if={part}", f"of={disk}", "bs=1M", f"seek={MINT[0] // MIB}", "conv=notrunc", "status=none")
os.remove(part)


def digest(start, length):
    h = hashlib.sha256()
    with open(disk, "rb") as f:
        f.seek(start)
        left = length
        while left:
            chunk = f.read(min(left, 4 * MIB))
            h.update(chunk)
            left -= len(chunk)
    return h.hexdigest()


before = {"EFI": digest(*ESP), "Mint": digest(*MINT)}

# ---- QEMU

code = next(f for f in ["/usr/share/OVMF/OVMF_CODE_4M.fd", "/usr/share/OVMF/OVMF_CODE.fd", "/usr/share/edk2/x64/OVMF_CODE.4m.fd"]
            if os.path.exists(f))
vars_path = os.path.join(tmp, "vars.fd")
shutil.copy(code.replace("CODE", "VARS"), vars_path)
accel = ["-enable-kvm", "-cpu", "host"] if os.access("/dev/kvm", os.W_OK) else ["-cpu", "max"]


def boot(with_stick, name):
    global qemu, serial_path
    serial_path = os.path.join(tmp, f"serial-{name}.log")
    qmp_path = os.path.join(tmp, f"qmp-{name}.sock")
    stick = ["-drive", f"if=none,id=stick,format=raw,file={image},snapshot=on",
             "-device", "usb-storage,bus=xhci.0,drive=stick,bootindex=0"] if with_stick else []
    qemu = subprocess.Popen(
        ["qemu-system-x86_64", *accel, "-machine", "q35", "-m", "4G", "-smp", "4",
         "-drive", f"if=pflash,format=raw,readonly=on,file={code}",
         "-drive", f"if=pflash,format=raw,file={vars_path}",
         "-device", "qemu-xhci,id=xhci", *stick,
         "-drive", f"if=none,id=disk,format=raw,file={disk}",
         # No bootindex: with one, OVMF puts QEMU's order first in BootOrder, ahead of
         # the entry the install adds.
         "-device", "nvme,serial=elmos-test,drive=disk",
         "-device", "usb-kbd", "-device", "usb-tablet", "-vga", "none", "-device", "VGA,xres=1920,yres=1080", "-display", "none",
         "-nic", "user,model=e1000e", "-no-reboot",
         "-serial", f"file:{serial_path}", "-qmp", f"unix:{qmp_path},server=on,wait=off"])
    for _ in range(100):
        if os.path.exists(qmp_path):
            break
        time.sleep(0.1)
    qmp = socket.socket(socket.AF_UNIX)
    qmp.connect(qmp_path)
    f = qmp.makefile("rw")
    f.readline()

    def cmd(name, **args):
        f.write(json.dumps({"execute": name, "arguments": args}) + "\n")
        f.flush()
        while True:
            r = json.loads(f.readline())
            if "return" in r or "error" in r:
                if "error" in r:
                    fail(f"QMP {name}: {r['error']}")
                return r["return"]

    cmd("qmp_capabilities")
    facts = Facts(lambda: open(serial_path, errors="replace").read(), fail, lambda: qemu.poll() is None)
    return cmd, facts


def log():
    return open(serial_path, errors="replace").read()


def power_off(cmd):
    cmd("system_powerdown")
    try:
        qemu.wait(timeout=60)
    except subprocess.TimeoutExpired:
        qemu.kill()
        qemu.wait()


def clicker(cmd, facts):
    screen = facts.wait("buttons", lambda b: True, "Elm OS to start", timeout=600)
    del screen
    w, h = 1920, 1080
    mode = re.findall(r"\[host\] display \S+ (\d+)x(\d+)", log())
    if mode:
        w, h = map(int, mode[-1])

    def click(label, timeout=60):
        x, y = facts.button(label, timeout)
        cmd("input-send-event", events=[
            {"type": "abs", "data": {"axis": "x", "value": int(x / w * 0x7fff)}},
            {"type": "abs", "data": {"axis": "y", "value": int(y / h * 0x7fff)}}])
        time.sleep(1)
        cmd("input-send-event", events=[{"type": "btn", "data": {"button": "left", "down": True}}])
        time.sleep(0.3)
        cmd("input-send-event", events=[{"type": "btn", "data": {"button": "left", "down": False}}])
        time.sleep(0.5)

    return click


def shot(cmd, name):
    """A screenshot in build/NAME.png, to look at (needs ImageMagick; skipped without)."""
    ppm = os.path.join(tmp, name + ".ppm")
    cmd("screendump", filename=ppm)
    time.sleep(0.5)
    if shutil.which("convert"):
        subprocess.run(["convert", ppm, f"{ROOT}/build/{name}.png"], check=False)


# ---- 1: from the stick, install into the free space

cmd, facts = boot(True, "stick")
click = clicker(cmd, facts)
# A new Model on a stick: the Install app is open and the app list closed.
facts.wait("install", lambda v: "nvme0n1" in v["disks"], "the Install app to list the NVMe disk", timeout=60)
click("Free space...")
time.sleep(2)
shot(cmd, "install-pick")
click("Install…")
time.sleep(2)
shot(cmd, "install-confirm")
click("Yes, install")
facts.wait("install", lambda v: v["status"] != "running" and v["status"] != "none", "the install to finish", timeout=1200)
result = facts.get("install")["status"]
if result != "installed":
    fail(f"the install didn't work: {result}")
print("installed from the stick")
if "[install] boot entry Boot" not in log():
    fail("no UEFI boot entry was added")
click("Restart")
try:
    qemu.wait(timeout=60)  # -no-reboot: QEMU ends where the computer would restart
except subprocess.TimeoutExpired:
    fail("the Install app's Restart button didn't restart the computer")

# ---- the disk afterwards

after = {"EFI": digest(*ESP), "Mint": digest(*MINT)}
for name in before:
    if before[name] != after[name]:
        fail(f"the {name} partition changed")
print("the EFI and Mint partitions are unchanged")
table = json.loads(run("sfdisk", "--json", disk))["partitiontable"]
names = {p.get("name"): p for p in table["partitions"]}
for want in ["EFI System Partition", "Mint", "Elm OS", "Elm OS tools", "Elm OS data"]:
    if want not in names:
        fail(f"no {want!r} partition after the install: {list(names)}")
data = names["Elm OS data"]
end = (table["lastlba"] + 1) * 512
if (data["start"] + data["size"]) * 512 < end - 2 * MIB:
    fail("the data partition doesn't reach the end of the free space")
part = os.path.join(tmp, "data.img")
run("dd", f"if={disk}", f"of={part}", "bs=512", f"skip={data['start']}", f"count={data['size']}", "conv=sparse", "status=none")
run("e2fsck", "-fn", part)
blocks = int(next(ln for ln in run("dumpe2fs", "-h", part).splitlines() if ln.startswith("Block count:")).split()[-1])
if blocks * 4096 < data["size"] * 512 - 4 * MIB:
    fail(f"the data file system wasn't grown: {blocks} blocks in a {data['size'] * 512 // MIB} MiB partition")
listing = run("debugfs", "-R", "ls -l /", part)
if " log" not in listing:
    fail(f"the data partition has no log (the data wasn't taken along):\n{listing}")
os.remove(part)
print(f"the data partition: {blocks * 4096 // MIB} MiB, with the stick's data")

# ---- 2: without the stick, from the disk

cmd, facts = boot(False, "disk")
facts.wait("install", lambda v: True, "Elm OS to start from the disk", timeout=600)
text = log()
booted = [ln for ln in text.splitlines() if "[disks] booted from" in ln]
if not booted or "booted from partition" not in booted[0] or "using nvme0n1" not in booted[0]:
    fail(f"it didn't say it booted from the disk's EFI partition: {booted}")
print("started from the disk:", booted[0].split("] ", 1)[1])
time.sleep(5)  # the disks listed (Install.fromUsbStick)
if any(b["label"] == "Install" for b in facts.get("buttons") or []):
    fail("the toolbar has an Install button on Elm OS started from the disk")
print("no Install app when started from the disk")
power_off(cmd)

# ---- 3: spoil the installed kernel and tools, mark the data, and update from the stick


def partition(name):
    table = json.loads(run("sfdisk", "--json", disk))["partitiontable"]
    p = next(p for p in table["partitions"] if p.get("name") == name)
    return p["start"] * 512, p["size"] * 512


def extract(name):
    start, size = partition(name)
    path = os.path.join(tmp, name.replace(" ", "-") + ".img")
    run("dd", f"if={disk}", f"of={path}", "bs=1M", f"skip={start // MIB}", f"count={size // MIB}", "conv=sparse", "status=none")
    return path, start


def put_back(path, start):
    """Only what changed: the partition is mostly free space."""
    with open(path, "rb") as new, open(disk, "r+b") as f:
        f.seek(start)
        while chunk := new.read(4 * MIB):
            if f.read(len(chunk)) != chunk:
                f.seek(-len(chunk), os.SEEK_CUR)
                f.write(chunk)
    os.remove(path)


esp, start = extract("Elm OS")
junk = os.path.join(tmp, "junk.efi")
# So big that the new kernel doesn't fit beside it, as on a disk from when the EFI partition was
# 256 MiB: the update has to put it in the old one's place.
with open(junk, "wb") as f:
    f.truncate(partition("Elm OS")[1] - 64 * MIB)
run("mcopy", "-o", "-i", esp, junk, "::/EFI/BOOT/BOOTX64.EFI")
put_back(esp, start)
tools_start, tools_size = partition("Elm OS tools")
with open(disk, "r+b") as f:
    f.seek(tools_start)
    f.write(b"\0" * (4 * MIB))
data_img, data_start = extract("Elm OS data")
marker = os.path.join(tmp, "marker")
open(marker, "w").write("the laptop's own data\n")
# Elm OS powers off without unmounting /data, so its journal still has to be replayed:
# debugfs writes around the journal, and the replay at the next mount would undo them.
if subprocess.run(["e2fsck", "-fy", data_img], capture_output=True).returncode > 1:
    fail("e2fsck couldn't replay the data partition's journal")
run("debugfs", "-w", "-R", "mkdir programs", data_img)
run("debugfs", "-w", "-R", f"write {marker} marker", data_img)
# A save of an older version, as frame_snapshot_with_large writes it (host/common/src/msglog.rs).
old_save = os.path.join(tmp, "old-save")
with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "save-v72.bin"), "rb") as f:
    save = f.read()
with open(old_save, "wb") as f:
    for d in [save, b""]:
        f.write(b"%d %08x %s\n" % (len(d), zlib.crc32(d), d))
for command in ["rm log", "rm snapshot", f"write {old_save} snapshot"]:
    run("debugfs", "-w", "-R", command, data_img)
run("debugfs", "-w", "-R", f"write {marker} programs/current", data_img)
if not re.search(r"\scurrent\s*$", run("debugfs", "-R", "ls -l /programs", data_img), re.M):
    fail("couldn't put a build of the Elm program on the disk's data")
put_back(data_img, data_start)
before["Elm OS data size"] = partition("Elm OS data")
print("spoiled the disk's kernel and tools, and marked its data")

cmd, facts = boot(True, "update")
click = clicker(cmd, facts)
facts.wait("install", lambda v: "nvme0n1" in v["disks"], "the Install app to list the NVMe disk", timeout=60)
click("Update the Elm OS on it, keeping its data")
time.sleep(2)
click("Update…")
time.sleep(2)
shot(cmd, "install-update-confirm")
click("Yes, update")
facts.wait("install", lambda v: v["status"] != "running" and v["status"] != "none", "the update to finish", timeout=1200)
result = facts.get("install")["status"]
if result != "installed":
    fail(f"the update didn't work: {result}")
if "[migration] migrated the saved Model" not in log():
    fail("the update didn't migrate the disk's save")
print("updated from the stick, with the disk's save migrated")
power_off(cmd)

after = {"EFI": digest(*ESP), "Mint": digest(*MINT)}
for name in ["EFI", "Mint"]:
    if before[name] != after[name]:
        fail(f"the update changed the {name} partition")
if partition("Elm OS data") != before["Elm OS data size"]:
    fail("the update moved the data partition")
data_img, _ = extract("Elm OS data")
if "the laptop's own data" not in run("debugfs", "-R", "cat marker", data_img):
    fail("the update lost the disk's data")
listing = run("debugfs", "-R", "ls -l /programs", data_img)
if re.search(r"\scurrent\s*$", listing, re.M):
    fail(f"the update kept the disk's own build of the Elm program:\n{listing}")
run("e2fsck", "-fn", data_img)
os.remove(data_img)
print("the update kept the data and the EFI and Mint partitions")

# ---- 4: without the stick again

cmd, facts = boot(False, "disk-updated")
facts.wait("install", lambda v: True, "Elm OS to start from the updated disk", timeout=600)
booted = [ln for ln in log().splitlines() if "[disks] booted from" in ln]
if not booted or "booted from partition" not in booted[0] or "using nvme0n1" not in booted[0]:
    fail(f"the updated disk didn't start Elm OS: {booted}")
if "[migration] the saved Model is" in log():
    fail("the updated disk's save still had to be migrated")
# A draft build can't read what the migration gives (it has types with no migration yet).
if "elmos-draft-build" not in open("build/wire/src/ElmOs.elm").read():
    facts.wait("calculator", lambda text: text == "hello from 72", "the calculator to have the old save's text", timeout=120)
print("started from the updated disk")
power_off(cmd)

# ---- 5: from the stick, replace that Elm OS, all three partitions as one

old_start = min(partition(n)[0] for n in ["Elm OS", "Elm OS tools", "Elm OS data"])
old_end = sum(partition("Elm OS data"))
cmd, facts = boot(True, "replace")
click = clicker(cmd, facts)
facts.wait("install", lambda v: "nvme0n1" in v["disks"], "the Install app to list the NVMe disk", timeout=60)
click("Elm OS (partitions 3, 4 and 5)...")
time.sleep(2)
click("Install…")
time.sleep(2)
shot(cmd, "install-replace-confirm")
click("Yes, erase and install")
facts.wait("install", lambda v: v["status"] != "running" and v["status"] != "none", "the install to finish", timeout=1200)
result = facts.get("install")["status"]
if result != "installed":
    fail(f"replacing the Elm OS didn't work: {result}")
power_off(cmd)

for name, where in [("EFI", ESP), ("Mint", MINT)]:
    if before[name] != digest(*where):
        fail(f"replacing the Elm OS changed the {name} partition")
names = [p.get("name") for p in json.loads(run("sfdisk", "--json", disk))["partitiontable"]["partitions"]]
if sorted(names) != sorted(["EFI System Partition", "Mint", "Elm OS", "Elm OS tools", "Elm OS data"]):
    fail(f"the partitions after replacing the Elm OS: {names}")
if (partition("Elm OS")[0], sum(partition("Elm OS data"))) != (old_start, old_end):
    fail("the new Elm OS isn't where the old one was")
data_img, _ = extract("Elm OS data")
if re.search(r"\smarker\s*$", run("debugfs", "-R", "ls -l /", data_img), re.M):
    fail("the old Elm OS's data is still there")
run("e2fsck", "-fn", data_img)
os.remove(data_img)
print("replaced the Elm OS on the disk, leaving the EFI and Mint partitions")

cmd, facts = boot(False, "disk-replaced")
facts.wait("install", lambda v: True, "Elm OS to start from the replaced disk", timeout=600)
print("started from the replaced disk")
power_off(cmd)
shutil.rmtree(tmp)
print("PASS")
