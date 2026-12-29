"""Boot Elm OS headless in QEMU, drive it through QMP, and check what it does.

A smoke test of the plumbing under Elm, not of Elm OS's UI: it passes when Elm OS boots,
mounts the data disk, draws, the cursor follows the mouse, a worker process answers, Float
math gives the answers it should, the audio process plays the test sound, and the power button
powers off. It clicks no buttons, so moving or renaming them can't break it (Martin,
2026-12-15: the button-clicking part broke on every UI change and never found a bug).

Apart from one look at the screen (something is drawn, and the cursor moves with the
mouse), the test reads the facts Elm writes to the serial log (scripts/testfacts.py,
Main.testFacts).

With --usb the machine is a desktop without wifi, booted from the USB image, whose
kernel command line can't have ELMOS_TEST=1 and whose log goes to the screen: it checks
only that Elm OS boots under UEFI, draws, and that the cursor follows the mouse.

    python3 scripts/test-qemu.py          plain virtio GPU: checks the CPU fallback
    python3 scripts/test-qemu.py --gpu    virtio GPU with virgl: checks the GPU renderer
    python3 scripts/test-qemu.py --usb    build/elmos-usb.img on UEFI firmware with USB input,
                                          drawn on the CPU into the firmware's framebuffer

--gpu needs QEMU's OpenGL support and a host GPU (or Mesa's llvmpipe). It uses
QEMU's egl-headless display, which needs a GPU render node (/dev/dri/renderD128).
"""
import hashlib, http.server, json, math, os, socket, struct, subprocess, sys, tempfile, threading, time, zlib

from testfacts import Facts

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
tmp = tempfile.mkdtemp()
qmp_path, serial_path = os.path.join(tmp, "qmp.sock"), os.path.join(tmp, "serial.log")
# What the guest plays, recorded by QEMU's Intel HD Audio card (main's test sound).
wav_path = os.path.join(tmp, "sound.wav")
# eco builds for x86-64-v3 (AVX2), so the emulated CPU must have it.
accel = ["-enable-kvm", "-cpu", "host"] if os.access("/dev/kvm", os.W_OK) else ["-cpu", "max"]
gpu = "--gpu" in sys.argv[1:]
# 1920 x 1080, like scripts/run-qemu.sh and test-build.py: at QEMU's default 1280 x 800
# the Debug, Network and Weather windows open at start don't all fit, and the layout
# leaves the oldest (Debug) out.
res = "xres=1920,yres=1080"
if gpu:
    devices = ["-device", f"virtio-gpu-gl-pci,{res}", "-display", os.environ.get("QEMU_DISPLAY", "egl-headless")]
else:
    devices = ["-device", f"virtio-gpu-pci,{res}", "-display", "none"]

usb = "--usb" in sys.argv[1:]

# Stands in for geojs.io and open-meteo.com: the guest reaches it at 10.0.2.2 through
# QEMU's user-mode network, over the simulated wifi.
GEO = {"latitude": "59.33", "longitude": "18.07", "city": "Stockholm", "country": "Sweden"}
FORECAST = {"current": {"time": "2026-11-06T12:00", "temperature_2m": 4.6, "relative_humidity_2m": 81,
                        "weather_code": 2, "wind_speed_10m": 12.6},
            "daily": {"time": ["2026-11-06", "2026-11-07"], "weather_code": [3, 61],
                      "temperature_2m_max": [6.6, 5.5], "temperature_2m_min": [3.1, 2.6]}}
web_requests = []


