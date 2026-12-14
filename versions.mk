# Versions of what the build downloads, pinned so every build of a commit is the same.
# `make refresh` moves each one to the newest release and updates this file; commit it.
#
# The Linux kernel: a stable release from the 6.12 long-term series.
KERNEL_VER := v6.12.122
# wpa_supplicant (joins wifi networks) and hostapd (the simulated access point in QEMU),
# built from source with their own crypto instead of OpenSSL. SHA-256 of each tarball.
HOSTAP_VER := 2.12.2
WPA_SUPPLICANT_SHA256 := 69355cba5418b1beefbb0ab1dee8516ad863b19abab942b22535b6cd113012c5
HOSTAPD_SHA256 := f5288647328d761c618929a5b3f012ab534bbaaff597975f4f53332126e31f44
# eco, the Elm compiler: built from this commit of eco's master (with tools/eco-patched/*.patch,
# if there are any, applied unless ECO_PATCHED=0) by tools/build-patched-eco.sh, as eco's own static musl release
# bundle, in Docker, against the prebuilt LLVM/MLIR image eco's master pins (eco's
# scripts/deps.sh artifact alpine). No eco release has eco/system's SeqDict yet. ECO_VER is the
# version the bundle says it is. `make refresh` doesn't move these: change them by hand, together.
ECO_COMMIT := 6b8540d98a82eadbc13e62dbec9eba4784213528
ECO_LLVM_IMAGE := ghcr.io/eco-lang/eco-llvm-alpine:8d4fc8f1d17e64e1826346a0230a87b50ec371e4-e73f3c2e9447
ECO_VER := 0.2.0-elmos.6b8540d

# Node.js, which runs the quick JavaScript build of the Elm program that the Code app's
# "Build and run" switches to while the native build is being made (host/init/src/build.rs).
# The musl build from unofficial-builds.nodejs.org, on the tools partition only. SHA-256 of
# the tarball. `make refresh` doesn't move it yet: change both by hand.
NODE_VER := 26.13.1
NODE_SHA256 := 1b8a8a393c7fa5b2f66eaf0314aaa23c2f3cd3a3be14d5c7bac011bf9de236ea

# When `make refresh` last ran (seconds since 1970). `make` warns when it's 30 days old.
REFRESHED := 1797267274
