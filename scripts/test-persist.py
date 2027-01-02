"""Check that Elm OS's Model survives restarts and power cuts (elm/src/Persist.elm,
host/init/src/persist.rs), in QEMU, on a copy of build/data-empty.img.

  1. Boot, open the text editor and type "hello", open the calculator and work out
     6 * 7, and take a screenshot (a LargeData: once a snapshot saves it, it is a file
     in /data/large, and every later boot must read it back). Once Elm says so, wait for the host to say it has fsynced the log, then
     kill QEMU: a power cut. Check every entry on the disk has the right length and
     CRC-32, and that the host's message log (host/common/src/msglog.rs) carries on
     from the snapshot's number.
  2. Add half an entry to the end of the log, as a write cut short by the power would
     leave it. Boot: the editor and calculator must be as they were (Elm reads the
     snapshot (its CRC-32, compiled by eco, must match zlib's) and the host sends the
     logged messages again), and once Elm has written the snapshot it takes at start,
     the log must have no torn entry.
  3. Empty the log, so that the next boot has only that snapshot: the editor must still
     have "hello". Type " world" and restart with the toolbar's Restart button: Elm
     takes a snapshot before the restart, so the log has only the messages after it,
     and the next boot has "hello world".
  4. Draw in Paint, so that the Model is big enough for its snapshot to have pieces in
     files (host/common/src/pieces.rs), and type a letter: the next snapshot must keep the
     files of the pieces that didn't change, and the disk must have no other files.
  5. Power cuts at random moments while typing (and sometimes drawing, or taking a
     screenshot), and while the next boot writes its snapshot, a few times over: every boot must come back, with the editor's text one of the texts
     it had, never something else, every screenshot from before readable,
     and the log on the disk must have everything the host said it had fsynced.

What the editor and the calculator have, and where the buttons are, come from the facts
Elm writes to the serial log with ELMOS_TEST=1 (scripts/testfacts.py, Main.testFacts),
not from the screen, so a change to how Elm OS looks doesn't break this test.

The kernel's console messages are turned down (loglevel=4): the host's log lines and
the kernel's share the serial port, and a kernel line could land in the middle of one
the test waits for.

The host says when it has fsynced the log ("[persist] synced /data/log (N bytes)",
with ELMOS_DEBUG=1), so the test waits for that rather than for a time: QEMU without
KVM can take seconds to get round to a key press.

    python3 scripts/test-persist.py      (make test-persist)
"""
import hashlib, json, os, random, re, socket, struct, subprocess, sys, tempfile, time, zlib

from testfacts import Facts

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
tmp = tempfile.mkdtemp()
disk = os.path.join(tmp, "data.img")
subprocess.run(["cp", "--sparse=always", f"{ROOT}/build/data-empty.img", disk], check=True)
accel = ["-enable-kvm", "-cpu", "host"] if os.access("/dev/kvm", os.W_OK) else ["-cpu", "max"]
qemu = None
serial_path = None
boots = 0


def fail(msg):
    print("FAIL:", msg)
    if serial_path and os.path.exists(serial_path):
        print("---- serial log ----")
        print(open(serial_path, errors="replace").read()[-4000:])
    if qemu and qemu.poll() is None:
        qemu.kill()
    sys.exit(1)


def serial():
    return open(serial_path, errors="replace").read() if os.path.exists(serial_path) else ""


def wait_for(text, timeout=120):
    end = time.time() + timeout
    while time.time() < end:
        if text in serial():
            return
        if qemu.poll() is not None:
            fail(f"QEMU exited while waiting for {text!r}")
        time.sleep(0.2)
    fail(f"timed out waiting for {text!r}")


def boot():
    global qemu, serial_path, f, boots
    boots += 1
    serial_path = os.path.join(tmp, f"serial{boots}.log")
    qmp_path = os.path.join(tmp, f"qmp{boots}.sock")
    qemu = subprocess.Popen(
        ["qemu-system-x86_64", *accel, "-m", "4G", "-smp", "2",
         "-kernel", f"{ROOT}/build/bzImage", "-initrd", f"{ROOT}/build/initramfs-qemu.cpio",
         "-drive", f"if=virtio,format=raw,file={disk}", "-nic", "none",
         "-append", "console=ttyS0 loglevel=4 ELMOS_CURSOR=software ELMOS_DEBUG=1 ELMOS_TEST=1",
         "-vga", "none", "-device", "virtio-gpu-pci,xres=1920,yres=1080", "-display", "none",
         "-device", "virtio-keyboard-pci", "-device", "virtio-tablet-pci",
         "-no-reboot", "-serial", f"file:{serial_path}", "-qmp", f"unix:{qmp_path},server=on,wait=off"])
    wait_for("[persist] mounted /dev/vda1 at /data")
    wait_for("[boot] first frame")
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


