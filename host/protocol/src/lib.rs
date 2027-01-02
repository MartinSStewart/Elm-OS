//! Every message between the Elm program and the host, in both directions, as Rust
//! types: `Effect` is what Elm asks for on its `toHost` port (elm/src/Effect.elm
//! encodes them), and `ToElm` is what the host sends on `fromHost`
//! (elm/src/HostMessage.elm decodes them).
//!
//! On the wire both are postcard (https://postcard.jamesmunns.com/wire-format): compact
//! binary, with no field names. A message from Elm is a `Vec<Effect>`; one from the host
//! is one `ToElm`. In short: an enum is its variant's number (counting from 0 in the
//! order below) and then its fields in order; unsigned integers are varints (7 bits a
//! byte, low first, the top bit set on all but the last byte); signed ones are
//! zigzagged first (0, -1, 1, -2 ... become 0, 1, 2, 3 ...); f64 is 8 bytes and f32 4,
//! little-endian; bool is a byte; Option is a byte (0 None, 1 Some) and the value;
//! strings, byte strings and lists are their length as a varint, then the contents.
//! So the order of variants and of fields is the format: Elm's codecs follow it.
//!
//! Both sides are written by hand, so examples.json holds one example of every message
//! (as JSON, to be readable), and both sides are tested against it: `cargo test -p
//! protocol` (the tests below) checks the Rust side reads and writes exactly those, and
//! elm/tests/ProtocolTest.elm (make elm-tests) checks that the Elm side's bytes are the
//! same as Rust's (`cargo run -p protocol --bin protocol-examples` prints them). Add a
//! message here, to examples.json and to the Elm side together; `make check` runs both
//! tests.

use serde::{Deserialize, Serialize};

pub mod link;

/// A triangle of the scene Elm draws: x, y, u, v of each corner (screen pixels, then
/// texture atlas pixels: see common/src/atlas.rs) and the colour, 0xRRGGBBAA.
#[derive(Debug, Clone, Copy, PartialEq, Default)]
pub struct RenderTriangle {
    pub corners: [[f32; 4]; 3],
    pub rgba: u32,
    /// 1 to sample the atlas bilinearly, 0 for the nearest pixel.
    pub linear: u32,
    /// Left, top, width and height of the atlas rectangle the triangle repeats, in
    /// atlas pixels: u, v outside it wrap round into it, so the triangle shows the
    /// rectangle tiled (a pattern). Width 0 for none: u, v are used as they are.
    pub tile: [u16; 4],
    /// 1 to clamp u, v into the tile rather than wrap them round (so a picture's edge
    /// pixels repeat outwards, and bilinear sampling doesn't blend in its neighbours).
    pub clamp: u32,
    /// 1 to show a video's picture: u, v go from 0 to 1 across and down it, whatever its size, and
    /// the tile's left is the video's place in the frame's `Effect::ShowVideos`.
    pub video: u32,
}

/// A piece of a snapshot (`Effect::WriteSnapshot`, elm/src/Pieces.elm).
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub enum SnapshotPiece {
    /// `id` is a number the program hasn't used before.
    New {
        id: u64,
        #[serde(with = "serde_bytes")]
        data: Vec<u8>,
    },
    /// The piece with this number in the program's snapshot before this one.
    Again { id: u64 },
}

/// How many bytes each triangle takes in `Effect::Render`.
pub const RENDER_TRIANGLE_BYTES: usize = 60;

/// Reads the scene in `Effect::Render`: 60 bytes a triangle, all little-endian. First
/// the 12 numbers of its corners as 32-bit floats, then three unsigned 32-bit integers:
/// its colour; its tile's left (low 16 bits) and top (high 16 bits); and its tile's
/// width (bits 0-14), whether it shows a video (bit 15 set), height (bits 16-28), whether u, v clamp into the tile rather than
/// wrap round (bit 29 set), and whether it samples bilinearly (bit 31 set) or by the nearest pixel. None if the length isn't a whole number of triangles.
pub fn read_render(bytes: &[u8]) -> Option<Vec<RenderTriangle>> {
    if bytes.len() % RENDER_TRIANGLE_BYTES != 0 {
        return None;
    }
    let word = |b: &[u8], i: usize| [b[4 * i], b[4 * i + 1], b[4 * i + 2], b[4 * i + 3]];
    Some(
        bytes
            .chunks_exact(RENDER_TRIANGLE_BYTES)
            .map(|b| {
                let mut t = RenderTriangle::default();
                for k in 0..12 {
                    t.corners[k / 4][k % 4] = f32::from_le_bytes(word(b, k));
                }
                t.rgba = u32::from_le_bytes(word(b, 12));
                let (at, size) = (u32::from_le_bytes(word(b, 13)), u32::from_le_bytes(word(b, 14)));
                t.tile = [at as u16, (at >> 16) as u16, size as u16 & 0x7fff, (size >> 16) as u16 & 0x1fff];
                t.video = (size >> 15) & 1;
                t.linear = size >> 31;
                t.clamp = (size >> 29) & 1;
                t
            })
            .collect(),
    )
}

/// What one display shows: triangles as `read_render` reads them, in that display's
/// own pixels (0, 0 is its top left corner). The triangles are a byte string, so eco
/// and the host copy them rather than look at each number.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Scene {
    /// `Display::id`.
    pub display: u32,
    #[serde(with = "serde_bytes")]
    pub triangles: Vec<u8>,
}

/// A screen the host draws on. Displays sit side by side in one space that the mouse
/// moves through (`ToElm::Mouse` is in it): `x`, `y` is where the display's top left
/// corner is in that space, in pixels.
/// A program that hung or crashed: when (the wall clock, in whole milliseconds since
/// 1970) and how, as the host's log says it.
/// One time the computer slept (`PowerAction::Sleep`), or tried to.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct SleepReport {
    /// When it woke (or failed to sleep): milliseconds since 1970.
    pub at: f64,
    pub asleep_s: f64,
    /// The kind of sleep: "s2idle" (suspend-to-idle) or "deep" (S3).
    pub kind: String,
    /// How long of that the chipset spent in its lowest power state (S0ix), if the
    /// firmware says (ACPI's LPIT). Suspend-to-idle saves little battery without it.
    pub low_power_s: Option<f64>,
    /// What woke it ("lid", "power button", "alarm" once `wake_at` came, or the
    /// kernel's name for the device), "" if no wakeup source said.
    pub woke_by: String,
    /// How many seconds after falling asleep the alarm was set to wake it, if Elm gave
    /// a `wake_at`.
    pub alarm_s: Option<f64>,
    /// Why the alarm couldn't be set, "" if it was or none was asked for.
    pub alarm_error: String,
    /// Why it couldn't sleep, "" if it did.
    pub error: String,
}

/// How much of something (RAM, a disk) is used, and how much there is, in MiB.
#[derive(Serialize, Deserialize, Debug, Clone, Copy, PartialEq)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct Usage {
    pub used: u64,
    pub total: u64,
}

/// One frame, from the host asking Elm for it to it being on the screen, in
/// milliseconds; -1 for a step that didn't happen or isn't known (the CPU renderer has
/// no elmos-gpu steps; a frame elmos-gpu skipped for a newer one was never shown).
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct FrameTiming {
    /// Since the host asked for the frame before.
    pub interval: f32,
    /// From asking to having Elm's answer (the socket both ways, and Elm's update,
    /// view and encoding).
    pub elm: f32,
    /// Passing it on to elmos-gpu (GPU), or drawing it (CPU).
    pub submit: f32,
    /// From asking: elmos-gpu has the whole frame.
    pub received: f32,
    /// From asking: elmos-gpu has queued its page flips (its CPU work is done).
    pub queued: f32,
    /// The GPU drawing a recent frame (timer query results come a frame or two late).
    pub gpu: f32,
    /// From asking: the vblank it was shown at (GPU), or the CPU renderer done.
    pub shown: f32,
}

#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct Restart {
    pub at: f64,
    pub why: String,
}

#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct Display {
    /// The DRM connector's id: the same for the same socket from one boot to the next.
    pub id: u32,
    /// The connector's name as Linux gives it, such as "eDP-1" or "HDMI-A-1".
    pub name: String,
    pub x: i32,
    pub y: i32,
    pub w: u32,
    pub h: u32,
    /// Its physical size in millimetres, 0 if the screen didn't say.
    pub width_mm: u32,
    pub height_mm: u32,
    /// How often it shows a new picture, in Hz.
    pub refresh_hz: f32,
}

/// Where a display's top left corner is in the space the displays share.
#[derive(Serialize, Deserialize, Debug, Clone, Copy, PartialEq)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct DisplayPlace {
    /// `Display::id`.
    pub display: u32,
    pub x: i32,
    pub y: i32,
}

