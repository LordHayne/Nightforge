#!/bin/bash
# The graphics memory a game on D3DMetal is told of (wrapper/d3dmetal-memory.m, part of hide-steam-dock.dylib): the rules on
# made-up values, then the library built with build.sh's own line, in an x86_64 program with a stand-in for D3DMetal 3.0.
# tests/D3DMetalMemoryTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

clang -O2 -Wall -Wextra -Werror -I wrapper -o "$WORK/rules" tests/D3DMetalMemoryTest/rules.c wrapper/d3dmetal-memory-rules.c
"$WORK/rules"

if ! /usr/bin/arch -x86_64 /usr/bin/true 2>/dev/null; then
  echo "– the library in a process: skipped, no Rosetta"
  exit 0
fi
line="$(sed -e ':a' -e '/\\$/N; s/\\\n//; ta' build.sh | grep '^clang .*/hide-steam-dock.dylib')"
for source in wrapper/d3dmetal-memory.m wrapper/d3dmetal-memory-rules.c; do
  case "$line" in *" $source"*) ;; *) echo "✗ build.sh doesn't build $source into hide-steam-dock.dylib"; exit 1 ;; esac
done
eval "$(echo "$line" | sed -e "s|-o \"\$OUT/Contents/Resources/hide-steam-dock.dylib\"|-o \"\$WORK/hide-steam-dock.dylib\"|")"
clang -arch x86_64 -mmacosx-version-min=11.0 -O2 -Wall -o "$WORK/probe" tests/D3DMetalMemoryTest/probe.c
mkdir -p "$WORK/D3DMetal.framework/Versions/A" "$WORK/other" "$WORK/home/Library/Application Support/Nightforge"
IMAGE="$WORK/D3DMetal.framework/Versions/A/D3DMetal"
clang -arch x86_64 -O2 -Wall -dynamiclib -o "$IMAGE" tests/D3DMetalMemoryTest/image.c
cp "$IMAGE" "$WORK/other/D3DMetal"
FOLDER="$WORK/home/Library/Application Support/Nightforge"
GAME='C:\Games\Test Game\bin\game.exe'

failed=0
# run <what> <expected> <program name> <image> [VAR=value …]
run() {
  local what="$1" expected="$2" program="$3" image="$4" got lines
  shift 4
  got="$( (env -i HOME="$WORK/home" PATH="/usr/bin:/bin" LIBRARY="$WORK/hide-steam-dock.dylib" "$@" \
          /bin/bash -c 'export DYLD_INSERT_LIBRARIES="$LIBRARY"; exec -a "$0" "$1" "$2"' "$program" "$WORK/probe" "$image") 2> "$WORK/stderr")" || got="crashed ($?)"
  lines="$(grep -c "memory put right" "$WORK/stderr" || true)"
  [ "$got" = "$expected" ] || { echo "✗ $what: expected \"$expected\", got \"$got\""; failed=1; }
  [ "$lines" = "$([ "$expected" = right ] && echo 1 || echo 0)" ] || { echo "✗ $what: $lines log lines"; failed=1; }
}
MARKER="$(sed -n 's/^#define NIGHTFORGE_PACE_MARKER "\(.*\)"$/\1/p' wrapper/d3dmetal-pace.h)=1"
permits() { printf '%s\nC:\\Games\\Test Game\n' "$1" > "$FOLDER/d3dmetal-pace"; printf '%s\nC:\\Games\\Test Game\n' "$2" > "$FOLDER/play-permit"; }
permits 60 33
run "a game with a frame limit" right "$GAME" "$IMAGE" "$MARKER"
permits 0 32
run "a game without one" right "$GAME" "$IMAGE" "$MARKER"
permits 60 31
run "switched off (d3dmetal.memory)" apple "$GAME" "$IMAGE" "$MARKER"
permits 60 32
run "another image than D3DMetal's" apple "$GAME" "$WORK/other/D3DMetal" "$MARKER"
run "another game than the permit's" apple 'C:\Games\Other\game.exe' "$IMAGE" "$MARKER"
run "no marker (an anti-cheat game's environment)" apple "$GAME" "$IMAGE"
rm -f "$FOLDER/d3dmetal-pace" "$FOLDER/play-permit"
run "no permit (a game with an anti-cheat)" apple "$GAME" "$IMAGE" "$MARKER"

# A Mac with less than 24 GB, on this one: the library built so that this Mac counts as small and leaves 45 % to macOS. What the
# game takes for itself has to come off its budget while it runs.
SMALL="$WORK/small.dylib"
beside=$(( $(/usr/sbin/sysctl -n hw.memsize) / 100 * 45 ))
eval "$(echo "$line" | sed -e "s|-o \"\$OUT/Contents/Resources/hide-steam-dock.dylib\"|-DNIGHTFORGE_ALL_GRAPHICS_FROM=~0ull -DNIGHTFORGE_LEFT_TO_THE_MAC=${beside}ull -o \"\$SMALL\"|")"
permits 60 33
read -r first later <<< "$( (env -i HOME="$WORK/home" PATH="/usr/bin:/bin" LIBRARY="$SMALL" "$MARKER" \
  /bin/bash -c 'export DYLD_INSERT_LIBRARIES="$LIBRARY"; exec -a "$0" "$1" "$2" grows' "$GAME" "$WORK/probe" "$IMAGE") 2> "$WORK/stderr")"
gives="$(sed -n 's/.*of \([0-9]*\) Metal gives.*/\1/p' "$WORK/stderr")"
if [ -z "$gives" ]; then
  echo "✗ a small Mac: no budget of ours"; failed=1
elif [ "$first" = "$gives" ]; then
  echo "– a small Mac: skipped, Metal gives less than half of this one"
elif [ $((first - later)) -lt 512 ] || [ $((first - later)) -gt 1536 ]; then
  echo "✗ a small Mac: $first MB, and $later MB after the game took 800 MB for itself"; failed=1
else
  echo "✓ a small Mac: what the game takes for itself comes off its budget while it runs"
fi
if [ $failed = 0 ]; then echo "✓ the library: D3DMetal's answer put right only where marker, permit, program and D3DMetal agree"; fi
exit $failed
