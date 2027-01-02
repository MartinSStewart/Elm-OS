"""Check that Elm OS can build its own Elm program again from the Code app's edits and
switch to the new build without restarting (host/init/src/build.rs, elm/src/Code.elm),
in QEMU, on an empty 4 GiB data disk with build/tools-qemu.img as the tools disk:

  1. In the Code app, add a variant to Sprite.Decoration, which the Model holds (and
     which nothing matches on without a wildcard, so the program still compiles),
     and press "Build and run": the host must stop at "Checking the Model's types",
     before compiling anything, and hand the Code app a migration from the running
     build's types (Evergreen.Migrate.Local, tools/wire's --freeze-local), which it
     saves among its modules.
  2. Build again: the migration has no hole (a new variant needs none), so the host
     compiles Elm OS with it (slow without KVM: eco under QEMU's emulated CPU), first
     the quick build, then the native one, installs each as local-..., and switches to
     it. The quick build must have read the Model through the migration (Persist's
     note), and still have Sprite and the migration saved.
  3. Power cut while the native build compiles: the next boot must run the quick
     build again (programs/current names it, and /init mounts the tools partition
     for Node), with the Model, not the build before it, which can't read it.
  4. A comment added to Sprite, and Build and run again: the quick build, then the
     native one, which must still have Sprite saved; programs/current must name it.

Like test-switch.py it reads the facts Elm writes with ELMOS_TEST=1
(scripts/testfacts.py), not the screen.

    python3 scripts/test-build.py      (make test-build)
"""
import json, os, re, shutil, socket, subprocess, sys, tempfile, time

from testfacts import Facts

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
tmp = tempfile.mkdtemp()
disk = os.path.join(tmp, "data.img")
# Like build/data-empty.img: room for the new build beside the old one.
subprocess.run([f"{ROOT}/scripts/make-data-image.sh", disk, "4096"], check=True)
kvm = os.access("/dev/kvm", os.W_OK)
accel = ["-enable-kvm", "-cpu", "host"] if kvm else ["-cpu", "max"]
# Compiling takes about 2 minutes on a real CPU, and many times that emulated.
COMPILE_MINUTES = 15 if kvm else 120
qemu = None
boots = 0
serial_path = os.path.join(tmp, "serial.log")
qmp_path = os.path.join(tmp, "qmp.sock")
f = None
w = h = 0


def fail(msg):
    print("FAIL:", msg)
    if os.path.exists(serial_path):
        print("---- the host's lines in the serial log ----")
        for line in open(serial_path, errors="replace").read().splitlines():
            if line.startswith(("[host] running", "[host] switch", "[host] build", "[build]", "[host] not ",
                                "[host] couldn't", "[elm]")) and "test buttons" not in line:
                print(line[:400])
    if qemu and qemu.poll() is None:
        try:
            f.write(json.dumps({"execute": "screendump", "arguments": {"filename": "/tmp/test-build-fail.ppm"}}) + "\n")
            f.flush()
            time.sleep(3)
        except Exception:
            pass
        qemu.kill()
    sys.exit(1)


def serial():
    return open(serial_path, errors="replace").read() if os.path.exists(serial_path) else ""


def wait_for(text, timeout=180, since=0):
    end = time.time() + timeout
    while text not in serial()[since:]:
        if qemu.poll() is not None:
            fail(f"QEMU exited while waiting for {text!r}")
        if time.time() > end:
            fail(f"timed out waiting for {text!r}")
        time.sleep(0.5)


def cmd(name, **args):
    f.write(json.dumps({"execute": name, "arguments": args}) + "\n")
    f.flush()
    while True:
        r = json.loads(f.readline())
        if "return" in r or "error" in r:
            if "error" in r:
                fail(f"QMP {name}: {r['error']}")
            return r["return"]


facts = Facts(serial, fail, lambda: qemu.poll() is None)