/// What Elm asks the host to do.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(rename_all = "camelCase", rename_all_fields = "camelCase", deny_unknown_fields)]
pub enum Effect {
    /// The scene to draw on each display, once a frame (see `Scene`).
    Render(Vec<Scene>),
    /// The mouse cursor: its fill colour, 0xRRGGBBAA, the UI scale (1 or 2), which
    /// sets how far mouse motion moves it, and where its picture is in the texture
    /// atlas (Elm picks the shape, elm/src/Cursor.elm, and the picture for the scale).
    /// Sent with every frame; the host redraws the cursor only when it changes.
    Cursor { rgba: u32, scale: u32, image: CursorImage },
    WifiScan,
    WifiConnect { ssid: String, password: String },
    WifiDisconnect,
    Power { action: PowerAction },
    /// Answered with `ToElm::HttpResponse` or `ToElm::HttpError`, with the same id.
    Http(HttpRequest),
    /// Answered with `ToElm::Dir`.
    ListDir { path: String },
    /// Answered with `ToElm::Files`.
    ReadFiles { id: String, paths: Vec<String> },
    /// Answered with `ToElm::Bytes`.
    ReadBytes { path: String, offset: u64, length: usize },
    /// Answered with `ToElm::Sha256`: of the first `length` bytes, or the whole file.
    Sha256 { path: String, length: Option<u64> },
    /// Writes a kernel setting under /sys. No answer.
    WriteSys { path: String, text: String },
    /// Adds `text` to the end of a file on the data disk. No answer.
    AppendFile { path: String, text: String },
    /// Replaces a file on the data disk with these bytes, atomically. No answer.
    WriteFile {
        path: String,
        #[serde(with = "serde_bytes")]
        data: Vec<u8>,
    },
    /// A line for the serial console / log, from Elm.
    Log { text: String },
    /// The answer to `ToElm::Switching`: the snapshot is written (the effects before
    /// this one), so the host can stop this program and start the new one.
    SwitchReady,
    /// Answered with `ToElm::Snapshot`: what the last `WriteSnapshot` wrote, once the
    /// host has checked it.
    ReadSnapshot,
    /// Replaces the snapshot with these pieces, one after another, atomically, and then drops
    /// the messages up to number `seq` from the log, which the snapshot has in it. The host
    /// has the pieces that are as they were in the program's snapshot before this one
    /// (common::pieces).
    WriteSnapshot {
        pieces: Vec<SnapshotPiece>,
        seq: u64,
        /// The files in the LargeData directory (`LARGE_DATA_DIR`) that the snapshot
        /// needs, by name. The host keeps them with the snapshot, and at start deletes the
        /// files that neither it nor a logged message after it names.
        large: Vec<String>,
    },
    /// Sends the logged messages numbered after `after` that went to earlier programs
    /// (each with its number), then `ToElm::ReplayDone`.
    ReplayLog { after: u64 },
    /// Opens a WebSocket (ws:// or wss://) with these extra request headers, such as a
    /// cookie. Answered with `ToElm::WebSocketOpened`, then a `ToElm::WebSocketMessage`
    /// for each message, and last `ToElm::WebSocketClosed`, all with the same id.
    WebSocketOpen { id: String, url: String, headers: Vec<(String, String)> },
    /// A binary message on an open WebSocket.
    WebSocketSend {
        id: String,
        #[serde(with = "serde_bytes")]
        data: Vec<u8>,
    },
    /// Closes a WebSocket; `ToElm::WebSocketClosed` follows.
    WebSocketClose { id: String },
    /// Opens a TLS connection to `host`:`port` (certificate checked against the CAs
    /// compiled in, as for HTTPS), for protocols like IMAP that aren't HTTP. Answered
    /// with `ToElm::TlsOpened`, then a `ToElm::TlsData` for each chunk of bytes the
    /// server sends, and last `ToElm::TlsClosed`, all with the same id. The host only
    /// moves bytes: what they mean is up to Elm.
    TlsOpen { id: String, host: String, port: u16 },
    /// Bytes to send on an open TLS connection.
    TlsSend {
        id: String,
        #[serde(with = "serde_bytes")]
        data: Vec<u8>,
    },
    /// Closes a TLS connection; `ToElm::TlsClosed` follows.
    TlsClose { id: String },
    /// Writes pixels into the texture atlas (common/src/atlas.rs), 4 bytes each (red, green, blue,
    /// alpha, not premultiplied), `width`
    /// to a row, as many rows as `pixels` holds, with the top left one at left, top.
    /// What falls outside it is dropped. The host keeps a copy (for the CPU
    /// rasteriser and a restarted GPU process); Elm writes everything again each time a
    /// program starts. No answer.
    WriteTexture {
        left: u32,
        top: u32,
        width: u32,
        #[serde(with = "serde_bytes")]
        pixels: Vec<u8>,
    },
    /// Compiles these sources into a new build of the Elm program and switches to it
    /// (host/init/src/build.rs): every module, each as its path under elm/src (such as
    /// "Code/Types.elm") and its text. `running` is the running build's sources, the
    /// same way (its SourceCode.elm): when the Model's types aren't the running build's,
    /// the host freezes those as Evergreen.Local and needs a migration from them,
    /// "Evergreen/Migrate/Local.elm" in `modules` (tools/wire's --freeze-local, build.rs);
    /// without one, or with holes still in it, the build stops at
    /// `BuildStatus::MigrationNeeded`. Answered with `ToElm::Build`s as it goes.
    Build { modules: Vec<(String, String)>, running: Vec<(String, String)> },
    /// Lists the computer's disks and what is on them (host/init/src/install.rs), for
    /// the Install app. Answered with `ToElm::Disks`.
    ListDisks,
    /// Installs Elm OS on `disk` (`DiskInfo::name`): in `target`, it makes an EFI system
    /// partition, an "Elm OS tools" and an "Elm OS data" partition, copies itself there
    /// and adds a UEFI boot entry. Everything else on the disk is left as it is.
    /// `layout` is the `DiskInfo::layout` the choice was made from: the host refuses if
    /// the disk has changed since. With `keep_data`, the data partition starts with a
    /// copy of this one's (the Model, its log, builds), otherwise empty. Answered with
    /// `ToElm::Install`s as it goes.
    Install { disk: String, layout: String, target: InstallTarget, keep_data: bool },
    /// Replaces the Elm OS installed on `disk` (`DiskInfo::installed`) with this one,
    /// keeping its data partition: rewrites its EFI system partition's kernel and its
    /// tools partition. Answered like `Install`.
    UpdateInstall { disk: String, layout: String },
    /// Leaves a build made on this computer (`ToElm::System`'s `build` is `local-...`)
    /// for the newest deployed build, which it otherwise stays away from so as not to
    /// drop the edits it was made from. The host downloads and switches to it as it
    /// does for updates; a failure comes back as a `ToElm::Build` that failed.
    FollowDeployed,
    /// Lights the keyboards' Caps Lock lights, or puts them out (Elm keeps whether Caps
    /// Lock is on). Keyboards plugged in later get the same. No answer.
    KeyboardLights { caps_lock: bool },
    /// Runs a job in a worker process (workers.rs): the same build as this program,
    /// started again just for jobs, so a slow pure function doesn't hold up frames.
    /// `job` is the program's own encoding of what to run (Elm's Workers.Job, in
    /// Wire3); the host only carries it. Answered with `ToElm::AsyncAnswer` or
    /// `ToElm::AsyncFailed`, with the same id, which counts as a request in flight
    /// (`DataDisk`'s `http_in_flight`) until it is answered.
    Async {
        id: String,
        #[serde(with = "serde_bytes")]
        job: Vec<u8>,
    },
    /// From a worker process only: the answer to the job it was given
    /// (`ToElm::AsyncJob`), in the program's own encoding (Workers.Answer, in Wire3).
    /// `large` are the files in the LargeData directory (`LARGE_DATA_DIR`) that the answer
    /// names, which the worker wrote: as in `WriteSnapshot`.
    AsyncDone {
        id: String,
        #[serde(with = "serde_bytes")]
        answer: Vec<u8>,
        large: Vec<String>,
    },
    /// What should be playing, now that it changed: `graph` is the program's own
    /// encoding (Elm's AudioMix.encodeGraph), with the sources it plays that the audio
    /// process doesn't have yet. The host passes it on to the audio process (audio.rs),
    /// starting one if there is none; `ToElm::AudioRestarted` says when one started
    /// again without what it had been sent.
    Audio {
        #[serde(with = "serde_bytes")]
        graph: Vec<u8>,
        sources: Vec<AudioSource>,
    },
    /// From the audio process only: the samples `ToElm::AudioNeed` asked for, 16-bit
    /// little-endian, left then right, with the request's `start_ms`; and whether
    /// anything plays after them (a sound that hasn't ended, or loops), or the host can
    /// stop the sound card until the next `Audio`.
    AudioSamples {
        start_ms: f64,
        #[serde(with = "serde_bytes")]
        samples: Vec<u8>,
        more: bool,
    },
    /// Mounts the USB sticks plugged in, read-only, under /media (removable.rs), and
    /// unmounts those taken out. Answered with `ToElm::Dir` for /media.
    MountRemovable,
    /// Reads a whole file (at most 16 MiB). Answered with `ToElm::File`.
    ReadFile { path: String },
    /// Makes a new key and a certificate for it signed with itself, for `TlsOpenPeer`.
    /// Answered with `ToElm::Certificate`; the host doesn't keep it.
    MakeCertificate { name: String },
    /// Like `TlsOpen`, to a peer that is known by its certificate rather than by a name a
    /// CA vouches for (Syncthing's devices): shows ours, takes any the peer has, and
    /// tells Elm which that was with `ToElm::TlsPeerOpened` (instead of `TlsOpened`).
    /// Whether it is the right one is Elm's to check, before it sends anything.
    /// `protocol` is the ALPN protocol. What the peer sends is Syncthing's Block Exchange
    /// Protocol, and comes one message at a time as `ToElm::PeerMessage`s, not as
    /// `ToElm::TlsData`: the parts of files go straight to the disk (bep.rs).
    TlsOpenPeer {
        id: String,
        host: String,
        port: u16,
        #[serde(with = "serde_bytes")]
        certificate: Vec<u8>,
        #[serde(with = "serde_bytes")]
        key: Vec<u8>,
        protocol: String,
    },
    /// Listens for UDP packets to this port, broadcasts too, until the computer
    /// restarts: each comes as a `ToElm::UdpPacket`. Asking again changes nothing.
    UdpListen { port: u16 },
    /// The videos that the triangles of the next `Render` show (`RenderTriangle::video`), and
    /// the moment each is at. Sent before every frame with a video in it, and once, empty,
    /// after the last one. A video that isn't listed any more is closed.
    ShowVideos { videos: Vec<ShownVideo> },
    /// The next compressed pictures of a video, in the order they are to be decoded, sent
    /// some time before they are shown. With `restart`, what was sent before is forgotten and these
    /// follow nothing (the first is one that can be decoded on its own): at the start, and after a jump
    /// to another place in the video. The host decodes them in a process of its own (video.rs). What
    /// a file is, and which pictures are needed when, is worked out in Elm (VideoStream.elm).
    VideoData { video: u32, restart: bool, pictures: Vec<VideoPicture> },
    /// Records from the microphone (`ToElm::MicrophoneSound`), or stops.
    Microphone { on: bool },
    /// Has a laptop's sound go through the older of the kernel's two drivers, which plays but
    /// has no built-in microphones, or through the newer again. Nothing on other computers.
    SoundDriver { older: bool },
    /// From the audio process only: `ToElm::MicrophoneHeard`'s sound without what the speakers
    /// played, one channel, 16-bit little-endian, 48000 a second. The host sends it to the
    /// program as `ToElm::MicrophoneSound`.
    MicrophoneCleaned {
        #[serde(with = "serde_bytes")]
        samples: Vec<u8>,
    },
    /// How many of the `ToElm::PeerMessage`s of this connection the program is done with.
    /// The host reads no more from the peer while too many aren't (tls_socket.rs), so what
    /// comes faster than it is dealt with waits on the other computer rather than here.
    PeerMessagesDone { id: String, count: u64 },
    /// Puts parts of a file together, in this order, once each is checked against its SHA-256
    /// (`PeerMessage::Block`'s), and deletes them. Answered with `ToElm::PartsJoined`.
    JoinParts { id: String, parts: Vec<FilePart> },
    /// While on, the pointer stays where it is and the mouse's motion comes as
    /// `ToElm::MouseMotion` rather than `ToElm::Mouse`, for games. Buttons and the wheel come
    /// as always. Elm hides the cursor itself (an empty picture). A new Elm program starts with
    /// it off.
    CapturePointer { on: bool },
    /// Puts the displays in these places, which decides where the pointer goes from one to
    /// another (they start side by side). The host keeps them until the connected displays
    /// change, and the pointer stays where it is on its display. Answered with
    /// `ToElm::DisplaysChanged` if that moved any.
    ArrangeDisplays { places: Vec<DisplayPlace> },
}

