"""Types text into the Elm OS running on this computer, as if on its keyboard: a stand-in for
a clipboard shared with it. Either in QEMU (make run, make run-cpu, make run-usb), through its
control socket (build/qemu-qmp.sock), or in the dev runner (make dev), through its own
(build/dev-keys.sock, host/dev/src/main.rs). With both running, the one started last.

The text is what's piped in, or else the clipboard (wl-paste, xclip, xsel or pbpaste).
Click the text box in Elm OS first. Keys are a US keyboard's; characters it doesn't have
are left out, and said so.

    make paste                    the clipboard
    echo hello | make paste       what's piped in
"""
import json, os, shutil, socket, subprocess, sys, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
QEMU = os.path.join(ROOT, "build", "qemu-qmp.sock")
DEV = os.path.join(ROOT, "build", "dev-keys.sock")

# A US keyboard: the key for each character (QEMU's name for it), and whether it needs shift.
KEYS = {" ": ("spc", False), "\n": ("ret", False), "\t": ("tab", False)}
for c in "abcdefghijklmnopqrstuvwxyz":
    KEYS[c] = (c, False)
    KEYS[c.upper()] = (c, True)
for c in "0123456789":
    KEYS[c] = (c, False)
for c, key in zip(")!@#$%^&*(", "0123456789"):
    KEYS[c] = (key, True)
for plain, shifted, key in [("-", "_", "minus"), ("=", "+", "equal"), ("[", "{", "bracket_left"),
                            ("]", "}", "bracket_right"), ("\\", "|", "backslash"), (";", ":", "semicolon"),
                            ("'", '"', "apostrophe"), (",", "<", "comma"), (".", ">", "dot"),
                            ("/", "?", "slash"), ("`", "~", "grave_accent")]:
    KEYS[plain] = (key, False)
    KEYS[shifted] = (key, True)

# The dev runner takes Linux's codes for the keys (input-event-codes.h), here a row at a time.
CODES = {"shift": 42, "spc": 57, "ret": 28, "tab": 15, "backslash": 43, "grave_accent": 41}
for first, row in [(2, "1 2 3 4 5 6 7 8 9 0 minus equal"),
                   (16, "q w e r t y u i o p bracket_left bracket_right"),
                   (30, "a s d f g h j k l semicolon apostrophe"),
                   (44, "z x c v b n m comma dot slash")]:
    for i, key in enumerate(row.split()):
        CODES[key] = first + i


def clipboard():
    for command in (["wl-paste", "--no-newline"], ["xclip", "-selection", "clipboard", "-o"],
                    ["xsel", "--clipboard", "--output"], ["pbpaste"]):
        if shutil.which(command[0]):
            r = subprocess.run(command, capture_output=True, text=True)
            if r.returncode == 0:
                return r.stdout
    sys.exit("No clipboard tool found (wl-paste, xclip, xsel or pbpaste); pipe the text in instead.")


text = sys.stdin.read() if not sys.stdin.isatty() else clipboard()
# A copied token or line usually ends in a newline that isn't meant to be typed.
text = text.rstrip("\n")


def connect():
    """The one that answers; a socket stays behind when what made it is killed."""
    there = [p for p in (QEMU, DEV) if os.path.exists(p)]
    for path in sorted(there, key=os.path.getmtime, reverse=True):
        s = socket.socket(socket.AF_UNIX)
        try:
            s.connect(path)
            return path, s
        except OSError:
            s.close()
    sys.exit("Elm OS isn't running: start it with make dev or make run first.")


path, s = connect()
f = s.makefile("rw")


def cmd(name, **args):
    f.write(json.dumps({"execute": name, "arguments": args}) + "\n")
    f.flush()
    while True:
        r = json.loads(f.readline())
        if "error" in r:
            sys.exit(f"QEMU said no to {name}: {r['error']}")
        if "return" in r:
            return


if path == QEMU:
    f.readline()
    cmd("qmp_capabilities")
skipped = set()
for ch in text:
    if ch not in KEYS:
        skipped.add(ch)
        continue
    key, shift = KEYS[ch]
    if path == DEV:
        # Each line is a key's code, then 1 as it goes down or 0 as it comes up.
        held = ([CODES["shift"]] if shift else []) + [CODES[key]]
        f.write("".join([f"{code} 1\n" for code in held] + [f"{code} 0\n" for code in reversed(held)]))
        continue
    # Held for 30 ms, then a pause: QEMU releases the keys itself after the hold, and a
    # second press of the same key before that would be lost. Faster than this, keys go
    # missing in a QEMU without KVM.
    cmd("send-key", keys=([{"type": "qcode", "data": "shift"}] if shift else []) + [{"type": "qcode", "data": key}],
        **{"hold-time": 30})
    time.sleep(0.12)
f.flush()
print(f"typed {len(text) - sum(text.count(c) for c in skipped)} characters into {'QEMU' if path == QEMU else 'make dev'}")
if skipped:
    print("left out (not on a US keyboard): " + " ".join(repr(c) for c in sorted(skipped)))
