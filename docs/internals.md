# How Elm OS fits together

The details behind the short overview in the [README](../README.md).

## The host and the Elm program

- The host (`/init`) and the Elm program are separate static programs that talk over a Unix
  socket (`host/protocol/src/link.rs`). The Elm program links `host/link`, a small Rust library
  that hooks into eco's runtime with a constructor that runs before eco's `main` and forwards its
  ports (`eco_port_send`, `eco_port_subscribe`, `eco_port_subscribe_bytes`) over the socket. The
  `Makefile` links it using eco's own static musl link line.
- When the Elm program exits or crashes, `/init` starts it again (after 0.1 s, doubling up to
  10 s while it keeps failing). The new program gets the newest screen, renderer, wifi, data disk
  and mouse state first, then the events that waited (keys, HTTP answers). Frames, stats and
  answers to the old program's file reads are dropped. The data disk message lists the HTTP
  requests the host is still answering, so `Persist.elm` doesn't report them as interrupted.
  This is the base for switching to a newer build of the Elm program without restarting.
  When a program that had drawn hangs or crashes, the logged messages it got since its last
  frame (the click that set off the hang, say) are listed in `/data/skipped` and left out of
  every replay, so the next program starts from the Model just before them instead of doing
  the same again.
- When something goes wrong that the Elm program can't show, the host draws an error screen
  itself (`host/init/src/error_screen.rs`, in the pixel font):
  - The Elm program ends five times in a row within 30 s of starting (a crash loop), or hangs
    (a frame unanswered for 30 s, or 5 minutes for the first one, `ELMOS_HANG_SECS`; the host stops it): the host stops
    starting it and shows how each run ended (exit status or signal, or hung) and the last
    lines it wrote on stderr or `Effect.Log`. Enter starts it again. The program's stderr goes
    through the host, line by line, to the console as before.
  - `/init` panics on a thread other than the host thread: the message stays on screen, and
    Enter restarts the computer. If the host thread itself panicked (or is stuck), the message
    is saved in `/data/host-panic.txt` and the computer restarts; the next boot shows it before
    starting Elm, until Enter. The USB stick's kernel has `panic=10` in case `/init` dies anyway.
  - For testing: `ELMOS_ELM=<path>` runs another program in place of the built-in build, and
    `ELMOS_TEST_PANIC=thread|main` makes `/init` panic ten seconds after it starts.
- Elm uses no effect packages besides `Time`: everything Elm sends goes out as bytes on
  one port, `Effect.toHost`: the `Effect`s (cursor colour, wifi scan/connect/disconnect,
  power, HTTP, files) as JSON, and each frame's scene as triangles, each message
  starting with a byte saying which. Everything comes back the same way, as bytes on `Effect.fromHost` (each message a kind byte and JSON). HTTP runs in the host with ureq and rustls, checking
  certificates against Mozilla's CA list compiled in from `webpki-roots`, so there is no
  OpenSSL, libcurl or CA bundle in the image. eco's runtime still references libcurl, so the
  host provides stubs that fail cleanly.
