# Elm OS

This project is an exploration of the following ideas: 
* Applications are just Elm functions. Permission and data access is managed via Elm's type system instead of a userspace/kernel boundary.
* Elm OS and all apps written for it are in a monorepo and compiled together. The entire OS should be type safe.
* A single UI framework. Can we make the UI simple enough to make it practical for a typical user (without AI assistance) to edit/create UIs within the OS without losing too many modern features?
* No terminal or command line
* No web browser, no JS, no CSS. Apps are instead designed for websites with a basic HTML renderer as a fallback
* Hot reloading for Elm OS updates. Unless an update changes the UI, the user should not notice when an upgrade happens.

_The remaining text in this readme is AI generated. So is 99% of the code in this project._

## Build and run

You need Linux on x86_64 with Docker + buildx (eco, the Elm compiler, is built from the
pinned commit on the first `make`, about 20 minutes), Rust with the musl target, `musl-gcc`,
the kernel build tools and `qemu-system-x86_64`. `make` checks for everything first and prints
an `apt install` line for whatever is missing (`make check-deps` only checks).

```sh
make              # build everything (clones the pinned Linux kernel into ./linux)
make run          # boot in a QEMU window (GPU); make run-cpu for CPU drawing
make dev          # run just the Elm program in a desktop window, rebuilds on save
make dev-native   # the same with the native build that goes into Elm OS
make dev-jvm      # the same with eco's Java build: exact Ints, and quicker to build than the native one
make new-app NAME="Dice"   # make a new app from a template (so does the Code app's New app button)
make check        # every test that doesn't boot (code rules, Elm tests, wire, protocol)
make test         # headless boot smoke test; see the Makefile for the other test-* targets
make usb          # USB stick image; make usb-write DEV=/dev/sdX writes it
```

Elm OS is designed for a 1920x1080 screen, or 4K with everything drawn at 2x. QEMU and `make dev`
use 1920x1080; `make run QEMU_RES=3840x2160` and `make dev DEV_SIZE=3840x2160` try 4K.

`make V=1 ...` shows every command. In QEMU and `make dev` there is a simulated wifi network,
**Elm OS test network**, password `password`. The JavaScript build that `make dev` uses has
53-bit Ints and none of eco's native crashes or speed, so check a change natively before
relying on it.

### Set up Docker

Building eco (the first `make`, about 20 minutes) uses Docker with BuildKit. On Debian, Ubuntu and
Linux Mint:

```sh
sudo apt install docker.io docker-buildx
sudo usermod -aG docker $USER   # then log out and back in, so docker works without sudo
docker buildx version           # must print a version
```

Without `docker-buildx`, the build stops with "BuildKit is enabled but the buildx component is
missing". `make` checks all of this (`tools/check-docker.sh`) before it starts building and says
what to install. If apt has no `docker-buildx` (older releases), install Docker from
[Docker's own repository](https://docs.docker.com/engine/install/ubuntu/), which includes it.


## Booting a real PC

`make usb-write DEV=/dev/sdX` writes the stick (it refuses anything that isn't a whole USB
disk). Turn Secure Boot off, then pick the stick's UEFI entry in the one-time boot menu
(F12 on Dell/Lenovo/Acer, F9 on HP, Esc or F8 on ASUS). Supported hardware, kernel options
and what's on the stick: [docs/builds.md](docs/builds.md).

## Layout

| Path | What it is |
| --- | --- |
| `elm/src/` | The Elm program (`Main.elm`), the UI framework (`Ui.elm`) and the apps |
| `elm/src/Effect.elm` | Everything Elm can ask the host to do, sent as bytes on one port |
| `elm/src/Persist.elm` | Saving the Model: snapshots plus a replayed message log |
| `elm/src/Evergreen/` | Frozen versions of the Model's types and the migrations between them |
| `elm/src/WireGen/`, `tools/wire/` | Generates the Model's Wire3 encoders/decoders, and `make migration` |
| `elm/assets/` | Files the program reads from disk as `LargeData` (fonts, sprites, songs) |
| `host/init/` | Rust `/init`: runs the Elm program, input, networking, HTTP, saving, updates |
| `host/gpu/`, `host/common/` | GPU renderer (Mesa), CPU rasteriser, atlas |
| `host/protocol/` | Every Elm/host message as Rust types, with tested examples |
| `host/dev/` | Stands in for `/init` in `make dev` |
| `kernel/elmos.config`, `versions.mk` | Kernel options, pinned versions (`make refresh` updates them) |

How saving, migrations, switching builds without a restart, the `deployed` branch and the
codec generator work: [docs/internals.md](docs/internals.md). Pinned versions and
reproducible builds: [docs/builds.md](docs/builds.md).

## Known limits

- Needs a Haswell or newer CPU (eco targets AVX2); QEMU needs `-cpu max` or KVM.
- GPU drawing on Intel and NVIDIA (GTX 900 to RTX 20, nouveau); everything else draws on the CPU.
- IPv4 only; wifi on Intel cards, WPA2 (no WPA3-only networks, 802.1X or captive portals).
- The whole Model is in RAM, and is read and decoded at start, in one message of at most 256 MB
  (snapshots write only what changed).

## License

Elm OS is under the MIT license ([LICENSE](LICENSE)). The software it bundles keeps its own
licenses: see [THIRD_PARTY.md](THIRD_PARTY.md).
