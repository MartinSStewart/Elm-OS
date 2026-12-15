#!/bin/sh
# Model-checks every TLA+ model here with TLC (make test-tla): each NAME.tla against
# NAME.cfg, which must pass, and against each NAME-mutant-*.cfg, which breaks one rule the
# model's property relies on and must make TLC find a failure.
# TLC comes from the pinned tla2tools.jar (downloaded once into ~/.cache/elm-os); it
# needs java.
set -eu
cd "$(dirname "$0")"
# A stable release: v1.8.0 on GitHub is TLA+'s rolling nightly, rebuilt every day,
# so its hash never holds.
JAR_VERSION=1.7.4
JAR_SHA256=936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88
JAR=${TLA2TOOLS_JAR:-$HOME/.cache/elm-os/tla2tools-$JAR_VERSION.jar}
if [ ! -f "$JAR" ]; then
  mkdir -p "$(dirname "$JAR")"
  curl -sSfL -o "$JAR.tmp" "https://github.com/tlaplus/tlaplus/releases/download/v$JAR_VERSION/tla2tools.jar"
  echo "$JAR_SHA256  $JAR.tmp" | sha256sum -c --quiet || { rm -f "$JAR.tmp"; exit 1; }
  mv "$JAR.tmp" "$JAR"
fi
command -v java >/dev/null || { echo "test-tla: needs java" >&2; exit 1; }
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
# In a scratch copy: TLC writes its states and counterexample traces next to the model.
tlc() {
  rm -rf "$out/run" && mkdir "$out/run" && cp "$1" "$2" "$out/run/"
  (cd "$out/run" && java -XX:+UseParallelGC -cp "$JAR" tlc2.TLC -workers auto -deadlock \
    -config "$2" "$1" > "$out/log" 2>&1) || true
}
status=0
for model in *.tla; do
  name=${model%.tla}
  tlc "$model" "$name.cfg"
  if grep -q "No error has been found" "$out/log"; then
    echo "test-tla: $name passes"
  else
    echo "test-tla: $name FAILS:" >&2
    grep -v "^Picked up" "$out/log" >&2
    status=1
  fi
  for mutant in "$name"-mutant-*.cfg; do
    [ -f "$mutant" ] || continue
    tlc "$model" "$mutant"
    if grep -q "is violated" "$out/log"; then
      echo "test-tla: $name with $mutant fails, as it must"
    else
      echo "test-tla: $name with $mutant isn't caught:" >&2
      grep -v "^Picked up" "$out/log" | tail -20 >&2
      status=1
    fi
  done
done
exit $status