- Both sides of those messages are written by hand, so `host/protocol/examples.json` has
  an example of every one, in both directions. `cargo test -p protocol` checks the host reads
  and writes exactly those, and `elm/tests/ProtocolTest.elm` that Elm does. A host message
  Elm can't read is logged (`[elm] couldn't read a message from the host: ...`) and dropped.
- Mesa's drivers are shared libraries and `/init` is static, so `/init` pipes each frame to
  `elmos-gpu`, a small dynamically linked program. If that fails or finds only a software
  driver, `/init` draws on the CPU instead. Mesa comes prebuilt from Alpine Linux.
- Videos: Elm reads the file (`elm/src/Mp4.elm`) and sends the compressed pictures a second ahead
  of when they are shown (`elm/src/VideoStream.elm`). `/init` hands them to `elmos-video`
  (`host/video`), a process for each video that decodes H.264 or VP8 into memory `/init` and
  `elmos-gpu` share, so no picture is copied through a pipe. The videos of at-chat's calls
  (`elm/src/LiveVideo.elm`) go the same way, each picture as soon as it comes. A triangle can show the video's picture as it can
  show an image (`RenderTriangle::video`), so windows and menus cover videos as they do anything.
- Elm draws only when the host sends a `frame` message, which follows the display's refresh.
  Each frame is 60 bytes per triangle (three corners of screen and atlas coordinates as
  32-bit floats, plus a colour, which part of the atlas it repeats, and whether the atlas is
  sampled bilinearly or by the nearest pixel), all sampling one texture atlas of colour pixels
  (`host/common/src/atlas.rs`), which Elm fills (`elm/src/Atlas.elm`, `elm/src/ImageCache.elm`).
  Letters and icons are white in it, so that they show in the triangle's colour.
  They go out on a bytes port, which eco lends to the host without encoding or copying, and
  the host hands them to the renderer nearly as they are. With JSON, encoding and parsing
  them took most of Elm's time per frame: `make measure-frames` measured 88 ms per frame
  with JSON and 15 ms with bytes (QEMU without KVM, virgl GPU), 10 fps then and 37 fps now.
- The other port payloads are JSON; see `elm/src/Effect.elm` and the decoders in `elm/src/Main.elm`.
- `wpa_supplicant` is built from w1.fi's source with its internal crypto instead of OpenSSL.
  That crypto has no elliptic curves, so WPA3-only (SAE) networks can't be joined; WPA2 and
  WPA2/WPA3 mixed networks work, with management frame protection when the router offers it.
- An idle eco program exits, so `Main.elm` keeps a `Time.every` subscription alive. If Elm
  does exit, the host reboots, because PID 1 must not exit.

## Saving the Model

`elm/src/Persist.elm` wraps the program so its Model survives restarts and power cuts. The host
appends every message it sends Elm to a log on the data disk before sending it, numbered (the
bytes it sends, so Elm encodes nothing per message), and now and then (at start, when the
messages since the last one add up to 256 KB, and before powering off or restarting) Elm writes
the Model as a snapshot (only what changed since the one before is encoded and written) with the number of the last message it has, and the host drops
the logged messages up to there. At start Elm loads the snapshot and asks the host for the
logged messages after it, and replays them through `update`. This works because `update` is
deterministic: time (`HostMessage.Tick`, `Frame`), input and every answer from the host arrive as
messages from the host, which is why Persist gives the program no subscriptions of its own.
Drawing is left out of `update` (`Main.draw`), so replaying is quick.

- **Where:** the GPT partition named "Elm OS data" (ext4): the second partition on the USB stick,
  and `build/data-qemu.img` in QEMU. `host/init/src/persist.rs` waits up to 5 s for it at start
  (a USB stick appears a second or two after boot; `ELMOS_DATA_WAIT` on the kernel command line
  changes that), mounts it at `/data` and tells Elm. Without one, nothing is saved.
- **Pieces:** a snapshot is the Model in Lamdera's Wire3 bytes (see below), cut into pieces of
  up to about 256 KB (`elm/src/Pieces.elm`). Elm keeps the Model of the last snapshot it wrote, and
  a part of the Model that is `==` to what it was then isn't encoded: Elm only says that its
  pieces are the same as before. `tools/wire` generates, for each of the Model's types that can
  be big, the `w3_split_T` function that does this. The pieces of one snapshot, joined up, are
  exactly what encoding the Model whole gives, so reading a snapshot and migrating it know
  nothing of pieces. For each piece Elm also keeps which `LargeData` are named in it, so that the
  files of those in unchanged pieces are kept too (`LargeData.afterSnapshot`). After a restart the first snapshot is
  encoded whole, but the host writes only the pieces it doesn't have.
- **Files:** `/data/snapshot` lists the pieces, with a CRC-32 of its own
  (`host/common/src/pieces.rs`). A piece of 32 KB or more is a file in `/data/pieces`, named by its
  SHA-256; smaller ones are in the list itself.
  `/data/log` is binary (`host/common/src/msglog.rs`): each entry has its length, CRC-32 and
  number. Either way a write cut short by a power cut is recognised and ignored, along with
  anything after it. Messages the snapshot already has are skipped by their numbers.
- **Writes:** one host thread does them, in order. A snapshot's new pieces are fsynced
  first; then the list goes to a new file, which is fsynced and renamed over the old one; and
  only then is the log trimmed (rewritten the same way) and are the pieces deleted that no
  snapshot file names. So a power cut leaves the old snapshot or the new one, whole. Log appends are fsynced within a second (a USB stick is slow to fsync and wears), so a
  power cut loses at most the last second.
- **HTTP requests in flight:** a request doesn't outlive the host, so the snapshot keeps the ids
  of requests not yet answered (worked out from the logged messages, so no extra write before each
  request), and after a restart or power cut each gets `Effect.Interrupted` as its answer. As
  with a timeout, whether the server got it is unknown. A second request with an id that is
  still waiting isn't sent.
- **Changing types:** see "Versions and migrations" below. The snapshot says which version of
  the Model's types wrote it, and an older one is migrated. The log holds the host's messages, not
  Msgs, so it replays into a newer build too, and the Msg type can change freely (it needn't be
  serializable). A snapshot that can't be read is kept as `/data/snapshot-unreadable` and the
  Model starts afresh.

## Versions and migrations

Every commit that changes the types the Model is made of adds a version of them, as Lamdera's
Evergreen does, so a Model saved by an older build is migrated rather than lost:

1. Change the types, and build: `make` warns and lists what changed since the newest version.
   Until the migration is written it's a *draft build*, for trying the change out: its Model is
   called version n+1 and is read from version n's snapshot as it is (afresh if that fails), and
   `make run` boots it on a copy of the data disk (`build/data-draft.img`, copied anew each run),
   so `build/data-qemu.img` never holds a Model no commit describes. `make check-migration`, which
   `make check` (so CI), `make release` and `make usb` run, refuses a draft.
2. `make migration` freezes the program as version n+1 (`elm/src/Evergreen/V<n+1>/`; never edit
   it) and writes `elm/src/Evergreen/Migrate/V<n+1>.elm`, a function from version n's Model to
   version n+1's. It writes all it can (fields and variants that are still there, through Lists,
   Dicts, Maybes and the like); where it can't (a new field, a variant that's gone, a type that
   changed) it writes `Unimplemented`, which doesn't compile, with why in a comment. When there's
   a likely answer (`guess` in `elm/src/WireGen/Generate.elm`) it comes after that: a new field
   gets what the program's `init` gives it, or an empty value; a type that was renamed, or a value
   put in a type of its own, is converted; a variant that's gone becomes the one that replaced it.
3. Replace each `Unimplemented`; where there's a guess, check it, and delete only the word and its
   comment. The migration can call the program's own code as it is now,
   frozen: `Evergreen.V<n+1>.HackerNews.init`, say, rather than a copy written out by hand. The
   starting values of the types that changed or are new are there already: every value whose
   signature is just the type (`init : Model`), in the type's own module or its parent
   (`VectorEditor` for `VectorEditor.Types`), with what it uses. Then run
   `make migration` again: while version n+1 isn't committed, it copies the program again from
   the code as it is now, with whatever the migration calls, and leaves the migration as it is.
   Starting values the migration doesn't use go once it has no `Unimplemented` left.
4. Build, and commit the change, the frozen version and the migration together. Run
   `make check-migration` (or `make check`) before committing: a commit without its migration
   fails CI, so `deployed` doesn't move to it.

The frozen copy (`elm/src/WireGen/Freeze.elm`) is each module renamed to `Evergreen.V<n>.<Module>`,
exposing everything, with only what's needed: the Model's types, what the migration calls, and
what those use in turn (for a version with no call into the code, about 1,400 lines; with
`Main.init`, about 1,500). Once committed it never changes, so the migration keeps compiling
whatever happens to the code later.

Only what changed is copied. A module whose copy would be the same as an earlier version's (the
same declarations, naming the same modules) is shared: version n+1 imports
`Evergreen.V<j>.<Module>` instead, so those types are the very same types in both versions and the
migration passes them on as they are. A changed type is copied with every module that uses it, up
to `Main`, which every version has. Version 21 of dev's Model, for example, is 12 modules and about
830 lines instead of 47 and 2,270, and its migration about 690 lines instead of 1,850. The
migration can still name `Evergreen.V<n+1>.<Module>` for a shared module: `make migration` changes
that to the earlier version that has it, and a function that copy doesn't have goes into a
*supplement*, a copy of the module with only that function, which imports the rest (types too)
from the earlier copy. Since newer versions import older ones, an old version can't be deleted on
its own, and none is ever deleted: a device's data always carries over, and a LargeData file
written by an old version is read through that version's codecs and the migrations since, when
it is first used (`WireLargeData`, written by tools/wire).
A migration passes a LargeData on with `LargeData.migrate value` (what `make migration` writes),
which reads nothing and takes no function: every file of a type is migrated by the one
`migrate_<Module>_<Type>` its migration module exposes (wire refuses to build without it), when the
running build first reads it. `LargeData.get` stops the program in a migration (only the running
build's types read files); `LargeData.set` is fine.

The Elm program itself reads only its own types. A snapshot of an earlier version is turned into one
of the build's own before that build starts, by a *migration program*: a small Elm program with only
the migrations from that version on and the codecs of the types they start and end with. Elm OS
makes it when it needs one (`host/common/src/migration.rs`, `host/init/src/migration.rs`):
`wire-tool --migration-from <version>` writes it from the frozen sources, eco compiles it to
JavaScript, and Node runs it on the snapshot, about 10 seconds in all. So the old versions cost a
build of Elm OS hardly any time or memory (only those of the types kept in LargeData files are in
it). When:

- *A published build* (below): compiled after the download, while the old build still runs, from
  the release's `evergreen.gz` (the frozen versions' sources), and run in the switch.
- *Build and run*: compiled with the build, from this computer's sources, and run in the switch.
- *A newer USB stick*: at boot, from `/tools/evergreen.gz`, before the Elm program starts.
- *Updating an installed disk*: on a copy of the disk's snapshot, before anything is written.

If it fails, there is no switch or update, and the snapshot stays as it was. At boot, where there
is no earlier build to go back to, Elm OS starts without saving instead.

`make test-migration` checks it in QEMU with a version 72 snapshot, and `make test-wire`
checks a migration from version 1 to 2 of its own test program (`tools/wire/test/src/Evergreen`),
and that freezing shares what didn't change (`tools/wire/test/freeze`).
Version 2 of Elm OS's own Model added `upgradingTo` (below); a Model saved by a version 1 build
was checked to come back in a version 2 one, migrated.

## Assets: files the program reads from disk

Every file under `elm/assets` is an *asset*: the program has it as `LargeData Bytes`, read
from disk the first time it is used and dropped from memory like any LargeData, so neither
its bytes nor any code for them are in the program. A file's module is its folder's and its
name is its file name's: `elm/assets/Sprites/cursor-arrow.1x.webp` is
`Assets.Sprites.cursor_arrow_1x_webp` (a file directly in `elm/assets` is in `Assets`):

```elm
LargeData.get Assets.Midi.cave_story_piano_mid
```

`make` (`tools/assets/gen.js`) writes those modules into `elm/src/Assets` (checked in, like
`Generated/ModelTree.elm`, so the Code app and the code rules see them) and the files, named by
their SHA-256, into `build/assets/assets`. Each build has its own copy (`/usr/lib/elmos/assets`,
or a build's `assets` beside its program on the data disk). A snapshot that reaches one
copies its file to `/data/large`, so a later build without it still reads the Model. A build
on the computer (Code app) keeps the running build's assets.

The assets are the MIDI app's songs (`elm/assets/Midi`), the emoji (`elm/assets/Emoji`, read when
one is first on screen, see `elm/src/Emoji.elm`), the fonts (`elm/assets/Fonts`, see below) and the
rest of the texture atlas: the pixel font and the sprites (`elm/assets/Sprites`, see
`elm/src/Sprites.elm`). Elm makes the atlas from them (`elm/src/Atlas.elm`, with a lossless
WebP decoder in `elm/src/WebP.elm`) and sends it to the host as each program starts, so a new
font or sprite needs no flash. `make atlas` writes it as `build/atlas.png`.

## Text: glyphs drawn in Elm from the font files

`elm/src/TrueType.elm` reads the outlines, widths and kerning straight from the TrueType files in
`elm/assets/Fonts` (`tools/make-fonts.py` fetches them), and `elm/src/GlyphDraw.elm` turns an outline into
pixels. It also moves the outline's flat edges to whole rows of pixels, up and down only, so that small text is
sharp, much as FreeType's "light" hinting does. `elm/src/Fonts.elm` says which file has a character: Noto Sans in four styles
(Latin, Greek, Cyrillic), then a Chinese and Japanese font, then a Korean one.

Nothing is drawn ahead of time. `Sprite` lays text out knowing only what box each glyph is in, and
`ImageCache.place` draws the glyphs a frame shows that aren't in the atlas yet, just before the frame.

Scripts written from right to left (Arabic, Hebrew) or whose letters join and change shape (Arabic, the Indian
scripts) aren't supported. Chinese characters that Japanese writes a bit differently have their Chinese shape.

## Sound files: decoded in Elm as they play

`Audio.fromFile` plays an `AudioFile` (`elm/src/AudioFile.elm`), which is an MP3, M4A or Ogg file's bytes as
`LargeData Bytes` and what checking it found: its length, and where to start reading for any
moment of it. `AudioFile.fromBytes` does that check, once, so keep the result in the Model.

```elm
AudioFile.fromBytes response.body
    |> Result.map (\file -> Audio.audio (Audio.fromFile file) startTime)