def cmd(name, **args):
    f.write(json.dumps({"execute": name, "arguments": args}) + "\n")
    f.flush()
    while True:
        r = json.loads(f.readline())
        if "return" in r or "error" in r:
            if "error" in r:
                fail(f"QMP {name}: {r['error']}")
            return r["return"]


def wait_for_syncs(count=2, timeout=60):
    """Waits until the host has fsynced the log `count` times from now. Everything Elm
    wrote before now is on the disk after the first, unless the writing thread was
    behind; the second makes sure."""
    start = len(serial())
    end = time.time() + timeout
    while serial()[start:].count("[persist] synced /data/log") < count:
        if time.time() > end:
            fail("the host didn't say it fsynced the log")
        if qemu.poll() is not None:
            fail("QEMU exited while waiting for the log to be fsynced")
        time.sleep(0.2)


def synced_log_bytes():
    """How long the host last said the log was when it fsynced it, or emptied it."""
    found = re.findall(r"\[persist\] (?:synced|wrote) /data/log \((\d+) bytes\)", serial())
    return int(found[-1]) if found else 0


def power_cut():
    qemu.kill()
    qemu.wait()


def screen_size():
    """The display's size, from the host's "[host] display <name> <w>x<h> ..." line."""
    m = re.search(r"\[host\] display \S+ (\d+)x(\d+)", serial())
    if not m:
        fail("the host didn't say how big the display is")
    return int(m.group(1)), int(m.group(2))


facts = Facts(serial, fail, lambda: qemu.poll() is None)


def move(x, y):
    cmd("input-send-event", events=[
        {"type": "abs", "data": {"axis": "x", "value": int(x / w * 0x7fff)}},
        {"type": "abs", "data": {"axis": "y", "value": int(y / h * 0x7fff)}}])
    facts.wait("pointer", lambda p: abs(p[0] - x) <= 1 and abs(p[1] - y) <= 1, f"the pointer at {x},{y}")


def click(x, y):
    move(x, y)
    cmd("input-send-event", events=[{"type": "btn", "data": {"button": "left", "down": True}}])
    time.sleep(0.3)
    cmd("input-send-event", events=[{"type": "btn", "data": {"button": "left", "down": False}}])
    time.sleep(0.3)


def press(label):
    """Clicks the button that says `label` (see Facts.button)."""
    click(*facts.button(label))


def app_list(show):
    """Shows or hides the app list (Main.showAppList): the buttons that open apps, and
    Restart, are only there. The Windows key switches it, so it is pressed only if the list
    isn't that way already: it is shown when Elm OS first starts, and a restored Model has it
    as it was. Waits until it has done so."""
    def shown(buttons):
        return any(b["label"] == "Power off" for b in buttons)

    if shown(facts.wait("buttons", lambda _: True, "the buttons")) != show:
        cmd("send-key", keys=[{"type": "qcode", "data": "meta_l"}])
        facts.wait("buttons", lambda bs: shown(bs) == show, f"the app list to {'open' if show else 'close'}")


def open_app(label):
    """Clicks the app list's button that says `label`, which opens or closes that app. Waits
    for the windows to change before hiding the list: the keyboard and the mouse are
    separate devices, so the Windows key could reach Elm before the click."""
    app_list(True)
    before = facts.get("windows")
    press(label)
    facts.wait("windows", lambda open_: open_ != before, f"the {label} button to open or close its app")
    app_list(False)


def restart():
    """Restarts with the app list's button, and waits for the computer to go off."""
    app_list(True)
    press("Restart")
    move(*facts.button("Yes"))
    try:
        cmd("input-send-event", events=[{"type": "btn", "data": {"button": "left", "down": True}}])
        time.sleep(0.3)
        cmd("input-send-event", events=[{"type": "btn", "data": {"button": "left", "down": False}}])
    except (OSError, ValueError):
        pass  # with KVM, Elm can restart (and QEMU exit) before the button comes back up
    try:
        qemu.wait(timeout=30)
    except subprocess.TimeoutExpired:
        fail("Restart didn't restart")
    if "[persist] wrote /data/snapshot" not in serial():
        fail("no snapshot before the restart")


