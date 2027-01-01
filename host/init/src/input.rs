//! Input devices: every /dev/input/event* device. Devices come and go (USB keyboards
//! show up a moment after boot, or get plugged in later), so the list is rescanned now
//! and then.
//!
//! Mice move the pointer by relative motion, tablets (QEMU's) by absolute position.
//! Mouse motion is scaled by the UI scale (Elm sends it with the cursor colour), so the
//! same hand movement crosses the same amount of UI on a 1x and a 2x screen, and
//! accelerated like libinput's default for mice: slow movements stay precise, fast ones
//! go further. This is done here rather than in Elm because the cursor plane is moved
//! straight from these numbers, without waiting for Elm or a frame.
//! A touchpad reports absolute finger positions too, but it should feel like a
//! mouse: the pointer moves by how far the finger moves, and a quick tap clicks.
//! Two fingers moving together scroll instead, "naturally" (the content follows the
//! fingers, as on phones and by default on macOS, Windows and GNOME).
//! Each finger is followed on its own (the ABS_MT_* slots), so a finger landing or
//! lifting never makes the pointer jump or lose motion, and while the pad is pressed
//! down (a click held) the pointer follows whichever finger moves: the thumb holding
//! the click rests, the other finger drags. Touchpads without slots fall back to the
//! kernel's single-touch emulation (ABS_X/ABS_Y follow one finger, BTN_TOOL_DOUBLETAP
//! says two are down).
//! Palms: a finger that lands near the left, right or top edge of the pad (where a
//! palm rests while typing, or about to type) never taps, and neither does any touch
//! that starts just after a key was typed (libinput's "disable while typing", for taps
//! only: the pointer still moves). A palm on the edge next to a tapping finger doesn't
//! make the tap a two-finger (right) click either.
//! Tap and drag: tap, then touch again straight away (within TAP_DRAG_WINDOW) and
//! move: the button stays down until that finger lifts, as with libinput. Tapping
//! twice is a double click.
//!
//! While Elm has captured the pointer (`Effect::CapturePointer`, for a game), the pointer
//! stays where it is, and the motion goes to Elm as it comes from the device: a mouse's
//! counts, not accelerated or scaled, or a touchpad's movement in the pixels it would move
//! the pointer. A tablet's absolute positions are ignored then.
//!
//! Sends Elm:
//!   {"t":"mouse","x":X,"y":Y}            absolute pixels
//!   ToElm::MouseMotion { dx, dy }        instead, while the pointer is captured
//!   {"t":"button","b":N,"down":true}     N: 0 left, 1 right, 2 middle
//!   {"t":"wheel","dy":N}                 scroll wheel clicks, positive away from you (up)
//!   {"t":"gesture","dx":F,"dy":F,"pinch":F} two-finger scrolling, UI pixels (positive down, right), or a pinch (spread ratio)
//!   {"t":"scrollMomentum","velocity":F}  the fingers lifted: keep going at F UI px/s
//!   {"t":"key","code":C,"down":true}     C: Linux KEY_* code
//!   {"t":"key","code":C,"down":true,"repeat":true}   held down (autorepeat)
//!   ToElm::Lid { closed }                a laptop's lid closed or opened (EV_SW SW_LID)
//!
//! The lid: Elm decides what closing it does (Main.elm: sleep, unless a screen other
//! than the built-in one is on). Sleeping is `PowerAction::Sleep` (host.rs).
//!
//! Keyboard lights: Elm decides whether Caps Lock is on (it toggles it on KEY_CAPSLOCK)
//! and says so with `Effect::KeyboardLights`. The light is only lit here, on every
//! keyboard that has one, and on one plugged in later. The kernel's own keyboard
//! handling is off (sys.rs, KDSKBMODE K_OFF), so nothing else lights it.

use protocol::ToElm;
use std::fs::File;
use std::io::{Read, Write};
use std::os::fd::AsRawFd;
use std::os::unix::fs::OpenOptionsExt;

use crate::elm;
use crate::sys;

const EV_SYN: u16 = 0;
const SYN_REPORT: u16 = 0;
const EV_KEY: u16 = 1;
const EV_REL: u16 = 2;
const EV_ABS: u16 = 3;
const EV_SW: u16 = 0x05;
const EV_LED: u16 = 0x11;
const SW_LID: u16 = 0x00;
const LED_CAPSL: u16 = 1;
const REL_X: u16 = 0;
const REL_Y: u16 = 1;
const REL_WHEEL: u16 = 8;
const ABS_X: u16 = 0;
const ABS_Y: u16 = 1;
const ABS_MT_SLOT: u16 = 0x2f;
const ABS_MT_POSITION_X: u16 = 0x35;
const ABS_MT_POSITION_Y: u16 = 0x36;
const ABS_MT_TRACKING_ID: u16 = 0x39;
/// The most fingers followed at once.
const MAX_SLOTS: usize = 16;
/// How much of the touchpad's width, at its left and right edges, and of its height,
/// at its top edge, is palm country: a finger landing there doesn't tap (libinput's
/// edge palm zones are the same size).
const PALM_EDGE_SIDES: f64 = 0.08;
const PALM_EDGE_TOP: f64 = 0.05;
/// How long after a key is typed a touch can't tap.
const TAP_AFTER_TYPING: f64 = 0.5;
/// How long a tap's click is held, and how soon after it a touch drags with it.
const TAP_DRAG_WINDOW: f64 = 0.2;
/// The fingers' speed as they lift is their scrolling over this many seconds before.
const MOMENTUM_WINDOW: f64 = 0.1;
/// A finger that lands alone holds its pointer motion back this long (seconds), in
/// case it is the first of two fingers landing to scroll: the second one rarely lands
/// in the same instant. If no second finger comes the held motion catches up, so a
/// one-finger move only starts this much later; if one does, the motion is dropped
/// and the pointer stays where it was. (libinput ignores a touch's first 3 reports.)
const SETTLE_LANDING: f64 = 0.05;
/// When fingers lift from a scroll one at a time, the one left behind doesn't move
/// the pointer for this long (seconds): it is most likely lifting too.
/// (libinput's gesture switch timeout.)
const SETTLE_LIFTING: f64 = 0.1;
/// If the fingers held still this long before lifting, nothing glides.
const MOMENTUM_STILL: f64 = 0.05;
/// The fastest glide, in UI pixels a second: a flick shouldn't fly off to the end.
const MOMENTUM_MAX: f64 = 8000.0;
const KEY_POWER: u16 = 116;
/// Ctrl, Shift, Alt and Super (left and right): held for Ctrl+click and the like, so
/// pressing one isn't typing.
const MODIFIERS: [u16; 8] = [29, 42, 54, 56, 97, 100, 125, 126];
/// How long after waking the power button is ignored (`Inputs::woke`).
const POWER_AFTER_WAKING: f64 = 3.0;
const BTN_MISC: u16 = 0x100;
const BTN_LEFT: u16 = 0x110;
const BTN_RIGHT: u16 = 0x111;
const BTN_MIDDLE: u16 = 0x112;
const BTN_TOOL_FINGER: u16 = 0x145;
const BTN_TOUCH: u16 = 0x14a;
const BTN_TOOL_DOUBLETAP: u16 = 0x14d;
const BTN_TOOL_TRIPLETAP: u16 = 0x14e;
const BTN_TOOL_QUADTAP: u16 = 0x14f;
const INPUT_PROP_POINTER: usize = 0;
const KEY_CNT: usize = 0x300;

#[repr(C)]
#[derive(Clone, Copy, Default)]
struct InputEvent {
    sec: i64,
    usec: i64,
    type_: u16,
    code: u16,
    value: i32,
}

#[repr(C)]
#[derive(Clone, Copy, Default)]
struct AbsInfo {
    value: i32,
    minimum: i32,
    maximum: i32,
    fuzz: i32,
    flat: i32,
    resolution: i32,
}

const fn ior(nr: u64, size: u64) -> u64 {
    (2 << 30) | (size << 16) | ((b'E' as u64) << 8) | nr
}

fn ioctl_read<T>(f: &File, request: u64, out: &mut T) -> bool {
    // SAFETY: each request below reads into a buffer of its stated size.
    unsafe { libc::ioctl(f.as_raw_fd(), request as _, out as *mut T) >= 0 }
}

/// One finger on a touchpad (an ABS_MT_* slot).
#[derive(Clone, Copy)]
struct Contact {
    id: i32, // the kernel's tracking id, -1: no finger
    x: i32,
    y: i32,
    // where it was at the last SYN_REPORT, if it was down then
    seen: bool,
    prev_x: i32,
    prev_y: i32,
    // landed near the pad's left, right or top edge: maybe a palm, so it doesn't tap
    edge: bool,
}

impl Default for Contact {
    fn default() -> Contact {
        Contact { id: -1, x: 0, y: 0, seen: false, prev_x: 0, prev_y: 0, edge: false }
    }
}