def move(x, y):
    cmd("input-send-event", events=[
        {"type": "abs", "data": {"axis": "x", "value": int(x / w * 0x7fff)}},
        {"type": "abs", "data": {"axis": "y", "value": int(y / h * 0x7fff)}}])
    facts.wait("pointer", lambda p: abs(p[0] - x) <= 1 and abs(p[1] - y) <= 1, f"the pointer at {x},{y}")


def press(label, timeout=30):
    x, y = facts.button(label, timeout)
    move(x, y)
    cmd("input-send-event", events=[{"type": "btn", "data": {"button": "left", "down": True}}])
    time.sleep(0.3)
    cmd("input-send-event", events=[{"type": "btn", "data": {"button": "left", "down": False}}])
    time.sleep(0.5)


def keys(*qcodes):
    cmd("send-key", keys=[{"type": "qcode", "data": q} for q in qcodes])
    time.sleep(0.2)


QCODES = {" ": ["spc"], "|": ["shift", "backslash"], "-": ["minus"], "\n": ["ret"]}


def type_text(text):
    for ch in text:
        if ch in QCODES:
            keys(*QCODES[ch])
        elif ch.isupper():
            keys("shift", ch.lower())
        else:
            keys(ch)


def focused_text():
    for b in facts.get("buttons") or []:
        if b["textBox"] and b["focused"]:
            return b["label"]
    return None


def type_checked(text):
    """type_text, but each key is sent again (up to 3 times) until the focused text box
    shows it, and the text must end with what was typed: the cursor was at its end."""
    start = focused_text()
    for ch in text:
        before = focused_text()
        for _ in range(3):
            type_text(ch)
            end = time.time() + 120
            while time.time() < end and focused_text() == before:
                time.sleep(0.2)
            if focused_text() != before:
                break
        else:
            fail(f"typing {ch!r} never reached the text box")
    # (Enter may indent the next line, so only the start is compared.)
    if not focused_text().startswith(start + text):
        fail(f"the text box doesn't end with {text!r}: {focused_text()[-80:]!r}")


def settled():
    """Waits for the buttons an unsaved change brings (Save, Commit): they move the others."""
    facts.wait("buttons", lambda bs: any(b["label"] == "Commit" for b in bs), "the Commit button", timeout=1200)
    time.sleep(1)


def code_fact(check, what, timeout=60, since=0):
    return facts.wait("code", check, what, timeout=timeout, since=since)


def scroll_to(label):
    """Scrolls the Code app's list of modules (under the pointer, over "AesGcm", a module with no submodules) down
    until the module button `label` shows."""
    x, y = facts.button("AesGcm")
    move(x, y)
    for _ in range(200):
        if any(not b["textBox"] and b["label"] == label for b in facts.get("buttons") or []):
            # Until the scrolling (with momentum) stops: the button stays put.
            last = None
            for _ in range(60):
                time.sleep(1)
                now = facts.button(label)
                if now == last:
                    return
                last = now
            fail(f"the list of modules never stopped scrolling")
        cmd("input-send-event", events=[{"type": "btn", "data": {"button": "wheel-down", "down": True}}])
        cmd("input-send-event", events=[{"type": "btn", "data": {"button": "wheel-down", "down": False}}])
        time.sleep(0.5)
    fail(f"scrolling the list of modules never showed {label}")


def wait_idle():
    """Opening a module starts a type check; under QEMU's emulated CPU, keys sent while
    the guest is that busy can be lost (virtio-input drops what the guest hasn't taken),
    so keys wait for it and each one is checked (type_checked)."""
    facts.wait("typecheck", lambda t: t is not None and "problems" in t, "the type check to finish", timeout=600)
    time.sleep(2)