```

The decoders are `elm/src/Mp3.elm`, `Aac.elm` (in the MP4 files `Mp4.elm` reads) and `Vorbis.elm` (in the Ogg
files `Ogg.elm` reads). The audio process does the decoding, and gets only the name of
the file on the data disk: it reads the few hundred bytes of each frame with `LargeData.slice`, so
neither process has the whole song in memory. It decodes half a second ahead, one frame at a time
between the host's requests (`elm/src/AudioStream.elm`, `AudioMix.decodeAhead`). What it has
decoded is only a cache: where the song is still follows from the time and the description, so
seeking is a new description, and a restarted audio process carries on in the right place.

XM files (`elm/src/Xm.elm`) aren't recorded sound but notes and the instruments to play them with,
so their blocks are worked out by playing the song: `Xm/Timeline.elm` finds the order of its rows,
and `Xm/Channel.elm` does what FastTracker 2 does with each channel in a tick. To start in the
middle it plays everything before that without mixing it, which takes some tens of milliseconds.

## Switching builds without restarting

Builds of the Elm program can live on the data disk, in `/data/programs/<name>/elm`, and
`/data/programs/current` names the one to run (without it, the initramfs's
`/usr/lib/elmos/elm`). The host (`host/init/src/elm.rs`, `programs.rs`) replaces the running
program with another build, without restarting the computer:

1. It sends `{"t":"switching","to":NAME}`. The program shows "Upgrade to NAME in progress" in
   the top right corner (`elm/src/Notifications.elm`), takes a snapshot, and answers `switchReady`. Everything else the host
   would send waits.
2. It stops the program, keeps a copy of the snapshot, migrates the snapshot if the new build's
   Model is of newer types (above), and starts the new build. Wifi, the data disk and HTTP requests carry on.
3. Once the new build draws a frame it becomes `current`. If the migration fails, it exits first, or draws nothing for
   90 s, the host puts the snapshot copy back and starts the old build again. A build on the
   disk that fails to draw three times running is given up on, for the built-in one, until the
   next boot.

A switch starts when the updater finds a new build (below), or when `/data/programs/next` names
a build at boot (the host removes it first, so a failing build isn't retried). A build can only
be switched away from if it knows `switching`: those from before 1391d07 don't.
`make test-switch` checks a switch, and going back from a build that fails.

## Published builds and the `deployed` branch

CI (`.github/workflows/boot-test.yml`) builds and tests every push. For each commit on `main`
that passes, it publishes a release, `build-<first 12 digits of the commit>`, with the Elm
program (`elm`) and `manifest.json` (`make release`, `tools/release.sh`):

    {"commit": ..., "hostVersion": ..., "modelVersion": 2, "elmSha256": ...}

and then moves the `deployed` branch to that commit (only forwards: a slower run for an older
commit leaves it alone). Computers running Elm OS follow `deployed` (`host/init/src/update.rs`):
a little after the first frame, then every 10 minutes, the host asks GitHub where `deployed` is
(the repository is public, so no token), and if that isn't the running build, downloads the
release's `elm`, checks it against the manifest's SHA-256, puts it in `/data/programs`, and
switches to it as above. It doesn't when GitHub says the running build is newer than `deployed`
(CI is still on it), when the build is for another host version, or when its Model version is
older than the running one's (a Model can't be migrated backwards). Only the USB stick follows
`deployed` (`ELMOS_UPDATES=1` in its kernel command line); `make run` keeps the build you made.
`make test-update` checks this against a stand-in for GitHub. `main` itself is never held back,
since there are no pull requests; `deployed` is what has passed.

`hostVersion` is a SHA-256 of the protocol between the Elm program and the host (the messages
and their framing in `host/protocol`, without comments or tests; `tools/host-version.sh`), also
in the initramfs as `/etc/elmos/host-version`. A computer can only switch to a build with its
own host version: a commit that changes the protocol needs the USB stick flashed again, and the
Elm program then says so in the bottom right corner. Other host, kernel or wpa_supplicant
changes don't stop a computer from taking new builds, but it keeps its old host until the stick
is flashed again.

To roll back a bad build, move `deployed` back yourself:
`git push --force origin <good commit>:deployed`. The next commit on `main` that passes moves it
forwards again.

## Encoders and decoders (tools/wire)

Nobody writes the code that turns the Model into bytes and back: `tools/wire` writes it
from the types before each build, the way Lamdera's Wire does, and in the same format, Wire3
(`elm/src/Wire.elm`), so the same codecs talk to Lamdera apps' servers (`elm/src/AsciiCollab.elm`
speaks to ascii-collab.app). Functions in `elm/src/WireCodecs.elm` get codecs for other types,
such as what a Lamdera app sends and receives: tools/wire writes each one's body from its type.
Those are exactly Lamdera's (`w3l_encode_T`); the Model's (`w3_encode_T`) differ in one way:
an Int past 32 bits is a 64-bit integer, as eco's Ints are, where Lamdera writes a float. It is an Elm program, compiled natively with eco: its
command line is `tools/wire/cli` (eco's `eco/system` for files) and its code generators are
`elm/src/WireGen`, which read the source with eco's own parser (the copy in `elm/src/Compiler`).
With `--cache` (as `make` and the Code app's Build and run use it) it keeps what it parsed, and
parses again only the modules that changed.

- `make` runs it on `elm/src` and compiles `build/wire` instead: a copy of `elm/` in which each
  module that defines a type the Model or Msg is made of gets `w3_encode_T` and `w3_decode_T` at
  its end, and exposes them. Being in the module, they can see the variants of an opaque type.
  The copy only ever adds to a line or replaces a blank one, so eco's errors name
  `src/Main.elm` and the line numbers of the real file. The generated code is readable: look at
  the end of any module in `build/wire/src`.
- It also writes `build/wire/src/ElmOs.elm`, the program's `main`: `Persist.program
  Main.persistConfig` with the codecs, a description of every type they cover (its hash
  goes in the snapshot). `Migrations.elm`, beside it, has the migrations from each earlier
  version, for the tests only; `--migration-from` writes a migration program instead (above).
- It handles records, custom types, tuples, type variables, recursive types, `Int`, `Float`
  (NaN and infinities too), `String`, `Char`, `Bool`, `Order`, `List`, `Array`, `Set`, `Dict`,
  `Maybe`, `Result`, `Bytes`, `SeqDict`, `SeqSet`, elm-units' `Quantity`, `Time.Posix` and
  `Json.Encode.Value`. It stops the
  build, saying which field, for a function, an extensible record or another package's type.
  Type variables that are only labels (a `Quantity`'s units) don't need to be saveable.
- `make test-wire` checks it on a program with all of those (`tools/wire/test`): the generated
  code must compile and read back what it writes. `make elm-tests` also runs on `build/wire`.