struct Device {
    file: File,
    name: String,     // eventN
    caps_light: bool, // a keyboard with a Caps Lock light
    lid: bool,        // a laptop's lid switch
    has_abs: bool,
    touchpad: bool,
    ax: AbsInfo,
    ay: AbsInfo,
    // touchpad state
    mt: bool, // reports each finger (ABS_MT_* slots), not only the emulated one
    slot: usize,
    contacts: Vec<Contact>, // by slot; one (the emulated finger) without slots
    buttons: u8, // bit n: the pad's button n is pressed down
    touching: bool,
    tap_moved: f64,
    tap_clicked: bool,
    fingers: i32, // most fingers down during this touch
    // most fingers down at once during this touch that landed away from the edges
    tap_fingers: i32,
    landed: bool, // this touch's first report was seen (where it landed is known)
    typing: bool, // this touch started just after a key was typed: it doesn't tap
    tools: u8,    // bit n: the BTN_TOOL_* for n + 1 fingers is down
    scroll: f64,  // two-finger scrolling since the last SYN_REPORT, in device pixels
    scroll_x: f64,
    pinch: f64, // how much two fingers spread since the last SYN_REPORT (1: not at all)
    // this scroll's recent reports (when, UI pixels), for its speed as the fingers lift
    scroll_reports: Vec<(f64, f64)>,
    touch_start: f64,
    // fingers down at the last report of this touch (0: none yet)
    last_fingers: i32,
    // until when (evdev time) the pointer motion is held back (see SETTLE_LANDING)
    settle_until: f64,
    // whether the held motion catches up once settled (else it's dropped)
    settle_keep: bool,
    // two fingers scrolled or pinched since the finger count last changed
    gesturing: bool,
    // the held motion, in device pixels
    held_x: f64,
    held_y: f64,
    frac_x: f64,
    frac_y: f64,
    // mouse state: motion since the last SYN_REPORT, and how fast the mouse was moving
    rel_x: i32,
    rel_y: i32,
    last_motion: f64,
    velocity: f64, // counts per millisecond
}

fn test_bit(bits: &[u8], bit: usize) -> bool {
    bits.get(bit / 8).is_some_and(|b| b >> (bit % 8) & 1 == 1)
}

impl Device {
    fn open(name: &str) -> Option<Device> {
        let path = format!("/dev/input/{name}");
        // Writable for the keyboard lights; read-only if it can't be.
        let open = |write: bool| {
            std::fs::OpenOptions::new()
                .read(true)
                .write(write)
                .custom_flags(libc::O_NONBLOCK | libc::O_CLOEXEC)
                .open(&path)
        };
        let file = open(true).or_else(|_| open(false)).ok()?;
        let size = std::mem::size_of::<AbsInfo>() as u64;
        let (mut ax, mut ay) = (AbsInfo::default(), AbsInfo::default());
        let has_abs = ioctl_read(&file, ior(0x40 + ABS_X as u64, size), &mut ax)
            && ioctl_read(&file, ior(0x40 + ABS_Y as u64, size), &mut ay)
            && ax.maximum > ax.minimum
            && ay.maximum > ay.minimum;
        let mut props = [0u8; 8];
        let mut keys = [0u8; KEY_CNT / 8 + 1];
        ioctl_read(&file, ior(0x09, props.len() as u64), &mut props);
        ioctl_read(&file, ior(0x20 + EV_KEY as u64, keys.len() as u64), &mut keys);
        let mut leds = [0u8; 2];
        ioctl_read(&file, ior(0x20 + EV_LED as u64, leds.len() as u64), &mut leds);
        let mut switches = [0u8; 2];
        ioctl_read(&file, ior(0x20 + EV_SW as u64, switches.len() as u64), &mut switches);
        let lid = test_bit(&switches, SW_LID as usize);
        let touchpad = has_abs && (test_bit(&props, INPUT_PROP_POINTER) || test_bit(&keys, BTN_TOOL_FINGER as usize));
        // Slots, with the fingers' positions in their own ranges (usually ABS_X's).
        let (mut mslot, mut mx, mut my) = (AbsInfo::default(), AbsInfo::default(), AbsInfo::default());
        let mt = touchpad
            && ioctl_read(&file, ior(0x40 + ABS_MT_SLOT as u64, size), &mut mslot)
            && ioctl_read(&file, ior(0x40 + ABS_MT_POSITION_X as u64, size), &mut mx)
            && ioctl_read(&file, ior(0x40 + ABS_MT_POSITION_Y as u64, size), &mut my)
            && mslot.maximum > 0
            && mx.maximum > mx.minimum
            && my.maximum > my.minimum;
        if mt {
            (ax, ay) = (mx, my);
        }
        let mut devname = [0u8; 128];
        ioctl_read(&file, ior(0x06, devname.len() as u64), &mut devname);
        let end = devname.iter().position(|&b| b == 0).unwrap_or(0);
        let devname = if end == 0 {
            "?".into()
        } else {
            String::from_utf8_lossy(&devname[..end]).into_owned()
        };
        log!(
            "host",
            "input {}: {}{}",
            path,
            devname,
            if mt {
                format!(" (touchpad, {} fingers)", mslot.maximum + 1)
            } else if touchpad {
                " (touchpad)".into()
            } else if has_abs {
                " (absolute)".into()
            } else if lid {
                " (lid switch)".into()
            } else {
                String::new()
            }
        );
        let slots = if mt { (mslot.maximum as usize + 1).min(MAX_SLOTS) } else { 1 };
        let mut dev = Device::new(file, name, has_abs, touchpad, ax, ay, slots);
        dev.mt = mt;
        dev.slot = (mslot.value.max(0) as usize).min(slots - 1);
        dev.caps_light = test_bit(&leds, LED_CAPSL as usize);
        dev.lid = lid;
        Some(dev)
    }

    fn new(file: File, name: &str, has_abs: bool, touchpad: bool, ax: AbsInfo, ay: AbsInfo, slots: usize) -> Device {
        Device {
            file,
            name: name.to_owned(),
            caps_light: false,
            lid: false,
            has_abs,
            touchpad,
            ax,
            ay,
            mt: false,
            slot: 0,
            contacts: vec![Contact::default(); slots.max(1)],
            buttons: 0,
            touching: false,
            tap_moved: 0.0,
            tap_clicked: false,
            fingers: 0,
            tap_fingers: 0,
            landed: false,
            typing: false,
            tools: 0,
            scroll: 0.0,
            scroll_x: 0.0,
            pinch: 1.0,
            scroll_reports: Vec::new(),
            touch_start: 0.0,
            last_fingers: 0,
            settle_until: 0.0,
            settle_keep: false,
            gesturing: false,
            held_x: 0.0,
            held_y: 0.0,
            frac_x: 0.0,
            frac_y: 0.0,
            rel_x: 0,
            rel_y: 0,
            last_motion: 0.0,
            velocity: 0.0,
        }
    }
}

impl Device {
    /// Whether the lid is closed now (EVIOCGSW), if this is a lid switch.
    fn lid_closed(&self) -> Option<bool> {
        if !self.lid {
            return None;
        }
        let mut switches = [0u8; 2];
        ioctl_read(&self.file, ior(0x1b, switches.len() as u64), &mut switches)
            .then(|| test_bit(&switches, SW_LID as usize))
    }

    /// Lights the Caps Lock light, or puts it out.
    fn light_caps(&self, on: bool) {
        if !self.caps_light {
            return;
        }
        let events = [
            InputEvent { type_: EV_LED, code: LED_CAPSL, value: on as i32, ..InputEvent::default() },
            InputEvent { type_: EV_SYN, code: SYN_REPORT, value: 0, ..InputEvent::default() },
        ];
        // SAFETY: InputEvent is the kernel's struct input_event, plain data.
        let bytes =
            unsafe { std::slice::from_raw_parts(events.as_ptr() as *const u8, std::mem::size_of_val(&events)) };
        if let Err(e) = (&self.file).write_all(bytes) {
            log!("host", "input /dev/input/{}: setting the Caps Lock light: {e}", self.name);
        }
    }
}

fn send_button(b: i32, down: bool) {
    elm::send(&ToElm::Button { b, down });
}

/// Where the pointer can go: the displays' rectangles (x, y, w, h), which Elm can
/// arrange (`Effect::ArrangeDisplays`), in one space (protocol::Display).
#[derive(Clone, Debug, PartialEq)]
pub struct Area {
    pub rects: Vec<(i32, i32, u32, u32)>,
}

impl Area {
    /// One w x h display.
    pub fn single(w: u32, h: u32) -> Area {
        Area { rects: vec![(0, 0, w.max(1), h.max(1))] }
    }

    /// The smallest rectangle around every display.
    pub fn bounds(&self) -> (i32, i32, u32, u32) {
        let x0 = self.rects.iter().map(|r| r.0).min().unwrap_or(0);
        let y0 = self.rects.iter().map(|r| r.1).min().unwrap_or(0);
        let x1 = self.rects.iter().map(|r| r.0 + r.2 as i32).max().unwrap_or(1);
        let y1 = self.rects.iter().map(|r| r.1 + r.3 as i32).max().unwrap_or(1);
        (x0, y0, (x1 - x0).max(1) as u32, (y1 - y0).max(1) as u32)
    }

    /// The display (an index into `rects`) the point is on, if any.
    pub fn find(&self, x: i32, y: i32) -> Option<usize> {
        self.rects
            .iter()
            .position(|&(rx, ry, w, h)| x >= rx && y >= ry && x < rx + w as i32 && y < ry + h as i32)
    }

    /// The point on a display nearest to (x, y): the pointer can't leave the
    /// displays, and slides along an edge that has no display past it.
    pub fn clamp(&self, x: i32, y: i32) -> (i32, i32) {
        if self.find(x, y).is_some() {
            return (x, y);
        }
        self.rects
            .iter()
            .map(|&(rx, ry, w, h)| (x.clamp(rx, rx + w as i32 - 1), y.clamp(ry, ry + h as i32 - 1)))
            .min_by_key(|&(cx, cy)| (cx - x) as i64 * (cx - x) as i64 + (cy - y) as i64 * (cy - y) as i64)
            .unwrap_or((x, y))
    }

