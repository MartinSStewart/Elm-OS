# Elm OS build.
#
#   make            build build/bzImage and build/initramfs.cpio
#   make V=1 ...    any of these, printing every command and all its output (normally
#                   only errors, warnings and the result are: see "Quiet output" at the end)
#   make run        boot it in QEMU in a window, 1920 x 1080 (QEMU_RES=WxH to change,
#                   QEMU_HEADS=2 for two displays)
#   make dev        run the Elm program in a window on this computer, without the OS,
#                   rebuilding it in seconds as elm/src changes (see "the dev runner" below)
#   make test       boot headless, inject input, check a screenshot (CPU fallback)
#   make test-gpu   the same on QEMU's virgl GPU, drawn by the GPU renderer
#   make test-displays  two displays side by side, each with its own frame (needs an X
#                   server, e.g. xvfb-run; TEST_DISPLAYS_GPU=1 draws on virgl)
#   make GPU=0      leave Mesa out: CPU rendering only, and an 18 MB initramfs
#   make test-persist  boot twice with a power cut between: the Model must come back
#   make test-switch   switch to another build of the Elm program without restarting
#   make test-migration  bring an older save to this build, and a migration that fails
#   make test-build    build the Elm program again on Elm OS (Code app) and switch to it
#   make test-update   follow the deployed branch, against a stand-in for GitHub
#   make measure-frames  how long Elm takes to answer a frame, in QEMU (MEASURE_GPU=1 for virgl)
#   make usb        build/elmos-usb.img, a UEFI-bootable USB stick image for real PCs
#   make usb-write DEV=/dev/sdX   write it to a USB stick (checks and asks first)
#   make run-usb / make test-usb  boot the USB image in QEMU on UEFI firmware
#   make run-install  try the installer: the USB image (no check-migration, so it works on a
#                   draft) next to an empty 16 GB NVMe disk, build/install-disk.img, kept with the
#                   firmware's boot entries (build/install-vars.fd) from one run to the next;
#                   STICK=0 boots without the stick, from that disk. Delete both to start afresh.
#   make test-install  install Elm OS from the USB image onto a disk with Linux Mint on it, in
#                   QEMU, and boot that disk without the stick (scripts/test-install.py)
#   make atlas      build/atlas.png, the texture atlas as Elm makes it at the start (pixel font, sprites) to look at
#   make format     format every Elm source (tools/format); make format-check fails if one isn't formatted
#   make rules      check Elm OS's own code rules (elm/src/Rules, tools/rules/README.md); make rules-fix
#                   also applies their fixes
#   make elm-tests  run the Elm program's unit tests (elm/tests, e.g. the calculator)
#   make test-wire  test tools/wire, which writes the encoders and decoders for the Model and Msg
#   make test-tla   check the TLA+ models in tools/tla with TLC (needs java)
#   make test-largedata  test eco/system's LargeData kernel, natively and in JS
#   make test-format  run tools/format (Elm OS's Elm formatter) over every Elm file and check it
#   make test-typecheck  type check elm/src with tools/typecheck (the Code app's checker); make package-interfaces
#   make new-app NAME="Stop watch"  make a new app from a template (a text box and a button), wired up
#                   in Main and UiId; the Code app's "New app" button does the same (tools/new-app)
#   make test-new-app  compile Elm OS with an app made by make new-app
#   make migration  after changing the Model's types: freeze the program as the next version
#                   (elm/src/Evergreen/V<n>) and write the migration to fill in (Evergreen/Migrate);
#                   again after filling it in, to copy the code it calls
#   make migration <type>  add the function for one type to that migration
#                   (make migration <old name> <new name> if it was renamed)
#   make check-migration  fail if the Model's types changed with no migration (make check,
#                   make release and make usb run it; make and make run only warn)
#   make protocol-tests  test the host's side of the messages between Elm and the host (host/protocol)
#   make host-tests  /init's unit tests (host/init: touchpad scrolling, error screen text)
#   make check      the tests that don't boot anything: check-migration, format-check, test-format, test-typecheck,
#                   rules, test-new-app,
#                   elm-tests, test-wire, same-messages, protocol-tests, host-tests, dev-check (CI runs these, then test
#                   and test-persist)
#   make refresh    move the kernel, wpa_supplicant, packages and crates to their newest releases
#   make eco        build the eco versions.mk pins (any make does; needs Docker) and print where it is
#   make ECO_PATCHED=0 ...  use that eco commit without the patches in tools/eco-patched
#   make docker     build the USB image in a pinned Docker environment, into build-docker/:
#                   the same commit gives the same bytes on any machine (make docker TARGET=all)
#
# `make run` and `make test` also give the guest a simulated wifi network to join
# ("Elm OS test network", password is "password"): see host/init/src/net/mod.rs.
#
# `make run` gives it a data disk too, build/data-qemu.img, where Elm OS saves its
# state (elm/src/Persist.elm), so it comes back the next time. Delete the file to
# start afresh. The tests use their own empty copy.
#
# Needs (`make check-deps` checks them): musl-gcc, a C toolchain for the kernel, cpio,
# qemu-system-x86_64, and a Linux source tree in $(KERNEL_SRC). eco is installed by make.