/// A video on the screen.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct ShownVideo {
    /// The number `Effect::VideoData` gives it.
    pub video: u32,
    /// The moment to show, in milliseconds from its start: the last picture at or before it.
    pub time_ms: f64,
    /// Its colours are those of HD video (BT.709), not of older video (BT.601).
    pub bt709: bool,
    /// They use all of 0 to 255, not 16 to 235.
    pub full_range: bool,
}

/// A compressed picture of a video.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct VideoPicture {
    /// When it is shown, in milliseconds from the start of the video.
    pub time_ms: f64,
    /// An H.264 access unit as a byte stream (with start codes: H.264's Annex B), with the
    /// parameter sets it needs in front of one that can be decoded on its own. Or a VP8 frame.
    #[serde(with = "serde_bytes")]
    pub data: Vec<u8>,
}

/// A sound for the audio process: 16-bit little-endian samples, `channels` (1 or 2) of
/// them interleaved, by the id the program's graphs know it by.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct AudioSource {
    pub id: u32,
    pub sample_rate: u32,
    pub channels: u32,
    #[serde(with = "serde_bytes")]
    pub samples: Vec<u8>,
}

/// Where on a disk `Effect::Install` puts Elm OS.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(rename_all = "camelCase", rename_all_fields = "camelCase", deny_unknown_fields)]
pub enum InstallTarget {
    /// The free space (a `Region` without a partition) that starts at this byte.
    Free { start: u64 },
    /// In place of this partition (`PartitionInfo::number`), erasing it. The EFI
    /// partition of an installed Elm OS stands for all three of its partitions.
    Partition { number: u32 },
    /// The whole disk, erasing everything on it.
    WholeDisk,
}

/// A disk, for the Install app.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct DiskInfo {
    /// The kernel's name for it, such as "nvme0n1" or "sda".
    pub name: String,
    /// What the disk says it is, such as "Samsung SSD 970 EVO 1TB" (can be empty).
    pub model: String,
    pub bytes: u64,
    pub usb: bool,
    /// Elm OS runs from this disk (its data partition is mounted from it).
    pub booted: bool,
    /// Some partition on it is in use (mounted), so it can't be written to.
    pub busy: bool,
    /// Elm OS is installed on it (an "Elm OS" EFI, tools and data partition), so
    /// `Effect::UpdateInstall` can update it.
    pub installed: bool,
    /// A fingerprint of its partition table and size: `Effect::Install` passes it back.
    pub layout: String,
    pub table: DiskTable,
    /// The disk from start to end: partitions and the free space between them.
    pub regions: Vec<Region>,
}

#[derive(Serialize, Deserialize, Debug, Clone, Copy, PartialEq)]
#[serde(rename_all = "camelCase")]
pub enum DiskTable {
    Gpt,
    /// The old (MBR) kind: Elm OS can only go on the whole disk.
    Mbr,
    /// No partition table: an empty disk.
    Empty,
}

#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct Region {
    /// Its first byte and size. Free space smaller than a megabyte isn't listed.
    pub start: u64,
    pub bytes: u64,
    /// None for free space.
    pub partition: Option<PartitionInfo>,
}

#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct PartitionInfo {
    pub number: u32,
    /// Its GPT name (can be empty).
    pub name: String,
    pub contents: Contents,
}

/// What a partition holds, from its type and the first bytes of it.
#[derive(Serialize, Deserialize, Debug, Clone, Copy, PartialEq)]
#[serde(rename_all = "camelCase")]
pub enum Contents {
    /// An EFI system partition: boot loaders (Windows', GRUB...). Never erased.
    EfiSystem,
    /// Windows' files (or another NTFS volume).
    Ntfs,
    /// Encrypted by Windows' BitLocker.
    BitLocker,
    /// Linux's usual file system (Mint, Ubuntu...).
    Ext4,
    Btrfs,
    Fat,
    Swap,
    /// Encrypted Linux (LUKS).
    Luks,
    /// Windows' small reserved partition.
    MicrosoftReserved,
    WindowsRecovery,
    ElmOsData,
    ElmOsTools,
    /// Only zeros at its start.
    Empty,
    Other,
}

