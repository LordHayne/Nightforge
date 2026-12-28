#!/bin/bash
# Tessellation held low for a game that crawled on D3DMetal (wrapper/d3dmetal-tessellation.m, part of hide-steam-dock.dylib):
# the library built with build.sh's own line, in an x86_64 program that gives Metal the constants D3DMetal gives it. Only where
# marker, permit, program and D3DMetal agree; every other constant and every other process as it was.
# When a game gets it is TessellationLimit's matter (tests/StartingValuesTest).
# tests/D3DMetalTessellationTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

if ! /usr/bin/arch -x86_64 /usr/bin/true 2>/dev/null; then
  echo "– tessellation held low: skipped, no Rosetta"
  exit 0
fi
line="$(sed -e ':a' -e '/\\$/N; s/\\\n//; ta' build.sh | grep '^clang .*/hide-steam-dock.dylib')"
case "$line" in *" wrapper/d3dmetal-tessellation.m"*) ;; *) echo "✗ build.sh doesn't build wrapper/d3dmetal-tessellation.m into hide-steam-dock.dylib"; exit 1 ;; esac
eval "$(echo "$line" | sed -e "s|-o \"\$OUT/Contents/Resources/hide-steam-dock.dylib\"|-Werror -o \"\$WORK/hide-steam-dock.dylib\"|")"
clang -arch x86_64 -mmacosx-version-min=11.0 -O2 -Wall -framework Foundation -o "$WORK/probe" tests/D3DMetalTessellationTest/probe.m
mkdir -p "$WORK/D3DMetal.framework/Versions/A" "$WORK/other" "$WORK/home/Library/Application Support/Nightforge"
IMAGE="$WORK/D3DMetal.framework/Versions/A/D3DMetal"
clang -arch x86_64 -O2 -Wall -dynamiclib -o "$IMAGE" tests/D3DMetalTessellationTest/image.c
cp "$IMAGE" "$WORK/other/D3DMetal"
FOLDER="$WORK/home/Library/Application Support/Nightforge"
GAME='C:\Games\Test Game\bin\game.exe'
HELD="64:4 16:4 4:4 2:2 1:1 other:64 whole:64"
APPLE="64:64 16:16 4:4 2:2 1:1 other:64 whole:64"

failed=0
# run <what> <expected> <program name> <image> [VAR=value …]
run() {
  local what="$1" expected="$2" program="$3" image="$4" got lines
  shift 4
  got="$( (env -i HOME="$WORK/home" PATH="/usr/bin:/bin" LIBRARY="$WORK/hide-steam-dock.dylib" "$@" \
          /bin/bash -c 'export DYLD_INSERT_LIBRARIES="$LIBRARY"; exec -a "$0" "$1" "$2"' "$program" "$WORK/probe" "$image") 2> "$WORK/stderr")" || got="crashed ($?)"
  lines="$(grep -c "tessellation held to 4 where the game asks for up to 64" "$WORK/stderr" || true)"
  [ "$got" = "$expected" ] || { echo "✗ $what: expected \"$expected\", got \"$got\""; failed=1; }
  [ "$lines" = "$([ "$expected" = "$HELD" ] && echo 1 || echo 0)" ] || { echo "✗ $what: $lines log lines"; failed=1; }
}
MARKER="$(sed -n 's/^#define NIGHTFORGE_PACE_MARKER "\(.*\)"$/\1/p' wrapper/d3dmetal-pace.h)=1"
permits() { printf '%s\nC:\\Games\\Test Game\n' "$1" > "$FOLDER/d3dmetal-pace"; printf '%s\nC:\\Games\\Test Game\n' "$2" > "$FOLDER/play-permit"; }
permits 60 113
run "a game that crawled" "$HELD" "$GAME" "$IMAGE" "$MARKER"
permits 0 64
run "without a frame limit or anything else" "$HELD" "$GAME" "$IMAGE" "$MARKER"
permits 60 49
run "a game that didn't crawl" "$APPLE" "$GAME" "$IMAGE" "$MARKER"
permits 60 113
run "another image than D3DMetal's" "$APPLE" "$GAME" "$WORK/other/D3DMetal" "$MARKER"
run "another game than the permit's" "$APPLE" 'C:\Games\Other\game.exe' "$IMAGE" "$MARKER"
run "no marker (an anti-cheat game's environment)" "$APPLE" "$GAME" "$IMAGE"
rm -f "$FOLDER/d3dmetal-pace" "$FOLDER/play-permit"
run "no permit (a game with an anti-cheat)" "$APPLE" "$GAME" "$IMAGE" "$MARKER"
if [ $failed = 0 ]; then echo "✓ Tessellation is held low only in a game that crawled, where marker, permit, program and D3DMetal agree"; fi
exit $failed
