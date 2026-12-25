#!/bin/bash
# Saves what the messages of the Lamdera apps that Elm OS talks to are made of, from the types
# their servers run (the newest of src/Evergreen): at-chat.txt and ascii-collab.txt here.
# `make same-messages` fails when Elm OS's own types aren't the same any more.
#
# For a new version of an app: change its commit (at-chat's is in tools/at-chat/copy.sh) and Elm
# OS's types, then run this.
#
# Needs git, build/wire-tool (`make build/wire-tool`) and network access to github.com.
set -euo pipefail

ASCII_COLLAB_COMMIT=e047227670eb06c2ad170861ea9e590cc19cf186

HERE=$(cd "$(dirname "$0")" && pwd)
AT_CHAT_COMMIT=$(sed -n 's/^AT_CHAT_COMMIT=//p' "$HERE/../at-chat/copy.sh")
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

# The packages whose types the messages have.
DIRS=
while read -r name version; do
    git -c advice.detachedHead=false clone -q --depth 1 --branch "$version" "https://github.com/$name.git" "$WORK/packages/$name"
    DIRS=$DIRS,$WORK/packages/$name/src
done <<< "mgold/elm-nonempty-list 4.2.0
MartinSStewart/elm-nonempty-string 2.0.0
MartinSStewart/elm-uint64 2.0.0
MartinSStewart/elm-email 1.0.0
lamdera/program-test 3.0.0
elm/time 1.0.0
elm/url 1.0.0"
# Core packages import what other modules have without saying so.
sed -i '/^import Basics exposing/d' "$WORK/packages/elm/time/src/Time.elm"

save() {
    local app=$1 commit=$2 version
    git clone -q "https://github.com/MartinSStewart/$app.git" "$WORK/$app"
    git -C "$WORK/$app" -c advice.detachedHead=false checkout -q "$commit"
    version=$(ls "$WORK/$app/src/Evergreen" | sed -n 's/^V\([0-9]*\)$/\1/p' | sort -n | tail -1)
    mkdir -p "$WORK/types/$app/Evergreen"
    cp -r "$WORK/$app/src/Evergreen/V$version" "$WORK/types/$app/Evergreen/"
    "$HERE/../../build/wire-tool" messages "$WORK/types/$app$DIRS" "Evergreen.V$version.Types.ToBackend" "Evergreen.V$version.Types.ToFrontend" > "$WORK/$app.txt"
    { echo "version $version, commit $commit (written by update.sh)"; cat "$WORK/$app.txt"; } > "$HERE/$app.txt"
}

save at-chat "$AT_CHAT_COMMIT"
save ascii-collab "$ASCII_COLLAB_COMMIT"