def snapshots_written():
    """The snapshots this boot wrote, as (their bytes, how many of them were written)."""
    return [(int(a), int(b)) for a, b in re.findall(r"wrote /data/snapshot \((\d+) bytes, (\d+) of them now", serial())]


def resize_canvas(size):
    """Types the canvas size (as Paint writes it, "320 × 192") in Paint's size box, the only text
    box with a size in it, unless it has it already. Returns the box's x on the screen."""
    def size_box(buttons):
        return next((b for b in buttons if b["textBox"] and re.fullmatch(r"\d+ × \d+", b["label"])), None)

    box = size_box(facts.wait("buttons", lambda bs: size_box(bs) is not None, "Paint's canvas size box"))
    if box["label"] != size:
        click(box["x"], box["y"])
        facts.wait("buttons", lambda bs: (size_box(bs) or {"focused": False})["focused"], "the canvas size box to have the focus")
        cmd("send-key", keys=[{"type": "qcode", "data": "ctrl"}, {"type": "qcode", "data": "a"}])
        type_text(size.replace(" × ", "x"))
        cmd("send-key", keys=[{"type": "qcode", "data": "ret"}])
        # Once it is typed in, the box says the size the way Paint does.
        facts.wait("buttons", lambda bs: (size_box(bs) or {"label": ""})["label"] == size, f"the canvas to be {size}")
    return box["x"]


def scribble():
    """Opens the Paint app, drags the mouse all over its canvas, and closes it. That puts tens of
    KB of pixels in the Model: enough for its snapshot to have pieces in files of their own. The
    canvas is a small one, and Paint is only open meanwhile, as drawing a big one takes QEMU's
    emulated CPU seconds a frame."""
    open_app("Paint")
    size_box_x = resize_canvas("320 × 192")
    # The canvas is as wide as fits to the right of the sidebar, which the size box is in, and in the middle.
    left, right = size_box_x + 160, w - 40
    middle, across = (facts.button("Clear")[1] + h) / 2, (right - left) * 0.25

    def somewhere():
        move(random.randint(left, right), int(middle + random.uniform(-across, across)))

    somewhere()
    cmd("input-send-event", events=[{"type": "btn", "data": {"button": "left", "down": True}}])
    for _ in range(8):
        time.sleep(0.05)
        somewhere()
    cmd("input-send-event", events=[{"type": "btn", "data": {"button": "left", "down": False}}])
    time.sleep(0.3)
    open_app("Paint")


def click_editor():
    """Clicks in the text editor's text (its toolbar has a text box too, for the file's
    name, which is empty here), and waits for it to have the keyboard focus: the keyboard
    and the mouse are separate devices, so keys sent after a click can reach Elm before it."""
    app_list(False)  # still open from before a Restart: the Model keeps it
    text = facts.get("editor")
    click(*facts.button(text, text_box=True))
    facts.wait("buttons", lambda bs: any(b["textBox"] and b["focused"] and b["label"] == text for b in bs),
               "the editor to have the focus")
    cmd("send-key", keys=[{"type": "qcode", "data": "end"}])


def wait_text(name, want, since=0):
    facts.wait(name, lambda value: value == want, f"the {name} to have {want!r}", since=since)


def restored_text():
    """The editor's text once this boot has restored the Model: the first the editor
    fact says, since Elm draws (and so writes facts) only once the log is replayed."""
    return facts.wait("editor", lambda _: True, "the editor's text after the restore", timeout=120)


QCODES = {" ": "spc", "-": "minus", ".": "dot"}


def take_screenshot():
    """PrintScreen: the whole screen, saved when the key is let go."""
    cmd("send-key", keys=[{"type": "qcode", "data": "print"}])


def check_screenshots(want_suffix):
    """The screenshots taken before (newest first), each read back from its file."""
    got = facts.wait("screenshots", lambda _: True, "the screenshots after the restore")
    if got[len(got) - len(want_suffix):] != want_suffix:
        fail(f"the screenshots are {got}, which don't end with the ones taken before, {want_suffix}")
    check_assets()
    return got


def check_assets():
    """The program's assets (elm/assets), read from /usr/lib/elmos/assets: the MIDI app's two
    songs (their .mid files' sizes) and the first sprite's 2x picture (its pixel count)."""
    got = facts.wait("assets", lambda _: True, "the assets")
    if got[:2] != [9867, 8875] or len(got) != 3 or got[2] <= 0:
        fail(f"the assets are {got}, not the songs' sizes [9867, 8875] and a sprite's pixel count")