    /// The width of the display the point is on (or the first display).
    fn width_at(&self, x: i32, y: i32) -> u32 {
        self.find(x, y).or(if self.rects.is_empty() { None } else { Some(0) }).map_or(1, |i| self.rects[i].2)
    }
}

pub struct Inputs {
    devices: Vec<Device>,
    pub mouse_x: i32,
    pub mouse_y: i32,
    /// When to release a tap's click, if one is pending.
    pub tap_release_at: Option<f64>,
    tap_button: i32,
    /// A touch that came straight after a tap: the tap's click is held until it lifts.
    tap_dragging: bool,
    /// Elm has captured the pointer.
    pub captured: bool,
    /// The UI scale: device pixels per mouse count, before acceleration.
    pub scale: f64,
    // what's left of the pointer's motion after rounding to whole pixels
    frac_x: f64,
    frac_y: f64,
    /// Whether Elm was last told to glide (ScrollMomentum), so a new touch stops it.
    gliding: bool,
    /// Whether Elm last said Caps Lock is on (`Effect::KeyboardLights`), for keyboards
    /// plugged in later.
    caps_lock: bool,
    /// The power button does nothing until then (just after waking: see `woke`).
    power_ignored_until: f64,
    /// When a key (not a modifier) was last pressed, in evdev time: a touch just after
    /// it is a palm, not a tap.
    typed_at: f64,
}

/// How fast two fingers were scrolling as they lifted at `end`, in UI pixels a second,
/// from their reports (when, UI pixels): 0 if they had stopped.
fn momentum(reports: &[(f64, f64)], end: f64) -> f64 {
    let (Some(&(first, _)), Some(&(last, _))) = (reports.first(), reports.last()) else {
        return 0.0;
    };
    if end - last > MOMENTUM_STILL {
        return 0.0;
    }
    // Over the window, or the whole scroll if it was shorter (from the report before
    // its first, which isn't known: count the first report as one report's time).
    let from = (end - MOMENTUM_WINDOW).max(first);
    let recent: Vec<_> = reports.iter().filter(|(t, _)| *t >= from).collect();
    let span = match recent.as_slice() {
        [] => return 0.0,
        [_] => 1.0 / 100.0,
        [a, .., b] => (b.0 - a.0) * recent.len() as f64 / (recent.len() - 1) as f64,
    };
    if span <= 0.0 {
        return 0.0;
    }
    let distance: f64 = recent.iter().map(|(_, dy)| dy).sum();
    (distance / span).clamp(-MOMENTUM_MAX, MOMENTUM_MAX)
}

/// The palm edges, in touchpad units: a finger landing left of `left`, right of
/// `right` or above `top` is maybe a palm.
fn palm_edges(ax: &AbsInfo, ay: &AbsInfo) -> (i32, i32, i32) {
    let side = ((ax.maximum - ax.minimum) as f64 * PALM_EDGE_SIDES) as i32;
    let top = ((ay.maximum - ay.minimum) as f64 * PALM_EDGE_TOP) as i32;
    (ax.minimum + side, ax.maximum - side, ay.minimum + top)
}

/// How much faster than the mouse's own counts the pointer moves, at a speed in counts
/// per millisecond: libinput's "adaptive" profile for mice at its default speed setting
/// (filter-linear.c), assuming 1000 dpi like libinput does without a hardware database.
/// Below 0.07 counts/ms (crawling) it slows down for precision, up to 0.4 it's 1:1,
/// then it rises to 2x at about 1.3 counts/ms (a brisk flick).
pub fn acceleration(velocity: f64) -> f64 {
    let factor = if velocity < 0.07 {
        10.0 * velocity + 0.3
    } else if velocity < 0.4 {
        1.0
    } else {
        1.1 * (velocity - 0.4) + 1.0
    };
    factor.min(2.0)
}

impl Inputs {
    /// No devices yet: the pointer starts in the middle of the first display, and the
    /// first scan() opens the devices.
    pub fn new(area: &Area) -> Inputs {
        let (x, y, w, h) = area.rects.first().copied().unwrap_or((0, 0, 1, 1));
        Inputs {
            devices: Vec::new(),
            mouse_x: x + w as i32 / 2,
            mouse_y: y + h as i32 / 2,
            tap_release_at: None,
            tap_button: 0,
            tap_dragging: false,
            captured: false,
            scale: 1.0,
            frac_x: 0.0,
            frac_y: 0.0,
            gliding: false,
            caps_lock: false,
            power_ignored_until: 0.0,
            typed_at: f64::NEG_INFINITY,
        }
    }

    /// `Effect::KeyboardLights`: lights (or puts out) every keyboard's Caps Lock light.
    pub fn set_caps_lock(&mut self, on: bool) {
        self.caps_lock = on;
        for d in &self.devices {
            d.light_caps(on);
        }
    }

    /// Whether a lid switch says the lid is closed now; None without one.
    pub fn lid_closed(&self) -> Option<bool> {
        self.devices.iter().find_map(|d| d.lid_closed())
    }

    /// Just after waking from sleep. The press of the power button that woke the
    /// computer can reach us as KEY_POWER, which would power it off: ignore the
    /// button for a moment. And the fingers on a touchpad before sleeping have lifted.
    pub fn woke(&mut self) {
        self.power_ignored_until = sys::now() + POWER_AFTER_WAKING;
        for d in &mut self.devices {
            d.touching = false;
            d.tools = 0;
            d.buttons = 0;
            d.scroll_reports.clear();
            for c in &mut d.contacts {
                *c = Contact::default();
            }
        }
    }

    pub fn scan(&mut self) {
        let Ok(dir) = std::fs::read_dir("/dev/input") else {
            return;
        };
        for e in dir.flatten() {
            let name = e.file_name().to_string_lossy().into_owned();
            if name.starts_with("event") && !self.devices.iter().any(|d| d.name == name) && self.devices.len() < 32 {
                if let Some(d) = Device::open(&name) {
                    // A keyboard's lights start off: light it as the others are.
                    if self.caps_lock {
                        d.light_caps(true);
                    }
                    self.devices.push(d);
                }
            }
        }
    }

    pub fn fds(&self) -> Vec<i32> {
        self.devices.iter().map(|d| d.file.as_raw_fd()).collect()
    }

    /// Releases a tap's click once it has been held long enough.
    pub fn release_tap(&mut self, now: f64) {
        if self.tap_release_at.is_some_and(|t| now >= t) {
            send_button(self.tap_button, false);
            self.tap_release_at = None;
        }
    }

    /// The pointer's position goes to Elm once a whole read is done (host.rs), but a
    /// button pressed in the same read must come after the motion before it, or the
    /// click lands where the pointer was. This happens when the system is slow to read
    /// its input, as in QEMU without KVM, and on a quick move-and-click.
    fn send_motion_first(&mut self, moved: bool, area: &Area) {
        if moved {
            (self.mouse_x, self.mouse_y) = area.clamp(self.mouse_x, self.mouse_y);
            elm::send(&ToElm::Mouse { x: self.mouse_x, y: self.mouse_y });
        }
    }

    /// Reads device `i` (index into fds()). Returns whether the pointer moved.
    pub fn read(&mut self, i: usize, area: &Area) -> bool {
        let mut moved = false;
        let mut buf = [0u8; std::mem::size_of::<InputEvent>() * 64];
        loop {
            let got = self.devices[i].file.read(&mut buf);
            match got {
                Ok(n) if n > 0 => {
                    for chunk in buf[..n].chunks_exact(std::mem::size_of::<InputEvent>()) {
                        // SAFETY: the kernel writes whole input_event structs.
                        let ev: InputEvent = unsafe { std::ptr::read_unaligned(chunk.as_ptr() as *const InputEvent) };
                        self.handle(i, &ev, area, &mut moved);
                    }
                }
                Err(e) if e.kind() == std::io::ErrorKind::WouldBlock || e.kind() == std::io::ErrorKind::Interrupted => {
                    break
                }
                _ => {
                    // unplugged
                    log!("host", "input /dev/input/{}: gone", self.devices[i].name);
                    self.devices.remove(i);
                    break;
                }
            }
        }
        moved
    }

    /// Two fingers stopped scrolling (lifted): tell Elm how fast the content should
    /// keep going.
    fn end_scroll(&mut self, i: usize, time: f64) {
        let dev = &mut self.devices[i];
        if dev.scroll_reports.is_empty() {
            return;
        }
        let velocity = momentum(&dev.scroll_reports, time);
        dev.scroll_reports.clear();
        if velocity != 0.0 {
            self.gliding = true;
            elm::send(&ToElm::ScrollMomentum { velocity });
        }
    }

    /// A touchpad position event: where a finger (the current slot's, or the emulated
    /// one) is now. Nothing moves until the SYN_REPORT (touchpad_frame).
    fn touchpad_abs(&mut self, i: usize, code: u16, value: i32) {
        let dev = &mut self.devices[i];
        match (dev.mt, code) {
            (true, ABS_MT_SLOT) => dev.slot = (value.max(0) as usize).min(dev.contacts.len() - 1),
            (true, ABS_MT_TRACKING_ID) => {
                let c = &mut dev.contacts[dev.slot];
                c.id = value;
                c.seen = false; // a new finger (or none): no motion from where the last one was
            }
            (true, ABS_MT_POSITION_X) => dev.contacts[dev.slot].x = value,
            (true, ABS_MT_POSITION_Y) => dev.contacts[dev.slot].y = value,
            (false, ABS_X) => dev.contacts[0].x = value,
            (false, ABS_Y) => dev.contacts[0].y = value,
            _ => {}
        }
    }

