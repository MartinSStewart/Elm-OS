"""Check that a save of older types comes along to a newer Elm OS (host/init/src/migration.rs),
in QEMU with build/tools-qemu.img as the tools disk, on a copy of build/data-empty.img:

  1. The disk has a save of version 72 of the Model's types (scripts/save-v72.bin: every text in it
     is "hello from 72", and the rest is empty), as after flashing a newer USB stick. The
     host must compile the migration from that version, run it, and start Elm with the Model:
     the calculator shows that text. (A draft build, whose types have no migration yet, can't
     read what it gives, so then only the host's part is checked.)
  2. A switch to a build of other types whose migration fails: the host must go back to the build
     before, with the Model as it was.

    python3 scripts/test-migration.py      (make test-migration)
"""
import json, os, re, subprocess, sys, tempfile, time, zlib

from testfacts import Facts

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEXT = "hello from 72"
tmp = tempfile.mkdtemp()
disk = os.path.join(tmp, "data.img")
part = os.path.join(tmp, "part.img")
subprocess.run(["cp", "--sparse=always", f"{ROOT}/build/data-empty.img", disk], check=True)
accel = ["-enable-kvm", "-cpu", "host"] if os.access("/dev/kvm", os.W_OK) else ["-cpu", "max"]
draft = "elmos-draft-build" in open(f"{ROOT}/build/wire/src/ElmOs.elm").read()
qemu = None
serial_path = None
boots = 0


def serial():
    return open(serial_path, errors="replace").read() if serial_path and os.path.exists(serial_path) else ""


def fail(msg):
    print("FAIL:", msg)
    print("---- serial log ----")
    print(serial()[-4000:])
    if qemu and qemu.poll() is None:
        qemu.kill()
    sys.exit(1)


def wait_for(text, timeout):
    end = time.time() + timeout
    while text not in serial():
        if time.time() > end:
            fail(f"timed out waiting for {text!r}")
        if qemu.poll() is not None:
            fail(f"QEMU exited while waiting for {text!r}")
        time.sleep(0.5)


def boot():
    global qemu, serial_path, boots
    boots += 1
    serial_path = os.path.join(tmp, f"serial{boots}.log")
    qemu = subprocess.Popen(
        ["qemu-system-x86_64", *accel, "-m", "4G", "-smp", "2",
         "-kernel", f"{ROOT}/build/bzImage", "-initrd", f"{ROOT}/build/initramfs-qemu.cpio",
         "-drive", f"if=virtio,format=raw,file={disk}",
         "-drive", f"if=virtio,format=raw,readonly=on,file={ROOT}/build/tools-qemu.img", "-nic", "none",
         "-append", "console=ttyS0 loglevel=4 ELMOS_CURSOR=software ELMOS_TEST=1",
         "-vga", "none", "-device", "virtio-gpu-pci,xres=1920,yres=1080", "-display", "none",
         "-no-reboot", "-serial", f"file:{serial_path}"])


def stop():
    qemu.kill()
    qemu.wait()


def write_files(commands):
    """Runs debugfs commands on the data partition (with its journal replayed first)."""
    size = os.path.getsize(disk) // 2**20 - 2
    subprocess.run(["dd", f"if={disk}", f"of={part}", "bs=1M", "skip=1", f"count={size}", "conv=sparse", "status=none"], check=True)
    subprocess.run(["e2fsck", "-fy", part], capture_output=True)
    for c in commands:
        subprocess.run(["debugfs", "-w", "-R", c, part], check=True, capture_output=True)
    subprocess.run(["dd", f"if={part}", f"of={disk}", "bs=1M", "seek=1", "conv=notrunc", "status=none"], check=True)


def scratch(name, data):
    path = os.path.join(tmp, name)
    open(path, "wb").write(data)
    return path


facts = Facts(serial, fail, lambda: qemu.poll() is None)

# ---- 1. a newer image on a disk with an older save

save = open(f"{ROOT}/scripts/save-v72.bin", "rb").read()
# As frame_snapshot_with_large writes it (host/common/src/msglog.rs).
framed = b"".join(b"%d %08x %s\n" % (len(d), zlib.crc32(d), d) for d in [save, b""])
write_files([f"write {scratch('snapshot', framed)} snapshot"])
boot()
wait_for("[migration] the saved Model is version 72's", 300)
wait_for("[migration] compiled the migration from", 1200)
wait_for("[migration] migrated the saved Model", 300)
wait_for("[boot] first frame", 300)
for line in re.findall(r"\[migration\] (?:compiled|migrated).*", serial()):
    print("  " + line.strip())
if draft:
    print("the host migrated a save of version 72 (a draft build can't read what it gives: not checked)")
else:
    facts.wait("calculator", lambda text: text == TEXT, "the calculator to have the text of the version 72 save")
    if "starting afresh" in serial():
        fail("Elm started afresh")
    print("a save of version 72 came along to this build")

# ---- 2. a migration that fails

time.sleep(5)
stop()
version = int(open(f"{ROOT}/build/model-version").read())
manifest = {"commit": "f" * 40, "hostVersion": open(f"{ROOT}/build/host-version").read().strip(),
            "modelVersion": version, "modelStructure": f"{version}\nstructure;other\n"}
write_files(["mkdir programs", "mkdir programs/bad", f"write {ROOT}/build/elm programs/bad/elm", "sif programs/bad/elm mode 0100755",
             f"write {scratch('manifest.json', json.dumps(manifest).encode())} programs/bad/manifest.json",
             f"write {scratch('migration.js', b'throw new Error(`made to fail`)')} programs/bad/migration.js",
             f"write {scratch('next', b'bad' + bytes([10]))} programs/next"])
boot()
wait_for("the saved Model couldn't be migrated for build bad", 300)
if "[migration] the saved Model is" in serial():
    fail("the save wasn't kept migrated: this boot migrated it again")
failed = serial().index("the saved Model couldn't be migrated for build bad")
if "made to fail" not in serial():
    fail("the host doesn't say how the migration failed")
if "[host] running build bad" in serial():
    fail("the host started the build whose migration failed")
if not draft:
    facts.wait("calculator", lambda text: text == TEXT, "the build before to have the text again", 300, since=failed)
else:
    facts.wait("calculator", lambda text: True, "the build before to start again", 300, since=failed)
if "starting afresh" in serial() or "[host] switched to build bad" in serial():
    fail("the build before didn't carry on with its Model")
stop()
print("a migration that failed: back to the build before, with the Model")
print("PASS")