/// How `Effect::Install` (or `UpdateInstall`) is going.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(rename_all = "camelCase", rename_all_fields = "camelCase", deny_unknown_fields)]
pub enum InstallStatus {
    /// The step it is on, and how far through the whole install it is (0 to 1).
    Running { step: String, done: f64 },
    /// It stopped: at which step, and why. `wrote` says whether the disk was changed.
    Failed { step: String, message: String, wrote: bool },
    /// Done. `grub` is a GRUB menu entry that starts it, for a computer whose other
    /// system's GRUB comes first (Linux Mint's /etc/grub.d/40_custom).
    Installed { grub: String },
}

/// A mouse cursor's picture, `width` x `height` device pixels of the texture atlas: the
/// fill colour where the rectangle with its top left corner at `fill` (x, y in atlas
/// pixels) is covered, over black where the one at `outline` is. The hot spot (`hot_x`,
/// `hot_y`) is the pixel that points, which goes where the mouse is.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq, Eq, Default)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct CursorImage {
    pub width: u32,
    pub height: u32,
    pub hot_x: u32,
    pub hot_y: u32,
    pub fill: [u32; 2],
    pub outline: Option<[u32; 2]>,
}

#[derive(Serialize, Deserialize, Debug, Clone, Copy, PartialEq)]
#[serde(rename_all = "camelCase")]
pub enum PowerAction {
    Off,
    Restart,
    /// Suspend to RAM until something wakes the computer: opening the lid, the power
    /// button, or the hardware clock's alarm at `wake_at` (milliseconds since 1970).
    /// No answer: messages simply start coming again.
    #[serde(rename_all = "camelCase")]
    Sleep { wake_at: Option<f64> },
}

#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct HttpRequest {
    pub id: String,
    pub method: String,
    pub url: String,
    #[serde(default)]
    pub headers: Vec<(String, String)>,
    /// Bytes, so any kind of body can be sent (an empty one for none).
    #[serde(default, with = "serde_bytes")]
    pub body: Vec<u8>,
    pub timeout_ms: Option<f64>,
    /// The longest answer to take, in bytes; none for 16 MiB. A longer one fails.
    pub max_bytes: Option<u64>,
}