    /// A touchpad report is complete: move the pointer by how far a finger moved, or
    /// with two fingers down, scroll. A full swipe across the pad moves the pointer
    /// about one and a half screen widths (of the display it is on).
    fn touchpad_frame(&mut self, i: usize, area: &Area, moved: &mut bool, time: f64) {
        let w = area.width_at(self.mouse_x, self.mouse_y);
        let holding = self.tap_dragging;
        let dev = &mut self.devices[i];
        if !dev.mt {
            // The emulated finger is down while anything touches.
            dev.contacts[0].id = if dev.touching { 0 } else { -1 };
        }
        // Each finger's motion since the last report, in touchpad units. A finger that
        // just landed has none yet.
        let mut motions = Vec::new();
        // Where each finger was and is, for the distance between two.
        let mut moves = Vec::new();
        let mut down = 0;
        let mut away_from_edges = 0;
        let (left, right, top) = palm_edges(&dev.ax, &dev.ay);
        let landing = !dev.landed;
        for c in dev.contacts.iter_mut() {
            if c.id < 0 {
                c.seen = false;
                continue;
            }
            down += 1;
            // Where a finger lands decides whether it is a palm. (Without slots, the
            // emulated finger is new whenever the finger count changes: only where the
            // touch began counts.)
            if if dev.mt { !c.seen } else { landing } {
                c.edge = c.x < left || c.x > right || c.y < top;
            }
            if !c.edge {
                away_from_edges += 1;
            }
            if c.seen {
                motions.push(((c.x - c.prev_x) as f64, (c.y - c.prev_y) as f64));
                moves.push((c.prev_x as f64, c.prev_y as f64, c.x as f64, c.y as f64));
            }
            (c.prev_x, c.prev_y, c.seen) = (c.x, c.y, true);
        }
        if dev.touching {
            dev.landed = true;
            let fingers = if dev.mt {
                away_from_edges
            } else if away_from_edges > 0 {
                dev.fingers
            } else {
                0
            };
            dev.tap_fingers = dev.tap_fingers.max(fingers);
        }
        let fingers = if dev.mt { down } else { 8 - dev.tools.leading_zeros() as i32 };
        let fingers = if dev.touching { fingers } else { 0 };
        let mut catch_up = (0.0, 0.0);
        if fingers != dev.last_fingers {
            // A lone finger lifted before it settled (a quick flick): its motion still
            // counts. Otherwise whatever was held back belonged to the old finger count.
            if dev.last_fingers == 1 && fingers == 0 && dev.settle_keep {
                catch_up = (dev.held_x, dev.held_y);
            }
            (dev.held_x, dev.held_y) = (0.0, 0.0);
            if dev.last_fingers == 0 && fingers == 1 {
                // A finger landed alone: maybe a second is about to land.
                dev.settle_until = time + SETTLE_LANDING;
                dev.settle_keep = true;
            } else if fingers == 1 && dev.gesturing {
                // Down to one finger from a scroll: maybe it's lifting too.
                dev.settle_until = time + SETTLE_LIFTING;
                dev.settle_keep = false;
            } else {
                dev.settle_until = 0.0;
                dev.settle_keep = false;
            }
            dev.last_fingers = fingers;
            dev.gesturing = false;
        }
        if catch_up != (0.0, 0.0) {
            let x = catch_up.0 + dev.frac_x;
            let y = catch_up.1 + dev.frac_y;
            let (whole_x, whole_y) = (x.trunc(), y.trunc());
            (dev.frac_x, dev.frac_y) = (x - whole_x, y - whole_y);
            if whole_x != 0.0 || whole_y != 0.0 {
                self.mouse_x += whole_x as i32;
                self.mouse_y += whole_y as i32;
                *moved = true;
            }
            return;
        }
        if !dev.touching || motions.is_empty() {
            return;
        }
        // Pixels per touchpad unit along x. Along y, correct for touchpads whose units
        // aren't square (the resolutions are units per mm), so diagonals stay diagonal.
        let sx = 1.5 * w as f64 / (dev.ax.maximum - dev.ax.minimum) as f64;
        let mut sy = sx;
        if dev.ax.resolution > 0 && dev.ay.resolution > 0 {
            sy *= dev.ax.resolution as f64 / dev.ay.resolution as f64;
        }
        // Two fingers or more down: scrolling, unless a click is held (pressing the pad
        // with one finger and dragging with another).
        if fingers >= 2 && dev.buttons == 0 && !holding {
            dev.frac_x = 0.0;
            dev.frac_y = 0.0;
            dev.gesturing = true;
            let n = motions.len() as f64;
            let dx = motions.iter().map(|m| m.0).sum::<f64>() / n * sx;
            let dy = motions.iter().map(|m| m.1).sum::<f64>() / n * sy;
            dev.tap_moved += dx.abs() + dy.abs();
            // Two fingers that moved apart or together more than they moved along are
            // pinching: zoom, and don't scroll.
            if let [(px1, py1, x1, y1), (px2, py2, x2, y2)] = moves[..] {
                let before = ((px2 - px1) * sx).hypot((py2 - py1) * sy);
                let now = ((x2 - x1) * sx).hypot((y2 - y1) * sy);
                if before > 0.0 && now > 0.0 && (now - before).abs() > dx.hypot(dy) {
                    dev.pinch *= now / before;
                    return;
                }
            }
            // Fingers moving down (y growing) pull the content down by as many pixels
            // as the pointer would have moved (sent at the SYN_REPORT), so the content
            // stays under the fingers from the first pixel.
            dev.scroll_x += dx;
            dev.scroll += dy;
            return;
        }
        // The pointer follows the finger that moved furthest: with one finger resting
        // (the thumb pressing the pad) and another dragging, the dragging one.
        let (mx, my) = motions.iter().copied().fold((0.0, 0.0), |best: (f64, f64), m| {
            if m.0.hypot(m.1) > best.0.hypot(best.1) { m } else { best }
        });
        let (mut x, mut y) = (mx * sx, my * sy);
        // Just after the finger count changed, hold the motion back (not while a click
        // is held: the dragging finger is meant to move it).
        if time < dev.settle_until && dev.buttons == 0 && !holding {
            dev.held_x += x;
            dev.held_y += y;
            dev.tap_moved += x.abs() + y.abs();
            return;
        }
        if dev.settle_keep {
            // (already counted in tap_moved)
            x += dev.held_x;
            y += dev.held_y;
            dev.tap_moved -= dev.held_x.abs() + dev.held_y.abs();
        }
        (dev.held_x, dev.held_y) = (0.0, 0.0);
        let x = x + dev.frac_x;
        let y = y + dev.frac_y;
        let (whole_x, whole_y) = (x.trunc(), y.trunc());
        dev.frac_x = x - whole_x;
        dev.frac_y = y - whole_y;
        if whole_x == 0.0 && whole_y == 0.0 {
            return;
        }
        dev.tap_moved += whole_x.abs() + whole_y.abs();
        if self.captured {
            elm::send(&ToElm::MouseMotion { dx: whole_x as i32, dy: whole_y as i32 });
            return;
        }
        self.mouse_x += whole_x as i32;
        self.mouse_y += whole_y as i32;
        *moved = true;
    }