class Stub(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        web_requests.append(self.path)
        body = json.dumps(GEO if self.path.startswith("/geo") else FORECAST).encode()
        self.send_response(200)
        self.send_header("content-type", "application/json")
        self.send_header("content-length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


web = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Stub)
threading.Thread(target=web.serve_forever, daemon=True).start()
web_url = f"http://10.0.2.2:{web.server_address[1]}"
if usb:
    ovmf = next(f for f in ["/usr/share/ovmf/OVMF.fd", "/usr/share/qemu/OVMF.fd", "/usr/share/edk2/x64/OVMF.fd"]
                if os.path.exists(f))
    boot = ["-machine", "q35", "-bios", ovmf,
            "-drive", f"if=none,id=stick,format=raw,file={ROOT}/build/elmos-usb.img,snapshot=on",
            "-device", "qemu-xhci", "-device", "usb-storage,drive=stick,bootindex=0",
            "-device", "usb-kbd", "-device", "usb-tablet", "-device", "usb-mouse",
            "-vga", "none", "-device", f"VGA,{res}", "-display", "none",
            # Like a desktop: wired Ethernet (Intel, the e1000e driver), and no wifi.
            "-nic", "user,model=e1000e"]
else:
    # An empty data disk, so the test starts from Elm OS's first boot (and checks it saves).
    data_disk = os.path.join(tmp, "data.img")
    subprocess.run(["cp", "--sparse=always", f"{ROOT}/build/data-empty.img", data_disk], check=True)
    boot = ["-kernel", f"{ROOT}/build/bzImage", "-initrd", f"{ROOT}/build/initramfs-qemu.cpio",
            "-nic", "user,model=virtio-net-pci", "-drive", f"if=virtio,format=raw,file={data_disk}",
            # make test has Elm draw the cursor, so the screenshots show it; make test-gpu
            # puts it on the cursor plane, which screendumps leave out.
            "-append", "console=ttyS0 loglevel=4 retain_initrd" + ("" if gpu else " ELMOS_CURSOR=software")
            + f" ELMOS_TEST=1 ELMOS_GEO_URL={web_url}/geo.json ELMOS_WEATHER_URL={web_url}/forecast",
            "-vga", "none", *devices, "-device", "virtio-keyboard-pci",
            "-device", "virtio-tablet-pci", "-device", "virtio-mouse-pci",
            "-audiodev", f"wav,id=snd0,path={wav_path},out.frequency=48000,out.channels=2,out.format=s16",
            "-device", "intel-hda", "-device", "hda-output,audiodev=snd0"]
serial_ports = ["-serial", f"file:{serial_path}"]
qemu = subprocess.Popen(
    ["qemu-system-x86_64", *accel, "-m", "4G", "-smp", "2", *boot, "-no-reboot",
     *serial_ports, "-qmp", f"unix:{qmp_path},server=on,wait=off"])


def fail(msg):
    print("FAIL:", msg)
    print("---- serial log ----")
    print(open(serial_path, errors="replace").read()[-4000:])
    qemu.kill()
    sys.exit(1)


def wait_for(text, timeout=60):
    end = time.time() + timeout
    while time.time() < end:
        if os.path.exists(serial_path) and text in open(serial_path, errors="replace").read():
            return
        if qemu.poll() is not None:
            fail(f"QEMU exited while waiting for {text!r}")
        time.sleep(0.2)
    fail(f"timed out waiting for {text!r}")


if not usb:
    wait_for("[host] display", timeout=120)
    log = open(serial_path, errors="replace").read()
    on_gpu = "on the GPU" in log
    print("renderer:", "GPU" if on_gpu else "CPU")
    if gpu and not on_gpu:
        fail("expected the GPU renderer")
    if not gpu and on_gpu:
        fail("expected the CPU fallback on a GPU without 3D")
    wait_for("cursor", timeout=30)
    hw_cursor = "cursor on the cursor plane" in open(serial_path, errors="replace").read()
    print("cursor:", "cursor plane" if hw_cursor else "drawn by Elm")
    if gpu and not hw_cursor:
        fail("expected the GPU renderer to put the cursor on the cursor plane")
    # The System info app's build hash: the initramfs QEMU was handed, byte for byte.
    wait_for("[boot] first frame", timeout=60)
    wait_for("[files] sha256 /sys/firmware/initrd ", timeout=60)
    want = hashlib.sha256(open(f"{ROOT}/build/initramfs-qemu.cpio", "rb").read()).hexdigest()
    if f"sha256 /sys/firmware/initrd {want}" not in open(serial_path, errors="replace").read():
        fail(f"expected the boot image hash {want}")
    print("boot image hash matches build/initramfs-qemu.cpio")
    wait_for("[persist] mounted /dev/vda1 at /data", timeout=30)
    print("mounted the data disk")
else:
    hw_cursor = None  # unknown: on the stick the log goes to the screen
for _ in range(100):  # QEMU makes the socket a moment after it starts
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


def screen():
    path = os.path.join(tmp, "shot.ppm")
    f.write(json.dumps({"execute": "screendump", "arguments": {"filename": path}}) + "\n")
    f.flush()
    while True:
        r = json.loads(f.readline())
        if "return" in r or "error" in r:
            break
    if "error" in r:
        # SDL and GTK windows with gl=on have no surface for QMP to dump; grab
        # the X screen instead. Only for a bare Xvfb, where the window sits at 0,0
        # (needs ImageMagick): DISPLAY=:99 QEMU_DISPLAY=gtk,gl=on,show-menubar=off
        if not os.environ.get("DISPLAY"):
            fail(f"QMP screendump: {r['error']}")
        size = log.split("[host] display ")[1].split()[0]
        subprocess.run(["import", "-window", "root", "-crop", size + "+0+0", "+repage", "-depth", "8", path], check=True)
    time.sleep(0.3)
    data = open(path, "rb").read()
    parts = data.split(b"\n", 3)  # P6, "w h", 255, pixels
    w, h = map(int, parts[1].split())
    return w, h, parts[3]


def pixel(shot, x, y):
    w, _, px = shot
    i = (y * w + x) * 3
    return tuple(px[i:i + 3])


def move(fx, fy):
    cmd("input-send-event", events=[
        {"type": "abs", "data": {"axis": "x", "value": int(fx * 0x7fff)}},
        {"type": "abs", "data": {"axis": "y", "value": int(fy * 0x7fff)}}])
    time.sleep(1)


def running():
    return qemu.poll() is None


facts = Facts(lambda: open(serial_path, errors="replace").read(), fail, running)


def save_png(shot, path):
    w, h, px = shot
    rows = b"".join(b"\0" + px[y * w * 3:(y + 1) * w * 3] for y in range(h))
    chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    open(path, "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                          + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b""))


def region(shot, x0, y0, x1, y1):
    w, _, px = shot
    return b"".join(px[(y * w + x0) * 3:(y * w + x1) * 3] for y in range(y0, y1))


def colours(shot):
    """How many colours a sample of the screen's pixels has."""
    w, h, px = shot
    return len({px[i:i + 3] for i in range(0, len(px) - 2, 3 * 997)})


# ---- the one look at the screen: Elm OS draws, and the cursor moves with the mouse

end = time.time() + (180 if usb else 60)
while True:
    shot = screen()
    if colours(shot) >= 8:
        break
    if time.time() > end:
        save_png(shot, f"{ROOT}/build/screenshot.png")
        fail("Elm OS never drew anything (build/screenshot.png)")
    if not running():
        fail("QEMU exited before Elm OS drew anything")
    time.sleep(2)
w, h, _ = shot
s = 2 if w >= 2000 else 1  # the UI scale (Units.scaleFor)
print(f"screen {w}x{h}: Elm OS draws")
if usb:
    print("booted from the USB image under UEFI")


def at_pointer(fx, fy):
    """Where the pointer is in device pixels, after moving the mouse to (fx, fy) of the screen."""
    return int(fx * w), int(fy * h)


def pointer_at(x, y):
    """Waits for Elm to say the pointer is at (x, y), give or take a pixel."""
    facts.wait("pointer", lambda p: abs(p[0] - x) <= 1 and abs(p[1] - y) <= 1, f"the pointer at {x},{y}")


def move_and_wait(fx, fy):
    move(fx, fy)
    if not usb:
        pointer_at(*at_pointer(fx, fy))
    time.sleep(0.5)  # for the frame drawn then to reach the screen


def screen_when(check, timeout=20):
    """The first screen `check` passes, polling: a frame takes a second or more to reach
    QEMU's screen without KVM (the CPU rasteriser in /init), so a fixed wait is either
    slow or, depending on where in a frame the mouse moved, too short. None if none did."""
    end = time.time() + timeout
    while True:
        shot = screen()
        if check(shot):
            return shot
        if time.time() > end:
            return None


# Under the pointer, then the same place with the pointer gone: they must differ, as Elm
# draws the cursor (with a cursor plane, which screendumps leave out, Elm still draws an
# orange copy of it).
x, y = at_pointer(0.25, 0.25)
under = (x, y, x + 10 * s, y + 16 * s)
before = screen()
move_and_wait(0.25, 0.25)
here = screen_when(lambda shot: region(shot, *under) != region(before, *under))
if here is None:
    save_png(screen(), f"{ROOT}/build/screenshot.png")
    fail("the screen didn't change where the pointer moved to (build/screenshot.png)")
move_and_wait(0.75, 0.25)
x, y = at_pointer(0.75, 0.25)
there = screen_when(lambda shot: region(shot, *under) != region(here, *under))
if there is None:
    save_png(here, f"{ROOT}/build/screenshot.png")
    fail("the screen under the pointer didn't change when the pointer moved away (build/screenshot.png)")
if screen_when(lambda shot: region(shot, x, y, x + 10 * s, y + 16 * s) != region(here, x, y, x + 10 * s, y + 16 * s)) is None:
    fail("the screen didn't change where the pointer moved to")
print("the cursor follows the mouse")

if usb:
    cmd("system_powerdown")
    try:
        qemu.wait(timeout=30)
    except subprocess.TimeoutExpired:
        fail("the power button did not power off")
    print("power button powers off")
    print("PASS (the USB image: boots, draws, cursor; the rest needs make test)")
    sys.exit(0)

# ---- the rest from the facts Elm writes to the log

# A mouse (relative motion, like the desktop's) moves the pointer by its counts, times
# the UI scale, times libinput-style acceleration: one quick 100-count report after a
# rest is fast (2 counts/ms or more), so it goes the full 2x, 200 UI pixels.
move_and_wait(0.25, 0.25)
x, y = at_pointer(0.25, 0.25)
cmd("input-send-event", events=[{"type": "rel", "data": {"axis": "x", "value": 100}}])
pointer_at(x + 200 * s, y)
print("a 100-count mouse flick moves the pointer 200 UI pixels")


# Elm runs a job in a worker process at start (Main's SelfTestJob, Workers.elm): the
# same program started again by the host (host/init/src/workers.rs), answering through it.
facts.wait("worker", lambda answer: answer == {"count": 1000, "sum": 500500}, "a worker process to add up 1..1000")
print("a worker process added up 1..1000 for Elm")

# The same Float math as when elm/src/FloatCheck.elm's checksums were written down. A new
# eco can change it: the names and checksums it prints then go into that file.
wrong = facts.wait("floatMath", lambda answer: True, "the Float math check")
if wrong:
    fail("Float math gives other answers than elm/src/FloatCheck.elm expects: " + ", ".join(wrong))
print("Float math gives the answers it should")



def sound_440():
    """The seconds of the recording that are loud and A (440 Hz, Main.testSound)."""
    try:
        data = open(wav_path, "rb").read()[44:]
    except OSError:
        return 0.0
    left = struct.unpack(f"<{len(data) // 4 * 2}h", data[: len(data) // 4 * 4])[0::2]
    window, found = 4800, 0  # 0.1 s at 48 kHz
    for at in range(0, len(left) - window, window):
        part = left[at:at + window]
        rms = math.sqrt(sum(x * x for x in part) / window)
        crossings = sum(1 for a, b in zip(part, part[1:]) if (a < 0) != (b < 0))
        # The OS volume starts at 60%, which scales samples by its cube (SoundVolume.elm):
        # the test sound records at an RMS of about 1250.
        if rms > 500 and abs(crossings / 2 / 0.1 - 440) < 20:
            found += 1
    return found * 0.1


def startup_sound():
    """Whether the recording has the startup sound (StartupSound.elm): its first note,
    E flat (311.13 Hz), against notes a little below and above it."""
    try:
        data = open(wav_path, "rb").read()[44:]
    except OSError:
        return False
    left = struct.unpack(f"<{len(data) // 4 * 2}h", data[: len(data) // 4 * 4])[0::2]
    window = 9600  # 0.2 s at 48 kHz

    def loudness(part, hz):
        turns = [2 * math.pi * hz * i / 48000 for i in range(len(part))]
        return math.hypot(sum(x * math.cos(t) for x, t in zip(part, turns)), sum(x * math.sin(t) for x, t in zip(part, turns))) * 2 / len(part)

    for at in range(0, len(left) - window, window // 2):
        part = left[at:at + window]
        if max(part) > 100:
            note = loudness(part, 311.13)
            if note > 50 and note > 3 * max(loudness(part, 277.18), loudness(part, 349.23)):
                return True
    return False


# Elm plays a second of A five seconds after its first Tick (Main.testSound): the audio
# process (host/init/src/audio.rs, AudioMix.elm) works out the samples, which the host
# writes to the sound card. Under TCG the audio process can be late, which leaves gaps
# of silence, so this asks for most of it rather than all.
end = time.time() + 120
while sound_440() < 0.5:
    if time.time() > end or not running():
        audio_log = [line for line in open(serial_path, errors="replace").read().splitlines() if "audio" in line]
        fail(f"no 440 Hz in the recording ({sound_440():.1f} s of it): " + "\n".join(audio_log[-30:]))
    time.sleep(2)
print(f"played the test sound: {sound_440():.1f} s of 440 Hz recorded")
if startup_sound():
    print("played the startup sound")
elif "-enable-kvm" in accel:
    fail("the startup sound isn't in the recording")
else:
    # It plays by the clock, just after the first frame, and is over in half a second: sooner
    # than Elm can take to draw a frame, and so to ask for it, on an emulated CPU.
    print("the startup sound isn't in the recording: not a failure without KVM, where a frame can take longer than the sound")
wait_for("[audio] stopped after", timeout=60)
for line in [line for line in open(serial_path, errors="replace").read().splitlines() if "[audio]" in line][:12]:
    print("   ", line.strip())

save_png(screen(), f"{ROOT}/build/screenshot.png")

# The power button (ACPI) should power the machine off, which ends QEMU.
cmd("system_powerdown")
try:
    qemu.wait(timeout=30)
except subprocess.TimeoutExpired:
    fail("the power button did not power off")
if "power button" not in open(serial_path, errors="replace").read():
    fail("QEMU stopped, but not through Elm OS's power-button handler")
print("power button powers off")
print("PASS (screenshot in build/screenshot.png)")
