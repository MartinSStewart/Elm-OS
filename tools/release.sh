#!/bin/sh
# Writes build/release: what CI publishes for each commit on main that passes its
# tests, as a GitHub release tagged build-<commit> (.github/workflows/boot-test.yml).
#
#   elm            the Elm program (build/elm), which a computer running Elm OS can
#                  switch to without restarting (host/init/src/elm.rs)
#   elm.gz         the same, gzipped (about a sixth of the size): what hosts download
#                  since there is one (host/init/src/update.rs); older hosts take `elm`
#   assets.gz      the program's assets (build/assets/assets, see elm/assets), when it
#                  has any: gzipped, each file as its name's length (4 bytes, big-endian),
#                  its name, its length (8 bytes) and its bytes
#   manifest.json  {"commit", "hostVersion", "modelVersion", "elmSha256", "elmBytes", "elmGz",
#                  "modelShape", "modelStructure", "assets"}: elmSha256 and elmBytes (its
#                  size) are the unzipped program's; "assets" is how many files
#                  assets.gz holds (0: there is none); a computer
#                  can only switch to it if its own host has that hostVersion
#                  (tools/host-version.sh, /etc/elmos/host-version); otherwise the
#                  USB stick needs flashing again
#   version-structures.gz  each frozen version's number and types (build/wire/src's), which
#                  say whose saved Models the build can read (update.rs). A file of its
#                  own: hosts take no manifest.json over 64 KiB
#
#     tools/release.sh      (make release)
set -eu
cd "$(dirname "$0")/.."
rm -rf build/release
mkdir -p build/release
cp build/elm build/release/elm
gzip -9 -n -c build/elm > build/release/elm.gz
commit=$(git rev-parse HEAD)
if ! git diff --quiet HEAD -- 2>/dev/null; then commit="$commit-dirty"; fi
model=$(ls elm/src/Evergreen | sed -n 's/^V\([0-9][0-9]*\)$/\1/p' | sort -n | tail -1)
elm_sha=$(sha256sum build/release/elm | cut -d' ' -f1)
assets=$(python3 -I -c '
import gzip, os, struct, sys
src, out = sys.argv[1], sys.argv[2]
names = sorted(os.listdir(src)) if os.path.isdir(src) else []
if names:
    with gzip.GzipFile(out, "wb", 9, mtime=0) as z:
        for name in names:
            data = open(os.path.join(src, name), "rb").read()
            z.write(struct.pack(">I", len(name)) + name.encode() + struct.pack(">Q", len(data)) + data)
print(len(names))' build/assets/assets build/release/assets.gz)
# modelShape and modelStructure: build/wire/src/model-shape and model-structure
# (tools/wire), so a computer that switched to this build can still tell whether a
# build it compiles itself keeps the Model's types (host/init/src/build.rs).
python3 -I -c 'import json, sys; print(json.dumps({"commit": sys.argv[1], "hostVersion": sys.argv[2], "modelVersion": int(sys.argv[3]), "elmSha256": sys.argv[4], "elmBytes": int(sys.argv[8]), "elmGz": True, "modelShape": open(sys.argv[5]).read(), "modelStructure": open(sys.argv[6]).read(), "assets": int(sys.argv[7])}))' \
  "$commit" "$(tools/host-version.sh)" "${model:-0}" "$elm_sha" build/wire/src/model-shape build/wire/src/model-structure "$assets" "$(wc -c < build/release/elm)" > build/release/manifest.json
gzip -9 -n -c build/wire/src/version-structures > build/release/version-structures.gz
cat build/release/manifest.json