    fn handle(&mut self, i: usize, ev: &InputEvent, area: &Area, moved: &mut bool) {
        let event_time = ev.sec as f64 + ev.usec as f64 / 1e6;
        let (touchpad, has_abs) = (self.devices[i].touchpad, self.devices[i].has_abs);
        match ev.type_ {
            EV_SYN if ev.code == SYN_REPORT => {
                if touchpad {
                    self.touchpad_frame(i, area, moved, event_time);
                }
                let dev = &mut self.devices[i];
                if dev.pinch != 1.0 {
                    elm::send(&ToElm::Gesture { dx: 0.0, dy: 0.0, pinch: dev.pinch });
                    dev.pinch = 1.0;
                }
                if dev.scroll != 0.0 || dev.scroll_x != 0.0 {
                    let (dx, dy) = (dev.scroll_x / self.scale, dev.scroll / self.scale);
                    elm::send(&ToElm::Gesture { dx, dy, pinch: 1.0 });
                    dev.scroll_x = 0.0;
                    dev.scroll = 0.0;
                    dev.scroll_reports.retain(|(t, _)| event_time - t <= MOMENTUM_WINDOW);
                    dev.scroll_reports.push((event_time, dy));
                }
                if self.captured && (dev.rel_x != 0 || dev.rel_y != 0) {
                    elm::send(&ToElm::MouseMotion { dx: dev.rel_x, dy: dev.rel_y });
                    dev.rel_x = 0;
                    dev.rel_y = 0;
                }
                if dev.rel_x != 0 || dev.rel_y != 0 {
                    let (dx, dy) = (dev.rel_x as f64, dev.rel_y as f64);
                    dev.rel_x = 0;
                    dev.rel_y = 0;
                    // Velocity over the time since the last motion, averaged with the
                    // one before so one late report doesn't jerk the pointer. After a
                    // pause (more than 50 ms) the mouse starts again from rest.
                    let dt_ms = ((event_time - dev.last_motion) * 1000.0).clamp(1.0, 50.0);
                    let now_velocity = dx.hypot(dy) / dt_ms;
                    let velocity = if dt_ms >= 50.0 {
                        now_velocity
                    } else {
                        (now_velocity + dev.velocity) / 2.0
                    };
                    dev.velocity = now_velocity;
                    dev.last_motion = event_time;
                    let factor = acceleration(velocity) * self.scale;
                    let (x, y) = (dx * factor + self.frac_x, dy * factor + self.frac_y);
                    let (whole_x, whole_y) = (x.trunc(), y.trunc());
                    self.frac_x = x - whole_x;
                    self.frac_y = y - whole_y;
                    self.mouse_x += whole_x as i32;
                    self.mouse_y += whole_y as i32;
                    *moved = true;
                }
            }
            EV_REL => {
                let dev = &mut self.devices[i];
                if ev.code == REL_X {
                    dev.rel_x += ev.value;
                }
                if ev.code == REL_Y {
                    dev.rel_y += ev.value;
                }
                if ev.code == REL_WHEEL && ev.value != 0 {
                    elm::send(&ToElm::Wheel { dy: ev.value });
                }
            }
            EV_SW if ev.code == SW_LID => {
                let closed = ev.value != 0;
                log!("host", "lid {}", if closed { "closed" } else { "opened" });
                elm::send(&ToElm::Lid { closed });
            }
            EV_ABS if touchpad => self.touchpad_abs(i, ev.code, ev.value),
            EV_ABS if has_abs && self.captured => {}
            EV_ABS if has_abs => {
                // A tablet (QEMU's) spans every display.
                let d = &self.devices[i];
                let (x0, y0, w, h) = area.bounds();
                if ev.code == ABS_X {
                    self.mouse_x = x0
                        + ((ev.value - d.ax.minimum) as i64 * w as i64 / (d.ax.maximum - d.ax.minimum + 1) as i64) as i32;
                    *moved = true;
                }
                if ev.code == ABS_Y {
                    self.mouse_y = y0
                        + ((ev.value - d.ay.minimum) as i64 * h as i64 / (d.ay.maximum - d.ay.minimum + 1) as i64) as i32;
                    *moved = true;
                }
            }
            EV_KEY if ev.value == 2 => {
                // autorepeat: for typing
                if ev.code < BTN_MISC && ev.code != KEY_POWER {
                    if !MODIFIERS.contains(&ev.code) {
                        self.typed_at = event_time;
                    }
                    elm::send(&ToElm::Key { code: ev.code, down: true, repeat: true });
                }
            }
            EV_KEY => {
                let down = ev.value == 1;
                let dev = &mut self.devices[i];
                if touchpad && ev.code == BTN_TOUCH {
                    if down {
                        if self.gliding {
                            self.gliding = false;
                            elm::send(&ToElm::ScrollMomentum { velocity: 0.0 });
                        }
                        dev.touching = true;
                        dev.contacts[0].seen = dev.mt && dev.contacts[0].seen;
                        dev.tap_moved = 0.0;
                        dev.tap_clicked = false;
                        dev.fingers = 1;
                        dev.tap_fingers = 0;
                        dev.landed = false;
                        dev.typing = event_time - self.typed_at < TAP_AFTER_TYPING;
                        dev.scroll = 0.0;
                        dev.scroll_x = 0.0;
                        dev.pinch = 1.0;
                        dev.frac_x = 0.0;
                        dev.frac_y = 0.0;
                        dev.touch_start = event_time;
                        // Straight after a one-finger tap: hold its click while this
                        // finger drags (tap and drag).
                        if self.tap_button == 0 && self.tap_release_at.is_some_and(|t| sys::now() < t) {
                            self.tap_release_at = None;
                            self.tap_dragging = true;
                        }
                    } else {
                        self.end_scroll(i, event_time);
                        let dev = &mut self.devices[i];
                        dev.touching = false;
                        // A short touch that barely moved, without pressing the pad down: a
                        // tap, so click. Hold the button for a moment (released by
                        // release_tap), because a press and release in the same instant is
                        // invisible to a program that reacts to the button being held.
                        // Palms (fingers that landed on the edges, or touches straight
                        // after typing) don't tap, and don't count as tapping fingers.
                        let fingers = dev.tap_fingers;
                        let tap = !dev.tap_clicked
                            && !dev.typing
                            && fingers > 0
                            && dev.tap_moved < 20.0
                            && event_time - dev.touch_start < 0.25;
                        if self.tap_dragging {
                            // The finger that dragged with a tap's click lifted: let go.
                            // If it was a tap itself, that was a double tap: click again.
                            self.tap_dragging = false;
                            self.send_motion_first(*moved, area);
                            send_button(0, false);
                            if tap {
                                send_button(0, true);
                                self.tap_release_at = Some(sys::now() + TAP_DRAG_WINDOW);
                            }
                        } else if tap && self.tap_release_at.is_none() {
                            self.tap_button = if fingers >= 2 { 1 } else { 0 }; // two-finger tap: right click
                            self.send_motion_first(*moved, area);
                            send_button(self.tap_button, true);
                            self.tap_release_at = Some(sys::now() + TAP_DRAG_WINDOW);
                        }
                    }
                } else if touchpad && (BTN_TOOL_FINGER..=BTN_TOOL_QUADTAP).contains(&ev.code) {
                    // The number of fingers changed. Without slots, the emulated finger's
                    // position may jump to another finger: start again from there.
                    if !dev.mt {
                        dev.contacts[0].seen = false;
                    }
                    let f = match ev.code {
                        BTN_TOOL_FINGER => 1,
                        BTN_TOOL_DOUBLETAP => 2,
                        BTN_TOOL_TRIPLETAP => 3,
                        _ => 4,
                    };
                    if down {
                        dev.tools |= 1 << (f - 1);
                        dev.fingers = dev.fingers.max(f);
                    } else {
                        dev.tools &= !(1 << (f - 1));
                        if dev.tools <= 1 {
                            // down to one finger (or none): the scroll is over
                            self.end_scroll(i, event_time);
                        }
                    }
                } else if ev.code == BTN_LEFT || ev.code == BTN_RIGHT || ev.code == BTN_MIDDLE {
                    let b = match ev.code {
                        BTN_LEFT => 0,
                        BTN_RIGHT => 1,
                        _ => 2,
                    };
                    if touchpad {
                        dev.tap_clicked = true;
                        if down {
                            dev.buttons |= 1 << b;
                        } else {
                            dev.buttons &= !(1 << b);
                        }
                        if self.tap_dragging && b == 0 && down {
                            // Pressed down while tap-dragging: the button is already
                            // down, and now the press holds it.
                            self.tap_dragging = false;
                            return;
                        }
                    }
                    self.send_motion_first(*moved, area);
                    send_button(b, down);
                } else if ev.code == KEY_POWER {
                    if down && sys::now() < self.power_ignored_until {
                        log!("host", "power button: ignored, just after waking");
                    } else if down && sys::is_pid1() {
                        log!("host", "power button: powering off");
                        sys::reboot(true);
                    }
                } else if ev.code < BTN_MISC {
                    if down && !MODIFIERS.contains(&ev.code) {
                        self.typed_at = event_time;
                    }
                    elm::send(&ToElm::Key { code: ev.code, down, repeat: false });
                }
            }
            _ => {}
        }
        (self.mouse_x, self.mouse_y) = area.clamp(self.mouse_x, self.mouse_y);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// The queue of messages to Elm is shared by every test thread: tests that read it
    /// take turns.
    static QUEUE: std::sync::Mutex<()> = std::sync::Mutex::new(());

    fn queue_lock() -> std::sync::MutexGuard<'static, ()> {
        QUEUE.lock().unwrap_or_else(|e| e.into_inner())
    }

    /// A 100 x 60 mm touchpad, 10 units per mm, on a 1000 pixel wide screen: a unit
    /// is 1.5 pixels of pointer motion. Without slots (single-touch emulation only).
    fn touchpad() -> Inputs {
        touchpad_with(1, false)
    }

    /// The same touchpad, reporting 5 fingers in slots.
    fn multitouch() -> Inputs {
        touchpad_with(5, true)
    }

    fn touchpad_with(slots: usize, mt: bool) -> Inputs {
        let axis = |maximum| AbsInfo {
            maximum,
            resolution: 10,
            ..AbsInfo::default()
        };
        let mut inputs = Inputs::new(&Area::single(1000, 600));
        let null = File::open("/dev/null").unwrap();
        let mut dev = Device::new(null, "test", true, true, axis(1000), axis(600), slots);
        dev.mt = mt;
        inputs.devices.push(dev);
        inputs
    }

    const SYN: (u16, u16, i32) = (EV_SYN, SYN_REPORT, 0);

    /// Finger `slot` lands (id = slot + 10) at (x, y).
    fn land(slot: i32, x: i32, y: i32) -> Vec<(u16, u16, i32)> {
        vec![
            (EV_ABS, ABS_MT_SLOT, slot),
            (EV_ABS, ABS_MT_TRACKING_ID, slot + 10),
            (EV_ABS, ABS_MT_POSITION_X, x),
            (EV_ABS, ABS_MT_POSITION_Y, y),
        ]
    }

    /// Finger `slot` moves to (x, y).
    fn to(slot: i32, x: i32, y: i32) -> Vec<(u16, u16, i32)> {
        vec![(EV_ABS, ABS_MT_SLOT, slot), (EV_ABS, ABS_MT_POSITION_X, x), (EV_ABS, ABS_MT_POSITION_Y, y)]
    }

    fn lift(slot: i32) -> Vec<(u16, u16, i32)> {
        vec![(EV_ABS, ABS_MT_SLOT, slot), (EV_ABS, ABS_MT_TRACKING_ID, -1)]
    }

    fn report(parts: &[Vec<(u16, u16, i32)>]) -> Vec<(u16, u16, i32)> {
        let mut events: Vec<_> = parts.concat();
        events.push(SYN);
        events
    }