/// What the host tells Elm: input, frames, hardware and network state, and the answers
/// to Elm's effects.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(rename_all = "camelCase", rename_all_fields = "camelCase", deny_unknown_fields)]
pub enum ToElm {
    /// First, to each program: the connected displays, the built-in one (if any)
    /// first. When they change later, `DisplaysChanged` says so.
    Displays { displays: Vec<Display> },
    /// Draw a frame now. `time` is the host's monotonic clock, in milliseconds (for
    /// how long since the last frame); `posix` is the wall clock, in whole milliseconds
    /// since 1970 (it can jump when NTP sets the clock).
    Frame { time: f64, posix: f64 },
    Mouse { x: i32, y: i32 },
    Button { b: i32, down: bool },
    /// Wheel clicks, positive is up.
    Wheel { dy: i32 },
    /// A key went down or up (evdev's code); `repeat` is the keyboard's autorepeat.
    Key { code: u16, down: bool, repeat: bool },
    /// Which renderer draws.
    Renderer { gpu: bool, name: String, hardware_cursor: bool },
    /// For the about page. `build` is the build running (programs on the data disk):
    /// "" for the built-in one, the commit's first 12 digits for a deployed one, or
    /// "local-..." for one made on this computer. Each program is told its own.
    /// `restarts`: the times since boot that a program hung or crashed and was started
    /// again, oldest first (the last few), for the System info app.
    System { kernel: String, cpu: String, commit: String, build: String, restarts: Vec<Restart> },
    /// Once, when the first frame is on screen: milliseconds since the kernel started.
    Boot { init_ms: f64, elm_ms: f64, frame_ms: f64 },
    /// For the System info app, twice a second: the load, and the timings of each frame shown
    /// (or skipped) since the last Stats, oldest first.
    Stats {
        cores: i64,
        cpu: f64,
        cpu_elm: f64,
        cpu_host: f64,
        cpu_gpu: f64,
        mem_used: i64,
        mem_total: i64,
        /// The Elm program's and its workers' share of that, and the most they may have; none
        /// without a limit (the dev runner).
        elm_memory: Option<Usage>,
        /// None without a data disk.
        data_disk: Option<Usage>,
        frames: Vec<FrameTiming>,
    },
    /// The wifi card, if there is one.
    WifiDevice { name: Option<String> },
    WifiScan { networks: Vec<WifiNetwork> },
    WifiStatus { state: WifiState, ssid: String, ip: String, error: String },
    /// The wired (Ethernet) cards; empty without one.
    Wired { links: Vec<WiredLink> },
    /// Only when set on the kernel command line, for the tests.
    NetConfig { geo_url: String, weather_url: String },
    /// Where the data disk is mounted, or null without one. Sent again to each Elm
    /// program the host starts (elm.rs), with the ids of the HTTP requests an earlier
    /// one made that the host is still working on, or has an answer for that it will
    /// deliver next: those weren't cut off (Persist.elm).
    DataDisk {
        path: Option<String>,
        http_in_flight: Vec<String>,
        /// The ids of the WebSockets open now: they belong to the host and stay open
        /// from one program to the next. Any other is closed.
        web_sockets_open: Vec<String>,
    },
    /// Any status, 404 included. The body as it came, so not necessarily text.
    HttpResponse { id: String, status: u16, body: Body },
    HttpError { id: String, error: HttpFailure, message: String },
    /// Sorted; null if the directory can't be listed.
    Dir { path: String, entries: Option<Vec<String>> },
    /// Each path with its text, null if it can't be read.
    Files { id: String, files: Vec<(String, Option<String>)> },
    /// Hex, null unless all the bytes asked for were read.
    Bytes { path: String, offset: u64, hex: Option<String> },
    /// Hex, null if the file is shorter than asked or can't be read.
    Sha256 { path: String, hex: Option<String> },
    /// The host is about to replace this program with build `to` (elm.rs): take a
    /// snapshot and answer `Effect::SwitchReady`. After that answer, this program gets
    /// one more frame (to show it is upgrading) and nothing else.
    Switching { to: String },
    /// The newest deployed build (update.rs) is for another host version, so this
    /// computer can't switch to it: its USB stick needs flashing again. Sent again to
    /// each program the host starts.
    ReflashNeeded { build: String },
    /// Once a second, so the program's clock-driven work is in the log too. `time` is
    /// the wall clock (CLOCK_REALTIME), in whole milliseconds since 1970 UTC: from the
    /// hardware clock at boot, then from the network (host/init/src/ntp.rs).
    Tick { time: f64 },
    /// The answer to `Effect::ReadSnapshot`: the pieces of the last `WriteSnapshot` joined up,
    /// which the host checked against their checksums (so Elm doesn't go through a big
    /// snapshot byte by byte while nothing is drawn), null if there is none. A snapshot that
    /// is cut short, doesn't match its checksums or lacks a piece is `damaged`, with no data:
    /// the host has kept it as snapshot-unreadable.
    Snapshot {
        #[serde(with = "serde_bytes")]
        data: Option<Vec<u8>>,
        damaged: bool,
    },
    /// After `Effect::ReplayLog`'s messages: the number of the last message that went
    /// to an earlier program. Messages numbered after it are new.
    ReplayDone { upto: u64 },
    /// The WebSocket is open: the server's response headers (a cookie it sets, say).
    WebSocketOpened { id: String, headers: Vec<(String, String)> },
    /// A message from the server, binary or text (as UTF-8).
    WebSocketMessage {
        id: String,
        #[serde(with = "serde_bytes")]
        data: Vec<u8>,
    },
    /// The WebSocket has closed, or couldn't open, and why. Its id can be used again.
    WebSocketClosed { id: String, reason: String },
    /// A display was plugged in or out (or a window resized, in the dev runner): the
    /// displays now, as in `Displays`. Unlike `Displays`, not the start of a program.
    DisplaysChanged { displays: Vec<Display> },
    /// Smooth scrolling (two fingers on a touchpad), in UI pixels: how far the content
    /// under the pointer follows the fingers. Positive is down, the way the content
    /// goes for a `Wheel` click up. A mouse wheel still sends `Wheel`. No longer sent
    /// (see `Gesture`), but the message log still holds some.
    Scroll { dy: f64 },
    /// The fingers left the touchpad (or all but one did) while scrolling: the content
    /// they were scrolling should keep going at `velocity` UI pixels a second (positive
    /// is down, as for `Scroll`), slowing down. 0 when the fingers had stopped. Also
    /// sent with 0 when a finger touches the pad again, which stops any glide.
    ScrollMomentum { velocity: f64 },
    /// The TLS connection is open.
    TlsOpened { id: String },
    /// Bytes from the server, as they came: a chunk can end anywhere.
    TlsData {
        id: String,
        #[serde(with = "serde_bytes")]
        data: Vec<u8>,
    },
    /// The TLS connection has closed, or couldn't open, and why. Its id can be used again.
    TlsClosed { id: String, reason: String },
    /// How the build that `Effect::Build` asked for is going.
    Build { status: BuildStatus },
    /// Two fingers on a touchpad, in UI pixels: how far the content
    /// under the pointer follows the fingers. `dy` positive is down, the way the content
    /// goes for a `Wheel` click up; `dx` positive is right. `pinch` is how much the
    /// fingers spread: the distance between them now over what it was (1 when they
    /// kept their distance, above 1 zooms in). A report is either a scroll or a pinch,
    /// whichever the fingers did most. A mouse wheel still sends `Wheel`.
    Gesture { dx: f64, dy: f64, pinch: f64 },
    /// The computer's disks (`Effect::ListDisks`).
    Disks { disks: Vec<DiskInfo> },
    /// How `Effect::Install` or `UpdateInstall` is going.
    Install { status: InstallStatus },
    /// A laptop's lid closed or opened (ACPI's lid switch). Also after the computer
    /// woke from `PowerAction::Sleep` with the lid still closed (a key pressed in a bag,
    /// say), unless it woke straight away.
    Lid { closed: bool },
    /// The times the computer slept since boot (oldest first, the last few), and the
    /// PCI devices no driver looks after ("00:1f.3 8086:a0c8 audio"): Linux leaves
    /// those powered on while asleep, which can keep the chipset out of S0ix.
    Sleeps { sleeps: Vec<SleepReport>, no_driver: Vec<String> },
    /// To a worker process only (workers.rs): run this job (`Effect::Async`'s) and
    /// answer `Effect::AsyncDone` with the same id. A worker gets nothing else.
    AsyncJob {
        id: String,
        #[serde(with = "serde_bytes")]
        job: Vec<u8>,
    },
    /// The answer to `Effect::Async`, from a worker, as it sent it: like an HTTP body,
    /// in a LargeData file when it is big (so the message log stays small).
    /// `large` is `Effect::AsyncDone`'s.
    AsyncAnswer { id: String, answer: Body, large: Vec<String> },
    /// `Effect::Async` got no answer: the worker crashed or was killed (it ran out of
    /// memory, say), or couldn't be started. `message` says which.
    AsyncFailed { id: String, message: String },
    /// To the audio process only: `Effect::Audio`'s graph and new sources.
    AudioGraph {
        #[serde(with = "serde_bytes")]
        graph: Vec<u8>,
        sources: Vec<AudioSource>,
    },
    /// To the audio process only: work out `frames` frames at `sample_rate`, the first
    /// of which is heard at `start_ms` (wall clock, as `Tick`'s, with a fraction), and
    /// answer `Effect::AudioSamples`.
    AudioNeed { start_ms: f64, frames: u32, sample_rate: u32 },
    /// The audio process started again (it crashed, say) without the graph and sources
    /// it had: the program sends them all again (Persist.elm). Not logged: it doesn't
    /// change the Model.
    AudioRestarted,
    /// The MIDI inputs (a USB piano keyboard, say: ALSA's raw MIDI devices, midi.rs),
    /// at start and whenever one is plugged in or out. Each time a device is opened it
    /// gets a new `id`, so notes held on one that went away (or on one from before a
    /// restart) can be let go.
    MidiDevices { devices: Vec<MidiDevice> },
    /// Bytes from a MIDI input as they came (a message can be cut anywhere, and running
    /// status left out; MidiViewer/Midi.elm puts them together), minus the real-time
    /// bytes (0xF8 to 0xFF: clock, active sensing...), which keyboards send several
    /// times a second whether or not anyone plays. `time` is the wall clock when they
    /// were read, as `Tick`'s.
    Midi {
        device: u64,
        time: f64,
        #[serde(with = "serde_bytes")]
        data: Vec<u8>,
    },
    /// A file `Effect::ReadFile` asked for: null if it couldn't be read, or is over
    /// 16 MiB.
    File {
        path: String,
        #[serde(with = "serde_bytes")]
        data: Option<Vec<u8>>,
    },
    /// `Effect::Async` got no answer because the kernel's OOM killer killed its worker:
    /// the computer ran out of memory. The program asks whether to run the job again
    /// (it sends `Effect::Async` again) or drop it. Counts as an answer, like
    /// `AsyncFailed`.
    AsyncOutOfMemory { id: String },
    /// Whether the computer is low on memory (memory.rs): at start, and whenever it
    /// changes.
    Memory { low: bool },
    /// The data disk (persist.rs): at start, and whenever one of these changes. `low`:
    /// under a tenth of it is free; `free_mib` is how much is (MiB), sent again while
    /// low as it changes. `not_saving`: why nothing is written to it until the next
    /// restart (a write failed, or the host fell back to the built-in build, which
    /// mustn't overwrite the Model a newer build saved), or null while saving.
    Storage { low: bool, free_mib: u64, not_saving: Option<String> },
    /// What `Effect::MakeCertificate` made: an X.509 certificate and its private key
    /// (PKCS #8), both DER.
    Certificate {
        #[serde(with = "serde_bytes")]
        certificate: Vec<u8>,
        #[serde(with = "serde_bytes")]
        key: Vec<u8>,
    },
    /// The connection `Effect::TlsOpenPeer` asked for is open, to the peer that has the
    /// key of this certificate (DER).
    TlsPeerOpened {
        id: String,
        #[serde(with = "serde_bytes")]
        certificate: Vec<u8>,
    },
    /// A UDP packet to a port that `Effect::UdpListen` listens to, and the IPv4 address
    /// it came from.
    UdpPacket {
        port: u16,
        from: String,
        #[serde(with = "serde_bytes")]
        data: Vec<u8>,
    },
    /// The next 20 ms from the microphone, after `Effect::Microphone`: one channel, 16-bit
    /// little-endian.
    MicrophoneSound {
        sample_rate: u32,
        #[serde(with = "serde_bytes")]
        samples: Vec<u8>,
    },
    /// There is no microphone, or it stopped working: nothing more comes until the next
    /// `Effect::Microphone`.
    MicrophoneFailed { reason: String },
    /// The microphone that sound comes from, before the first of it and when it becomes
    /// another.
    MicrophoneUsed { name: String },
    /// To the audio process only: 20 ms from the microphone, one channel, 16-bit little-endian,
    /// the first sample heard at `start_ms` (as `AudioNeed`'s), and what the sound card was given
    /// to play since the last of these. Answered with `Effect::MicrophoneCleaned`.
    MicrophoneHeard {
        sample_rate: u32,
        start_ms: f64,
        #[serde(with = "serde_bytes")]
        samples: Vec<u8>,
        played: Vec<PlayedSound>,
    },
    /// A message from the peer of a connection that `Effect::TlsOpenPeer` opened. Only so
    /// many come before `Effect::PeerMessagesDone` says that they are dealt with.
    PeerMessage { id: String, message: PeerMessage },
    /// The file that `Effect::JoinParts` put together, or why it couldn't.
    PartsJoined { id: String, result: Joined },
    /// While the pointer is captured (`Effect::CapturePointer`): how far the mouse moved, right
    /// and down, in its own counts (neither accelerated nor scaled).
    MouseMotion { dx: i32, dy: i32 },
    /// A newer build is deployed, but this computer can't use it (update.rs), and `why`, for the
    /// user. Sent once for each such build, until it is asked for again or the computer
    /// restarts. One made for another host is `ReflashNeeded` instead.
    UpdateRefused { build: String, why: String },
}

/// A piece the sound card was given (`ToElm::MicrophoneHeard`): left and right, 16-bit
/// little-endian, the first heard at `start_ms`.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct PlayedSound {
    pub sample_rate: u32,
    pub start_ms: f64,
    #[serde(with = "serde_bytes")]
    pub samples: Vec<u8>,
}

/// What a Syncthing device sent (<https://docs.syncthing.net/specs/bep-v1.html>).
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(rename_all = "camelCase", rename_all_fields = "camelCase", deny_unknown_fields)]
pub enum PeerMessage {
    /// The first thing it sends, as it came.
    Hello(#[serde(with = "serde_bytes")] Vec<u8>),
    /// Any message but a Response: which kind (the header's `type`), and its body, unpacked.
    Message { kind: u32, body: Body },
    /// A Response: to which request, its error code (0 if there is none), and the name
    /// and size of the file that the data is in, for `Effect::JoinParts`.
    Block { request: u32, error: u32, part: String, size: u32 },
}

/// A part of a file (`Effect::JoinParts`): the name `PeerMessage::Block` gave it, and what it
/// has to hold.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct FilePart {
    pub name: String,
    #[serde(with = "serde_bytes")]
    pub sha256: Vec<u8>,
}

