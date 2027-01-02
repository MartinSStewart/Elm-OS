"""Check that Elm OS follows the deployed branch (host/init/src/update.rs), in QEMU,
against a stand-in for GitHub served from this machine, on a copy of
build/data-empty.img, with wired networking (QEMU's) and no simulated wifi:

  1. `deployed` is on a commit whose build changes the host (its manifest has another
     hostVersion): the host must say the USB stick needs flashing, and not switch.
     Then on one whose program is over the host's limit: it must say that too, and not
     download it. Then on one of newer types, whose migration can't be compiled (there is no
     tools disk here): it must say so, and carry on with the build it runs.
  2. `deployed` moves to a commit whose build this host can run (build/elm, with
     this build's host and Model versions): the host must download it, check it, and
     switch to it, and programs/current must name it afterwards.
  3. A build made on this computer (local-..., as the Code app's Build makes) is
     running: the host must leave it, until the Code app's "Back to deployed build"
     is pressed; then it must refuse a deployed build that can't read the Model, and
     switch to one that can.

Whether Elm shows a notice comes from the facts it writes to the serial log with
ELMOS_TEST=1 (scripts/testfacts.py, Main.testFacts), not from the screen.

    python3 scripts/test-update.py      (make test-update)
"""
import gzip, hashlib, http.server, json, os, re, socket, struct, subprocess, sys, tempfile, threading, time

from testfacts import Facts

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REPO = "MartinSStewart/Elm-OS"
tmp = tempfile.mkdtemp()
disk = os.path.join(tmp, "data.img")
subprocess.run(["cp", "--sparse=always", f"{ROOT}/build/data-empty.img", disk], check=True)
accel = ["-enable-kvm", "-cpu", "host"] if os.access("/dev/kvm", os.W_OK) else ["-cpu", "max"]
serial_path = os.path.join(tmp, "serial.log")
qemu = None

program = open(f"{ROOT}/build/elm", "rb").read()
# The good build is downloaded gzipped (elmGz, as tools/release.sh publishes it); the
# host must unzip it and check the program's SHA-256.
program_gz = gzip.compress(program, mtime=0)
# Its assets, as tools/release.sh publishes them (assets.gz, "assets" in the manifest):
# update.rs installs them beside the program, which stops the first time it reads one
# that isn't there.
assets_dir = f"{ROOT}/build/assets/assets"
asset_names = sorted(os.listdir(assets_dir)) if os.path.isdir(assets_dir) else []
assets_gz = gzip.compress(b"".join(
    struct.pack(">I", len(n)) + n.encode() + struct.pack(">Q", os.path.getsize(f"{assets_dir}/{n}"))
    + open(f"{assets_dir}/{n}", "rb").read() for n in asset_names), mtime=0)
host_version = open(f"{ROOT}/build/host-version").read().strip()
model_version = int(open(f"{ROOT}/build/model-version").read().strip())
model_structure = open(f"{ROOT}/build/wire/src/model-structure").read()
BAD, GOOD, OTHER, BIG, NEWER = "a" * 40, "b" * 40, "c" * 40, "d" * 40, "e" * 40
builds = {
    BAD[:12]: {"commit": BAD, "hostVersion": "0" * 64, "modelVersion": model_version,
               "elmSha256": hashlib.sha256(program).hexdigest()},
    GOOD[:12]: {"commit": GOOD, "hostVersion": host_version, "modelVersion": model_version,
                "elmSha256": hashlib.sha256(program).hexdigest(), "elmGz": True,
                "modelStructure": model_structure,
                "assets": len(asset_names)},
    # A build that can't read this Model: neither its types nor those it migrates from.
    OTHER[:12]: {"commit": OTHER, "hostVersion": host_version, "modelVersion": model_version,
                 "elmSha256": hashlib.sha256(program).hexdigest(),
                 "modelStructure": f"{model_version}\nstructure;other\n",
                 "versionStructures": "1 structure;older\n"},
}
# A program over the host's limit (update.rs, MAX_PROGRAM), as far as its manifest says.
builds[BIG[:12]] = {**builds[GOOD[:12]], "commit": BIG, "elmBytes": (2 << 30) + 1}
# A build of newer types, which has a migration from this build's.
builds[NEWER[:12]] = {**builds[GOOD[:12]], "commit": NEWER, "modelVersion": model_version + 1,
                      "modelStructure": f"{model_version + 1}\nstructure;newer\n",
                      "versionStructures": f"{model_version} {model_structure.splitlines()[1]}\n{model_version + 1} structure;newer\n"}
# The old versions' sources, which the host asks for to compile a migration. None are in it: see 1c.
evergreen_gz = gzip.compress(b"", mtime=0)
deployed = [BAD]
downloads = []