def type_text(text, pause=0.15):
    for ch in text:
        cmd("send-key", keys=[{"type": "qcode", "data": QCODES.get(ch, ch)}])
        time.sleep(pause)


# ---- reading the data disk, as Persist.elm does

def partition_copy():
    """A copy of the data partition, as the kernel would see it when it mounts it: with
    the journal replayed (debugfs doesn't, and a power cut leaves the latest writes
    only in the journal). e2fsck also checks the filesystem is whole."""
    part = os.path.join(tmp, "part.img")
    subprocess.run(["dd", f"if={disk}", f"of={part}", "bs=1M", "skip=1", f"count={os.path.getsize(disk) // 2**20 - 2}", "conv=sparse", "status=none"], check=True)
    r = subprocess.run(["e2fsck", "-fy", part], capture_output=True, text=True)
    if r.returncode > 1:
        fail(f"the data partition is damaged after the power cut:\n{r.stdout}{r.stderr}")
    return part


def disk_file(name):
    r = subprocess.run(["debugfs", "-R", f"cat /{name}", partition_copy()], capture_output=True)
    return r.stdout if r.returncode == 0 and b"not found" not in r.stderr else None


def files_in(name):
    """The names of the files in a directory of the data disk."""
    r = subprocess.run(["debugfs", "-R", f"ls -p /{name}", partition_copy()], capture_output=True, text=True, check=True)
    return {line.split("/")[5] for line in r.stdout.splitlines() if line.count("/") > 5} - {".", ".."}


def replace_file(name, data):
    """Replaces a file on the data disk (with its journal replayed first)."""
    part = partition_copy()
    path = os.path.join(tmp, name)
    open(path, "wb").write(data)
    subprocess.run(["debugfs", "-w", "-R", f"rm /{name}", part], check=True, capture_output=True)
    subprocess.run(["debugfs", "-w", "-R", f"write {path} {name}", part], check=True, capture_output=True)
    subprocess.run(["dd", f"if={part}", f"of={disk}", "bs=1M", "seek=1", "conv=notrunc", "status=none"], check=True)


def snapshot_pieces(data):
    """A snapshot file's pieces (host/common/src/pieces.rs: `ELMOSSN1`, the length of the
    rest (u64), its CRC-32 (u32), and the rest in postcard), as ("inline", bytes) or
    ("file", SHA-256 in hex, length)."""
    if data[:8] != b"ELMOSSN1":
        fail(f"the snapshot isn't a list of pieces: {data[:40]!r}")
    length, crc = struct.unpack_from("<QI", data, 8)
    body = data[20:]
    if len(body) != length or zlib.crc32(body) != crc:
        fail("the snapshot file has the wrong length or CRC-32")
    at = 0

    def varint():
        nonlocal at
        n = shift = 0
        while True:
            byte = body[at]
            at += 1
            n |= (byte & 127) << shift
            shift += 7
            if byte < 128:
                return n

    def take(n):
        nonlocal at
        at += n
        return body[at - n:at]

    pieces = []
    for _ in range(varint()):
        if varint() == 0:
            pieces.append(("inline", take(varint())))
        else:
            sha = take(32).hex()
            pieces.append(("file", sha, varint()))
    return pieces