#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(rename_all = "camelCase", rename_all_fields = "camelCase", deny_unknown_fields)]
pub enum Joined {
    File(Body),
    Failed { message: String },
}

/// A MIDI input (`ToElm::MidiDevices`): its `id` for `ToElm::Midi`, and its sound
/// card's name ("MC70", say).
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct MidiDevice {
    pub id: u64,
    pub name: String,
}

/// A build made on the computer (`Effect::Build`): the step it is on, why it stopped
/// (the step and what the tools said), or that it worked and the host is switching to
/// it, which `ToElm::Switching` follows.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(rename_all = "camelCase", rename_all_fields = "camelCase", deny_unknown_fields)]
pub enum BuildStatus {
    Running { step: String },
    Failed { step: String, output: String },
    Built { build: String },
    /// The Model's types aren't the running build's, and `Effect::Build` had no
    /// migration from them, or one with `Unimplemented` holes: `text` is the migration
    /// to fill in (the one sent, or tools/wire's draft), as module `path`, and `changes`
    /// which types differ.
    MigrationNeeded { path: String, text: String, changes: String },
    /// The copies of the running build's types (Evergreen.Local) and of the new build's
    /// (Evergreen.LocalNew) that a migration made on the computer is between, by path
    /// under elm/src, as the host wrote them for this build: the Code app type checks the
    /// migration against them. Sent before `MigrationNeeded`, or before the build goes on
    /// with the migration it was sent.
    LocalTypes { modules: Vec<(String, String)> },
}

/// Whether the host writes this message in the log (on the data disk) before sending
/// it, so that replaying the log gives back what the program did: every message but
/// the ones about the log itself, and what the microphone hears, which is nobody's to find
/// on the disk. A replay leaves that out: it was sent on to the others in the call already.
pub fn is_logged(msg: &ToElm) -> bool {
    !matches!(
        msg,
        ToElm::DataDisk { .. } | ToElm::Snapshot { .. } | ToElm::ReplayDone { .. } | ToElm::AudioRestarted | ToElm::MicrophoneSound { .. }
    )
}

/// What goes on the socket to the Elm program for one message: its number in the log
/// (an Option<u64> in postcard: 0, or 1 and a varint), then the message
/// (`ToElm::to_bytes`).
pub fn from_host_payload(seq: Option<u64>, message: &[u8]) -> Vec<u8> {
    let mut out = postcard::to_allocvec(&seq).expect("an Option<u64> always encodes");
    out.extend_from_slice(message);
    out
}

/// The number and the message's bytes, from `from_host_payload`'s.
pub fn read_from_host_payload(payload: &[u8]) -> Option<(Option<u64>, &[u8])> {
    postcard::take_from_bytes::<Option<u64>>(payload).ok()
}

#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct WifiNetwork {
    pub ssid: String,
    /// dBm
    pub signal: i32,
    pub security: Security,
}

#[derive(Serialize, Deserialize, Debug, Clone, Copy, PartialEq)]
#[serde(rename_all = "camelCase")]
pub enum Security {
    Open,
    Wpa,
    /// WPA3 only, which our wpa_supplicant can't join (it has no SAE).
    Wpa3,
    Enterprise,
    Wep,
}

#[derive(Serialize, Deserialize, Debug, Clone, Copy, PartialEq)]
#[serde(rename_all = "camelCase")]
pub enum WifiState {
    Idle,
    Connecting,
    Dhcp,
    Connected,
    Failed,
}

#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct WiredLink {
    pub name: String,
    pub state: WiredState,
    pub ip: String,
}

#[derive(Serialize, Deserialize, Debug, Clone, Copy, PartialEq)]
#[serde(rename_all = "camelCase")]
pub enum WiredState {
    NoCable,
    Dhcp,
    Connected,
    Failed,
}

/// An HTTP response's body or a worker's answer. A big one is written to the LargeData
/// directory before the message is logged, so neither the log nor the message carries
/// it: `Stored` names the file, which holds the body as Wire.elm writes Bytes (its length, as Lamdera writes an
/// Int, then the bytes), so it is the same file Elm's LargeData.store would write for it.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
#[serde(rename_all = "camelCase")]
pub enum Body {
    Inline(#[serde(with = "serde_bytes")] Vec<u8>),
    /// `LargeData.stored`'s key: the file's name (the SHA-256 of what it holds), then
    /// `-h-0` (no value hash: Elm works it out when it first needs it).
    Stored { key: String },
}

/// The LargeData files a logged message names (their SHA-256): a big HTTP body, worker
/// answer or synced file, which the host wrote, and what a worker wrote. Kept at start while
/// the log holds it.
pub fn stored_files(msg: &ToElm) -> Vec<String> {
    let in_body = |body: &Body| match body {
        Body::Stored { key } => vec![key.split('-').next().unwrap_or_default().to_owned()],
        Body::Inline(_) => Vec::new(),
    };
    match msg {
        ToElm::HttpResponse { body, .. }
        | ToElm::PeerMessage { message: PeerMessage::Message { body, .. }, .. }
        | ToElm::PartsJoined { result: Joined::File(body), .. } => in_body(body),
        ToElm::AsyncAnswer { answer, large, .. } => {
            let mut files = in_body(answer);
            files.extend(large.iter().cloned());
            files
        }
        _ => Vec::new(),
    }
}

/// Bodies (and worker answers) at least this big are `Body::Stored`, when there is a data disk.
pub const BODY_INLINE_MAX: usize = 64 * 1024;

/// The host migrates the saved Model before it starts a build of newer types, as no build can
/// itself. Here so that a host that doesn't (one without this line) has another host version
/// (tools/host-version.sh), and never takes such a build: it would start afresh. To go up when
/// what a build's migration needs of the host does.
pub const MIGRATION: u32 = 1;

/// Where LargeData's files are, on the data disk: eco's LargeData kernel writes them
/// (as ECO_LARGE_DATA_DIR tells it), and the host writes big HTTP bodies there.
pub const LARGE_DATA_DIR: &str = "large";

#[derive(Serialize, Deserialize, Debug, Clone, Copy, PartialEq)]
#[serde(rename_all = "camelCase")]
pub enum HttpFailure {
    BadUrl,
    Timeout,
    Network,
}

/// The wall clock now, in whole milliseconds since 1970.
pub fn wall_clock_ms() -> f64 {
    let since_1970 = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH);
    since_1970.map_or(0, |d| d.as_millis()) as f64
}

impl ToElm {
    /// A `Tick` with the wall clock now.
    pub fn tick_now() -> ToElm {
        ToElm::Tick { time: wall_clock_ms() }
    }

    /// A `Frame` asked for at `time` on the host's monotonic clock, with the wall clock now.
    pub fn frame_now(time: f64) -> ToElm {
        ToElm::Frame { time, posix: wall_clock_ms() }
    }

    /// What goes on the socket to the Elm program.
    pub fn to_bytes(&self) -> Vec<u8> {
        postcard::to_allocvec(self).expect("a ToElm always encodes")
    }

    /// Reads what `to_bytes` wrote (a message in the log, persist.rs).
    pub fn from_bytes(bytes: &[u8]) -> Option<ToElm> {
        postcard::from_bytes(bytes).ok()
    }
}

/// Reads one message from Elm: its effects, in order. If it can't, the error says which
/// effect it couldn't read (its place in the list and its variant number), at which
/// byte, and shows the bytes from there, so a log line is enough to find the encoder
/// in elm/src/Effect.elm that disagrees with `Effect`.
pub fn read_effects(bytes: &[u8]) -> Result<Vec<Effect>, String> {
    let (count, mut rest) = postcard::take_from_bytes::<u32>(bytes).map_err(|e| format!("{e}, in the effect count"))?;
    let mut effects = Vec::with_capacity(count.min(1024) as usize);
    for i in 0..count {
        match postcard::take_from_bytes::<Effect>(rest) {
            Ok((effect, after)) => {
                effects.push(effect);
                rest = after;
            }
            Err(e) => {
                let at = bytes.len() - rest.len();
                let variant = postcard::take_from_bytes::<u32>(rest).map_or("?".to_owned(), |(v, _)| v.to_string());
                let shown: Vec<String> = rest.iter().take(48).map(|b| format!("{b:02x}")).collect();
                let read: Vec<&str> = effects.iter().map(effect_name).collect();
                return Err(format!(
                    "{e}, in effect {} of {count} (variant {variant}), at byte {at} of {}; after [{}]; bytes from there: {}",
                    i + 1,
                    bytes.len(),
                    read.join(", "),
                    shown.join(" ")
                ));
            }
        }
    }
    Ok(effects)
}