    fn buttons(msgs: &[ToElm]) -> Vec<(i32, bool)> {
        msgs.iter()
            .filter_map(|m| if let ToElm::Button { b, down } = m { Some((*b, *down)) } else { None })
            .collect()
    }

    #[test]
    fn click_with_the_thumb_and_drag_with_another_finger() {
        let _q = queue_lock();
        let mut t = multitouch();
        let (x0, y0) = (t.mouse_x, t.mouse_y);
        // The thumb lands near the bottom and presses the pad down.
        let msgs = send(
            &mut t,
            &report(&[
                vec![(EV_KEY, BTN_TOUCH, 1), (EV_KEY, BTN_TOOL_FINGER, 1)],
                land(0, 500, 580),
                vec![(EV_KEY, BTN_LEFT, 1)],
            ]),
        );
        assert_eq!(buttons(&msgs), vec![(0, true)]);
        // The index finger lands far above it: the pointer doesn't jump there.
        let msgs = send(
            &mut t,
            &report(&[vec![(EV_KEY, BTN_TOOL_FINGER, 0), (EV_KEY, BTN_TOOL_DOUBLETAP, 1)], land(1, 300, 200)]),
        );
        assert_eq!((t.mouse_x, t.mouse_y), (x0, y0));
        assert!(msgs.is_empty(), "{}", msgs.len());
        // It drags up and right while the thumb rests (wobbling a little): the pointer
        // follows it all the way, and nothing scrolls.
        let mut msgs = Vec::new();
        for n in 1..=10 {
            msgs.extend(send(&mut t, &report(&[to(0, 500 + n % 2, 580), to(1, 300 + 10 * n, 200 - 10 * n)])));
        }
        assert_eq!(scrolled(&msgs), 0.0);
        assert!(buttons(&msgs).is_empty());
        assert_eq!((t.mouse_x, t.mouse_y), (x0 + 150, y0 - 150));
        // The thumb lets go of the click and lifts mid-drag: no jump, and the dragging
        // finger keeps moving the pointer.
        let msgs = send(
            &mut t,
            &report(&[
                vec![(EV_KEY, BTN_LEFT, 0), (EV_KEY, BTN_TOOL_DOUBLETAP, 0), (EV_KEY, BTN_TOOL_FINGER, 1)],
                lift(0),
            ]),
        );
        assert_eq!(buttons(&msgs), vec![(0, false)]);
        assert_eq!((t.mouse_x, t.mouse_y), (x0 + 150, y0 - 150));
        send(&mut t, &report(&[to(1, 400, 98)]));
        assert_eq!((t.mouse_x, t.mouse_y), (x0 + 150, y0 - 150 - 3));
        // Two fingers without a click still scroll.
        send(
            &mut t,
            &report(&[vec![(EV_KEY, BTN_TOOL_FINGER, 0), (EV_KEY, BTN_TOOL_DOUBLETAP, 1)], land(0, 600, 100)]),
        );
        let msgs = send(&mut t, &report(&[to(0, 600, 200), to(1, 400, 198)]));
        assert_eq!(scrolled(&msgs), 150.0);
        assert_eq!((t.mouse_x, t.mouse_y), (x0 + 150, y0 - 153));
        // Lifting the fingers after scrolling isn't a tap.
        let msgs = send(
            &mut t,
            &report(&[vec![(EV_KEY, BTN_TOOL_DOUBLETAP, 0), (EV_KEY, BTN_TOUCH, 0)], lift(0), lift(1)]),
        );
        assert!(buttons(&msgs).is_empty());
    }

    #[test]
    fn the_pointer_stays_put_while_fingers_land_and_lift_to_scroll() {
        let _q = queue_lock();
        let mut t = multitouch();
        let (x0, y0) = (t.mouse_x, t.mouse_y);
        // One finger lands and slides a little before the second lands 30 ms later.
        send(&mut t, &report(&[vec![(EV_KEY, BTN_TOUCH, 1), (EV_KEY, BTN_TOOL_FINGER, 1)], land(0, 400, 300)]));
        send(&mut t, &report(&[to(0, 403, 305)]));
        send(&mut t, &report(&[to(0, 405, 310)]));
        send(
            &mut t,
            &report(&[vec![(EV_KEY, BTN_TOOL_FINGER, 0), (EV_KEY, BTN_TOOL_DOUBLETAP, 1)], to(0, 406, 312), land(1, 500, 300)]),
        );
        // They scroll; the pointer never moved.
        let mut msgs = Vec::new();
        for n in 1..=5 {
            msgs.extend(send(&mut t, &report(&[to(0, 406, 312 + 10 * n), to(1, 500, 300 + 10 * n)])));
        }
        assert_eq!(scrolled(&msgs), 75.0);
        assert_eq!((t.mouse_x, t.mouse_y), (x0, y0));
        // One finger lifts 20 ms before the other, which slides a bit as it goes.
        send(
            &mut t,
            &report(&[vec![(EV_KEY, BTN_TOOL_DOUBLETAP, 0), (EV_KEY, BTN_TOOL_FINGER, 1)], lift(1)]),
        );
        send(&mut t, &report(&[to(0, 410, 370)]));
        let msgs = send(&mut t, &report(&[to(0, 412, 375)]));
        assert_eq!(scrolled(&msgs), 0.0);
        send(&mut t, &report(&[vec![(EV_KEY, BTN_TOUCH, 0), (EV_KEY, BTN_TOOL_FINGER, 0)], lift(0)]));
        assert_eq!((t.mouse_x, t.mouse_y), (x0, y0));
        // A finger left behind after a scroll that keeps going does move the pointer,
        // once it has settled.
        send(&mut t, &report(&[vec![(EV_KEY, BTN_TOUCH, 1), (EV_KEY, BTN_TOOL_DOUBLETAP, 1)], land(0, 400, 300), land(1, 500, 300)]));
        send(&mut t, &report(&[to(0, 400, 310), to(1, 500, 310)]));
        send(
            &mut t,
            &report(&[vec![(EV_KEY, BTN_TOOL_DOUBLETAP, 0), (EV_KEY, BTN_TOOL_FINGER, 1)], lift(1)]),
        );
        send(&mut t, &report(&[to(0, 400, 320)]));
        assert_eq!((t.mouse_x, t.mouse_y), (x0, y0));
        wait(SETTLE_LIFTING);
        send(&mut t, &report(&[to(0, 400, 330)]));
        assert_eq!((t.mouse_x, t.mouse_y), (x0, y0 + 15));
        send(&mut t, &report(&[vec![(EV_KEY, BTN_TOUCH, 0), (EV_KEY, BTN_TOOL_FINGER, 0)], lift(0)]));
    }

    #[test]
    fn one_finger_moves_the_whole_way_once_settled() {
        let _q = queue_lock();
        let mut t = multitouch();
        let (x0, y0) = (t.mouse_x, t.mouse_y);
        let touch = report(&[vec![(EV_KEY, BTN_TOUCH, 1), (EV_KEY, BTN_TOOL_FINGER, 1)], land(0, 400, 300)]);
        let release = report(&[vec![(EV_KEY, BTN_TOUCH, 0), (EV_KEY, BTN_TOOL_FINGER, 0)], lift(0)]);
        // The motion held back while no second finger came catches up.
        send(&mut t, &touch);
        for n in 1..=8 {
            send(&mut t, &report(&[to(0, 400 + 10 * n, 300)]));
            if n < 5 {
                assert_eq!((t.mouse_x, t.mouse_y), (x0, y0));
            }
        }
        assert_eq!((t.mouse_x, t.mouse_y), (x0 + 120, y0));
        send(&mut t, &release);
        // A flick that lifts before settling moves it too, and isn't a tap.
        send(&mut t, &touch);
        send(&mut t, &report(&[to(0, 420, 300)]));
        let msgs = send(&mut t, &release);
        assert_eq!((t.mouse_x, t.mouse_y), (x0 + 150, y0));
        t.release_tap(f64::INFINITY);
        assert!(buttons(&[msgs, elm::take_queued()].concat()).is_empty());
    }

    #[test]
    fn tap_and_drag() {
        let _q = queue_lock();
        let mut t = multitouch();
        let (x0, y0) = (t.mouse_x, t.mouse_y);
        let touch = |slot| report(&[vec![(EV_KEY, BTN_TOUCH, 1), (EV_KEY, BTN_TOOL_FINGER, 1)], land(slot, 500, 300)]);
        let release = |slot| report(&[vec![(EV_KEY, BTN_TOUCH, 0), (EV_KEY, BTN_TOOL_FINGER, 0)], lift(slot)]);
        // A tap clicks, and holds the click a moment.
        send(&mut t, &touch(0));
        let msgs = send(&mut t, &release(0));
        assert_eq!(buttons(&msgs), vec![(0, true)]);
        assert!(t.tap_release_at.is_some());
        // Touching again within that moment and moving drags: the click stays down.
        let mut msgs = send(&mut t, &touch(1));
        for n in 1..=10 {
            msgs.extend(send(&mut t, &report(&[to(1, 500 + 10 * n, 300)])));
        }
        assert!(t.tap_release_at.is_none());
        t.release_tap(f64::INFINITY);
        assert!(buttons(&msgs).is_empty());
        assert_eq!((t.mouse_x, t.mouse_y), (x0 + 150, y0));
        // Lifting that finger lets go.
        let msgs = send(&mut t, &release(1));
        assert_eq!(buttons(&msgs), vec![(0, false)]);
        // Once the tap's moment is over, a touch is only a touch.
        send(&mut t, &touch(0));
        assert_eq!(buttons(&send(&mut t, &release(0))), vec![(0, true)]);
        t.release_tap(f64::INFINITY);
        assert_eq!(buttons(&elm::take_queued()), vec![(0, false)]);
        send(&mut t, &touch(0));
        let msgs = send(&mut t, &report(&[to(0, 600, 300)]));
        assert!(buttons(&msgs).is_empty());
        assert!(buttons(&send(&mut t, &release(0))).is_empty());
        // Two taps in a row: a double click.
        send(&mut t, &touch(0));
        let mut msgs = send(&mut t, &release(0));
        send(&mut t, &touch(0));
        msgs.extend(send(&mut t, &release(0)));
        t.release_tap(f64::INFINITY);
        msgs.extend(elm::take_queued());
        assert_eq!(buttons(&msgs), vec![(0, true), (0, false), (0, true), (0, false)]);
        // A press while tap-dragging takes the click over: it stays down until the pad
        // is let go, and lifting the finger first doesn't release it.
        send(&mut t, &touch(0));
        send(&mut t, &release(0));
        send(&mut t, &touch(1));
        assert!(buttons(&send(&mut t, &[(EV_KEY, BTN_LEFT, 1), SYN])).is_empty());
        assert!(buttons(&send(&mut t, &[(EV_KEY, BTN_LEFT, 0), SYN])).contains(&(0, false)));
        assert!(buttons(&send(&mut t, &release(1))).is_empty());
    }