class GitHub(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        body, status = None, 200
        if self.path == f"/repos/{REPO}/branches/deployed":
            body = json.dumps({"name": "deployed", "commit": {"sha": deployed[0]}}).encode()
        else:
            prefix = f"/{REPO}/releases/download/build-"
            if self.path.startswith(prefix):
                name, _, file = self.path[len(prefix):].partition("/")
                if name in builds and file == "manifest.json":
                    body = json.dumps({k: v for k, v in builds[name].items() if k != "versionStructures"}).encode()
                elif name in builds and file == "version-structures.gz" and builds[name].get("versionStructures"):
                    body = gzip.compress(builds[name]["versionStructures"].encode(), mtime=0)
                elif name in builds and file == "evergreen.gz":
                    body = evergreen_gz
                elif name in builds and file == "elm" and not builds[name].get("elmGz"):
                    body = program
                    downloads.append(name)
                elif name in builds and file == "assets.gz" and builds[name].get("assets"):
                    body = assets_gz
                elif name in builds and file == "elm.gz" and builds[name].get("elmGz"):
                    body = program_gz
                    downloads.append(name)
        if body is None:
            body, status = b'{"message": "Not Found"}', 404
        self.send_response(status)
        self.send_header("content-length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


web = http.server.ThreadingHTTPServer(("127.0.0.1", 0), GitHub)
threading.Thread(target=web.serve_forever, daemon=True).start()
url = f"http://10.0.2.2:{web.server_address[1]}"  # QEMU's address for this machine


def fail(msg):
    print("FAIL:", msg)
    if os.path.exists(serial_path):
        print("---- the host's lines in the serial log ----")
        for line in open(serial_path, errors="replace").read().splitlines():
            if line.startswith(("[update]", "[host] running", "[host] switch", "[host] build", "[host] not ",
                                "[host] the ", "[host] couldn't", "[net]", "[persist]", "[boot]")):
                print(line[:300])
    if qemu and qemu.poll() is None:
        qemu.kill()
    sys.exit(1)


def serial():
    return open(serial_path, errors="replace").read() if os.path.exists(serial_path) else ""


def wait_for(text, timeout=300):
    end = time.time() + timeout
    while text not in serial():
        if time.time() > end:
            fail(f"timed out waiting for {text!r}")
        if qemu.poll() is not None:
            fail(f"QEMU exited while waiting for {text!r}")
        time.sleep(0.5)


# A build left from before, which must be gone once the host has switched (a build is
# about 30 MB).
part = os.path.join(tmp, "part.img")
subprocess.run(["dd", f"if={disk}", f"of={part}", "bs=1M", "skip=1", f"count={os.path.getsize(disk) // 2**20 - 2}", "conv=sparse", "status=none"], check=True)
for c in ["mkdir programs", "mkdir programs/old", f"write {ROOT}/build/host-version programs/old/elm"]:
    subprocess.run(["debugfs", "-w", "-R", c, part], check=True, capture_output=True)
subprocess.run(["dd", f"if={part}", f"of={disk}", "bs=1M", "seek=1", "conv=notrunc", "status=none"], check=True)

qemu = subprocess.Popen(
    ["qemu-system-x86_64", *accel, "-m", "4G", "-smp", "2",
     "-kernel", f"{ROOT}/build/bzImage", "-initrd", f"{ROOT}/build/initramfs.cpio",
     "-drive", f"if=virtio,format=raw,file={disk}", "-nic", "user,model=virtio-net-pci",
     "-append", "console=ttyS0 loglevel=4 mac80211_hwsim.radios=0 ELMOS_CURSOR=software ELMOS_TEST=1"
     f" ELMOS_UPDATES=1 ELMOS_UPDATE_API={url} ELMOS_UPDATE_DOWNLOAD={url}"
     " ELMOS_UPDATE_FIRST=2 ELMOS_UPDATE_EVERY=3",
     "-vga", "none", "-device", "virtio-gpu-pci,xres=1920,yres=1080", "-display", "none",
     "-no-reboot", "-serial", f"file:{serial_path}"])


facts = Facts(serial, fail, lambda: qemu.poll() is None)


# ---- 1. a build that changes the host

wait_for("first frame")
wait_for(f"build {BAD[:12]} is deployed, but it changes the host: flash the USB stick again to run it")
if downloads or "switching from" in serial():
    fail("the host downloaded or switched to a build for another host")
facts.wait("notice", lambda text: "flash" in text, "a notice that the USB stick needs flashing")
print("a build for another host: not downloaded, the host says (and shows) the USB stick needs flashing")

# ---- 1b. a build whose program is too big

deployed[0] = BIG
wait_for(f"build {BIG[:12]} is deployed, but its program is 2049 MiB")
if downloads or "switching from" in serial():
    fail("the host downloaded or switched to a build that is too big")
facts.wait("cornerNotices", lambda texts: any(BIG[:12] in t and "2049 MiB" in t for t in texts), "a notice that the build is too big")
print("a build that is too big: not downloaded, and the screen says why")

# ---- 1c. a build of newer types, whose migration can't be compiled

deployed[0] = NEWER
wait_for(f"build {NEWER[:12]} is deployed, but the migration of your saved data to it couldn't be compiled")
if downloads != [NEWER[:12]] or "switching from" in serial():
    fail("the host switched to a build it has no migration to")
downloads.clear()
facts.wait("cornerNotices", lambda texts: any(NEWER[:12] in t and "migration" in t for t in texts), "a notice that the migration failed")
print("a build of newer types whose migration can't be compiled: not switched to, and the screen says why")

# ---- 2. a build it can run

deployed[0] = GOOD
wait_for(f"[host] switched to build {GOOD[:12]}")
switched = serial().index("[host] switching from")
if downloads != [GOOD[:12]]:
    fail(f"expected one download of build {GOOD[:12]}, got {downloads}")
# The new build writes all the facts when it starts.
facts.wait("notice", lambda text: text == "", "no notice after switching to the deployed build", since=switched)
time.sleep(5)  # the updater's next checks must find it up to date
if facts.get("notice", since=switched) != "":
    fail(f"a notice came back after switching to the deployed build: {facts.get('notice')!r}")
if downloads != [GOOD[:12]] or serial().count("switching from") != 1:
    fail("the host downloaded or switched again after it was up to date")
qemu.kill()
qemu.wait()

part = os.path.join(tmp, "part.img")
subprocess.run(["dd", f"if={disk}", f"of={part}", "bs=1M", "skip=1", f"count={os.path.getsize(disk) // 2**20 - 2}", "conv=sparse", "status=none"], check=True)
subprocess.run(["e2fsck", "-fy", part], capture_output=True)
current = subprocess.run(["debugfs", "-R", "cat /programs/current", part], capture_output=True).stdout
if current != f"{GOOD[:12]}\n".encode():
    fail(f"programs/current is {current!r}, not {GOOD[:12]}")
listing = subprocess.run(["debugfs", "-R", "ls -l /programs", part], capture_output=True, text=True).stdout
if " old" in listing or GOOD[:12] not in listing:
    fail(f"after the switch programs/ should hold only build {GOOD[:12]}:\n{listing}")
print(f"followed deployed to build {GOOD[:12]}: downloaded, checked, switched, and current")

# ---- 3. a build made on this computer

# Its manifest says typesChanged, wrongly (its types are the deployed build's): the host
# goes by the types.
LOCAL = "local-0123456789ab"
manifest = os.path.join(tmp, "manifest.json")
json.dump({"commit": f"{GOOD[:12]}-local", "builtIn": open(f"{ROOT}/build/commit").read().strip(),
           "hostVersion": host_version, "modelVersion": model_version, "typesChanged": True,
           "modelShape": open(f"{ROOT}/build/wire/src/model-shape").read(),
           "modelStructure": model_structure}, open(manifest, "w"))
name_file = os.path.join(tmp, "current")
open(name_file, "w").write(LOCAL + "\n")
# With the running build's assets, as build.rs copies them.
for c in [f"mkdir programs/{LOCAL}", f"mkdir programs/{LOCAL}/assets",
          *[f"write {assets_dir}/{n} programs/{LOCAL}/assets/{n}" for n in asset_names],
          f"write {ROOT}/build/elm programs/{LOCAL}/elm",
          f"sif programs/{LOCAL}/elm mode 0100755", f"write {manifest} programs/{LOCAL}/manifest.json",
          "rm programs/current", f"write {name_file} programs/current"]:
    subprocess.run(["debugfs", "-w", "-R", c, part], check=True, capture_output=True)
subprocess.run(["dd", f"if={part}", f"of={disk}", "bs=1M", "seek=1", "conv=notrunc", "status=none"], check=True)
downloads.clear()
os.remove(serial_path)

qmp_path = os.path.join(tmp, "qmp.sock")
qemu = subprocess.Popen(
    ["qemu-system-x86_64", *accel, "-m", "4G", "-smp", "2",
     "-kernel", f"{ROOT}/build/bzImage", "-initrd", f"{ROOT}/build/initramfs.cpio",
     "-drive", f"if=virtio,format=raw,file={disk}", "-nic", "user,model=virtio-net-pci",
     "-append", "console=ttyS0 loglevel=4 mac80211_hwsim.radios=0 ELMOS_CURSOR=software ELMOS_TEST=1"
     f" ELMOS_UPDATES=1 ELMOS_UPDATE_API={url} ELMOS_UPDATE_DOWNLOAD={url}"
     " ELMOS_UPDATE_FIRST=2 ELMOS_UPDATE_EVERY=3",
     "-vga", "none", "-device", "virtio-gpu-pci,xres=1920,yres=1080", "-display", "none",
     "-device", "qemu-xhci,id=xhci", "-device", "usb-tablet",
     "-no-reboot", "-serial", f"file:{serial_path}", "-qmp", f"unix:{qmp_path},server=on,wait=off"])
for _ in range(100):
    if os.path.exists(qmp_path):
        break
    time.sleep(0.1)
qmp = socket.socket(socket.AF_UNIX)
qmp.connect(qmp_path)
qmp_file = qmp.makefile("rw")
qmp_file.readline()


def qmp_cmd(name, **args):
    qmp_file.write(json.dumps({"execute": name, "arguments": args}) + "\n")
    qmp_file.flush()
    while True:
        r = json.loads(qmp_file.readline())
        if "error" in r:
            fail(f"QMP {name}: {r['error']}")
        if "return" in r:
            return r["return"]


def click(label):
    x, y = facts.button(label, 60)
    w, h = 1920, 1080
    mode = re.findall(r"\[host\] display \S+ (\d+)x(\d+)", serial())
    if mode:
        w, h = map(int, mode[-1])
    qmp_cmd("input-send-event", events=[
        {"type": "abs", "data": {"axis": "x", "value": int(x / w * 0x7fff)}},
        {"type": "abs", "data": {"axis": "y", "value": int(y / h * 0x7fff)}}])
    time.sleep(1)
    for down in [True, False]:
        qmp_cmd("input-send-event", events=[{"type": "btn", "data": {"button": "left", "down": down}}])
        time.sleep(0.3)


qmp_cmd("qmp_capabilities")
wait_for("first frame")
time.sleep(10)  # several of the updater's checks
if downloads or "switching from" in serial():
    fail("the host left the build made on this computer by itself")
print("a build made on this computer: left alone")
# The Code button is in the app list (Main.showAppList), which the Windows key shows and
# hides. Elm OS starts with it shown, and the restored Model keeps it as it was.
def list_shown():
    return any(b["label"] == "Power off" for b in facts.get("buttons") or [])


if not list_shown():
    qmp_cmd("send-key", keys=[{"type": "qcode", "data": "meta_l"}])
click("Code")
# The keyboard and the mouse are separate devices: wait for the click to open the Code app
# before the Windows key hides the list, or the key could reach Elm first.
facts.wait("windows", lambda open_: "Code" in sum(open_, []), "the Code button to open the Code app")
if list_shown():
    qmp_cmd("send-key", keys=[{"type": "qcode", "data": "meta_l"}])
facts.wait("buttons", lambda bs: not any(b["label"] == "Power off" for b in bs), "the app list to close")
deployed[0] = OTHER
click("Back to deployed build")
wait_for(f"build {OTHER[:12]} is deployed, but it can't read this build's Model", timeout=60)
if downloads or "switching from" in serial():
    fail("the host downloaded or switched to a build that can't read the Model")
print("\"Back to deployed build\": refused for a build that can't read the Model")
# The Code app shows why, in place of the code and its buttons.
click("Back to code")
deployed[0] = GOOD
click("Back to deployed build")
wait_for(f"[host] switched to build {GOOD[:12]}", timeout=120)
if f"switching from build {LOCAL} to build {GOOD[:12]}" not in serial():
    fail(f"the host didn't switch from build {LOCAL}")
# (No download: build GOOD is still on the disk from part 2.)
time.sleep(3)
if "Back to deployed build" in json.dumps(facts.get("buttons") or []):
    fail("the Code app still offers to go back to the deployed build")
qemu.kill()
qemu.wait()
subprocess.run(["dd", f"if={disk}", f"of={part}", "bs=1M", "skip=1", f"count={os.path.getsize(disk) // 2**20 - 2}", "conv=sparse", "status=none"], check=True)
subprocess.run(["e2fsck", "-fy", part], capture_output=True)
current = subprocess.run(["debugfs", "-R", "cat /programs/current", part], capture_output=True).stdout
if current != f"{GOOD[:12]}\n".encode():
    fail(f"programs/current is {current!r}, not {GOOD[:12]}")
print(f"\"Back to deployed build\": switched from {LOCAL} to build {GOOD[:12]}")
print("PASS")