def open_module(name):
    """Opens the module `name` with the search over the modules (Shift twice): at about a
    frame a second without KVM, the scrolled tree of modules moves under the pointer.
    The search needs the focus in the code, so first AesGcm (at the top of the tree)."""
    if (facts.get("code") or {}).get("module") != name:
        # A click can be lost while frames take seconds, as keys can.
        for _ in range(5):
            press("AesGcm")
            end = time.time() + 120
            while time.time() < end and facts.get("code")["module"] != "AesGcm":
                time.sleep(0.5)
            if facts.get("code")["module"] == "AesGcm":
                break
        else:
            fail("clicking AesGcm never opened it")
    facts.wait("buttons", lambda bs: any(b["textBox"] and b["focused"] for b in bs), "the code to have the focus")
    wait_idle()
    if facts.get("code")["module"] == name:
        return
    for _ in range(5):
        keys("shift")
        keys("shift")
        try_until = time.time() + 120
        while time.time() < try_until and focused_text() != "":
            time.sleep(0.5)
        if focused_text() == "":
            break
    else:
        fail("Shift twice never showed the search over the modules")
    type_checked(name)
    time.sleep(3)
    keys("ret")
    code_fact(lambda c: c["module"] == name, f"{name} to be open", timeout=600)


def add_decoration():
    """Opens Sprite and, with the find bar, replaces "| Strikethrough" (Decoration's last
    variant) with "| Strikethrough | Extra"."""
    replace_in_sprite("| Strikethrough", "| Strikethrough | Extra", "    | Strikethrough | Extra\n")


def replace_in_sprite(find, replacement, expect):
    """Opens Sprite and replaces `find` with `replacement` with the find bar, until the
    text has `expect`."""
    open_module("Sprite")
    facts.wait("buttons", lambda bs: any(b["textBox"] and b["focused"] for b in bs), "the code to have the focus")
    wait_idle()
    keys("ctrl", "f")
    facts.wait("buttons", lambda bs: any(b["textBox"] and b["focused"] and b["label"] == "" for b in bs),
               "the find box to have the focus")
    type_checked(find)
    x, y = facts.button("", text_box=True)
    move(x, y)
    cmd("input-send-event", events=[{"type": "btn", "data": {"button": "left", "down": True}}])
    time.sleep(0.3)
    cmd("input-send-event", events=[{"type": "btn", "data": {"button": "left", "down": False}}])
    facts.wait("buttons", lambda bs: any(b["textBox"] and b["focused"] and b["label"] == "" for b in bs),
               "the replace box to have the focus")
    type_checked(replacement)
    keys("ret")
    facts.wait("buttons", lambda bs: any(b["textBox"] and expect in b["label"] for b in bs),
               f"{replacement!r} to be in Sprite", timeout=120)
    keys("esc")


def boot():
    """Starts QEMU on the same disks, with a serial log of its own, and waits for the
    first frame."""
    global qemu, boots, serial_path, f, s, w, h
    boots += 1
    serial_path = os.path.join(tmp, f"serial{boots}.log")
    if os.path.exists(qmp_path):
        os.remove(qmp_path)
    # 8G: the native compile (4 to 7 GB, see build.rs codegen_pieces) runs while the
    # quick build runs in Node.
    qemu = subprocess.Popen(
        ["qemu-system-x86_64", *accel, "-m", "8G", "-smp", "4",
         "-kernel", f"{ROOT}/build/bzImage", "-initrd", f"{ROOT}/build/initramfs-qemu.cpio",
         "-drive", f"if=virtio,format=raw,file={disk}",
         "-drive", f"if=virtio,format=raw,readonly=on,file={ROOT}/build/tools-qemu.img",
         "-nic", "none",
         "-append", "console=ttyS0 loglevel=4 ELMOS_CURSOR=software ELMOS_TEST=1",
         "-vga", "none", "-device", "virtio-gpu-pci,xres=1920,yres=1080", "-display", "none",
         "-device", "virtio-keyboard-pci", "-device", "virtio-tablet-pci",
         "-no-reboot", "-serial", f"file:{serial_path}", "-qmp", f"unix:{qmp_path},server=on,wait=off"])
    wait_for("first frame", timeout=600)
    for _ in range(100):
        if os.path.exists(qmp_path):
            break
        time.sleep(0.1)
    s = socket.socket(socket.AF_UNIX)
    s.connect(qmp_path)
    f = s.makefile("rw")
    f.readline()
    cmd("qmp_capabilities")
    time.sleep(2)
    m = re.search(r"\[host\] display \S+ (\d+)x(\d+)", serial())
    if not m:
        fail("the host didn't say how big the display is")
    w, h = int(m.group(1)), int(m.group(2))