/// The effect's variant name, for logs.
pub fn effect_name(effect: &Effect) -> &'static str {
    match effect {
        Effect::Render(_) => "Render",
        Effect::Cursor { .. } => "Cursor",
        Effect::WifiScan => "WifiScan",
        Effect::WifiConnect { .. } => "WifiConnect",
        Effect::WifiDisconnect => "WifiDisconnect",
        Effect::Power { .. } => "Power",
        Effect::Http(_) => "Http",
        Effect::ListDir { .. } => "ListDir",
        Effect::ReadFiles { .. } => "ReadFiles",
        Effect::ReadBytes { .. } => "ReadBytes",
        Effect::Sha256 { .. } => "Sha256",
        Effect::WriteSys { .. } => "WriteSys",
        Effect::AppendFile { .. } => "AppendFile",
        Effect::WriteFile { .. } => "WriteFile",
        Effect::Log { .. } => "Log",
        Effect::SwitchReady => "SwitchReady",
        Effect::ReadSnapshot => "ReadSnapshot",
        Effect::WriteSnapshot { .. } => "WriteSnapshot",
        Effect::ReplayLog { .. } => "ReplayLog",
        Effect::WebSocketOpen { .. } => "WebSocketOpen",
        Effect::WebSocketSend { .. } => "WebSocketSend",
        Effect::WebSocketClose { .. } => "WebSocketClose",
        Effect::TlsOpen { .. } => "TlsOpen",
        Effect::TlsSend { .. } => "TlsSend",
        Effect::TlsClose { .. } => "TlsClose",
        Effect::WriteTexture { .. } => "WriteTexture",
        Effect::Build { .. } => "Build",
        Effect::ListDisks => "ListDisks",
        Effect::Install { .. } => "Install",
        Effect::UpdateInstall { .. } => "UpdateInstall",
        Effect::FollowDeployed => "FollowDeployed",
        Effect::KeyboardLights { .. } => "KeyboardLights",
        Effect::Async { .. } => "Async",
        Effect::AsyncDone { .. } => "AsyncDone",
        Effect::Audio { .. } => "Audio",
        Effect::AudioSamples { .. } => "AudioSamples",
        Effect::MountRemovable => "MountRemovable",
        Effect::ReadFile { .. } => "ReadFile",
        Effect::MakeCertificate { .. } => "MakeCertificate",
        Effect::TlsOpenPeer { .. } => "TlsOpenPeer",
        Effect::UdpListen { .. } => "UdpListen",
        Effect::ShowVideos { .. } => "ShowVideos",
        Effect::VideoData { .. } => "VideoData",
        Effect::Microphone { .. } => "Microphone",
        Effect::SoundDriver { .. } => "SoundDriver",
        Effect::MicrophoneCleaned { .. } => "MicrophoneCleaned",
        Effect::PeerMessagesDone { .. } => "PeerMessagesDone",
        Effect::JoinParts { .. } => "JoinParts",
        Effect::CapturePointer { .. } => "CapturePointer",
        Effect::ArrangeDisplays { .. } => "ArrangeDisplays",
    }
}