include versions.mk
# eco, the Elm compiler: built from the eco commit versions.mk pins, with tools/eco-patched/*.patch
# applied, by tools/build-patched-eco.sh into ECO_DIR (on the first `make`, or after versions.mk's
# eco lines or the patches change). It builds eco's own static musl release bundle in Docker,
# against the prebuilt LLVM/MLIR image eco pins, so it needs Docker and about 20 minutes the first
# time. Where /mnt/project-files exists (Claude's cloud threads) a finished build is shared through
# /mnt/project-files/eco-cache, so only the first checkout of a given set of patches builds it
# (ECO_PATCHED_CACHE, see that script). Your own eco, if you have one, isn't replaced or used:
# other projects may need another version. Every rule here runs this copy, and it goes first on
# PATH for the tools they start (elm-test-rs). `make ECO=/path/to/eco` uses another eco
# instead and builds nothing; `make ECO_PATCHED=0` builds and uses that eco commit unpatched.
ECO_PATCHED ?= 1
ECO_DIR    ?= $(or $(XDG_CACHE_HOME),$(HOME)/.cache)/elm-os/eco-$(ECO_VER)$(if $(filter 1,$(ECO_PATCHED)),-patched)
ifeq ($(origin ECO),undefined)
# eco splits an object into this many pieces and compiles them in parallel, one per core at a
# time (ECO_SPLIT_MAX_WORKERS). Its default count is four per core, but the bytes depend on the
# count, so it's fixed: builds on computers with other numbers of cores stay the same (the number
# of pieces at a time doesn't change them). Sixteen small pieces took 4.6 GiB at the peak and four
# big ones 8.3 GiB, in the same time (Elm OS on 4 cores, eco f6efcbb, 2026-12-11).
# host/init/src/build.rs uses the same number.
export ECO_SPLIT_CODEGEN := 16
# How many of them at a time: Elm OS takes about 12 GB in this half of the build plus 1 to 2 for
# each, so one with 16 GB of memory and ten with 32 (2026-12-28).
export ECO_SPLIT_MAX_WORKERS := $(or $(ECO_SPLIT_MAX_WORKERS),$(shell awk '/^MemTotal/ { n = int(($$2 / 1048576 - 12) / 2); print (n < 1 ? 1 : n) }' /proc/meminfo))
# eco's "dev" optimization tier with each piece optimized at O1: a
# one-line rebuild took 145 s instead of 172 s at the default (cgu tier, O2), on 4 cores, and
# `make bench` ran as fast (2026-11-28). host/init/src/build.rs uses the same.
export ECO_PARALLEL_OPT := dev
export ECO_OPT_LEVEL := 1
# elmos-bin/eco runs bin/eco with a package cache of its own (ECO_DIR/home/.eco), not
# ~/.eco, which every other eco of the same version shares and fills with files this one can't read.
ECO        := $(ECO_DIR)/elmos-bin/eco
export PATH := $(ECO_DIR)/elmos-bin:$(PATH)
# Not for the goals that don't need eco (usb-write does: it builds the image first).
ifneq ($(filter-out clean refresh check-fresh check-run-deps docker,$(or $(MAKECMDGOALS),all)),)
# Docker problems are explained up front, before the 20 minute build (tools/check-docker.sh).
ifeq ($(wildcard $(ECO_DIR)/elmos-bin/eco),)
$(shell tools/check-docker.sh)
ifneq ($(.SHELLSTATUS),0)
$(error Can't build eco without a working Docker; see above)
endif
endif
$(shell tools/build-patched-eco.sh $(ECO_DIR) $(if $(filter 1,$(ECO_PATCHED)),,--unpatched))
ifneq ($(.SHELLSTATUS),0)
$(error Couldn't build eco into $(ECO_DIR); see above)
endif
# eco/kernel (Eco.GC, in Persist.elm) where elm-test-rs looks for packages.
# Nothing else needs it there, so a failure (a package download, say) doesn't stop the build.
$(shell tools/elm-home-eco-kernel.sh $(ECO_DIR))
ifneq ($(.SHELLSTATUS),0)
$(warning Couldn't put eco/kernel into Elm's package cache; see above. Only the Elm tests need it, and the next make tries again)
endif
endif
endif
# Find eco's runtime the same way eco does: $ECO_RUNTIME_DIR if set, otherwise
# lib/eco-runtime next to the real eco binary (following symlinks). If this picks a
# different bundle from the one that compiled elm.o, the link fails with undefined eco_* symbols.
ECO_BIN    := $(realpath $(shell command -v $(ECO)))
# Runs the Elm tests in the folder it is started in, with elm-test-rs. One worker: its workers are
# threads of one process, and eco's LargeData names the temporary file it writes a value to by the
# process, so two workers storing the same value at once failed now and then (ENOENT, rename).
ELM_TEST   := $(abspath tools/elm-test.sh) $(ECO_BIN) --workers 1
RT         ?= $(or $(ECO_RUNTIME_DIR),$(abspath $(dir $(ECO_BIN))/../lib/eco-runtime))
KERNEL_SRC ?= linux
# Linux's stable releases (6.12.1 onwards) are only in the stable tree, not Linus's.
KERNEL_GIT ?= https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git
# (`:=`, not `?=`, for the $(shell)s that would otherwise run with recipes' shell:
# see "Quiet output" at the end.)
ifeq ($(origin JOBS),undefined)
JOBS       := $(shell nproc)
endif
# Build in parallel unless told otherwise (make -j1), so the Rust and the Elm compile at
# the same time. The kernel's make and wpa_supplicant's share these jobs.
ifeq ($(filter -j%,$(MAKEFLAGS)),)
MAKEFLAGS  += -j$(JOBS)
endif
BUILD      ?= build
GPU        ?= 1
ALPINE     := $(BUILD)/alpine
# Reproducible builds: every timestamp that ends up in the output is the last commit's
# time, so two builds of the same commit give the same bytes (see docs/builds.md).
ifeq ($(origin SOURCE_DATE_EPOCH),undefined)
SOURCE_DATE_EPOCH := $(shell git log -1 --format=%ct 2>/dev/null || echo 0)
endif
export SOURCE_DATE_EPOCH


# eco's own link line for a static musl executable (captured from
# `eco make --output=<exe>`), with the Elm program's link to the host (libelmos_link.a) added.
PROJECT_LIBS_FIRST := EcoEntryStatic EcoRuntimeStatic ElmKernel_Basics ElmKernel_Bitwise \
                      ElmKernel_Char ElmKernel_String ElmKernel_List
PROJECT_LIBS_REST  := $(filter-out $(patsubst %,$(RT)/project/lib%.a,$(PROJECT_LIBS_FIRST) ElmKernel_Utils EcoNativeDriverStatic), \
                        $(wildcard $(RT)/project/*.a))

.PHONY: rules rules-fix bench-audio bench-echo new-app test-new-app format format-check test-format package-interfaces test-typecheck FORCE eco atlas migration check-migration elm-tests test-wire same-messages test-tla test-largedata protocol-tests host-tests check all run run-cpu paste test test-gpu test-displays clean kernel-src check-deps check-run-deps \
        usb usb-write run-usb test-usb check-usb-deps refresh check-fresh docker test-persist test-switch test-migration test-build test-errors test-update test-install run-install release measure-frames \
        dev dev-native dev-jvm dev-check bench

all: $(BUILD)/bzImage $(BUILD)/initramfs.cpio $(BUILD)/initramfs-qemu.cpio | check-fresh
	@echo "Built $(BUILD)/bzImage and $(BUILD)/initramfs.cpio" $(SAY)

# Moves the kernel, wpa_supplicant, Alpine packages and Rust crates to their newest
# releases (see the script). The build warns when that was over 30 days ago.
refresh:
	tools/refresh.sh $(BUILD) $(KERNEL_GIT)

check-fresh:
	@tools/check-fresh.sh $(REFRESHED) 30 $(SAY) 2>&1

# Reproducible builds: any build of a commit is the same bytes on one machine (fixed
# timestamps and IDs, pinned downloads). Across machines the compilers must match too,
# so this builds inside tools/build-env/Dockerfile, with the checkout at /elmos and
# the output in build-docker/. Pass extra `docker build` flags in DOCKER_BUILD_FLAGS.
# eco is built first, out here (its build runs Docker itself), into the eco cache the
# container's make finds (its HOME is build-docker/home); it's a static program.
DOCKER ?= docker
TARGET ?= usb
docker:
	$(DOCKER) build $(DOCKER_BUILD_FLAGS) -t elmos-build tools/build-env
	mkdir -p build-docker/home
	DOCKER=$(DOCKER) tools/build-patched-eco.sh $(CURDIR)/build-docker/home/.cache/elm-os/$(notdir $(ECO_DIR)) \
	  $(if $(filter 1,$(ECO_PATCHED)),,--unpatched)
	$(DOCKER) run --rm --network host --user $$(id -u):$$(id -g) \
	  -e HTTPS_PROXY -e HTTP_PROXY -e https_proxy -e http_proxy -e NO_PROXY -e GUIDA_REGISTRY \
	  -e HOME=/elmos/build-docker/home -e CARGO_HOME=/elmos/build-docker/home/.cargo \
	  -v $(CURDIR):/elmos -w /elmos $(DOCKER_RUN_FLAGS) elmos-build \
	  make BUILD=build-docker $(TARGET)
	@[ ! -f build-docker/elmos-usb.img ] || { sha256sum build-docker/elmos-usb.img; \
	  echo "$$(cat build-docker/elmos-usb.img.sha256)  up to the data partition (the System info app's hash)"; }

# Builds the pinned eco (done above, as make starts) and prints its bin directory.
eco:
	@echo $(dir $(ECO_BIN))

# Fail early, with install hints, if a tool is missing. These are order-only
# prerequisites below, so they run first but never force a rebuild.
check-deps:
	@ECO=$(ECO) ECO_RUNTIME=$(RT) scripts/check-deps.sh build

check-run-deps:
	@scripts/check-deps.sh run

# ---- kernel
#
# Two kernels, built out of tree from the same Linux source and config:
#   build/kernel      for QEMU, which loads the initramfs separately (-initrd)
#   build/kernel-usb  for the USB stick: the initramfs and the command line are built
#                     into the kernel, because a PC's firmware starts BOOTX64.EFI with
#                     no arguments and no bootloader to hand it an initrd.

KOUT     := $(BUILD)/kernel
KOUT_USB := $(BUILD)/kernel-usb
# The kernel otherwise stamps in the build's time, user, host and a build counter.
# Its time is when `make refresh` last ran (REFRESHED in versions.mk), not the commit's:
# a new timestamp recompiles a good part of the kernel (about 30 s), and every commit
# would otherwise bring one. It is still the same for every build of a commit.
KERNEL_EPOCH := $(REFRESHED)
# Lines that run $(KMAKE) start with +, so the kernel's make shares this make's jobs:
# make only sees that a line runs make when $(MAKE) itself is in it.
KERNEL_TIMESTAMP := $(shell date -u -d @$(KERNEL_EPOCH) '+%a %b %e %H:%M:%S UTC %Y')
KMAKE     = SOURCE_DATE_EPOCH=$(KERNEL_EPOCH) $(MAKE) -C $(KERNEL_SRC) KBUILD_BUILD_USER=elmos KBUILD_BUILD_HOST=elmos \
            KBUILD_BUILD_VERSION=1 KBUILD_BUILD_TIMESTAMP='$(KERNEL_TIMESTAMP)'
# The kernel command line on the USB stick: messages on the screen (the last console=),
# quiet unless something is wrong. ttyS0 is for QEMU (make test-usb); a laptop has none.
# mac80211_hwsim.radios=0: no simulated wifi radios on real hardware (they are for QEMU).
# ELMOS_UPDATES=1: follow the deployed branch (host/init/src/update.rs); QEMU runs don't.
# panic=10: if /init dies anyway (its panic hook, host/init/src/error_screen.rs, normally
# shows the message or restarts), the kernel restarts the computer after 10 s rather
# than freezing.
# The older sound driver may take every sound chip, so that sound works whatever becomes of
# the newer one (host/init/src/sound_driver.rs). It can't be set later.
SOUND_CMDLINE := snd_hda_intel.dmic_detect=0
USB_CMDLINE ?= console=ttyS0 console=tty0 loglevel=4 panic=10 mac80211_hwsim.radios=0 ELMOS_UPDATES=1

kernel-src: $(KERNEL_SRC)/Makefile

# Shallow clone of Linux the first time you build. Set KERNEL_SRC to use a tree you already have.
$(KERNEL_SRC)/Makefile: | check-deps
	test -f $@ || git clone --depth 1 --branch $(KERNEL_VER) $(KERNEL_GIT) $(KERNEL_SRC)

# When KERNEL_VER changes (make refresh, or a pull), move ./linux to it, which rebuilds
# the kernels. A tree you set with KERNEL_SRC is yours: it is only checked, never changed.
$(BUILD)/kernel-version: versions.mk | $(KERNEL_SRC)/Makefile
	@mkdir -p $(BUILD)
	@have=$$(git -C $(KERNEL_SRC) describe --tags --exact-match 2>/dev/null || echo unknown); \
	if [ "$$have" != "$(KERNEL_VER)" ]; then \
	  if [ "$(origin KERNEL_SRC)" = file ]; then \
	    echo "Moving $(KERNEL_SRC) from $$have to $(KERNEL_VER)" $(SAY); \
	    git -C $(KERNEL_SRC) fetch --depth 1 $(KERNEL_GIT) tag $(KERNEL_VER) && \
	    git -C $(KERNEL_SRC) -c advice.detachedHead=false checkout -q $(KERNEL_VER) || exit 1; \
	  else \
	    echo "warning: $(KERNEL_SRC) is $$have, but this build expects $(KERNEL_VER)" $(SAY); \
	  fi; \
	fi
	@echo $(KERNEL_VER) | cmp -s - $@ || echo $(KERNEL_VER) > $@

# Out-of-tree builds need a clean source tree. Older versions of this Makefile built
# inside it, so clean that up once (it only removes build output).
$(KERNEL_SRC)/.elmos-clean: | $(KERNEL_SRC)/Makefile
	if [ -e $(KERNEL_SRC)/.config ] || [ -d $(KERNEL_SRC)/include/config ]; then \
	  echo "Cleaning the old in-tree kernel build in $(KERNEL_SRC) (make mrproper)" $(SAY); \
	  $(MAKE) -C $(KERNEL_SRC) mrproper; fi
	touch $@

$(KOUT)/.config: kernel/elmos.config $(BUILD)/kernel-version | $(KERNEL_SRC)/.elmos-clean check-deps
	@mkdir -p $(KOUT)
	+$(KMAKE) O=$(abspath $(KOUT)) tinyconfig
	cd $(KOUT) && $(abspath $(KERNEL_SRC))/scripts/kconfig/merge_config.sh -m -O . .config $(abspath kernel/elmos.config)
	+$(KMAKE) O=$(abspath $(KOUT)) olddefconfig
	tools/check-kernel-config.sh $@ kernel/elmos.config || { mv $@ $@.rejected; exit 1; }

$(BUILD)/bzImage: $(KOUT)/.config $(BUILD)/kernel-date
	+$(KMAKE) O=$(abspath $(KOUT)) bzImage
	cp $(KOUT)/arch/x86/boot/bzImage $@

# After bzImage, not beside it: two makes at once in one kernel output directory collide.
$(BUILD)/kheaders/include/linux/input.h: $(KOUT)/.config | $(BUILD)/bzImage
	+$(KMAKE) O=$(abspath $(KOUT)) headers_install INSTALL_HDR_PATH=$(abspath $(BUILD)/kheaders)

# The USB kernel: the same config plus the built-in initramfs and command line.
# Rewritten only when it changes (like gpu-setting), so the USB kernel isn't reconfigured for nothing.
$(BUILD)/usb.config: FORCE
	@mkdir -p $(BUILD)
	@{ echo 'CONFIG_INITRAMFS_SOURCE="$(abspath $(BUILD)/initramfs-usb.cpio.zst)"'; \
	  echo 'CONFIG_INITRAMFS_COMPRESSION_NONE=y'; \
	  echo 'CONFIG_CMDLINE_BOOL=y'; \
	  echo 'CONFIG_CMDLINE="$(SOUND_CMDLINE) $(USB_CMDLINE)"'; \
	  echo 'CONFIG_CMDLINE_OVERRIDE=y'; } > $@.new
	@cmp -s $@.new $@ && rm $@.new || mv $@.new $@

$(KOUT_USB)/.config: kernel/elmos.config $(BUILD)/usb.config $(BUILD)/kernel-version | $(KERNEL_SRC)/.elmos-clean check-deps
	@mkdir -p $(KOUT_USB)
	+$(KMAKE) O=$(abspath $(KOUT_USB)) tinyconfig
	cd $(KOUT_USB) && $(abspath $(KERNEL_SRC))/scripts/kconfig/merge_config.sh -m -O . .config \
	  $(abspath kernel/elmos.config) $(abspath $(BUILD)/usb.config)
	+$(KMAKE) O=$(abspath $(KOUT_USB)) olddefconfig
	tools/check-kernel-config.sh $@ kernel/elmos.config $(BUILD)/usb.config || { mv $@ $@.rejected; exit 1; }

$(BUILD)/BOOTX64.EFI: $(KOUT_USB)/.config $(BUILD)/initramfs-usb.cpio.zst $(BUILD)/kernel-date
	+$(KMAKE) O=$(abspath $(KOUT_USB)) bzImage
	cp $(KOUT_USB)/arch/x86/boot/bzImage $@

# ---- the /init binary: the host (Rust, host/init) + Elm program, one static executable

# The Elm program is compiled from build/wire, a copy of elm/ with encoders and
# decoders for the Model added by tools/wire (for Persist.elm), and the
# program's entry module, ElmOs.elm. Errors still name src/<Module>.elm and the
# original line numbers.
$(BUILD)/elm.o: $(BUILD)/wire/.done $(BUILD)/checked/.done tools/rules/ship.js $(BUILD)/eco-setting $(BUILD)/eco-backend | check-deps
	$(SHIP_CHECKED_CODE)
	$(call CHECK_TYPES)
	cd $(BUILD)/wire && $(ECO) make src/ElmOs.elm --output=$(abspath $@)

# eco lets garbage grow to three times what is in use before it collects it, which takes gigabytes
# here. host/init/src/build.rs has the same settings (ECO_HEAP). Only for these, as programs that eco
# compiled read the variable too.
$(BUILD)/elm.o $(BUILD)/elm.jar: export ECO_HEAP_CONFIG := $(abspath tools/eco-heap.json)

# Has eco check most of the program first, in processes of their own: it keeps what it finds on disk, and
# in memory until it exits. Checking everything in the process that compiles it took 14.6 GB, and this 9.2.
# (Doom imports most of the apps' modules, Main nearly everything.) Neither module has a `main`, so eco
# checks it and then says it can't build it. A mistake in the code comes up again in the compile, which shows it.
CHECK_TYPES = @for module in Doom Main; do (cd $(BUILD)/wire && \
  $(ECO) make src/$$module.elm $(1) --output=$(abspath $(BUILD)/check-types.mlir) > /dev/null 2>&1) || true; done

# What the type check and the code rules found in every module (`make rules`), and putting it in
# the program: one that isn't of quite the same code is fine, as the Code app checks the modules
# that differ. So `make dev` takes the last one there is.
CHECKED_CODE := $(BUILD)/checked/code
SHIP_CHECKED_CODE = node tools/rules/ship.js $(CHECKED_CODE) elm/src/CheckedCode.elm $(BUILD)/wire/src $(BUILD)/assets/assets

WIRE_FLAGS := --runtime elm/src/Wire.elm --entry ElmOs \
              --config Main.persistConfig --model Main.Model --msg Main.Msg

# .done gets the time wire started, not finished, so a file saved while wire runs (say an
# editor's elm-format pass, a moment after the save that started `make dev`'s rebuild) is
# still newer and is copied by the next build, rather than left stale in build/wire. The
# directories are here too, so a file deleted, or renamed or moved in (which keeps its
# time), also counts as a change.
#
# Assets: every file under elm/assets is Assets.<Folder>.<file_name> : LargeData Bytes.
# tools/assets/gen.js writes those modules into elm/src (checked in, like ModelTree.elm, with
# .started's time so they don't count as a change to elm/src) and the files, named by their
# SHA-256, into $(BUILD)/assets/assets, which the program reads them from.
$(BUILD)/wire/.done: $(BUILD)/wire-tool elm/elm.json $(shell find elm/src -name "*.elm" -o -type d) \
                     $(shell find elm/assets 2>/dev/null) $(BUILD)/BuildInfo.elm $(wildcard tools/assets/*.js)
	@mkdir -p $(BUILD)/wire
	@touch $@.started
	node tools/assets/gen.js elm/assets elm/src $(BUILD)/assets/assets
	find elm/src/Assets -newer $@.started -exec touch -r $@.started {} +
	cmp -s elm/elm.json $(BUILD)/wire/elm.json || cp elm/elm.json $(BUILD)/wire/elm.json
	$(call WIRE,$(BUILD)/wire,--src elm/src --out $(BUILD)/wire/src $(WIRE_FLAGS) --draft yes --cache $(BUILD)/wire-cache)
	@# The Model viewer's tree (elm/src/Generated/ModelTree.elm) is checked in, so the code
	@# rules see what it uses: copied back when the Model's types change it, with .started's time
	@# so it doesn't count as a change to elm/src.
	cmp -s $(BUILD)/wire/src/Generated/ModelTree.elm elm/src/Generated/ModelTree.elm || \
	  (cp $(BUILD)/wire/src/Generated/ModelTree.elm elm/src/Generated/ModelTree.elm && \
	   touch -r $@.started elm/src/Generated/ModelTree.elm)
	cmp -s $(BUILD)/BuildInfo.elm $(BUILD)/wire/src/BuildInfo.elm || cp $(BUILD)/BuildInfo.elm $(BUILD)/wire/src/BuildInfo.elm
	mv $@.started $@

# The commit and branch elm/src came from, for the Code app's commits (elm/src/BuildInfo.elm
# is its stub). Rewritten only when they change.
$(BUILD)/BuildInfo.elm: FORCE
	@mkdir -p $(BUILD); tools/build-info.sh > $@.new; cmp -s $@.new $@ && rm $@.new || mv $@.new $@

# Runs tools/wire with the flags $(2), writing into the directory $(1). When it fails,
# it still writes the program with placeholder codecs, so this compiles that: often
# what wire couldn't make sense of is a mistake the compiler explains far better (with
# the file and line), so its errors come first, then wire's.
define WIRE
	@echo "$(BUILD)/wire-tool $(2)"
	@if $(BUILD)/wire-tool $(2) 2> $(1)/wire-errors; then cat $(1)/wire-errors $(SAY); else \
	  echo "wire failed: compiling with placeholder codecs to see what eco says" >&2; \
	  if (cd $(1) && $(ECO) make src/ElmOs.elm --output=/dev/null > eco-output 2>&1); then \
	    echo "eco is happy with the code, so it's something only tools/wire can't handle:" >&2; \
	  else \
	    cat $(1)/eco-output >&2; \
	    echo "" >&2; echo "Fix eco's errors above first; they probably cause wire's:" >&2; \
	  fi; \
	  cat $(1)/wire-errors >&2; exit 1; \
	fi
endef

# Every commit that changes the types the Model is made of adds a version of them:
# a frozen copy of the program in elm/src/Evergreen/V<n>, and the migration from version
# n - 1 in elm/src/Evergreen/Migrate/V<n>.elm, so a Model saved by an older build is
# migrated rather than lost. The build stops when the types changed with no new version.
#
# `make migration` copies the program (as Evergreen.V<n>.<Module>, see
# elm/src/WireGen/Freeze.elm) and writes the migration, saying `Unimplemented` wherever
# it needs someone to fill it in, or to check the guess that comes after it. The migration can call any of the copied code, such as
# Evergreen.V<n>.HackerNews.init, and goes on compiling whatever happens to the code later.
# Only what's needed is copied: the Model's types and what the migration uses, and, while
# the migration still says `Unimplemented` anywhere or gives a field of the Model no value,
# the starting values of the types that
# changed or are new (an app's `init : Model`), ready for it to use. So run
# `make migration` again after writing the migration: while the newest version isn't
# committed, it's copied again from the code as it is now, with what the migration uses
# now, and the migration is left as it is (but for the names of shared modules, below).
#
# Only what changed is copied: a module whose copy would be the same as an earlier
# version's is shared, so V<n> imports Evergreen.V<j>.Ui, and the migration passes its
# types on as they are. A migration that names a shared module as Evergreen.V<n>.Ui is
# changed to name Evergreen.V<j>.Ui; a function the earlier copy doesn't have goes into a
# copy of the module with only that function (a supplement). So an old version can't be
# deleted on its own while a newer one may import it. Versions are never deleted: devices'
# data must always carry over (there was a `make migration-reset`, removed 2026-12-12), and
# LargeData files of an old version are read through that version's codecs and migrations.
#
# `make migration Ui.ElementState` adds the function for one type (and for the types in it) to
# the migration being written, if that hasn't got it: what holds the type changed into something
# else, say, so nothing in the migration as first written used it. For a type that was renamed
# or moved, give both names, the old one first: `make migration History.Types.UiId Git.Types.UiId`.
# With only one, it finds the other itself: the type in the same place in the Model, or the only one
# of the same name (marked with `Unimplemented` if they aren't the same). Otherwise it lists the
# types it could have been.
MIGRATION_TYPES := $(if $(filter migration,$(firstword $(MAKECMDGOALS))),$(wordlist 2,99,$(MAKECMDGOALS)))
ifneq ($(MIGRATION_TYPES),)
.PHONY: $(MIGRATION_TYPES)
$(MIGRATION_TYPES): migration ; @:
endif
migration: $(BUILD)/wire-tool $(BUILD)/format.js
ifneq ($(MIGRATION_TYPES),)
	@latest=$$(tools/latest-version.sh); \
	if [ -z "$$latest" ] || [ -z "$$(git status --porcelain -- elm/src/Evergreen/V$$latest)" ]; then \
	  echo "There's no migration being written (version $$latest is committed): run make migration first."; exit 1; \
	fi; \
	$(BUILD)/wire-tool --src elm/src --out $(BUILD)/wire/src $(WIRE_FLAGS) --version "$$latest" --migration-of "$(MIGRATION_TYPES)" && \
	$(FORMAT) --yes "elm/src/Evergreen/Migrate/V$$latest.elm"
else
	@latest=$$(tools/latest-version.sh); \
	if [ -n "$$latest" ] && [ -n "$$(git status --porcelain -- elm/src/Evergreen/V$$latest)" ]; then \
	  echo "Version $$latest isn't committed: copying it again from the code as it is now (Migrate/V$$latest.elm stays as it is)."; \
	  rm -r "elm/src/Evergreen/V$$latest"; \
	  $(BUILD)/wire-tool --src elm/src --out $(BUILD)/wire/src $(WIRE_FLAGS) --freeze yes --version "$$latest"; \
	else \
	  $(BUILD)/wire-tool --src elm/src --out $(BUILD)/wire/src $(WIRE_FLAGS) --freeze yes; \
	fi
	$(FORMAT) --yes elm/src/Evergreen
endif

# Until then, `make` (and so `make run` and `make test`) still builds, with a warning: a
# draft build, whose Model is called version n + 1 and is read from version n's as it
# is (starting afresh if that fails). `make run` boots it on a copy of the data disk,
# build/data-draft.img, so build/data-qemu.img never holds a Model of types no commit
# has. What's committed, released or put on a USB stick must have its migration:
# `make check` (so CI), `make release` and `make usb` run this, which fails without one.
# What isn't for `make run` can't use Debug either (`make release`, `make usb`, `make check`).
check-migration: $(BUILD)/wire-tool $(BUILD)/format.js
	$(BUILD)/wire-tool --src elm/src --out $(BUILD)/wire-check/src $(WIRE_FLAGS) --debug $(or $(DEBUG_OK),no)

# That the messages Elm OS sends at-chat and ascii-collab, and reads from them, are made of the
# types their servers have: Lamdera's bytes don't say what they are, so another type would be
# misread without an error. tools/message-types/update.sh saves the servers'.
same-messages: $(BUILD)/wire-tool
	$(call same_messages,at-chat,AtChat.elm,AtChat.Protocol)
	$(call same_messages,ascii-collab,AsciiCollab.elm,AsciiCollab.Types)
	@echo "passed: same-messages" $(SAY)

# (1) the app, (2) the module with its appVersion, (3) the module with its messages
define same_messages
	@grep -A 2 '^appVersion :' elm/src/$(2) | grep -qx "    $$(sed -n '1s/^version \([0-9]*\),.*/\1/p' tools/message-types/$(1).txt)" \
	  || { echo "elm/src/$(2): appVersion isn't the version in tools/message-types/$(1).txt" >&2; exit 1; }
	$(BUILD)/wire-tool same-messages elm/src tools/message-types/$(1).txt $(3).ToBackend $(3).ToFrontend
endef

# tools/wire is an Elm program too: its command line (tools/wire/cli, eco/system) around
# the code generators in elm/src/WireGen, which read modules with eco's parser in
# elm/src/Compiler (the Code app's Build and run runs it on the device too). Only the
# modules those import are dependencies, so editing an app doesn't rebuild it. eco 0.2
# crashes linking it (`eco make --output=<exe>`), so it's compiled to an object and
# linked here, the way /init is, plus the TLS libraries eco/system needs.
WIRE_SRC := tools/wire/elm.json $(shell find tools/wire/cli elm/src/WireGen elm/src/Compiler elm/src/Data elm/src/Extra -name "*.elm")
$(BUILD)/wire-tool.o: $(WIRE_SRC) $(BUILD)/eco-setting | check-deps
	@mkdir -p $(BUILD)
	@# Not at ECO_OPT_LEVEL=1: eco takes about 8 minutes over this program with it, and half a
	@# minute without (eco 8a6c82a, 2026-12-22).
	cd tools/wire && env -u ECO_OPT_LEVEL $(ECO) make cli/WireCli.elm --output=$(abspath $@)

WIRE_FREEZE_TEST = $(BUILD)/wire-tool --src $(BUILD)/wire-freeze-test/src --out $(BUILD)/wire-freeze-test/out \
  --runtime elm/src/Wire.elm --entry ElmOs --config Nest.config --model Nest.Model --msg Nest.Msg --freeze yes

# The TLA+ models in tools/tla (the LargeData files' life across power cuts), checked with
# TLC: each must pass, and each of its mutants must fail. Needs java.
test-tla:
	tools/tla/check.sh
	@echo "passed: test-tla" $(SAY)

# eco/system's LargeData kernel (tools/eco-patched/0001-large-data.patch), natively (with
# room for one value in memory, so values are evicted and read back) and in JS: every check
# of tools/largedata-test must say ok, and `get` of a migrated value must stop the program.
# Then assets, the same way.
LDT = $(BUILD)/largedata-test
LDT_ASSET = 7c1f8a18a1a018b79fa4b9b20f834d836cea7189ba10ecad04de40b077bdcadc
test-largedata: eco
	rm -rf $(LDT) && mkdir -p $(LDT)/large-native $(LDT)/large-js $(LDT)/large-abort
	cp -r tools/largedata-test/elm.json tools/largedata-test/src $(LDT)/
	cd $(LDT) && $(ECO) make src/LargeDataTest.elm --output=test.o && $(ECO) make src/LargeDataTest.elm --output=test.js
	cd $(LDT) && $(ECO) make src/LargeDataMigratedGet.elm --output=abort.o
	$(call LINK_ECO_EXE,$(LDT)/test,$(LDT)/test.o)
	$(call LINK_ECO_EXE,$(LDT)/abort,$(LDT)/abort.o)
	ECO_LARGE_DATA_DIR=$(abspath $(LDT)/large-native) ECO_LARGE_DATA_RAM=1 $(LDT)/test > $(LDT)/native.txt 2>&1
	ECO_LARGE_DATA_DIR=$(abspath $(LDT)/large-js) node tools/largedata-test/run-js.js $(LDT)/test.js LargeDataTest > $(LDT)/js.txt 2>&1
	if ECO_LARGE_DATA_DIR=$(abspath $(LDT)/large-abort) $(LDT)/abort > $(LDT)/abort.txt 2>&1; then \
	  echo "test-largedata: get of a migrated value didn't stop the program"; cat $(LDT)/abort.txt; exit 1; fi
	grep -q "passed on by .migrate." $(LDT)/abort.txt || { cat $(LDT)/abort.txt; exit 1; }
	for f in native js; do \
	  if grep -q FAIL $(LDT)/$$f.txt || [ "$$(grep -c '^ok ' $(LDT)/$$f.txt)" != 22 ]; then \
	    echo "test-largedata ($$f):"; cat $(LDT)/$$f.txt; exit 1; fi; done
	# Assets (tools/largedata-test/src/LargeDataAsset.elm): read from the build's own files,
	# copied to the program's by a snapshot, and a missing one stops the program.
	cd $(LDT) && $(ECO) make src/LargeDataAsset.elm --output=asset.o && $(ECO) make src/LargeDataAsset.elm --output=asset.js
	$(call LINK_ECO_EXE,$(LDT)/asset,$(LDT)/asset.o)
	mkdir -p $(LDT)/assets $(LDT)/assets-none $(LDT)/asset-native $(LDT)/asset-js
	printf '\000\000\000\013hello asset' > $(LDT)/assets/$(LDT_ASSET)
	ECO_LARGE_DATA_DIR=$(abspath $(LDT)/asset-native) ECO_LARGE_DATA_ASSETS=$(abspath $(LDT)/assets) $(LDT)/asset > $(LDT)/asset-native.txt 2>&1
	ECO_LARGE_DATA_DIR=$(abspath $(LDT)/asset-js) ECO_LARGE_DATA_ASSETS=$(abspath $(LDT)/assets) \
	  node tools/largedata-test/run-js.js $(LDT)/asset.js LargeDataAsset > $(LDT)/asset-js.txt 2>&1
	for f in native js; do \
	  if grep -q FAIL $(LDT)/asset-$$f.txt || [ "$$(grep -c '^ok ' $(LDT)/asset-$$f.txt)" != 4 ] || \
	     ! cmp -s $(LDT)/assets/$(LDT_ASSET) $(LDT)/asset-$$f/$(LDT_ASSET); then \
	    echo "test-largedata (assets, $$f):"; cat $(LDT)/asset-$$f.txt; exit 1; fi; done
	if ECO_LARGE_DATA_DIR=$(abspath $(LDT)/large-abort) ECO_LARGE_DATA_ASSETS=$(abspath $(LDT)/assets-none) \
	  $(LDT)/asset > $(LDT)/asset-missing.txt 2>&1; then \
	  echo "test-largedata: a missing asset didn't stop the program"; cat $(LDT)/asset-missing.txt; exit 1; fi
	grep -q "is in neither" $(LDT)/asset-missing.txt || { cat $(LDT)/asset-missing.txt; exit 1; }
	@echo "passed: test-largedata" $(SAY)

# tools/wire's own test: a program whose Model has every kind of type it handles
# (tools/wire/test), whose generated code must compile and read back what it writes.
test-wire: $(BUILD)/wire-tool | check-deps
	rm -rf $(BUILD)/wire-test && mkdir -p $(BUILD)/wire-test/in
	cp -r elm/src/. $(BUILD)/wire-test/in/ && rm -r $(BUILD)/wire-test/in/Main.elm $(BUILD)/wire-test/in/Evergreen
	cp -r tools/wire/test/src/. $(BUILD)/wire-test/in/
	cp -r elm/elm.json tools/wire/test/tests $(BUILD)/wire-test/
	$(BUILD)/wire-tool --src $(BUILD)/wire-test/in --out $(BUILD)/wire-test/src --runtime elm/src/Wire.elm \
	  --entry ElmOs --config WireApp.config --model WireApp.Model --msg WireApp.Msg
	cd $(BUILD)/wire-test && $(ECO) make src/ElmOs.elm --output=/dev/null && \
	  ECO_LARGE_DATA_DIR=$(abspath $(BUILD)/wire-test/large) $(ELM_TEST)
	# The migration program for version 1's Model compiles, with just what it needs.
	$(BUILD)/wire-tool --src $(BUILD)/wire-test/in --out $(BUILD)/wire-test/migration/src --runtime elm/src/Wire.elm \
	  --entry ElmOs --config WireApp.config --model WireApp.Model --msg WireApp.Msg \
	  --migration-from 1 --structures $(BUILD)/wire-test/src/version-structures
	cp elm/elm.json $(BUILD)/wire-test/migration/
	cd $(BUILD)/wire-test/migration && $(ECO) make src/Migration.elm --optimize --output=migration.js
	test ! -e $(BUILD)/wire-test/migration/src/WireApp.elm
	# Freezing a parent module and its child modules (tools/wire/test/freeze) must give
	# frozen modules that import only what they use, or they can import each other.
	rm -rf $(BUILD)/wire-freeze-test && cp -r tools/wire/test/freeze $(BUILD)/wire-freeze-test
	$(WIRE_FREEZE_TEST)
	cd $(BUILD)/wire-freeze-test && $(ECO) make src/Evergreen/V1/Nest.elm --output=/dev/null
	# Version 2 copies only what changed (tools/wire/test/freeze/v2): Nest.Inner and Nest,
	# whose Model has it. Nest.Leaf is version 1's, which the migration passes on as it is.
	cp tools/wire/test/freeze/v2/Nest/Inner.elm $(BUILD)/wire-freeze-test/src/Nest/
	$(WIRE_FREEZE_TEST)
	test -e $(BUILD)/wire-freeze-test/src/Evergreen/V2/Nest/Inner.elm
	test ! -e $(BUILD)/wire-freeze-test/src/Evergreen/V2/Nest/Leaf.elm
	grep -q "leaf = old.leaf" $(BUILD)/wire-freeze-test/src/Evergreen/Migrate/V2.elm
	grep -q "Interned.intern" $(BUILD)/wire-freeze-test/src/Evergreen/Migrate/V2.elm
	# It has the starting value of the type that changed, and what that uses, but no value
	# of a type that didn't, nor one that would have it copy Nest.Leaf.
	grep -q "^start : Inner" $(BUILD)/wire-freeze-test/src/Evergreen/V2/Nest/Inner.elm
	grep -q "^one : " $(BUILD)/wire-freeze-test/src/Evergreen/V2/Nest/Inner.elm
	! grep -q "^leaf : \|^hidden : " $(BUILD)/wire-freeze-test/src/Evergreen/V2/Nest/Inner.elm
	cd $(BUILD)/wire-freeze-test && $(ECO) make src/Evergreen/Migrate/V2.elm --output=/dev/null
	# `make migration <type>`: a function taken out of the migration is written again as it
	# was, and a type that's the same in both versions needs none.
	cp $(BUILD)/wire-freeze-test/src/Evergreen/Migrate/V2.elm $(BUILD)/wire-freeze-test/migration
	sed -i '/^migrate_Nest_Inner_Inner :/,$$d' $(BUILD)/wire-freeze-test/src/Evergreen/Migrate/V2.elm
	$(WIRE_FREEZE_TEST) --version 2 --migration-of Nest.Inner.Inner
	cmp $(BUILD)/wire-freeze-test/src/Evergreen/Migrate/V2.elm $(BUILD)/wire-freeze-test/migration
	! $(WIRE_FREEZE_TEST) --version 2 --migration-of Nest.Leaf.Leaf
	mv $(BUILD)/wire-freeze-test/migration $(BUILD)/wire-freeze-test/src/Evergreen/Migrate/V2.elm
	# Freezing version 2 again keeps it while the migration has a hole to fill in.
	cp $(BUILD)/wire-freeze-test/src/Evergreen/Migrate/V2.elm $(BUILD)/wire-freeze-test/migration
	# (The formatter puts the hole's comment on a line of its own.)
	sed -i 's/leaf = old.leaf/leaf = Unimplemented\n\n    {- a hole -}/' $(BUILD)/wire-freeze-test/src/Evergreen/Migrate/V2.elm
	rm -r $(BUILD)/wire-freeze-test/src/Evergreen/V2
	$(WIRE_FREEZE_TEST) --version 2
	grep -q "^start : Inner" $(BUILD)/wire-freeze-test/src/Evergreen/V2/Nest/Inner.elm
	# And while it gives a field of the Model no value, as one added since it was written.
	sed -i '/leaf = Unimplemented/,/a hole/d' $(BUILD)/wire-freeze-test/src/Evergreen/Migrate/V2.elm
	rm -r $(BUILD)/wire-freeze-test/src/Evergreen/V2
	$(WIRE_FREEZE_TEST) --version 2
	grep -q "^start : Inner" $(BUILD)/wire-freeze-test/src/Evergreen/V2/Nest/Inner.elm
	mv $(BUILD)/wire-freeze-test/migration $(BUILD)/wire-freeze-test/src/Evergreen/Migrate/V2.elm
	# A migration that calls a function of Nest.Leaf that version 1's copy doesn't have
	# gets a supplement (version 2's Nest.Leaf, with only that function), and its names
	# for what's shared become version 1's.
	cp tools/wire/test/freeze/v2/Nest/Leaf.elm $(BUILD)/wire-freeze-test/src/Nest/
	cp tools/wire/test/freeze/v2/Evergreen/Migrate/V2.elm $(BUILD)/wire-freeze-test/src/Evergreen/Migrate/
	rm -r $(BUILD)/wire-freeze-test/src/Evergreen/V2
	$(WIRE_FREEZE_TEST) --version 2
	! grep -q "^type" $(BUILD)/wire-freeze-test/src/Evergreen/V2/Nest/Leaf.elm
	# With no holes left, version 2 has only what the migration uses.
	! grep -q "^start" $(BUILD)/wire-freeze-test/src/Evergreen/V2/Nest/Inner.elm
	grep -q "^leaf : Evergreen.V1.Nest.Leaf.Leaf" $(BUILD)/wire-freeze-test/src/Evergreen/Migrate/V2.elm
	cd $(BUILD)/wire-freeze-test && $(ECO) make src/Evergreen/Migrate/V2.elm --output=/dev/null
	# Version 3 shares Nest.Leaf with version 1 too, past version 2's supplement.
	sed -i 's/^    | Empty/    | Empty\n    | Full/' $(BUILD)/wire-freeze-test/src/Nest/Inner.elm
	$(WIRE_FREEZE_TEST)
	test -e $(BUILD)/wire-freeze-test/src/Evergreen/V3/Nest/Inner.elm
	test ! -e $(BUILD)/wire-freeze-test/src/Evergreen/V3/Nest/Leaf.elm
	cd $(BUILD)/wire-freeze-test && $(ECO) make src/Evergreen/Migrate/V3.elm --output=/dev/null
	# A reference to a type its own module doesn't define (it moved) is reported as missing,
	# with where one of that name is, not as a package type.
	rm -rf $(BUILD)/wire-stale && mkdir -p $(BUILD)/wire-stale && cp -r $(BUILD)/wire-test/in $(BUILD)/wire-stale/in
	sed -i 's/^    , opaque : Opaque/    , opaque : Things.Colour/' $(BUILD)/wire-stale/in/WireApp.elm
	! $(BUILD)/wire-tool --src $(BUILD)/wire-stale/in --out $(BUILD)/wire-stale/out --runtime elm/src/Wire.elm \
	  --entry ElmOs --config WireApp.config --model WireApp.Model --msg WireApp.Msg 2> $(BUILD)/wire-stale/err
	grep -q "Sub.Things.Colour not found.*did you mean Sub.Everything.Colour" $(BUILD)/wire-stale/err
	# A build made on the computer whose Model's types aren't the running build's
	# (host/init/src/build.rs): --freeze-local copies the running types as Evergreen.Local
	# and the new ones as Evergreen.LocalNew, sharing what didn't change, and drafts the
	# migration, whose hole (Int became Float) is filled in here. Then the program compiles,
	# and so does the migration program, from the one's types to the other's.
	rm -rf $(BUILD)/wire-local && mkdir -p $(BUILD)/wire-local
	cp -r $(BUILD)/wire-test/in $(BUILD)/wire-local/running && cp -r $(BUILD)/wire-test/in $(BUILD)/wire-local/in
	cp elm/elm.json $(BUILD)/wire-local/
	sed -i 's/^    { int : Int$$/    { int : Float/' $(BUILD)/wire-local/in/WireApp.elm
	$(BUILD)/wire-tool --src $(BUILD)/wire-local/in --out $(BUILD)/wire-local/src --runtime elm/src/Wire.elm \
	  --entry ElmOs --config WireApp.config --model WireApp.Model --msg WireApp.Msg --freeze-local $(BUILD)/wire-local/running
	test -e $(BUILD)/wire-local/in/Evergreen/Local/WireApp.elm
	test -e $(BUILD)/wire-local/in/Evergreen/LocalNew/WireApp.elm
	grep -q "^init : Model" $(BUILD)/wire-local/in/Evergreen/LocalNew/WireApp.elm
	grep -q "Unimplemented" $(BUILD)/wire-local/in/Evergreen/Migrate/Local.elm
	grep -q "int = Unimplemented {- was Int, is Float, so this is a guess: -} (toFloat old.int)" $(BUILD)/wire-local/in/Evergreen/Migrate/Local.elm
	sed -i 's/Unimplemented {-.*-} //' $(BUILD)/wire-local/in/Evergreen/Migrate/Local.elm
	$(BUILD)/wire-tool --src $(BUILD)/wire-local/in --out $(BUILD)/wire-local/src --runtime elm/src/Wire.elm \
	  --entry ElmOs --config WireApp.config --model WireApp.Model --msg WireApp.Msg
	$(BUILD)/wire-tool --src $(BUILD)/wire-local/in --out $(BUILD)/wire-local/migration/src --runtime elm/src/Wire.elm \
	  --entry ElmOs --config WireApp.config --model WireApp.Model --msg WireApp.Msg \
	  --migration-from local --structures $(BUILD)/wire-local/src/version-structures
	cp elm/elm.json $(BUILD)/wire-local/migration/
	cd $(BUILD)/wire-local/migration && $(ECO) make src/Migration.elm --optimize --output=migration.js
	test "$$(cat $(BUILD)/wire-local/src/types-changed)" = yes
	cd $(BUILD)/wire-local && $(ECO) make src/ElmOs.elm --output=/dev/null
	@echo "passed: test-wire" $(SAY)

$(BUILD)/wire-tool: $(BUILD)/wire-tool.o
	$(RT)/ld.lld --eh-frame-hdr --no-dependent-libraries -static --strip-debug -o $@ \
	  $(RT)/crt/crt1.o $(RT)/crt/crti.o $(RT)/crt/clang_rt.crtbegin-x86_64.o \
	  $(RT)/mimalloc.o $(RT)/memfuncs.o \
	  $< \
	  --start-group \
	    $(patsubst %,$(RT)/project/lib%.a,$(PROJECT_LIBS_FIRST)) \
	    --whole-archive $(RT)/project/libElmKernel_Utils.a --no-whole-archive \
	    $(PROJECT_LIBS_REST) \
	  --end-group \
	  $(RT)/libc.a $(RT)/libc++.a $(RT)/libc++abi.a $(RT)/libcurl.a $(RT)/libssl.a $(RT)/libcrypto.a \
	  $(RT)/libzip.a $(RT)/libz.a $(RT)/libclang_rt.builtins-x86_64.a $(RT)/libunwind.a \
	  $(RT)/crt/clang_rt.crtend-x86_64.o $(RT)/crt/crtn.o
	@# What it parsed before (--cache) may not be what this one would make of it.
	rm -f $(BUILD)/wire-cache

# SOURCE_DATE_EPOCH and the kernels' timestamp, so what stamps them in (the cpio
# archives, the kernels) is rebuilt when they change, not only when their other inputs
# do. Rewritten only when they change, like gpu-setting.
$(BUILD)/source-date: FORCE
	@mkdir -p $(BUILD); echo $(SOURCE_DATE_EPOCH) | cmp -s - $@ || echo $(SOURCE_DATE_EPOCH) > $@

$(BUILD)/kernel-date: FORCE
	@mkdir -p $(BUILD); echo $(KERNEL_EPOCH) | cmp -s - $@ || echo $(KERNEL_EPOCH) > $@

# The commit goes on Elm's about page, read from /etc/elmos/commit in the initramfs.

$(BUILD)/commit: FORCE
	@mkdir -p $(BUILD); c=$$(git describe --always --dirty 2>/dev/null || echo unknown); \
	  echo "$$c" | cmp -s - $@ || echo "$$c" > $@

# Which Elm program builds this host can switch to (tools/host-version.sh).
$(BUILD)/host-version: FORCE
	@mkdir -p $(BUILD); v=$$(tools/host-version.sh); echo "$$v" | cmp -s - $@ || echo "$$v" > $@

# The newest version of the Model's types (elm/src/Evergreen/V<n>), for the updater
# (host/init/src/update.rs): it never switches to a build with an older one.
$(BUILD)/model-version: FORCE
	@mkdir -p $(BUILD); v=$$(ls elm/src/Evergreen | sed -n 's/^V\([0-9][0-9]*\)$$/\1/p' | sort -n | tail -1); \
	  echo "$$v" | cmp -s - $@ || echo "$$v" > $@

# What CI publishes for each commit on main (tools/release.sh): the Elm program and
# its manifest, in build/release.
# check-migration first, alone, so that when it fails it's the one thing said.
release: check-migration
	+$(MAKE) $(BUILD)/elm $(BUILD)/host-version $(BUILD)/evergreen.gz
	tools/release.sh

# The host is Rust (host/): /init, elmos-gpu and elmos-video.
# Both build for musl and x86-64-v3 (AVX2), like eco's output. ring (rustls's
# crypto) has some C and
# assembly, which cargo compiles with musl-gcc.
CARGO       ?= cargo
RUST_TARGET := x86_64-unknown-linux-musl
HOST_SRC    := host/Cargo.toml host/Cargo.lock $(shell find host/common host/protocol host/init host/link host/gpu host/video host/rusty_h264-decoder -name '*.rs' -o -name '*.js' -o -name Cargo.toml)
# Paths to this checkout and to cargo's crate sources end up in panic messages and in
# ring's C code; map them to fixed names so the output doesn't depend on where they are.
CARGO_HOME_DIR := $(or $(CARGO_HOME),$(HOME)/.cargo)
RUST_REMAP   = "--remap-path-prefix=$(abspath .)=/elmos","--remap-path-prefix=$(CARGO_HOME_DIR)=/cargo"
CARGO_BUILD  = cd host && CC_x86_64_unknown_linux_musl=musl-gcc \
  CFLAGS_x86_64_unknown_linux_musl='-ffile-prefix-map=$(abspath .)=/elmos -ffile-prefix-map=$(CARGO_HOME_DIR)=/cargo' \
  $(CARGO) build --release --locked --target $(RUST_TARGET)

# /init, the host: a static Rust program (musl), PID 1. It runs the Elm program,
# build/elm, as a process of its own (host/init/src/elm.rs).
$(BUILD)/init: $(HOST_SRC) | check-deps
	$(CARGO_BUILD) -p elmos-host --target-dir $(abspath $(BUILD)/cargo-init) \
	  --config 'target.$(RUST_TARGET).rustflags=["-Ctarget-cpu=x86-64-v3",$(RUST_REMAP)]'
	strip -o $@ $(BUILD)/cargo-init/$(RUST_TARGET)/release/elmos-init

# Decodes videos, a process each, for /init (host/video).
$(BUILD)/elmos-video: $(HOST_SRC) | check-deps
	$(CARGO_BUILD) -p elmos-video --target-dir $(abspath $(BUILD)/cargo-video) \
	  --config 'target.$(RUST_TARGET).rustflags=["-Ctarget-cpu=x86-64-v3",$(RUST_REMAP)]'
	strip -o $@ $(BUILD)/cargo-video/$(RUST_TARGET)/release/elmos-video

$(BUILD)/libelmos_link.a: $(HOST_SRC) | check-deps
	$(CARGO_BUILD) -p elmos-link --target-dir $(abspath $(BUILD)/cargo-link) \
	  --config 'target.$(RUST_TARGET).rustflags=["-Ctarget-cpu=x86-64-v3",$(RUST_REMAP)]'
	cp $(BUILD)/cargo-link/$(RUST_TARGET)/release/libelmos_link.a $@

# The Elm program, /usr/lib/elmos/elm: eco's own link line for a static musl
# executable, with the Elm program's end of its link to the host added (host/link;
# -u keeps its constructor, which nothing else refers to). eco's runtime still refers
# to libcurl for elm/http, which we don't use: host/link/src/no_curl.rs stands in for
# it, so neither libcurl nor OpenSSL is linked. --wrap=pthread_create starts threads
# through host/link/src/threads.rs, which makes garbage collections quick.
#
# ELM_LINK_ARGS(output, elm.o, libelmos_link.a): ld.lld's arguments, which the tools
# partition carries too (link-args, for host/init/src/build.rs).
ELM_LINK_ARGS = --eh-frame-hdr --no-dependent-libraries -static --strip-debug -o $(1) \
	  -u elmos_link_init --wrap=pthread_create \
	  $(RT)/crt/crt1.o $(RT)/crt/crti.o $(RT)/crt/clang_rt.crtbegin-x86_64.o \
	  $(RT)/mimalloc.o $(RT)/memfuncs.o \
	  $(2) \
	  --start-group \
	    $(patsubst %,$(RT)/project/lib%.a,$(PROJECT_LIBS_FIRST)) \
	    --whole-archive $(RT)/project/libElmKernel_Utils.a --no-whole-archive \
	    $(PROJECT_LIBS_REST) \
	    $(3) \
	  --end-group \
	  $(RT)/libc.a $(RT)/libc++.a $(RT)/libc++abi.a $(RT)/libzip.a $(RT)/libz.a \
	  $(RT)/libclang_rt.builtins-x86_64.a $(RT)/libunwind.a \
	  $(RT)/crt/clang_rt.crtend-x86_64.o $(RT)/crt/crtn.o

$(BUILD)/elm: $(BUILD)/libelmos_link.a $(BUILD)/elm.o
	$(RT)/ld.lld $(call ELM_LINK_ARGS,$@,$(BUILD)/elm.o,$(BUILD)/libelmos_link.a)

# ---- the tools partition: eco and what else building the Elm program again on the
# computer takes (scripts/make-tools-fs.sh, host/init/src/build.rs). On the USB stick,
# and for QEMU as a disk of its own, build/tools-qemu.img.
TOOLS_ECO_ROOT := $(ECO_DIR)

$(BUILD)/link-args: $(BUILD)/eco-setting Makefile
	@mkdir -p $(BUILD)
	printf '%s\n' $(subst $(RT),/tools/eco/lib/eco-runtime,$(call ELM_LINK_ARGS,@OUT@,@ELM_O@,/tools/libelmos_link.a)) > $@

# Node.js for the tools partition (versions.mk), checked against its SHA-256 every time.
NODE_TARBALL := $(BUILD)/src/node-v$(NODE_VER)-linux-x64-musl.tar.xz
$(NODE_TARBALL): versions.mk
	@mkdir -p $(BUILD)/src
	[ -f $@ ] || { curl -fsSL -o $@.tmp https://unofficial-builds.nodejs.org/download/release/v$(NODE_VER)/$(notdir $@) && mv $@.tmp $@; }
	echo "$(NODE_SHA256)  $@" | sha256sum -c --quiet || { echo "$@ doesn't match NODE_SHA256 in versions.mk"; rm -f $@; exit 1; }
	touch $@

# The sources of the frozen versions, which the host compiles the migration of a save from
# (host/init/src/migration.rs). Only changes when they do, so that tools.fs isn't made again.
$(BUILD)/evergreen.gz: $(BUILD)/wire/.done tools/pack.py
	python3 -I tools/pack.py $@.new elm/src:Evergreen elm/src:Snapshot.elm elm/src:Wire.elm $(BUILD)/wire/src:version-structures > /dev/null
	cmp -s $@.new $@ && rm $@.new || mv $@.new $@

# After elm.o, so that every package elm.json names is downloaded and compiled, but not
# remade when only the Elm code changes: `make run` would spend 10 s on it each time.
$(BUILD)/tools.fs: $(BUILD)/wire-tool $(BUILD)/libelmos_link.a $(BUILD)/link-args elm/elm.json \
                   scripts/make-tools-fs.sh tools/copy-libs.sh $(BUILD)/source-date $(TOOLS_ECO_ROOT)/bin/eco \
                   $(NODE_TARBALL) $(ALPINE)/.done $(BUILD)/evergreen.gz | $(BUILD)/elm.o
	@echo "Making the tools partition (eco, Node and their libraries, about 750 MB)" $(SAY)
	scripts/make-tools-fs.sh $(TOOLS_ECO_ROOT) elm/elm.json $(BUILD)/wire-tool $(BUILD)/libelmos_link.a $(BUILD)/link-args \
	  $(BUILD)/evergreen.gz $(NODE_TARBALL) $(ALPINE)/root $@ > /dev/null


$(BUILD)/tools-qemu.img: $(BUILD)/tools.fs scripts/make-tools-image.sh
	scripts/make-tools-image.sh $< $@

# ---- the GPU renderer: a small dynamically linked program, because Mesa's
# drivers are shared libraries. Mesa and its libraries come from Alpine Linux
# (musl, like us); see tools/fetch-mesa.py.

$(ALPINE)/.done: tools/fetch-mesa.py
	rm -rf $(ALPINE)/root
	python3 -I tools/fetch-mesa.py $(ALPINE)/root
	touch $@

$(BUILD)/elmos-gpu: $(HOST_SRC) $(ALPINE)/.done | check-deps
	$(CARGO_BUILD) -p elmos-gpu --target-dir $(abspath $(BUILD)/cargo-gpu) \
	  --config 'env.ELMOS_MESA_LIB="$(abspath $(ALPINE)/root/usr/lib)"' \
	  --config 'target.$(RUST_TARGET).linker="musl-gcc"' \
	  --config 'target.$(RUST_TARGET).rustflags=["-Ctarget-feature=-crt-static","-Clink-self-contained=no","-Clink-arg=-Wl,--allow-shlib-undefined","-Ctarget-cpu=x86-64-v3",$(RUST_REMAP)]'
	strip -o $@ $(BUILD)/cargo-gpu/$(RUST_TARGET)/release/elmos-gpu

# Stands in for Alpine's 178 MB libLLVM, which our GPU drivers never call (see the script).
$(BUILD)/llvm-stub/.done: tools/llvm-stub.sh $(ALPINE)/.done
	rm -rf $(BUILD)/llvm-stub
	tools/llvm-stub.sh $(ALPINE)/root $(BUILD)/llvm-stub
	touch $@

# ---- wifi: wpa_supplicant joins networks; hostapd is only for the simulated network
# in QEMU. Both built from w1.fi's release tarballs (versions.mk) as static programs,
# with their own crypto instead of OpenSSL (hostap/*.config), against Alpine's libnl.

LIBNL := $(BUILD)/libnl

$(LIBNL)/.done: tools/fetch-mesa.py
	rm -rf $(LIBNL)/root
	python3 -I tools/fetch-mesa.py $(LIBNL)/root libnl3-dev libnl3-static
	touch $@

$(BUILD)/src/%-$(HOSTAP_VER).tar.gz:
	@mkdir -p $(BUILD)/src
	curl -fsSL -o $@.tmp https://w1.fi/releases/$(notdir $@)
	mv $@.tmp $@

# build/wpa_supplicant from wpa_supplicant-VER.tar.gz, build/hostapd from hostapd-VER.tar.gz.
# The tarball is checked against its SHA-256 in versions.mk every time. hostap's Makefile
# asks pkg-config for libnl: point it at Alpine's libnl, not the build machine's.
HOSTAP_SHA256_wpa_supplicant := $(WPA_SUPPLICANT_SHA256)
HOSTAP_SHA256_hostapd := $(HOSTAPD_SHA256)

$(BUILD)/wpa_supplicant $(BUILD)/hostapd: $(BUILD)/%: $(BUILD)/src/%-$(HOSTAP_VER).tar.gz hostap/%.config versions.mk \
    $(LIBNL)/.done $(BUILD)/kheaders/include/linux/input.h | check-deps
	echo "$(HOSTAP_SHA256_$*)  $<" | sha256sum -c --quiet || { echo "$< doesn't match its SHA-256 in versions.mk"; exit 1; }
	rm -rf $(BUILD)/hostap-$* && mkdir -p $(BUILD)/hostap-$*
	tar xzf $< -C $(BUILD)/hostap-$* --strip-components=1
	{ cat hostap/$*.config; \
	  echo 'CC=musl-gcc'; \
	  echo 'CFLAGS += -Os -isystem $(abspath $(BUILD)/kheaders/include) -I$(abspath $(LIBNL)/root/usr/include/libnl3)'; \
	  echo 'LDFLAGS += -static -L$(abspath $(LIBNL)/root/usr/lib)'; } > $(BUILD)/hostap-$*/$*/.config
	PKG_CONFIG_LIBDIR=$(abspath $(LIBNL)/root/usr/lib/pkgconfig) PKG_CONFIG_SYSROOT_DIR=$(abspath $(LIBNL)/root) \
	  $(MAKE) -C $(BUILD)/hostap-$*/$* $*
	strip -o $@ $(BUILD)/hostap-$*/$*/$*

INITRAMFS_DEPS := $(BUILD)/init $(BUILD)/elmos-video $(BUILD)/elm $(BUILD)/wpa_supplicant $(if $(filter 1,$(GPU)),$(BUILD)/elmos-gpu $(BUILD)/llvm-stub/.done)

# Rebuild the initramfs when GPU= changes.
$(BUILD)/gpu-setting: FORCE
	@mkdir -p $(BUILD); echo $(GPU) | cmp -s - $@ || echo $(GPU) > $@
FORCE:

# Which eco compiles the Elm, and its version. When it changes (a new ECO_VER, or ECO=...),
# the Elm is compiled again and eco's caches of the old eco's output are dropped:
# objects from one eco don't link with another eco's runtime (undefined Elm_Kernel_* symbols).
$(BUILD)/eco-setting: FORCE
	@mkdir -p $(BUILD); s="$(ECO_BIN) $$($(ECO) --version)"; \
	  echo "$$s" | cmp -s - $@ || { rm -rf $(BUILD)/wire/eco-stuff $(BUILD)/wire-test/eco-stuff tools/wire/eco-stuff elm/eco-stuff; echo "$$s" > $@; }

# eco's backend settings (above, by ECO): elm.o is made again when they change.
$(BUILD)/eco-backend: FORCE
	@mkdir -p $(BUILD); s="$(ECO_SPLIT_CODEGEN) $(ECO_PARALLEL_OPT) $(ECO_OPT_LEVEL)"; \
	  echo "$$s" | cmp -s - $@ || echo "$$s" > $@

# /usr/share/licenses/elmos: Elm OS's LICENSE, THIRD_PARTY.md, and the license texts of
# everything built into the image (licenses/, Linux's and wpa_supplicant's from their
# sources, and the Rust crates' from tools/rust-licenses.py).
$(BUILD)/licenses/.done: LICENSE THIRD_PARTY.md $(wildcard licenses/*) \
    tools/rust-licenses.py host/Cargo.lock $(BUILD)/kernel-version $(BUILD)/src/wpa_supplicant-$(HOSTAP_VER).tar.gz
	rm -rf $(BUILD)/licenses && mkdir -p $(BUILD)/licenses/elmos
	cp LICENSE THIRD_PARTY.md licenses/* $(BUILD)/licenses/elmos/
	cp $(KERNEL_SRC)/COPYING $(BUILD)/licenses/elmos/linux-COPYING
	cp $(KERNEL_SRC)/LICENSES/preferred/GPL-2.0 $(BUILD)/licenses/elmos/linux-GPL-2.0
	cp $(KERNEL_SRC)/LICENSES/exceptions/Linux-syscall-note $(BUILD)/licenses/elmos/linux-syscall-note
	tar xzf $(BUILD)/src/wpa_supplicant-$(HOSTAP_VER).tar.gz -O wpa_supplicant-$(HOSTAP_VER)/README \
	  > $(BUILD)/licenses/elmos/wpa_supplicant-README
	python3 -I tools/rust-licenses.py $(BUILD)/licenses/elmos/rust-crates.txt
	touch $@

$(BUILD)/initramfs.cpio: $(INITRAMFS_DEPS) $(BUILD)/licenses/.done tools/copy-libs.sh tools/check-no-shell.sh tools/mkcpio.sh $(BUILD)/gpu-setting $(BUILD)/source-date $(BUILD)/commit $(BUILD)/host-version $(BUILD)/model-version
	rm -rf $(BUILD)/rootfs && mkdir -p $(BUILD)/rootfs/etc/elmos $(BUILD)/rootfs/usr/share/licenses
	cp -r $(BUILD)/licenses/elmos $(BUILD)/rootfs/usr/share/licenses/
	cp $(BUILD)/init $(BUILD)/rootfs/init
	mkdir -p $(BUILD)/rootfs/usr/lib/elmos
	cp $(BUILD)/elm $(BUILD)/rootfs/usr/lib/elmos/elm
	! [ -d $(BUILD)/assets/assets ] || cp -r $(BUILD)/assets/assets $(BUILD)/rootfs/usr/lib/elmos/assets
	cp $(BUILD)/commit $(BUILD)/rootfs/etc/elmos/commit
	cp $(BUILD)/source-date $(BUILD)/rootfs/etc/elmos/build-date
	cp $(BUILD)/host-version $(BUILD)/rootfs/etc/elmos/host-version
	cp $(BUILD)/model-version $(BUILD)/rootfs/etc/elmos/model-version
	cp $(BUILD)/wire/src/model-shape $(BUILD)/rootfs/etc/elmos/model-shape
	cp $(BUILD)/wire/src/model-structure $(BUILD)/rootfs/etc/elmos/model-structure
	cp $(BUILD)/wire/src/version-structures $(BUILD)/rootfs/etc/elmos/version-structures
	mkdir -p $(BUILD)/rootfs/usr/bin
	cp $(BUILD)/elmos-video $(BUILD)/rootfs/usr/bin/
	# All of the file system that elmos-video sees (host/video/src/main.rs).
	mkdir -p $(BUILD)/rootfs/var/empty
ifeq ($(GPU),1)
	cp $(BUILD)/elmos-gpu $(BUILD)/rootfs/usr/bin/
	STUB_DIR=$(BUILD)/llvm-stub tools/copy-libs.sh $(ALPINE)/root $(BUILD)/rootfs $(BUILD)/elmos-gpu
endif
	mkdir -p $(BUILD)/rootfs/usr/sbin
	cp $(BUILD)/wpa_supplicant $(BUILD)/rootfs/usr/sbin/
	tools/check-no-shell.sh $(BUILD)/rootfs
	tools/mkcpio.sh $(BUILD)/rootfs $@

# QEMU's initramfs: the normal one plus a simulated wifi access point (hostapd and its config).
$(BUILD)/wifi-sim.cpio: $(BUILD)/hostapd scripts/wifi-sim-hostapd.conf tools/mkcpio.sh $(BUILD)/source-date
	rm -rf $(BUILD)/simfs && mkdir -p $(BUILD)/simfs/usr/sbin $(BUILD)/simfs/etc/elmos
	cp $(BUILD)/hostapd $(BUILD)/simfs/usr/sbin/
	cp scripts/wifi-sim-hostapd.conf $(BUILD)/simfs/etc/elmos/hostapd.conf
	tools/mkcpio.sh $(BUILD)/simfs $@

$(BUILD)/initramfs-qemu.cpio: $(BUILD)/initramfs.cpio $(BUILD)/wifi-sim.cpio
	cat $^ > $@

# ---- the USB stick: a disk image with one EFI system partition holding
# EFI/BOOT/BOOTX64.EFI, the path a PC's firmware boots from removable media.
# The USB initramfs is the normal one plus Intel's GPU and wifi firmware and NVIDIA's
# GPU firmware (from Alpine).

$(BUILD)/firmware/.done-i915-wifi: tools/fetch-mesa.py
	rm -rf $(BUILD)/firmware
	python3 -I tools/fetch-mesa.py $(BUILD)/firmware/root linux-firmware-i915 linux-firmware-other
	touch $@

# Only the firmware files this kernel's i915 driver asks for (their names are in the
# kernel as strings): 44 of Alpine's 128 files, 4 MB rather than 10 MB.
#
# Wifi: firmware for Intel's AX201 (the Tiger Lake laptop's card, and most Intel
# laptops from 2019 to 2022), about 0.5 MB each. Another Intel card needs its
# iwlwifi-PREFIX here (`dmesg | grep iwlwifi` on Linux names the file it loads).
WIFI_FIRMWARE ?= Qu-b0-hr-b0:77 Qu-c0-hr-b0:77 QuZ-a0-hr-b0:77 so-a0-hr-b0:89

# NVIDIA: nouveau needs NVIDIA's signed firmware to run anything on Maxwell 2 (GTX 900)
# and newer cards, such as the GTX 1080; without it the screen still works, drawn on
# the CPU. This takes every desktop card's files, about 1 MB, except the GSP firmware
# (tens of MB), which only Turing and newer cards use, and only if told to (Ampere
# and newer then show the screen but draw on the CPU).
$(BUILD)/firmware-nvidia/.done: tools/fetch-mesa.py
	rm -rf $(BUILD)/firmware-nvidia
	python3 -I tools/fetch-mesa.py $(BUILD)/firmware-nvidia/root linux-firmware-nvidia
	touch $@

# Sound: Intel's signed SOF firmware for Tiger Lake, which its built-in microphones need
# (kernel/elmos.config), and what tells it how the sound goes, by the number of
# microphones: 1.5 MB of the package's 35. The kernel wants them uncompressed or .zst.
$(BUILD)/firmware-sound/.done: tools/fetch-mesa.py
	rm -rf $(BUILD)/firmware-sound
	python3 -I tools/fetch-mesa.py $(BUILD)/firmware-sound/root sof-firmware
	touch $@

$(BUILD)/firmware.cpio: $(BUILD)/firmware/.done-i915-wifi $(BUILD)/firmware-nvidia/.done $(BUILD)/firmware-sound/.done $(BUILD)/bzImage tools/pick-wifi-firmware.sh tools/mkcpio.sh $(BUILD)/source-date
	strings $(KOUT)/vmlinux | grep -E '^i915/[A-Za-z0-9_.-]+\.bin$$' | LC_ALL=C sort -u > $(BUILD)/firmware/wanted
	test -s $(BUILD)/firmware/wanted
	tools/pick-wifi-firmware.sh $(BUILD)/firmware/root/lib/firmware $(WIFI_FIRMWARE) > $(BUILD)/firmware/wifi
	rm -rf $(BUILD)/firmware/root/lib/firmware/nvidia
	cp -a $(BUILD)/firmware-nvidia/root/lib/firmware/nvidia $(BUILD)/firmware/root/lib/firmware/
	rm -rf $(BUILD)/firmware/root/lib/firmware/intel/sof $(BUILD)/firmware/root/lib/firmware/intel/sof-tplg
	mkdir -p $(BUILD)/firmware/root/lib/firmware/intel/sof $(BUILD)/firmware/root/lib/firmware/intel/sof-tplg
	cp -L $(addprefix $(BUILD)/firmware-sound/root/lib/firmware/intel/sof/,sof-tgl.ri sof-tgl-h.ri) $(BUILD)/firmware/root/lib/firmware/intel/sof/
	cp -L $(BUILD)/firmware-sound/root/lib/firmware/intel/sof-tplg/sof-hda-generic*.tplg $(BUILD)/firmware/root/lib/firmware/intel/sof-tplg/
	cd $(BUILD)/firmware/root && { echo lib; echo lib/firmware; echo lib/firmware/i915; \
	  sed 's|^|lib/firmware/|; s|$$|.zst|' ../wanted | while read -r f; do [ ! -e "$$f" ] || echo "$$f"; done; \
	  sed 's|^|lib/firmware/|' ../wifi; \
	  echo lib/firmware/intel; find lib/firmware/intel/sof lib/firmware/intel/sof-tplg | LC_ALL=C sort; \
	  find lib/firmware/nvidia -name 'tegra*' -prune -o -name gk20a -prune -o -name gm20b -prune -o -name gp10b -prune \
	    -o -name gsp -prune -o -print | LC_ALL=C sort; } \
	  | $(abspath tools/mkcpio.sh) . $(abspath $@) -

# /dev/console, which the kernel's own default initramfs provides and a built-in one
# replaces. Without it /init has no stdout or stderr. Made with the kernel's own tool,
# because a device node in a cpio archive otherwise needs root.
$(BUILD)/console.cpio: $(BUILD)/source-date | $(KERNEL_SRC)/Makefile
	@mkdir -p $(BUILD)
	cc -O2 -o $(BUILD)/gen_init_cpio $(KERNEL_SRC)/usr/gen_init_cpio.c
	$(BUILD)/gen_init_cpio -t $(SOURCE_DATE_EPOCH) $(KERNEL_SRC)/usr/default_cpio_list > $@

# The kernel unpacks concatenated cpio archives one after the other. Compressed, since the
# kernel with everything in it has to fit in 1 GiB of addresses (KERNEL_IMAGE_SIZE), which the
# Elm program alone would fill in time; it also takes less memory while starting.
$(BUILD)/initramfs-usb.cpio.zst: $(BUILD)/console.cpio $(BUILD)/initramfs.cpio $(BUILD)/firmware.cpio | check-usb-deps
	cat $^ | zstd -q -T0 -12 -f -o $@

# check-migration first, alone, so that when it fails it stops the build at once and is
# the one thing said, rather than being lost among a kernel build's output.
usb: check-migration
	+$(MAKE) $(BUILD)/elmos-usb.img
	@echo "Built $(BUILD)/elmos-usb.img" $(SAY)

$(BUILD)/elmos-usb.img: $(BUILD)/BOOTX64.EFI $(BUILD)/tools.fs scripts/make-usb-image.sh scripts/make-data-fs.sh scripts/usb-image-map.py | check-usb-deps check-migration
	scripts/make-usb-image.sh $< $(BUILD)/tools.fs $@

check-usb-deps:
	@scripts/check-deps.sh usb

# Writes the image to a USB stick, after checking it is one and asking you.
usb-write: usb
	scripts/write-usb.sh $(BUILD)/elmos-usb.img $(DEV)

# Boots the USB image in QEMU on UEFI firmware (OVMF), with USB keyboard and mouse.
# Debug is fine in it, as in `make run`.
run-usb: export DEBUG_OK := yes
run-usb: usb | check-run-deps
	scripts/run-qemu.sh --usb

# Types the clipboard (or what's piped in: `echo hi | make paste`) into the Elm OS that
# `make run` or `make dev` started, where the keyboard focus is (scripts/paste.py).
paste:
	python3 -I scripts/paste.py $(SAY)


test-usb: usb | check-run-deps
	python3 scripts/test-qemu.py --usb

# The USB image with the test facts on (ELMOS_TEST=1) and the log on the serial port (the
# last console=), without the updater. It builds BOOTX64.EFI with this command line, so the
# next make usb builds it again with the real one.
USB_TEST_CMDLINE = $(filter-out console=% ELMOS_UPDATES=%,$(USB_CMDLINE)) console=tty0 console=ttyS0 ELMOS_TEST=1
run-install: | check-run-deps check-usb-deps
	+$(MAKE) $(BUILD)/BOOTX64.EFI $(BUILD)/tools.fs
	scripts/make-usb-image.sh $(BUILD)/BOOTX64.EFI $(BUILD)/tools.fs $(BUILD)/elmos-usb-draft.img
	STICK=$(or $(STICK),1) scripts/run-qemu.sh --install

test-install: | check-run-deps check-usb-deps
	+$(MAKE) $(BUILD)/BOOTX64.EFI $(BUILD)/tools.fs USB_CMDLINE='$(USB_TEST_CMDLINE)'
	scripts/make-usb-image.sh $(BUILD)/BOOTX64.EFI $(BUILD)/tools.fs $(BUILD)/elmos-usb-test.img
	python3 -I scripts/test-install.py $(BUILD)/elmos-usb-test.img

# ---- running

# The data disk for QEMU. Made once: it holds what Elm OS saved, so it isn't rebuilt
# when the script changes. Delete it to start afresh.
# As big as the USB stick's (make-data-image.sh's default).
$(BUILD)/data-qemu.img: | check-usb-deps
	scripts/make-data-image.sh $@

# An empty one for the tests, which copy it: room for the two builds test-update keeps, and
# smaller than the stick's, as some write the whole partition back.
$(BUILD)/data-empty.img: scripts/make-data-image.sh scripts/make-data-fs.sh | check-usb-deps
	scripts/make-data-image.sh $@ 4096

# A draft build (see check-migration) gets a fresh copy of the data disk each time.
RUN_DATA = if grep -q elmos-draft-build $(BUILD)/wire/src/ElmOs.elm; then \
             echo "Draft build (no migration yet): booting on a copy of the data disk, $(BUILD)/data-draft.img"; \
             cp --sparse=always $(BUILD)/data-qemu.img $(BUILD)/data-draft.img; \
             export QEMU_DATA=$(BUILD)/data-draft.img; fi

run: all $(BUILD)/data-qemu.img $(BUILD)/tools-qemu.img | check-run-deps check-usb-deps
	$(RUN_DATA); scripts/run-qemu.sh

run-cpu: all $(BUILD)/data-qemu.img $(BUILD)/tools-qemu.img | check-run-deps check-usb-deps
	$(RUN_DATA); QEMU_GPU=0 scripts/run-qemu.sh

test: all $(BUILD)/data-empty.img | check-run-deps
	python3 scripts/test-qemu.py

test-gpu: all $(BUILD)/data-empty.img | check-run-deps
	python3 scripts/test-qemu.py --gpu

test-displays: all $(BUILD)/data-empty.img | check-run-deps
	python3 scripts/test-displays.py $(if $(filter 1,$(TEST_DISPLAYS_GPU)),--gpu)

test-persist: all $(BUILD)/data-empty.img | check-run-deps
	python3 scripts/test-persist.py

# Switching to another build of the Elm program without restarting, and going back
# from one that fails (see the script).
test-switch: all $(BUILD)/data-empty.img | check-run-deps
	python3 scripts/test-switch.py

# Build Elm OS again on Elm OS from the Code app's edits, and switch to it (slow
# without KVM: eco runs on QEMU's emulated CPU).
test-build: all $(BUILD)/tools-qemu.img | check-run-deps check-usb-deps
	python3 scripts/test-build.py

# A save of older types on a newer build, and a migration that fails (see the script).
test-migration: all $(BUILD)/data-empty.img $(BUILD)/tools-qemu.img | check-run-deps check-usb-deps
	python3 scripts/test-migration.py

# The error screen: a crash loop, a hang, and panics in /init (see the script).
test-errors: all $(BUILD)/data-empty.img | check-run-deps
	python3 scripts/test-errors.py

# Following the deployed branch, against a stand-in for GitHub (see the script).
test-update: all $(BUILD)/data-empty.img | check-run-deps
	python3 scripts/test-update.py

# How fast Elm answers frames, on the desktop in QEMU (see the script).
measure-frames: all $(BUILD)/data-empty.img | check-run-deps
	python3 scripts/measure-frames.py

# ---- the dev runner: the Elm program in a window on this computer, without the OS
#
# host/dev (elmos-dev) stands in for /init: it starts the Elm program the way /init
# does and talks the same protocol, draws its scene with the same rasteriser and atlas,
# passes HTTP and file reads through to this computer, makes up the wifi, and keeps the
# data disk in DEV_DATA. It rebuilds the program whenever elm/src changes and switches
# to the new build with the Model carried over (as a switch on Elm OS does). See
# host/dev/src/main.rs.
#
#   make dev         eco's JavaScript build of the program, run by Node: rebuilt in a
#                    few seconds. JavaScript isn't the native build: Ints are 53-bit
#                    floats there (and `//` and Bitwise are 32-bit), and eco's native
#                    bugs and speed don't show. So check with dev-native, or `make run`.
#   make dev-native  the native build/elm that goes into Elm OS: the same bytes, but
#                    eco takes a quarter of an hour or more to compile it.
#   make dev-jvm     eco's JVM build, run by Java: exact Ints and nearly native speed, for less
#                    time and memory than dev-native (no LLVM). Its first run downloads a JDK.
#
# DEV_SIZE sets the window's size (it can be resized too); 3840x2160 gives the 2x UI. A list such as 1920x1080,1920x1080
# opens a window per display, side by side as Elm sees them. To start afresh, remove the
# DEV_DATA directory.
DEV_SIZE ?= 1920x1080
DEV_DATA ?= $(BUILD)/dev-data
DEV_SRC  := $(HOST_SRC) $(shell find host/dev -name '*.rs' -o -name '*.js' -o -name Cargo.toml)

# --optimize halves the time Elm takes a frame in JavaScript, but refuses Debug.log
# and the rest of Debug (DEBUG REMNANTS), so then it's built again without. (Not
# decided by grepping for "Debug.": comments and strings have it.)
$(BUILD)/elm.js: $(BUILD)/wire/.done tools/rules/ship.js $(BUILD)/eco-setting | check-deps
	$(SHIP_CHECKED_CODE)
	cd $(BUILD)/wire && { $(ECO) make src/ElmOs.elm --optimize --output=$(abspath $@) > $(abspath $(BUILD)/elm.js.log) 2>&1 \
	  || { grep -q 'DEBUG REMNANTS' $(abspath $(BUILD)/elm.js.log) && $(ECO) make src/ElmOs.elm --output=$(abspath $@); } \
	  || { cat $(abspath $(BUILD)/elm.js.log); exit 1; }; }

# eco's JVM build: the same front end as the native build's, then eco-jvmc (tools/eco-jvm.Dockerfile)
# in place of LLVM. host/jvm/ElmosHost.java, its link to the host, goes into the jar with eco's runtime.
JVM_PROFILE := --config=$(ECO_DIR)/jvm/eco-jvm-profile.json
JDK := $(patsubst %/,%,$(dir $(ECO_DIR)))/jdk-$(JDK_VER)
$(JDK)/bin/javac:
	@mkdir -p $(JDK)
	curl -fsSL --retry 3 -o $(JDK).tar.gz "https://github.com/adoptium/temurin$(firstword $(subst ., ,$(JDK_VER)))-binaries/releases/download/jdk-$(subst +,%2B,$(JDK_VER))/OpenJDK$(firstword $(subst ., ,$(JDK_VER)))U-jdk_x64_linux_hotspot_$(subst +,_,$(JDK_VER)).tar.gz"
	echo "$(JDK_SHA256)  $(JDK).tar.gz" | sha256sum -c --quiet
	tar -xzmf $(JDK).tar.gz -C $(JDK) --strip-components=1 && rm $(JDK).tar.gz

$(BUILD)/jvm-runtime.jar: host/jvm/ElmosHost.java $(BUILD)/eco-setting | $(JDK)/bin/javac
	@rm -rf $(BUILD)/jvm && mkdir -p $(BUILD)/jvm
	$(JDK)/bin/javac -cp $(ECO_DIR)/jvm/eco-runtime.jar -d $(BUILD)/jvm $<
	cp $(ECO_DIR)/jvm/eco-runtime.jar $@.tmp
	$(JDK)/bin/jar uf0 $@.tmp -C $(BUILD)/jvm ElmosHost.class
	mv $@.tmp $@

$(BUILD)/elm.jar: $(BUILD)/wire/.done $(BUILD)/jvm-runtime.jar tools/rules/ship.js $(BUILD)/eco-setting | check-deps
	$(SHIP_CHECKED_CODE)
	$(call CHECK_TYPES,$(JVM_PROFILE))
	cd $(BUILD)/wire && $(ECO) make src/ElmOs.elm $(JVM_PROFILE) --output=$(abspath $(BUILD)/elm-jvm.mlir)
	$(ECO_DIR)/jvm/eco-jvmc --bundle-runtime=$(BUILD)/jvm-runtime.jar $(BUILD)/elm-jvm.mlir -o $@
	rm $(BUILD)/elm-jvm.mlir

# For this computer, not Elm OS: no musl target, and the window library is dynamic.
$(BUILD)/elmos-dev: $(DEV_SRC)
	cd host && $(CARGO) build --release --locked -p elmos-dev -p elmos-video --target-dir $(abspath $(BUILD)/cargo-dev)
	cp $(BUILD)/cargo-dev/release/elmos-video $(BUILD)/elmos-video-dev
	cp $(BUILD)/cargo-dev/release/elmos-dev $@

# The program's assets (elm/assets) are where `make` made them.
DEV_RUN = ECO_LARGE_DATA_ASSETS=$(abspath $(BUILD)/assets/assets) \
          $(BUILD)/elmos-dev --size $(DEV_SIZE) --data $(DEV_DATA) --commit "$$(git describe --always --dirty 2>/dev/null)" \
            --watch elm/src --watch elm/elm.json --watch elm/assets --eco $(ECO_BIN)

dev: $(BUILD)/elm.js $(BUILD)/elmos-dev
	$(DEV_RUN) --rebuild '$(MAKE) -s --no-print-directory $(BUILD)/elm.js' $(BUILD)/elm.js

dev-native: $(BUILD)/elm $(BUILD)/elmos-dev
	$(DEV_RUN) --rebuild '$(MAKE) -s --no-print-directory $(BUILD)/elm' $(BUILD)/elm

dev-jvm: $(BUILD)/elm.jar $(BUILD)/elmos-dev
	ELMOS_JAVA=$(JDK)/bin/java $(DEV_RUN) --rebuild '$(MAKE) -s --no-print-directory $(BUILD)/elm.jar' $(BUILD)/elm.jar

# Times the Hacker News app's slow steps (parsing a big comment page, logging and
# snapshotting it, laying it out) natively on a saved page: elm/bench. BENCH_ITEM picks
# the item page (elm/bench/fixtures/hn-item-<id>.html.gz).
BENCH_ITEM ?= elm/bench/fixtures/hn-item-50467087.html.gz

# Links an eco-compiled object ($(2)) into a static executable ($(1)) with eco's runtime, the way
# eco's own `--output=<exe>` would (which fails to link with the patched eco).
LINK_ECO_EXE = $(RT)/ld.lld --eh-frame-hdr --no-dependent-libraries -static --strip-debug -o $(1) \
	  $(RT)/crt/crt1.o $(RT)/crt/crti.o $(RT)/crt/clang_rt.crtbegin-x86_64.o \
	  $(RT)/mimalloc.o $(RT)/memfuncs.o \
	  $(2) \
	  --start-group \
	    $(patsubst %,$(RT)/project/lib%.a,$(PROJECT_LIBS_FIRST)) \
	    --whole-archive $(RT)/project/libElmKernel_Utils.a --no-whole-archive \
	    $(PROJECT_LIBS_REST) \
	  --end-group \
	  $(RT)/libc.a $(RT)/libc++.a $(RT)/libc++abi.a $(RT)/libzip.a $(RT)/libz.a \
	  $(RT)/libclang_rt.builtins-x86_64.a $(RT)/libunwind.a $(RT)/libcurl.a $(RT)/libssl.a $(RT)/libcrypto.a \
	  $(RT)/crt/clang_rt.crtend-x86_64.o $(RT)/crt/crtn.o

bench: $(BUILD)/wire/.done
	@mkdir -p $(BUILD)/bench/gen
	python3 -I elm/bench/make-fixture.py $(BUILD)/bench/gen/Fixture.elm elm/bench/fixtures/hn-top.html.gz $(BENCH_ITEM)
	python3 -I -c 'import json,sys; d=json.load(open("elm/elm.json")); d["source-directories"]=[sys.argv[1],sys.argv[2],"gen"]; json.dump(d,open(sys.argv[3],"w"),indent=4)' \
	  $(abspath $(BUILD)/wire/src) $(abspath elm/bench/src) $(BUILD)/bench/elm.json
	cd $(BUILD)/bench && $(ECO) make $(abspath elm/bench/src/Bench.elm) --optimize --output=bench.o
	$(call LINK_ECO_EXE,$(BUILD)/bench/bench,$(BUILD)/bench/bench.o)
	$(BUILD)/bench/bench

# The audio process's mixing (elm/src/AudioMix.elm), natively: how long 10 ms of sound takes.
bench-audio: $(BUILD)/wire/.done
	@mkdir -p $(BUILD)/bench-audio
	python3 -I -c 'import json,sys; d=json.load(open("elm/elm.json")); d["source-directories"]=[sys.argv[1],sys.argv[2]]; json.dump(d,open(sys.argv[3],"w"),indent=4)' \
	  $(abspath $(BUILD)/wire/src) $(abspath elm/bench/src) $(BUILD)/bench-audio/elm.json
	cd $(BUILD)/bench-audio && $(ECO) make $(abspath elm/bench/src/AudioBench.elm) --optimize --output=bench.o
	$(call LINK_ECO_EXE,$(BUILD)/bench-audio/bench,$(BUILD)/bench-audio/bench.o)
	$(BUILD)/bench-audio/bench

# Taking echo out of a call (elm/src/EchoCanceller.elm), natively: how long 20 ms of sound takes.
bench-echo: $(BUILD)/wire/.done
	@mkdir -p $(BUILD)/bench-echo
	python3 -I -c 'import json,sys; d=json.load(open("elm/elm.json")); d["source-directories"]=[sys.argv[1],sys.argv[2]]; json.dump(d,open(sys.argv[3],"w"),indent=4)' \
	  $(abspath $(BUILD)/wire/src) $(abspath elm/bench/src) $(BUILD)/bench-echo/elm.json
	cd $(BUILD)/bench-echo && $(ECO) make $(abspath elm/bench/src/EchoBench.elm) --optimize --debug --output=bench.o
	$(call LINK_ECO_EXE,$(BUILD)/bench-echo/bench,$(BUILD)/bench-echo/bench.o)
	$(BUILD)/bench-echo/bench

# ---- formatting: every Elm source is formatted by tools/format, Elm OS's own Elm formatter,
# written in Elm, which the Code app uses too (it writes what elm-format 0.8.8 writes, but
# without parentheses that change nothing and with lines over 120 characters broken; see
# tools/format/README.md). `make migration` formats what it writes.

ELM_DIRS := elm/src elm/tests elm/bench tools/wire/cli tools/wire/test tools/format/cli tools/typecheck/cli tools/rules/cli tools/new-app/cli tools/atlas/src
FORMAT = node tools/format/format.js $(BUILD)/format.js

format: $(BUILD)/format.js
	$(FORMAT) --yes $(ELM_DIRS)

format-check: $(BUILD)/format.js
	$(FORMAT) --validate $(ELM_DIRS)
	@echo "passed: format-check" $(SAY)

FORMAT_SRC := tools/format/elm.json $(shell find elm/src tools/format/cli -name "*.elm")

$(BUILD)/format.js: $(FORMAT_SRC) $(BUILD)/eco-setting | check-deps
	@mkdir -p $(BUILD)
	cd tools/format && $(ECO) make cli/FormatCli.elm --output=$(abspath $@)

# Formats every Elm file in the repo and checks that the output parses, that formatting it
# again changes nothing, that no token (comments included) was lost or added, and that the
# syntax tree is unchanged apart from comments, positions and parentheses.
test-format: $(BUILD)/format.js
	$(FORMAT) --test $(ELM_DIRS)
	@echo "passed: test-format" $(SAY)

# ---- type checking: Elm OS's copy of eco's type checker (elm/src/Compiler/Checker.elm,
# see tools/typecheck/README.md), run in node. The Code app checks the module it shows with
# it, starting from the packages' interfaces in elm/src/Generated/PackageInterfaces.elm.
# `make package-interfaces` writes those again (after a package changes in elm/elm.json);
# test-typecheck checks every module in elm/src, which eco compiles, so it must find no
# problem, and that both files are up to date. PackageSources.elm, beside it, is the text of
# the package modules the Replay app's interpreter runs.

ECO_PACKAGES := $(ECO_DIR)/home/.eco/0.3.0/packages
TYPECHECK = node tools/typecheck/typecheck.js $(BUILD)/typecheck.js $(ECO_PACKAGES)
TYPECHECK_SRC := tools/typecheck/elm.json $(shell find elm/src tools/typecheck/cli -name "*.elm")

$(BUILD)/typecheck.js: $(TYPECHECK_SRC) $(BUILD)/eco-setting | check-deps
	@mkdir -p $(BUILD)
	cd tools/typecheck && $(ECO) make cli/TypeCheckCli.elm --output=$(abspath $@)

package-interfaces: $(BUILD)/typecheck.js
	$(TYPECHECK) --package-interfaces elm/src/Generated/PackageInterfaces.elm

test-typecheck: $(BUILD)/typecheck.js
	$(TYPECHECK) --check
	@echo "passed: test-typecheck" $(SAY)

# ---- code rules: Elm OS's own (elm/src/Rules, see
# tools/rules/README.md), run in node over elm/src. They use the type checker, so this
# takes a few minutes, but only the first time: after that only what changed is checked again.

RULES = node tools/rules/rules.js $(BUILD)/rules.js elm/src --tests=elm/tests --saved=$(CHECKED_CODE)

# From build/wire, where the encoders of what the rules collect are.
$(BUILD)/rules.js: tools/rules/elm.json $(wildcard tools/rules/cli/*.elm) $(BUILD)/wire/.done $(BUILD)/eco-setting | check-deps
	cd tools/rules && $(ECO) make cli/RulesCli.elm --output=$(abspath $@)

rules: $(BUILD)/rules.js
	$(RULES)
	@echo "passed: rules" $(SAY)

rules-fix: $(BUILD)/rules.js
	$(RULES) --fix

# What they found in every module, for the build: the Code app starts from it.
$(BUILD)/checked/.done: $(BUILD)/rules.js tools/rules/rules.js
	@mkdir -p $(@D)
	$(RULES) --only-save
	@touch $@

# ---- new apps: the Code app's "New app" button (elm/src/Code/NewApp.elm), run in node.

NEW_APP_SRC := tools/new-app/elm.json $(shell find elm/src tools/new-app/cli -name "*.elm")

$(BUILD)/new-app.js: $(NEW_APP_SRC) $(BUILD)/eco-setting | check-deps
	@mkdir -p $(BUILD)
	cd tools/new-app && $(ECO) make cli/NewAppCli.elm --output=$(abspath $@)

new-app: $(BUILD)/new-app.js
	@node tools/new-app/new-app.js $(BUILD)/new-app.js elm/src "$(if $(filter command,$(origin NAME)),$$NAME)" $(SAY)

# An app made in a copy of elm/src must compile, and be formatted: the template and the
# wiring follow Main, UiId and App as they change.
test-new-app: $(BUILD)/new-app.js $(BUILD)/format.js $(BUILD)/wire-tool
	rm -rf $(BUILD)/new-app-test && mkdir -p $(BUILD)/new-app-test
	cp -r elm/src $(BUILD)/new-app-test/in && cp elm/elm.json $(BUILD)/new-app-test/
	node tools/new-app/new-app.js $(BUILD)/new-app.js $(BUILD)/new-app-test/in "Test app 2"
	$(FORMAT) --validate $(BUILD)/new-app-test/in/TestApp2.elm $(BUILD)/new-app-test/in/TestApp2 \
	  $(BUILD)/new-app-test/in/Main.elm $(BUILD)/new-app-test/in/UiId.elm
	# As a build made on the computer (host/init/src/build.rs): the migration written for it
	# has no holes to fill in, as the app's Model starts as its init. Given that migration
	# (the second Build and run), it compiles.
	$(BUILD)/wire-tool --src $(BUILD)/new-app-test/in --out $(BUILD)/new-app-test/src $(WIRE_FLAGS) --draft yes --freeze-local elm/src
	grep -q "testApp2 = Evergreen.LocalNew.TestApp2.init" $(BUILD)/new-app-test/in/Evergreen/Migrate/Local.elm
	! grep -q "Unimplemented {-" $(BUILD)/new-app-test/in/Evergreen/Migrate/Local.elm
	$(BUILD)/wire-tool --src $(BUILD)/new-app-test/in --out $(BUILD)/new-app-test/src $(WIRE_FLAGS) --draft yes --freeze-local elm/src
	$(BUILD)/wire-tool --src $(BUILD)/new-app-test/in --out $(BUILD)/new-app-test/src $(WIRE_FLAGS) --draft yes
	cd $(BUILD)/new-app-test && $(ECO) make src/ElmOs.elm --output=/dev/null
	@echo "passed: test-new-app" $(SAY)

# ---- tests that don't boot

# Unit tests of the Elm program's pure logic (elm/tests), run in node with elm-test-rs.
# They run on the build/wire copy, so they can use the generated encoders and decoders.
elm-tests: $(BUILD)/wire/.done
	rm -rf $(BUILD)/wire/tests && cp -r elm/tests $(BUILD)/wire/tests
	$(CARGO) run -q --locked --manifest-path host/Cargo.toml -p protocol --bin protocol-examples --target-dir $(abspath $(BUILD)/cargo-tools) > $(BUILD)/protocol-examples.json
	python3 -I tools/protocol-examples.py host/protocol/examples.json $(BUILD)/protocol-examples.json $(BUILD)/wire/tests/ProtocolExamples.elm
	cd $(BUILD)/wire && ECO_LARGE_DATA_DIR=$(abspath $(BUILD)/wire/test-large) ECO_LARGE_DATA_ASSETS=$(abspath $(BUILD)/assets/assets) $(ELM_TEST)
	@echo "passed: elm-tests" $(SAY)

# The host's side of the messages between Elm and the host, against the examples in
# host/protocol/examples.json (elm/tests/ProtocolTest.elm checks the Elm side). Runs on
# the build machine, not musl: the protocol crate has nothing of eco's.
protocol-tests:
	$(CARGO) test -q --locked --manifest-path host/Cargo.toml -p protocol --target-dir $(abspath $(BUILD)/cargo-tools)
	@echo "passed: protocol-tests" $(SAY)

# The unit tests of /init and of what it shares with the dev runner (host/common: the
# CPU rasteriser), on the build machine (they need nothing of eco's or musl's).
host-tests:
	$(CARGO) test -q --locked --manifest-path host/Cargo.toml -p elmos-host -p common -p elmos-video --target-dir $(abspath $(BUILD)/cargo-tools)
	@echo "passed: host-tests" $(SAY)

# That the dev runner (host/dev) still compiles: it stands in for /init, so a new
# message in host/protocol must be handled there too.
dev-check:
	$(CARGO) check -q --locked --manifest-path host/Cargo.toml -p elmos-dev --target-dir $(abspath $(BUILD)/cargo-tools)
	@echo "passed: dev-check" $(SAY)

# One after the other: they share eco's caches.
check:
	+$(MAKE) -j1 check-migration format-check test-format test-typecheck rules test-new-app elm-tests test-wire same-messages test-tla test-largedata protocol-tests host-tests dev-check
	@echo "make check: all passed" $(SAY)

# The texture atlas as an image. Elm makes it as each program starts (elm/src/Atlas.elm)
# and sends it to the host, so it is never in build/ otherwise: tools/atlas runs Atlas.elm
# in Node and writes what it makes as a PNG.
atlas: $(BUILD)/wire/.done
	@mkdir -p $(BUILD)/atlas
	python3 -I -c 'import json,sys; d=json.load(open("elm/elm.json")); d["source-directories"]=[sys.argv[1],sys.argv[2]]; json.dump(d,open(sys.argv[3],"w"),indent=4)' \
	  $(abspath elm/src) $(abspath tools/atlas/src) $(BUILD)/atlas/elm.json
	cd $(BUILD)/atlas && $(ECO) make $(abspath tools/atlas/src/AtlasPng.elm) --output=atlas.js
	ECO_LARGE_DATA_ASSETS=$(abspath $(BUILD)/assets/assets) ECO_LARGE_DATA_DIR=$(abspath $(BUILD)/atlas/large) \
	  node tools/atlas/run.js $(BUILD)/atlas/atlas.js $(BUILD)/atlas.png
	@echo "Wrote $(BUILD)/atlas.png" $(SAY)

clean:
	rm -rf $(BUILD)

# ---- Quiet output
#
# make prints only what needs you: the whole output of a step that failed (after the
# step's command), warnings, and what was built or passed. tools/quiet-sh does that: it
# is the shell recipes run with, and it keeps a step's output to itself unless the step
# fails. What a recipe has to say even when it works goes to $(SAY).
#
# `make V=1 ...` prints everything, as make normally does: every command, and all that
# it prints (V=1 is the kernel's own switch for this, and it passes to the kernel's make).
#
# The targets that are about what they print (QEMU's console, the tests' progress, the
# questions usb-write asks) print it as they go, without their commands. Their
# prerequisites are still quiet: `private` keeps the setting to the target itself.
#
# This is set last, after the makefile's own $(shell)s have run with the normal shell;
# a variable that runs $(shell) later, while recipes run, must be `:=` (it would run
# with this shell, which would keep its output to itself).
V ?= 0
ifeq ($(V),1)
SAY := >&2
else
MAKEFLAGS += -s --no-print-directory
SAY = >>"$$ELMOS_SAY"
SHELL := $(CURDIR)/tools/quiet-sh
eco migration refresh docker run run-cpu run-usb test test-gpu test-usb test-displays test-persist \
test-switch test-migration test-build test-errors test-update test-install run-install measure-frames usb-write dev dev-native bench: private SHELL := /bin/sh
endif
