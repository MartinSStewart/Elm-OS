#!/usr/bin/env bash
# Puts eco/kernel (eco's own package, which Persist.elm uses for Eco.GC) into Elm's own
# package cache (~/.elm, or $ELM_HOME) with its docs.json, as tools/build-patched-eco.sh
# does for eco/system: elm-review and elm-test only look for packages there. eco itself
# has it built in.
#
#   usage: tools/elm-home-eco-kernel.sh ECO_DIR
#
# Does nothing once done for this eco (ECO_DIR/.elm-home-kernel). Kept out of
# build-patched-eco.sh, whose text is part of eco's cache key.
set -euo pipefail
dir=$1
src=$dir/share/eco/kernel/eco-kernel-cpp
elm_pkg=${ELM_HOME:-$HOME/.elm}/0.19.1/packages/eco/kernel/1.0.0
stamp="$(cat "$dir/.eco-built" 2>/dev/null) $elm_pkg"
[ "$(cat "$dir/.elm-home-kernel" 2>/dev/null)" != "$stamp" ] || [ ! -f "$elm_pkg/docs.json" ] || exit 0
[ -d "$src" ] || { echo "elm-home-eco-kernel: no $src" >&2; exit 1; }
echo "Copying eco/kernel into $elm_pkg" >&2
tmp=$(mktemp -d "$dir/.tmp.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
cp -r "$src/elm.json" "$src/src" "$tmp/"
for f in LICENSE README.md docs.json; do [ ! -f "$src/$f" ] || cp "$src/$f" "$tmp/"; done
# Some of its modules' docs don't build (Eco.IO.Error leaves exposed names out), so it is
# listed with just the modules Elm OS uses.
python3 -I -c 'import json,sys; p=sys.argv[1]; d=json.load(open(p)); d["exposed-modules"]=["Eco.GC"]; json.dump(d,open(p,"w"),indent=4)' "$tmp/elm.json"
[ -f "$tmp/docs.json" ] || (cd "$tmp" && "$dir/elmos-bin/eco" make --docs=docs.json >/dev/null 2>&1) || {
    echo "elm-home-eco-kernel: eco couldn't make eco/kernel's docs.json" >&2; exit 1; }
rm -rf "$tmp/eco-stuff" "$tmp/elm-stuff"
mkdir -p "$(dirname "$elm_pkg")"
rm -rf "$elm_pkg"
mv "$tmp" "$elm_pkg"
trap - EXIT
echo "$stamp" > "$dir/.elm-home-kernel"