    /// One finger taps at (x, y) at `time`: the buttons it clicked (the tap's click is
    /// let go of straight away, so the next tap isn't a drag).
    fn tap_at(t: &mut Inputs, time: f64, x: i32, y: i32) -> Vec<(i32, bool)> {
        send_at(t, time, &report(&[vec![(EV_KEY, BTN_TOUCH, 1), (EV_KEY, BTN_TOOL_FINGER, 1)], land(0, x, y)]));
        let mut msgs = send_at(t, time + 0.05, &report(&[vec![(EV_KEY, BTN_TOUCH, 0), (EV_KEY, BTN_TOOL_FINGER, 0)], lift(0)]));
        t.release_tap(f64::INFINITY);
        msgs.extend(elm::take_queued());
        buttons(&msgs)
    }

    #[test]
    fn palms_on_the_edges_dont_tap() {
        let _q = queue_lock();
        elm::take_queued();
        let mut t = multitouch();
        let click = vec![(0, true), (0, false)];
        // The pad is 1000 x 600: the left and right 80 and the top 30 are palm edges.
        assert_eq!(tap_at(&mut t, 0.0, 500, 300), click);
        assert_eq!(tap_at(&mut t, 0.0, 40, 300), vec![]);
        assert_eq!(tap_at(&mut t, 0.0, 960, 300), vec![]);
        assert_eq!(tap_at(&mut t, 0.0, 500, 10), vec![]);
        assert_eq!(tap_at(&mut t, 0.0, 90, 40), click);
        // The bottom edge isn't one: thumbs tap there.
        assert_eq!(tap_at(&mut t, 0.0, 500, 590), click);
        // A palm resting on the edge while a finger taps: a left click, not a
        // two-finger right click.
        let palm = report(&[vec![(EV_KEY, BTN_TOUCH, 1), (EV_KEY, BTN_TOOL_FINGER, 1)], land(0, 20, 300)]);
        send(&mut t, &palm);
        send(&mut t, &report(&[vec![(EV_KEY, BTN_TOOL_FINGER, 0), (EV_KEY, BTN_TOOL_DOUBLETAP, 1)], land(1, 500, 300)]));
        let msgs = send(
            &mut t,
            &report(&[vec![(EV_KEY, BTN_TOOL_DOUBLETAP, 0), (EV_KEY, BTN_TOUCH, 0)], lift(0), lift(1)]),
        );
        t.release_tap(f64::INFINITY);
        assert_eq!([buttons(&msgs), buttons(&elm::take_queued())].concat(), click);
        // Two fingers away from the edges still right click.
        send(&mut t, &report(&[vec![(EV_KEY, BTN_TOUCH, 1), (EV_KEY, BTN_TOOL_DOUBLETAP, 1)], land(0, 400, 300), land(1, 500, 300)]));
        let msgs = send(
            &mut t,
            &report(&[vec![(EV_KEY, BTN_TOOL_DOUBLETAP, 0), (EV_KEY, BTN_TOUCH, 0)], lift(0), lift(1)]),
        );
        t.release_tap(f64::INFINITY);
        assert_eq!([buttons(&msgs), buttons(&elm::take_queued())].concat(), vec![(1, true), (1, false)]);
        // A palm on the edge still moves the pointer (only its tap is ignored).
        let (x0, y0) = (t.mouse_x, t.mouse_y);
        send(&mut t, &palm);
        wait(SETTLE_LANDING);
        send(&mut t, &report(&[to(0, 20, 340)]));
        assert_eq!((t.mouse_x, t.mouse_y), (x0, y0 + 60));
        assert!(buttons(&send(&mut t, &report(&[vec![(EV_KEY, BTN_TOUCH, 0), (EV_KEY, BTN_TOOL_FINGER, 0)], lift(0)]))).is_empty());
    }

    #[test]
    fn palms_on_the_edges_dont_tap_without_slots() {
        let _q = queue_lock();
        elm::take_queued();
        let mut t = touchpad();
        let tap = |t: &mut Inputs, x| {
            send(t, &[(EV_KEY, BTN_TOUCH, 1), (EV_KEY, BTN_TOOL_FINGER, 1), (EV_ABS, ABS_X, x), (EV_ABS, ABS_Y, 300), SYN]);
            let msgs = send(t, &[(EV_KEY, BTN_TOUCH, 0), (EV_KEY, BTN_TOOL_FINGER, 0), SYN]);
            t.release_tap(f64::INFINITY);
            elm::take_queued();
            buttons(&msgs)
        };
        assert!(tap(&mut t, 40).is_empty());
        assert_eq!(tap(&mut t, 500), vec![(0, true)]);
    }

    #[test]
    fn touches_just_after_typing_dont_tap() {
        let _q = queue_lock();
        elm::take_queued();
        let mut t = multitouch();
        // An "a" typed at 10 s: a touch 0.2 s later is a palm, one 0.6 s later taps.
        send_at(&mut t, 10.0, &[(EV_KEY, 30, 1), SYN, (EV_KEY, 30, 0), SYN]);
        elm::take_queued();
        assert_eq!(tap_at(&mut t, 10.2, 500, 300), vec![]);
        assert_eq!(tap_at(&mut t, 10.6, 500, 300), vec![(0, true), (0, false)]);
        // Holding a key down (autorepeat) is typing too.
        send_at(&mut t, 20.0, &[(EV_KEY, 30, 2), SYN]);
        elm::take_queued();
        assert_eq!(tap_at(&mut t, 20.1, 500, 300), vec![]);
        // Shift (for shift+click) isn't typing.
        send_at(&mut t, 30.0, &[(EV_KEY, 42, 1), SYN]);
        elm::take_queued();
        assert_eq!(tap_at(&mut t, 30.1, 500, 300), vec![(0, true), (0, false)]);
    }

    thread_local! {
        /// The evdev time of the last events sent.
        static CLOCK: std::cell::Cell<f64> = const { std::cell::Cell::new(0.0) };
    }

    /// The events, 10 ms after the last ones (a touchpad reporting at 100 Hz).
    fn send(inputs: &mut Inputs, events: &[(u16, u16, i32)]) -> Vec<ToElm> {
        send_at(inputs, CLOCK.get() + 0.01, events)
    }

    /// Lets `seconds` pass without a report.
    fn wait(seconds: f64) {
        CLOCK.set(CLOCK.get() + seconds);
    }

    /// The events, all at `time` seconds (evdev time).
    fn send_at(inputs: &mut Inputs, time: f64, events: &[(u16, u16, i32)]) -> Vec<ToElm> {
        CLOCK.set(time);
        let mut moved = false;
        for &(type_, code, value) in events {
            let ev = InputEvent {
                sec: time.trunc() as _,
                usec: ((time - time.trunc()) * 1e6).round() as _,
                type_,
                code,
                value,
            };
            inputs.handle(0, &ev, &Area::single(1000, 600), &mut moved);
        }
        elm::take_queued()
            .into_iter()
            .filter(|m| !matches!(m, ToElm::Mouse { .. }))
            .collect()
    }

    #[test]
    fn momentum_is_the_speed_as_the_fingers_lift() {
        // Reports every 10 ms: slow, then 20 UI pixels a report (2000 a second).
        let mut reports: Vec<(f64, f64)> = (0..5).map(|n| (n as f64 * 0.01, 2.0)).collect();
        reports.extend((5..20).map(|n| (n as f64 * 0.01, 20.0)));
        let v = momentum(&reports[reports.len() - 11..], 0.195);
        assert!((v - 2000.0).abs() < 1.0, "{v}");
        // Upwards too, and capped.
        let fast: Vec<_> = (0..10).map(|n| (n as f64 * 0.01, -500.0)).collect();
        assert_eq!(momentum(&fast, 0.095), -MOMENTUM_MAX);
        // Fingers that held still before lifting don't throw the content.
        assert_eq!(momentum(&reports, 0.3), 0.0);
        // A single report: one report's time, 10 ms.
        assert_eq!(momentum(&[(1.0, 5.0)], 1.0), 500.0);
        assert_eq!(momentum(&[], 1.0), 0.0);
    }

