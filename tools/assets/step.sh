#!/bin/sh
# The assets' part of `make`'s run of tools/wire (see the Makefile, $(BUILD)/wire/.done):
#
#   tools/assets/step.sh BUILD ECO STAMP WIRE-COMMAND...
#
# When wire wrote AssetGen.elm (there are asset modules in elm/assets), makes the assets with
# tools/assets/run.js into BUILD/assets and runs WIRE-COMMAND again, so the assets' modules get
# the keys it gave. Then copies elm/src's copies of the assets' modules (Assets/*.elm and AssetKeys.elm) into
# elm/src, where they are checked in like Generated/ModelTree.elm, with STAMP's time (so they
# don't count as a change to elm/src), and deletes the ones wire no longer writes.
set -e
build=$1 eco=$2 stamp=$3
shift 3
out=$build/wire/src
if [ -f "$out/AssetGen.elm" ]; then
    node tools/assets/run.js "$eco" "$out" elm/assets/files "$build/assets"
    "$@"
else
    rm -rf "$build/assets"
fi
# wire writes elm/src's copies of Assets/*.elm under AssetsInSrc/ (see Generate.elm's assetFiles).
copy() {
    cmp -s "$1" "elm/src/$2" || { cp "$1" "elm/src/$2" && touch -r "$stamp" "elm/src/$2"; }
}
mkdir -p elm/src/Assets
for f in $(cd "$out/AssetsInSrc" 2>/dev/null && ls Assets/*.elm 2>/dev/null); do
    copy "$out/AssetsInSrc/$f" "$f"
done
[ ! -f "$out/AssetKeys.elm" ] || copy "$out/AssetKeys.elm" AssetKeys.elm
for f in $(cd elm/src && ls Assets/*.elm 2>/dev/null); do
    [ -f "$out/AssetsInSrc/$f" ] || rm "elm/src/$f"
done
[ -f "$out/AssetKeys.elm" ] || [ ! -f elm/src/AssetKeys.elm ] || rm elm/src/AssetKeys.elm
rmdir elm/src/Assets 2>/dev/null || true
