#!/bin/sh
# Writes build/release: what CI publishes for each commit on main that passes its
# tests, as a GitHub release tagged build-<commit> (.github/workflows/boot-test.yml).
#
#   elm            the Elm program (build/elm), which a computer running Elm OS can
#                  switch to without restarting (host/init/src/elm.rs)
#   elm.gz         the same, gzipped (about a sixth of the size): what hosts download
#                  since there is one (host/init/src/update.rs); older hosts take `elm`
#   manifest.json  {"commit", "hostVersion", "modelVersion", "elmSha256", "elmGz",
#                  "modelShape", "modelStructure"}: elmSha256 is the unzipped program's;
#                  a computer
#                  can only switch to it if its own host has that hostVersion
#                  (tools/host-version.sh, /etc/elmos/host-version); otherwise the
#                  USB stick needs flashing again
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
# modelShape and modelStructure: build/wire/src/model-shape and model-structure
# (tools/wire), so a computer that switched to this build can still tell whether a
# build it compiles itself keeps the Model's types (host/init/src/build.rs).
python3 -I -c 'import json, sys; print(json.dumps({"commit": sys.argv[1], "hostVersion": sys.argv[2], "modelVersion": int(sys.argv[3]), "elmSha256": sys.argv[4], "elmGz": True, "modelShape": open(sys.argv[5]).read(), "modelStructure": open(sys.argv[6]).read()}))' \
  "$commit" "$(tools/host-version.sh)" "${model:-0}" "$elm_sha" build/wire/src/model-shape build/wire/src/model-structure > build/release/manifest.json
cat build/release/manifest.json