    /// How far the content scrolled, in UI pixels.
    fn scrolled(msgs: &[ToElm]) -> f64 {
        msgs.iter()
            .map(|m| if let ToElm::Gesture { dy, .. } = m { *dy } else { 0.0 })
            .sum()
    }

    #[test]
    fn the_pointer_stays_on_the_displays() {
        // A 2560 x 1600 panel with a 1920 x 1080 screen to its right, tops lined up.
        let area = Area { rects: vec![(0, 0, 2560, 1600), (2560, 0, 1920, 1080)] };
        assert_eq!(area.clamp(3000, 500), (3000, 500));
        assert_eq!(area.find(3000, 500), Some(1));
        // Below the smaller screen: back up onto it, or left onto the panel.
        assert_eq!(area.clamp(3000, 1100), (3000, 1079));
        assert_eq!(area.clamp(2600, 1500), (2559, 1500));
        assert_eq!(area.clamp(-5, -5), (0, 0));
        assert_eq!(area.clamp(5000, 10), (4479, 10));
        assert_eq!(area.bounds(), (0, 0, 4480, 1600));
        assert_eq!(Inputs::new(&area).mouse_x, 1280);
        // The screen above the panel instead: out at the top goes to it, out at the right doesn't.
        let area = Area { rects: vec![(0, 1080, 2560, 1600), (320, 0, 1920, 1080)] };
        assert_eq!(area.find(1000, 1079), Some(1));
        assert_eq!(area.clamp(2600, 1500), (2559, 1500));
        // No screen above the panel's corners.
        assert_eq!(area.clamp(100, 1070), (100, 1080));
    }

    /// The (across, down, pinch) of the scroll messages sent.
    fn gesture(msgs: &[ToElm]) -> (f64, f64, f64) {
        msgs.iter().fold((0.0, 0.0, 1.0), |(x, y, p), m| match m {
            ToElm::Gesture { dx, dy, pinch } => (x + dx, y + dy, p * pinch),
            _ => (x, y, p),
        })
    }

    #[test]
    fn two_fingers_pinch_or_scroll() {
        let _q = queue_lock();
        let mut t = multitouch();
        send(
            &mut t,
            &report(&[
                vec![(EV_KEY, BTN_TOUCH, 1), (EV_KEY, BTN_TOOL_DOUBLETAP, 1)],
                land(0, 400, 300),
                land(1, 600, 300),
            ]),
        );
        // Spreading from 200 apart to 300: a pinch, and nothing scrolls.
        let mut msgs = Vec::new();
        for n in 1..=10 {
            msgs.extend(send(&mut t, &report(&[to(0, 400 - 5 * n, 300), to(1, 600 + 5 * n, 300)])));
        }
        let (across, down, pinch) = gesture(&msgs);
        assert_eq!((across, down), (0.0, 0.0));
        assert!((pinch - 1.5).abs() < 1e-9, "{pinch}");
        // Moving together keeps their distance: a scroll across and down.
        let msgs = send(&mut t, &report(&[to(0, 360, 320), to(1, 660, 320)]));
        let (across, down, pinch) = gesture(&msgs);
        assert_eq!((across, down, pinch), (15.0, 30.0, 1.0));
        let msgs = send(&mut t, &report(&[to(0, 380, 320), to(1, 680, 320)]));
        assert_eq!(gesture(&msgs), (30.0, 0.0, 1.0));
    }

    #[test]
    fn touchpad_moves_and_scrolls() {
        let _q = queue_lock();
        let mut t = touchpad();
        let syn = (EV_SYN, SYN_REPORT, 0);
        // One finger: the pointer moves and nothing scrolls.
        let (x0, y0) = (t.mouse_x, t.mouse_y);
        send(
            &mut t,
            &[
                (EV_KEY, BTN_TOUCH, 1),
                (EV_KEY, BTN_TOOL_FINGER, 1),
                (EV_ABS, ABS_X, 500),
                (EV_ABS, ABS_Y, 300),
                syn,
            ],
        );
        wait(SETTLE_LANDING);
        let msgs = send(&mut t, &[(EV_ABS, ABS_Y, 340), syn]);
        assert_eq!(scrolled(&msgs), 0.0);
        assert_eq!((t.mouse_x, t.mouse_y), (x0, y0 + 60));
        // A second finger lands: moving down 200 units scrolls the content down the
        // 300 pixels the pointer would have moved, a message per report, and the
        // pointer stays put.
        send(
            &mut t,
            &[
                (EV_KEY, BTN_TOOL_FINGER, 0),
                (EV_KEY, BTN_TOOL_DOUBLETAP, 1),
                (EV_ABS, ABS_Y, 100),
                syn,
            ],
        );
        let mut msgs = Vec::new();
        for y in (110..=300).step_by(10) {
            msgs.extend(send(
                &mut t,
                &[(EV_ABS, ABS_X, 500 + y % 3), (EV_ABS, ABS_Y, y), syn],
            ));
        }
        assert_eq!(scrolled(&msgs), 300.0);
        assert_eq!(msgs.len(), 20);
        assert_eq!((t.mouse_x, t.mouse_y), (x0, y0 + 60));
        // Even a small movement scrolls straight away: 1 unit is 1.5 pixels.
        let msgs = send(&mut t, &[(EV_ABS, ABS_Y, 299), syn]);
        assert_eq!(scrolled(&msgs), -1.5);
        // Moving back up 99 units scrolls up.
        let msgs = send(&mut t, &[(EV_ABS, ABS_Y, 200), syn]);
        assert_eq!(scrolled(&msgs), -148.5);
        // Lifting the fingers after scrolling isn't a tap.
        let msgs = send(
            &mut t,
            &[(EV_KEY, BTN_TOOL_DOUBLETAP, 0), (EV_KEY, BTN_TOUCH, 0), syn],
        );
        assert!(buttons(&msgs).is_empty());
        // At a UI scale of 2, the same movement is half as many UI pixels.
        t.scale = 2.0;
        send(
            &mut t,
            &[
                (EV_KEY, BTN_TOUCH, 1),
                (EV_KEY, BTN_TOOL_DOUBLETAP, 1),
                (EV_ABS, ABS_X, 500),
                (EV_ABS, ABS_Y, 100),
                syn,
            ],
        );
        let msgs = send(&mut t, &[(EV_ABS, ABS_Y, 300), syn]);
        assert_eq!(scrolled(&msgs), 150.0);
    }

    #[test]
    fn a_captured_pointer_stays_and_its_motion_goes_to_elm() {
        let _lock = queue_lock();
        elm::take_queued();
        let none = AbsInfo::default;
        let mouse = Device::new(File::open("/dev/null").unwrap(), "mouse", false, false, none(), none(), 1);
        let mut t = Inputs::new(&Area::single(1000, 600));
        t.devices.push(mouse);
        t.captured = true;
        let (x, y) = (t.mouse_x, t.mouse_y);
        let msgs = send(&mut t, &[(EV_REL, REL_X, 7), (EV_REL, REL_Y, -3), (EV_SYN, SYN_REPORT, 0)]);
        assert_eq!(msgs, [ToElm::MouseMotion { dx: 7, dy: -3 }]);
        assert_eq!((t.mouse_x, t.mouse_y), (x, y));
        t.captured = false;
        send(&mut t, &[(EV_REL, REL_X, 7), (EV_SYN, SYN_REPORT, 0)]);
        assert!(t.mouse_x > x);
    }

    #[test]
    fn caps_lock_lights_keyboards_with_a_light() {
        let path = std::env::temp_dir().join(format!("elmos-caps-light-{}", std::process::id()));
        let file = std::fs::OpenOptions::new().create(true).truncate(true).write(true).read(true).open(&path).unwrap();
        let mut inputs = touchpad();
        let mut keyboard = Device::new(file, "keyboard", false, false, AbsInfo::default(), AbsInfo::default(), 1);
        keyboard.caps_light = true;
        inputs.devices.push(keyboard);
        inputs.set_caps_lock(true);
        inputs.set_caps_lock(false);
        let bytes = std::fs::read(&path).unwrap();
        std::fs::remove_file(&path).ok();
        let events: Vec<(u16, u16, i32)> = bytes
            .chunks_exact(std::mem::size_of::<InputEvent>())
            .map(|c| {
                // SAFETY: written as InputEvents above.
                let ev: InputEvent = unsafe { std::ptr::read_unaligned(c.as_ptr() as *const InputEvent) };
                (ev.type_, ev.code, ev.value)
            })
            .collect();
        // Only the keyboard: the touchpad (/dev/null) has no light.
        assert_eq!(events, vec![(EV_LED, LED_CAPSL, 1), SYN, (EV_LED, LED_CAPSL, 0), SYN]);
    }

    #[test]
    fn the_lid_closing_and_opening_tells_elm() {
        let _q = queue_lock();
        elm::take_queued();
        let mut inputs = Inputs::new(&Area::single(1000, 600));
        let null = File::open("/dev/null").unwrap();
        let mut lid = Device::new(null, "lid", false, false, AbsInfo::default(), AbsInfo::default(), 1);
        lid.lid = true;
        inputs.devices.push(lid);
        assert_eq!(send(&mut inputs, &[(EV_SW, SW_LID, 1), SYN]), vec![ToElm::Lid { closed: true }]);
        assert_eq!(send(&mut inputs, &[(EV_SW, SW_LID, 0), SYN]), vec![ToElm::Lid { closed: false }]);
        // Other switches (a tablet mode switch, headphones) say nothing.
        assert!(send(&mut inputs, &[(EV_SW, 1, 1), SYN]).is_empty());
    }
}
