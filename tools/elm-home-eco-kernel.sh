#!/usr/bin/env bash
# Puts eco/kernel (eco's own package, which Persist.elm uses for Eco.GC) into Elm's own
# package cache (~/.elm, or $ELM_HOME) with its docs.json, as tools/build-patched-eco.sh
# does for eco/system: elm-review and elm-test only look for packages there. eco itself
# has it built in.
#
#   usage: tools/elm-home-eco-kernel.sh ECO_DIR
#
# Fails, with eco's own message, if eco can't make the docs; the Makefile only warns then.
# Does nothing once done for this eco (ECO_DIR/.elm-home-kernel). Kept out of
# build-patched-eco.sh, whose text is part of eco's cache key.
set -euo pipefail
dir=$1
src=$dir/share/eco/kernel/eco-kernel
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
# A newly built eco has no packages yet, so this downloads elm/core and three others from GitHub:
# that can fail once and work the next time.
for try in 1 2 3; do
    [ ! -f "$tmp/docs.json" ] || break
    [ "$try" = 1 ] || sleep 3
    (cd "$tmp" && "$dir/elmos-bin/eco" make --docs=docs.json) >"$tmp/log" 2>&1 || true
done
[ -f "$tmp/docs.json" ] || {
    echo "elm-home-eco-kernel: eco couldn't make eco/kernel's docs.json (3 tries). It said:" >&2
    cat "$tmp/log" >&2
    exit 1; }
rm -f "$tmp/log"
rm -rf "$tmp/eco-stuff" "$tmp/elm-stuff"
mkdir -p "$(dirname "$elm_pkg")"
rm -rf "$elm_pkg"
mv "$tmp" "$elm_pkg"
trap - EXIT
echo "$stamp" > "$dir/.elm-home-kernel"