boot()

# ---- 1. a change to the Model's types: a migration is needed

press("Code")
add_decoration()
settled()
press("Build and run")
code_fact(lambda c: c["build"] == "failed Checking the Model's types", "the build to stop for a migration",
          timeout=1200)
edited = facts.get("code")["edited"]
if "Sprite" not in edited or "Evergreen.Migrate.Local" not in edited:
    fail(f"Sprite and the migration aren't both saved after the build stopped: {edited}")
print("a change to the Model's types: stopped before compiling, with a migration to fill in")

# ---- 2. with the migration: built and switched to, the Model migrated

press("Back to code")
mark = len(serial())
press("Build and run")
# First the quick build (JavaScript in Node), then the native one replaces it.
wait_for("[host] switched to build local-js-", timeout=10 * 60, since=mark)
quick = re.search(r"\[host\] switched to build (local-js-[0-9a-f]+)", serial()[mark:]).group(1)
after = serial().rindex("[host] switching from")
wait_for("[migration] migrated the saved Model", timeout=120, since=after)
code_fact(lambda c: "Sprite" in c["edited"] and "Evergreen.Migrate.Local" in c["edited"],
          "the quick build to still have Sprite and the migration saved", since=after)
print(f"made quick build {quick} on Elm OS with the migration and switched to it; the Model was migrated")
# ---- 3. a power cut before the native build: the quick build runs again at boot

time.sleep(5)  # the log is synced within a second
qemu.kill()
qemu.wait()
s.close()
boot()
if f"[host] running build {quick}" not in serial():
    fail(f"the boot after the power cut didn't run the quick build {quick}")
if "starting afresh" in serial():
    fail("the boot after the power cut started the Model afresh")
code_fact(lambda c: "Sprite" in c["edited"], "the quick build to have Sprite saved after the power cut")
print(f"the boot after a power cut ran {quick} again, with the Model")

# ---- 4. built again: the quick build, then the native one, with the Model

# The Model kept the Code app open (the toolbar button would close it).
if not any(b["label"] == "AesGcm" for b in facts.get("buttons") or []):
    press("Code")
replace_in_sprite("| Strikethrough | Extra", "| Strikethrough | Extra -- for test-build",
                  "    | Strikethrough | Extra -- for test-build\n")
mark = len(serial())
press("Build and run")
wait_for("[host] switched to build local-js-", timeout=10 * 60, since=mark)
after = serial().rindex("[host] switching from")
native = re.compile(r"\[host\] switched to build (local-[0-9a-f]+)\r?$", re.M)
end = time.time() + COMPILE_MINUTES * 60
while not native.search(serial()[after:]):
    if qemu.poll() is not None or time.time() > end:
        fail("no switch to the native build")
    if "[build] failed at" in serial()[after:]:
        fail("the native build failed")
    time.sleep(0.5)
name = native.search(serial()[after:]).group(1)
after = serial().rindex("[host] switching from")
code_fact(lambda c: "Sprite" in c["edited"], "the new build to still have Sprite saved", since=after)
print(f"built {name} on Elm OS and switched to it; the Model came along")
for line in serial()[mark:].splitlines():
    if line.startswith("[build]") and " s since the build started" in line:
        print("  " + line)
qemu.kill()
qemu.wait()

part = os.path.join(tmp, "part.img")
size = (os.path.getsize(disk) >> 20) - 2
subprocess.run(["dd", f"if={disk}", f"of={part}", "bs=1M", "skip=1", f"count={size}", "conv=sparse", "status=none"], check=True)
subprocess.run(["e2fsck", "-fy", part], capture_output=True)
current = subprocess.run(["debugfs", "-R", "cat /programs/current", part], capture_output=True).stdout
if current.decode().strip() != name:
    fail(f"programs/current is {current!r}, not {name}")
print("PASS")