class Wire3:
    """Reads Wire3 bytes as the snapshot holds them (elm/src/Wire.elm: Lamdera's, apart
    from Ints past 32 bits)."""

    def __init__(self, data, at=0):
        self.data, self.at = data, at

    def u8(self):
        self.at += 1
        return self.data[self.at - 1]

    def int(self):
        n0 = self.u8()
        if n0 <= 215:
            n = n0
        elif n0 < 252:
            n = (n0 - 216) * 256 + self.u8() + 216
        elif n0 == 255:
            # Past 32 bits: a big-endian 64-bit integer (Wire.encodeSnapshotInt).
            (i,) = struct.unpack_from(">q", self.data, self.at)
            self.at += 8
            return i
        else:
            width = n0 - 250
            n = int.from_bytes(self.data[self.at:self.at + width], "big")
            self.at += width
        return -((n + 1) // 2) if n & 1 else n // 2

    def bytes(self):
        n = self.int()
        if n < 0 or self.at + n > len(self.data):
            raise ValueError("past the end")
        self.at += n
        return self.data[self.at - n:self.at]

    def string(self):
        return self.bytes().decode("utf-8")

    def list(self, item):
        return [item() for _ in range(self.int())]


def log_entries(data, torn_ok=False):
    """The message log's entries as (number, message bytes) (host/common/src/msglog.rs:
    `ELMOSLG1`, the number of the last message dropped (u64), then each entry's length
    (u32), CRC-32 of what follows it (u32), number (u64) and message, little-endian).
    Each must have the right CRC-32, and the numbers must go up by one. Only the last
    may be cut short, and only if torn_ok."""
    if data[:8] != b"ELMOSLG1" or len(data) < 16:
        fail(f"the log isn't a message log: {data[:40]!r}")
    (base,) = struct.unpack_from("<Q", data, 8)
    at, out = 16, []
    while at < len(data):
        if len(data) < at + 16:
            break
        length, crc, seq = struct.unpack_from("<IIQ", data, at)
        end = at + 16 + length
        if end > len(data):
            break
        if zlib.crc32(data[at + 8:end]) != crc:
            fail(f"log: entry {len(out)} (number {seq}) has the wrong CRC-32")
        if seq != base + 1 + len(out):
            fail(f"log: entry {len(out)} is number {seq}, after {base + len(out)}")
        out.append((seq, data[at + 16:end]))
        at = end
    if at < len(data) and not torn_ok:
        fail(f"the log ends with part of an entry: {data[at:at + 40]!r}")
    return base, out


def piece_files():
    """The snapshot's pieces that are files, by name. Every file it names must be there and
    whole; `snapshot_text` checks that."""
    return {piece[1] for piece in snapshot_pieces(disk_file("snapshot")) if piece[0] == "file"}


def snapshot_text():
    """The snapshot as [format, version, modelHash, seq, model bytes, pending] (see
    Persist.elm's writeSnapshot; structureHash, after them, isn't read)."""
    data = disk_file("snapshot")
    if data is None:
        fail("no snapshot on the disk")
    payload = b""
    for piece in snapshot_pieces(data):
        if piece[0] == "inline":
            payload += piece[1]
        else:
            _, sha, length = piece
            stored = disk_file(f"pieces/{sha}")
            if stored is None or len(stored) != length or hashlib.sha256(stored).hexdigest() != sha:
                fail(f"the snapshot's piece {sha} is missing or damaged")
            payload += stored
    r = Wire3(payload)
    try:
        return [r.string(), r.int(), r.string(), r.int(), r.bytes(), r.list(r.string)]
    except (IndexError, ValueError) as e:
        fail(f"the snapshot isn't as Persist.elm writes it ({e!r}): {payload[:80]!r}")


boot()
w, h = screen_size()

# ---- 1. type, then a power cut

# Close the apps open from the start, so the text editor's text boxes are the only ones on screen.
app_list(True)
for name in sum(facts.wait("windows", lambda _: True, "the open windows"), []):
    press(name)
    facts.wait("windows", lambda open_: name not in sum(open_, []), f"the {name} button to close its app")
app_list(False)
open_app("Text editor")
facts.wait("buttons", lambda bs: any(b["textBox"] and b["focused"] for b in bs), "the editor to have the focus")
type_text("hello")
wait_text("editor", "hello")
open_app("Calculator")
facts.wait("windows", lambda open_: "Calculator" in sum(open_, []), "the calculator to open")
for key in ["kp_6", "kp_multiply", "kp_7", "kp_enter"]:
    cmd("send-key", keys=[{"type": "qcode", "data": key}])
    time.sleep(0.3)
wait_text("calculator", "42")
# A screenshot: a LargeData, kept in its own file once a snapshot has saved it. Every
# boot after this must read it back (the "screenshots" fact reads each one's file).
take_screenshot()
shots = facts.wait("screenshots", lambda s: len(s) == 1, "the screenshot to be taken")
# Elm has handled the keys, so it has asked for them to be logged.
wait_for_syncs()
power_cut()
print("power cut after typing")

log = disk_file("log")
base, logged = log_entries(log)
first_snap = snapshot_text()
if not logged:
    fail("no messages in the log after typing")
print(f"disk: snapshot {len(disk_file('snapshot'))} bytes (Model version {first_snap[1]}), log {len(logged)} messages, "
      f"numbered {logged[0][0]}..{logged[-1][0]}")
if base != first_snap[3]:
    fail(f"the log carries on from message {base}, but the snapshot has up to {first_snap[3]}")

# ---- 2. a torn write at the end of the log, then boot

replace_file("log", log + struct.pack("<IIQ", 57, 0x1234ABCD, logged[-1][0] + 1) + b"\x05\x01")
boot()
if restored_text() != "hello":
    fail(f"after the power cut the editor has {facts.get('editor')!r}, not 'hello'")
wait_text("calculator", "42")
check_screenshots(shots)
print("after the power cut, the editor, calculator and screenshot are back as they were")
wait_for("[persist] wrote /data/snapshot")
power_cut()
log_entries(disk_file("log"))  # no torn entry any more
print("Elm took a snapshot at start; the torn entry is gone")

# ---- 3. only the snapshot, then a clean restart

snap = snapshot_text()
replace_file("log", b"ELMOSLG1" + struct.pack("<Q", snap[3]))
boot()
if restored_text() != "hello":
    fail(f"from the snapshot taken at start alone, the editor has {facts.get('editor')!r}, not 'hello'")
check_screenshots(shots)
print("the snapshot taken at start has 'hello', and the screenshot, read from its file")
click_editor()
type_text(" world")
wait_text("editor", "hello world")
restart()
snap = snapshot_text()
# The host goes on logging what it sends (frames, say) until it restarts: those are
# after the snapshot's number.
base, after_restart = log_entries(disk_file("log"))
if base != snap[3]:
    fail(f"after Restart the log carries on from {base}, but the snapshot has up to {snap[3]}")
boot()
if restored_text() != "hello world":
    fail(f"after Restart the editor has {facts.get('editor')!r}, not 'hello world'")
check_screenshots(shots)
print(f"Restart takes a snapshot first: 'hello world', and the log has only the {len(after_restart)} messages after it")

# ---- 4. a Model with pieces in files

scribble()
wait_for_syncs()
power_cut()
boot()
wait_for("[persist] wrote /data/snapshot")
time.sleep(1)
power_cut()
snapshot_text()
drawn = piece_files()
if not drawn:
    fail("the snapshot has no pieces in files after drawing in Paint")
boot()
click_editor()
type_text("s")
wait_text("editor", "hello worlds")
restart()
total, written = snapshots_written()[-1]
if written > total // 4:
    fail(f"after typing one letter, {written} of the snapshot's {total} bytes were written")
snapshot_text()
if piece_files() != drawn:
    fail(f"typing a letter changed the snapshot's files from {drawn} to {piece_files()}")
if files_in("pieces") != drawn:
    fail(f"the disk has the pieces {files_in('pieces')}, but the snapshot names {drawn}")
boot()
if restored_text() != "hello worlds":
    fail(f"after Restart the editor has {facts.get('editor')!r}, not 'hello worlds'")
check_screenshots(shots)
print(f"one letter typed: {written} of the snapshot's {total} bytes written, its {len(drawn)} files kept")

# ---- 5. power cuts at random moments

random.seed(int(os.environ.get("SEED", time.time())))
texts = ["hello worlds"]
for round in range(int(os.environ.get("ROUNDS", 3))):
    # Sometimes a screenshot too, so a power cut can come while its file is written.
    if random.random() < 0.5:
        take_screenshot()
    if random.random() < 0.5:
        scribble()
    click_editor()
    durable = texts[-1]
    text = texts[-1]
    for ch in "".join(random.choice("abcdefgh ") for _ in range(random.randint(3, 12))):
        type_text(ch, pause=random.uniform(0.05, 0.5))
        text += ch
        texts.append(text)
    time.sleep(random.uniform(0, 1.5))
    power_cut()
    synced = synced_log_bytes()
    on_disk = disk_file("log") or b""
    if len(on_disk) < synced:
        fail(f"the host said it had fsynced {synced} bytes of the log, but the disk has {len(on_disk)}")
    log_entries(on_disk[:synced])  # and what it fsynced is whole
    # Another around when the next boot writes the snapshot it takes at start.
    boot()
    time.sleep(random.uniform(0, 1.5))
    power_cut()
    boot()
    got = restored_text()
    print(f"round {round + 1}: typed {text!r}, after the power cut {got!r} ({synced} bytes of the log were fsynced)")
    if got not in texts or len(got) < len(durable):
        fail(f"expected one of the texts it had, at least {durable!r}")
    texts = texts[:texts.index(got) + 1]
    shots = check_screenshots(shots)
power_cut()

print("PASS")
