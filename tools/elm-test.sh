#!/usr/bin/env bash
# Runs the Elm tests of the project in the current folder (its tests/), in node, with
# elm-test-rs: one program from its GitHub release, checked against its SHA-256 and kept in
# ~/.cache/elm-os. The npm package elm-test, which did this before, brought 37 packages, most
# of them whatever version was newest that day.
#
#   usage: tools/elm-test.sh ECO [elm-test-rs's arguments]
set -euo pipefail
VERSION=3.0.1
SHA256=3d99e394f2a90ddf5fcb579b7c9c822b62c2a71c5621cb9e2c5d5b37f8a9d5a7
eco=$1
shift
cache=${XDG_CACHE_HOME:-$HOME/.cache}/elm-os
bin=$cache/elm-test-rs-$VERSION
if [ ! -x "$bin" ]; then
  mkdir -p "$cache"
  tmp=$(mktemp -d "$cache/.tmp.XXXXXX")
  trap 'rm -rf "$tmp"' EXIT
  curl -fsSL -o "$tmp/elm-test-rs.tar.gz" "https://github.com/mpizenberg/elm-test-rs/releases/download/v$VERSION/elm-test-rs_linux.tar.gz"
  echo "$SHA256  $tmp/elm-test-rs.tar.gz" | sha256sum -c --quiet
  tar -xzf "$tmp/elm-test-rs.tar.gz" -C "$tmp" elm-test-rs
  mv "$tmp/elm-test-rs" "$bin"
  rm -rf "$tmp"
  trap - EXIT
fi
exec "$bin" --compiler "$eco" "$@"