/// What Elm sends for these effects (for the tests, and protocol-examples).
pub fn write_effects(effects: &[Effect]) -> Vec<u8> {
    postcard::to_allocvec(effects).expect("Effects always encode")
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::Value;

    fn examples(direction: &str) -> Vec<Value> {
        let all: Value = serde_json::from_str(include_str!("../examples.json")).unwrap();
        all[direction].as_array().unwrap().clone()
    }

    /// JSON values that mean the same: numbers compared as numbers (1 and 1.0 are the same).
    fn same(a: &Value, b: &Value) -> bool {
        match (a, b) {
            (Value::Number(x), Value::Number(y)) => x.as_f64() == y.as_f64(),
            (Value::Array(x), Value::Array(y)) => x.len() == y.len() && x.iter().zip(y).all(|(x, y)| same(x, y)),
            (Value::Object(x), Value::Object(y)) => {
                x.len() == y.len() && x.iter().all(|(k, v)| y.get(k).is_some_and(|w| same(v, w)))
            }
            _ => a == b,
        }
    }

    /// The variant's name: "name", or {"name": fields}.
    fn tag(v: &Value) -> String {
        match v {
            Value::String(t) => t.clone(),
            Value::Object(o) if o.len() == 1 => o.keys().next().unwrap().clone(),
            _ => panic!("{v} isn't an enum variant"),
        }
    }

    /// Each kind of message once, so a new kind of message must get an example. (This
    /// match has no `_` arm, so it stops compiling until the new one is listed.)
    fn effect_tag(e: &Effect) -> &'static str {
        match e {
            Effect::Render(_) => "render",
            Effect::Cursor { .. } => "cursor",
            Effect::WifiScan => "wifiScan",
            Effect::WifiConnect { .. } => "wifiConnect",
            Effect::WifiDisconnect => "wifiDisconnect",
            Effect::Power { .. } => "power",
            Effect::Http(_) => "http",
            Effect::ListDir { .. } => "listDir",
            Effect::ReadFiles { .. } => "readFiles",
            Effect::ReadBytes { .. } => "readBytes",
            Effect::Sha256 { .. } => "sha256",
            Effect::WriteSys { .. } => "writeSys",
            Effect::AppendFile { .. } => "appendFile",
            Effect::WriteFile { .. } => "writeFile",
            Effect::Log { .. } => "log",
            Effect::SwitchReady => "switchReady",
            Effect::ReadSnapshot => "readSnapshot",
            Effect::WriteSnapshot { .. } => "writeSnapshot",
            Effect::ReplayLog { .. } => "replayLog",
            Effect::WebSocketOpen { .. } => "webSocketOpen",
            Effect::WebSocketSend { .. } => "webSocketSend",
            Effect::WebSocketClose { .. } => "webSocketClose",
            Effect::TlsOpen { .. } => "tlsOpen",
            Effect::TlsSend { .. } => "tlsSend",
            Effect::TlsClose { .. } => "tlsClose",
            Effect::WriteTexture { .. } => "writeTexture",
            Effect::Build { .. } => "build",
            Effect::ListDisks => "listDisks",
            Effect::Install { .. } => "install",
            Effect::UpdateInstall { .. } => "updateInstall",
            Effect::FollowDeployed => "followDeployed",
            Effect::KeyboardLights { .. } => "keyboardLights",
            Effect::Async { .. } => "async",
            Effect::AsyncDone { .. } => "asyncDone",
            Effect::Audio { .. } => "audio",
            Effect::AudioSamples { .. } => "audioSamples",
            Effect::MountRemovable => "mountRemovable",
            Effect::ReadFile { .. } => "readFile",
            Effect::MakeCertificate { .. } => "makeCertificate",
            Effect::TlsOpenPeer { .. } => "tlsOpenPeer",
            Effect::UdpListen { .. } => "udpListen",
            Effect::ShowVideos { .. } => "showVideos",
            Effect::VideoData { .. } => "videoData",
            Effect::Microphone { .. } => "microphone",
            Effect::SoundDriver { .. } => "soundDriver",
            Effect::MicrophoneCleaned { .. } => "microphoneCleaned",
            Effect::PeerMessagesDone { .. } => "peerMessagesDone",
            Effect::JoinParts { .. } => "joinParts",
            Effect::CapturePointer { .. } => "capturePointer",
            Effect::ArrangeDisplays { .. } => "arrangeDisplays",
        }
    }
    const EFFECT_TAGS: usize = 50;

    fn to_elm_tag(m: &ToElm) -> &'static str {
        match m {
            ToElm::Displays { .. } => "displays",
            ToElm::Frame { .. } => "frame",
            ToElm::Mouse { .. } => "mouse",
            ToElm::Button { .. } => "button",
            ToElm::Wheel { .. } => "wheel",
            ToElm::Scroll { .. } => "scroll",
            ToElm::Gesture { .. } => "gesture",
            ToElm::ScrollMomentum { .. } => "scrollMomentum",
            ToElm::Key { .. } => "key",
            ToElm::Renderer { .. } => "renderer",
            ToElm::System { .. } => "system",
            ToElm::Boot { .. } => "boot",
            ToElm::Stats { .. } => "stats",
            ToElm::WifiDevice { .. } => "wifiDevice",
            ToElm::WifiScan { .. } => "wifiScan",
            ToElm::WifiStatus { .. } => "wifiStatus",
            ToElm::Wired { .. } => "wired",
            ToElm::NetConfig { .. } => "netConfig",
            ToElm::DataDisk { .. } => "dataDisk",
            ToElm::HttpResponse { .. } => "httpResponse",
            ToElm::HttpError { .. } => "httpError",
            ToElm::Dir { .. } => "dir",
            ToElm::Files { .. } => "files",
            ToElm::Bytes { .. } => "bytes",
            ToElm::Sha256 { .. } => "sha256",
            ToElm::Switching { .. } => "switching",
            ToElm::ReflashNeeded { .. } => "reflashNeeded",
            ToElm::Tick { .. } => "tick",
            ToElm::Snapshot { .. } => "snapshot",
            ToElm::ReplayDone { .. } => "replayDone",
            ToElm::WebSocketOpened { .. } => "webSocketOpened",
            ToElm::WebSocketMessage { .. } => "webSocketMessage",
            ToElm::WebSocketClosed { .. } => "webSocketClosed",
            ToElm::DisplaysChanged { .. } => "displaysChanged",
            ToElm::TlsOpened { .. } => "tlsOpened",
            ToElm::TlsData { .. } => "tlsData",
            ToElm::TlsClosed { .. } => "tlsClosed",
            ToElm::Build { .. } => "build",
            ToElm::Disks { .. } => "disks",
            ToElm::Install { .. } => "install",
            ToElm::Lid { .. } => "lid",
            ToElm::Sleeps { .. } => "sleeps",
            ToElm::AsyncJob { .. } => "asyncJob",
            ToElm::AsyncAnswer { .. } => "asyncAnswer",
            ToElm::AsyncFailed { .. } => "asyncFailed",
            ToElm::AsyncOutOfMemory { .. } => "asyncOutOfMemory",
            ToElm::Memory { .. } => "memory",
            ToElm::Storage { .. } => "storage",
            ToElm::AudioGraph { .. } => "audioGraph",
            ToElm::AudioNeed { .. } => "audioNeed",
            ToElm::AudioRestarted => "audioRestarted",
            ToElm::MidiDevices { .. } => "midiDevices",
            ToElm::Midi { .. } => "midi",
            ToElm::File { .. } => "file",
            ToElm::Certificate { .. } => "certificate",
            ToElm::TlsPeerOpened { .. } => "tlsPeerOpened",
            ToElm::UdpPacket { .. } => "udpPacket",
            ToElm::MicrophoneSound { .. } => "microphoneSound",
            ToElm::MicrophoneFailed { .. } => "microphoneFailed",
            ToElm::MicrophoneUsed { .. } => "microphoneUsed",
            ToElm::MicrophoneHeard { .. } => "microphoneHeard",
            ToElm::PeerMessage { .. } => "peerMessage",
            ToElm::PartsJoined { .. } => "partsJoined",
            ToElm::MouseMotion { .. } => "mouseMotion",
            ToElm::UpdateRefused { .. } => "updateRefused",
        }
    }
    const TO_ELM_TAGS: usize = 65;

    #[test]
    fn reads_the_render_example() {
        let render = examples("toHost").into_iter().find(|e| tag(e) == "render").unwrap();
        let Effect::Render(scenes) = serde_json::from_value(render).unwrap() else { panic!("not a Render") };
        assert_eq!(scenes.iter().map(|s| s.display).collect::<Vec<_>>(), vec![33, 34]);
        assert_eq!(read_render(&scenes[1].triangles), Some(vec![]));
        let bytes = &scenes[0].triangles;
        let at = |x: f32, y: f32| [x, y, 4.0 + x, 3588.0 + y];
        let tri = |corners| RenderTriangle { corners, rgba: 0xffff_ffff, linear: 0, tile: [0; 4], clamp: 0, video: 0 };
        let (tl, tr, br, bl) = (at(0.0, 0.0), at(10.0, 0.0), at(10.0, 10.0), at(0.0, 10.0));
        assert_eq!(read_render(bytes), Some(vec![tri([tl, tr, br]), tri([tl, br, bl])]));
        assert_eq!(read_render(&bytes[1..]), None);
    }

    #[test]
    fn reads_a_tile_and_linear_sampling() {
        // As Sprite.encoder packs them: left + top * 2^16, width + height * 2^16 + 2^31.
        let mut bytes = vec![0u8; 52];
        bytes.extend((256u32 + 224 * 65536).to_le_bytes());
        bytes.extend((16u32 + 20 * 65536 + (1 << 31)).to_le_bytes());
        let t = read_render(&bytes).unwrap()[0];
        assert_eq!((t.tile, t.linear), ([256, 224, 16, 20], 1));
        // Bit 29: clamped into the tile.
        let mut bytes = vec![0u8; 52];
        bytes.extend((3u32 + 4 * 65536).to_le_bytes());
        bytes.extend((600u32 + 400 * 65536 + (1 << 29)).to_le_bytes());
        let t = read_render(&bytes).unwrap()[0];
        assert_eq!((t.tile, t.linear, t.clamp), ([3, 4, 600, 400], 0, 1));
    }

    #[test]
    fn reads_every_effect_elm_sends() {
        let mut tags = std::collections::BTreeSet::new();
        let mut all = Vec::new();
        for example in examples("toHost") {
            let effect: Effect = serde_json::from_value(example.clone())
                .unwrap_or_else(|e| panic!("can't read {example}: {e}"));
            assert_eq!(effect_tag(&effect), tag(&example));
            // Nothing in the example was ignored: it comes back the same.
            let back = serde_json::to_value(&effect).unwrap();
            assert!(same(&back, &example), "{example} came back as {back}");
            tags.insert(tag(&example));
            all.push(effect);
        }
        assert_eq!(tags.len(), EFFECT_TAGS, "examples.json needs one toHost example of each Effect; it has {tags:?}");
        // And on the wire, all of them in one message.
        assert_eq!(read_effects(&write_effects(&all)), Ok(all));
    }

    #[test]
    fn sends_what_elm_reads() {
        let mut tags = std::collections::BTreeSet::new();
        for example in examples("fromHost") {
            let message: ToElm = serde_json::from_value(example.clone())
                .unwrap_or_else(|e| panic!("{example} isn't a ToElm: {e}"));
            assert_eq!(to_elm_tag(&message), tag(&example));
            let back = serde_json::to_value(&message).unwrap();
            assert!(same(&back, &example), "{example} came back as {back}");
            assert_eq!(postcard::from_bytes::<ToElm>(&message.to_bytes()), Ok(message));
            tags.insert(tag(&example));
        }
        assert_eq!(tags.len(), TO_ELM_TAGS, "examples.json needs one fromHost example of each ToElm; it has {tags:?}");
    }

    #[test]
    fn the_wire_format_is_postcard() {
        // Variant 1 (Cursor), rgba 0xff0000ff as a varint, scale 2, then a 1 x 2
        // image with its hot spot at 0, 1, its fill at 5, 3600 and Some outline at
        // 300, 3601.
        let image = CursorImage { width: 1, height: 2, hot_x: 0, hot_y: 1, fill: [5, 3600], outline: Some([300, 3601]) };
        let cursor = Effect::Cursor { rgba: 0xff00_00ff, scale: 2, image };
        assert_eq!(write_effects(&[cursor]), vec![1, 1, 0xff, 0x81, 0x80, 0xf8, 0x0f, 2, 1, 2, 0, 1, 5, 0x90, 0x1c, 1, 0xac, 0x02, 0x91, 0x1c]);
        // Variant 2 (Mouse), zigzagged -1 and 300.
        assert_eq!(ToElm::Mouse { x: -1, y: 300 }.to_bytes(), vec![2, 1, 0xd8, 0x04]);
        assert!(read_effects(&[1, 99]).is_err());
        // The error says which effect couldn't be read, and shows its bytes.
        let bad = [2, 2, 3, 5, 0xff, 0xff];
        assert_eq!(
            read_effects(&bad),
            Err("Hit the end of buffer, expected more data, in effect 2 of 2 (variant 3), at byte 2 of 6; after [WifiScan]; bytes from there: 03 05 ff ff".to_owned())
        );
    }

    #[test]
    fn messages_carry_their_number() {
        let tick = ToElm::Tick { time: 0.0 }.to_bytes();
        assert_eq!(from_host_payload(None, &tick), [vec![0], tick.clone()].concat());
        assert_eq!(from_host_payload(Some(300), &tick), [vec![1, 0xac, 0x02], tick.clone()].concat());
        assert_eq!(read_from_host_payload(&from_host_payload(Some(300), &tick)), Some((Some(300), &tick[..])));
        assert_eq!(read_from_host_payload(&from_host_payload(None, &tick)), Some((None, &tick[..])));
    }
}
