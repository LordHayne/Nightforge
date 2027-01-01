#!/bin/bash
# Nightforge's frame limit on D3DMetal (wrapper/d3dmetal-pace.m, part of hide-steam-dock.dylib) and the frame rate it
# writes to wine.log: the rules on made-up values, the app reading and learning from the lines they write (main.swift),
# then the library built as build.sh builds it, in an x86_64 program like a Wine process on D3DMetal. Beside it what else
# the permit lets in: macOS's thread block kept after a signal (wrapper/d3dmetal-registers.c, signals.c).
# tests/D3DMetalPaceTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

clang -O2 -Wall -Wextra -Werror -framework CoreFoundation -I wrapper -o "$WORK/rules" tests/D3DMetalPaceTest/rules.c wrapper/d3dmetal-pace-rules.c wrapper/d3dmetal-registers.c
"$WORK/rules"

# The app's side of it: the whole app except its entry point, plus the test driver.
OUT="$WORK/d3dmetal-pace-test"
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$OUT" $SOURCES tests/Shared/TestDefaults.swift tests/D3DMetalPaceTest/main.swift
"$OUT" "$WORK/rules"

if ! /usr/bin/arch -x86_64 /usr/bin/true 2>/dev/null; then
  echo "– the library in a process: skipped, no Rosetta"
  exit 0
fi
line="$(sed -e ':a' -e '/\\$/N; s/\\\n//; ta' build.sh | grep '^clang .*/hide-steam-dock.dylib')"
for source in wrapper/d3dmetal-pace.m wrapper/d3dmetal-pace-rules.c wrapper/d3dmetal-registers.c; do
  case "$line" in *" $source"*) ;; *) echo "✗ build.sh doesn't build $source into hide-steam-dock.dylib"; exit 1 ;; esac
done
# The library with build.sh's own line, only the output put here.
eval "$(echo "$line" | sed -e "s|-o \"\$OUT/Contents/Resources/hide-steam-dock.dylib\"|-o \"\$WORK/hide-steam-dock.dylib\"|")"
clang -arch x86_64 -mmacosx-version-min=11.0 -O2 -Wall -framework Metal -framework QuartzCore -o "$WORK/probe" tests/D3DMetalPaceTest/probe.m
clang -arch x86_64 -mmacosx-version-min=11.0 -O2 -Wall -dynamiclib -o "$WORK/clock.dylib" tests/D3DMetalPaceTest/clock.c
# Something dyld loads under D3DMetal's name, and another under a name that isn't.
mkdir -p "$WORK/D3DMetal.framework/Versions/A" "$WORK/other"
echo 'int nightforge_test_image(void) { return 1; }' > "$WORK/image.c"
clang -arch x86_64 -dynamiclib -o "$WORK/D3DMetal.framework/Versions/A/D3DMetal" "$WORK/image.c"
clang -arch x86_64 -dynamiclib -o "$WORK/other/winemetal.so" "$WORK/image.c"
D3DMETAL="$WORK/D3DMetal.framework/Versions/A/D3DMetal"
GAME='C:\Program Files (x86)\Steam\steamapps\common\Test Game\bin\game.exe'
mkdir -p "$WORK/home/Library/Application Support/Nightforge"
PERMIT="$WORK/home/Library/Application Support/Nightforge/d3dmetal-pace"

failed=0
# The probe's three frames, 5 s apart on the library's clock (clock.c): one period, its line written once.
RATE='info:  [nightforge-d3dmetal] game: 0.3 FPS over 10 s, frames 3333.3 ms on average, slowest 5000 ms'
# run <what> <expected output> <program name> <image> [VAR=value …]: the probe as that program, with the library. Where it
# takes hold, its two lines are in the log; where it doesn't, not a word of it.
run() {
  local what="$1" expected="$2" program="$3" image="$4"
  shift 4
  local got
  # DYLD_INSERT_LIBRARIES only after bash: macOS drops it on the way into a system program like /bin/bash.
  got="$( (env -i HOME="$WORK/home" PATH="/usr/bin:/bin" LIBRARY="$WORK/hide-steam-dock.dylib:$WORK/clock.dylib" "$@" \
          /bin/bash -c 'export DYLD_INSERT_LIBRARIES="$LIBRARY"; exec -a "$0" "$1" "$2"' "$program" "$WORK/probe" "$image") 2> "$WORK/stderr")"
  if [ "$got" = "no-class" ]; then echo "– $what: this Mac's Metal doesn't have that way"; return; fi
  if [ "$got" != "$expected" ]; then
    echo "✗ $what: expected \"$expected\", got \"$got\""
    failed=1
  fi
  local lines rates
  lines="$(grep -c 'D3DMetal frame limit' "$WORK/stderr" || true)"
  rates="$(grep -F '[nightforge-d3dmetal]' "$WORK/stderr" || true)"
  case "$expected" in
    "redirected 3 sync 1")
      [ "$lines" = 1 ] || { echo "✗ $what: $lines log lines, not one"; failed=1; }
      [ "$rates" = "$RATE" ] || { echo "✗ $what: the frame rate's line reads \"$rates\""; failed=1; } ;;
    *)
      [ "$lines" = 0 ] || { echo "✗ $what: a log line though nothing was hooked"; failed=1; }
      [ -z "$rates" ] || { echo "✗ $what: frames counted though nothing was hooked: $rates"; failed=1; } ;;
  esac
}

# What Steam hands every game it starts; the same for all of them, so no restart between two.
MARKER="$(sed -n 's/^#define NIGHTFORGE_PACE_MARKER "\(.*\)"$/\1/p' wrapper/d3dmetal-pace.h)"
[ -n "$MARKER" ] || { echo "✗ no marker in wrapper/d3dmetal-pace.h"; exit 1; }
printf '60\nC:\\Program Files (x86)\\Steam\\steamapps\\common\\Test Game\n' > "$PERMIT"
run "D3DMetal, marker, permit and the game's program" "redirected 3 sync 1" "$GAME" "$D3DMETAL" "$MARKER=1"
# D3DMetal 4 on Metal 4: no command buffer, the drawable itself, in each of the ways Metal has for it.
for way in now after at mixed; do
  run "Metal 4, $way" "redirected 3 sync 1" "$GAME" "$D3DMETAL" "$MARKER=1" NIGHTFORGE_TEST_METAL4=$way
  run "Metal 4, $way, without the marker" "redirected 0 sync 0" "$GAME" "$D3DMETAL" NIGHTFORGE_TEST_METAL4=$way
done
run "Metal 4 without D3DMetal" "redirected 0 sync 0" "$GAME" "$WORK/other/winemetal.so" "$MARKER=1" NIGHTFORGE_TEST_METAL4=now
run "no D3DMetal loaded (DXMT, DXVK, Steam)" "redirected 0 sync 0" "$GAME" "$WORK/other/winemetal.so" "$MARKER=1"
run "nothing loaded" "redirected 0 sync 0" "$GAME" "-" "$MARKER=1"
run "no marker (an anti-cheat game's environment), the permit there" "redirected 0 sync 0" "$GAME" "$D3DMETAL"
run "a marker that isn't 1" "redirected 0 sync 0" "$GAME" "$D3DMETAL" "$MARKER=0"
run "the variable a Steam of an older Nightforge has, no marker" "redirected 0 sync 0" "$GAME" "$D3DMETAL" D3DM_MAX_FPS=60
run "another game than the permit's" "redirected 0 sync 0" \
  'C:\Program Files (x86)\Steam\steamapps\common\Overwatch\Overwatch.exe' "$D3DMETAL" "$MARKER=1"
# Metal handing on to presentDrawable: from inside afterMinimumDuration: Metal's own, once – no loop, no crash (S1).
run "Metal calls presentDrawable: back from inside" "redirected 3 sync 1" "$GAME" "$D3DMETAL" "$MARKER=1" NIGHTFORGE_TEST_REENTER=1
printf '40\nC:\\Program Files (x86)\\Steam\\steamapps\\common\\Test Game\n' > "$PERMIT"
run "the next start's permit in the same Steam, the limit FramePacing goes down to: 1/40 s" "redirected 3 sync 1" "$GAME" "$D3DMETAL" \
  "$MARKER=1" NIGHTFORGE_TEST_LIMIT=40
OTHER='C:\Program Files (x86)\Steam\steamapps\common\Other Game\game.exe'
printf '60\nC:\\Program Files (x86)\\Steam\\steamapps\\common\\Other Game\n' > "$PERMIT"
run "another game after it in the same Steam, at 60" "redirected 3 sync 1" "$OTHER" "$D3DMETAL" "$MARKER=1"
run "the game before, started past Nightforge now: the permit isn't its" "redirected 0 sync 0" "$GAME" "$D3DMETAL" "$MARKER=1"
rm -f "$PERMIT"
run "no permit (a game with an anti-cheat)" "redirected 0 sync 0" "$GAME" "$D3DMETAL" "$MARKER=1"

# macOS's own thread block after a signal: signals.c does what Wine's handler does, with a stand-in for Apple's bridge.
clang -arch x86_64 -mmacosx-version-min=11.0 -O2 -Wall -o "$WORK/signals" tests/D3DMetalPaceTest/signals.c
for word in 1 0; do
  echo "int supports_non_native_code_regions(void) { return $word; }" > "$WORK/shared.c"
  clang -arch x86_64 -dynamiclib -o "$WORK/shared-$word.dylib" "$WORK/shared.c"
done
# after <what> <whole|lost> <program name> <image> [VAR=value …]: the thread after two signals; two lines in the log where
# the library takes hold (that it does, and the first signal), none where it doesn't.
after() {
  local what="$1" expected="$2" program="$3" image="$4" got lines wanted=0
  shift 4
  got="$( (env -i HOME="$WORK/home" PATH="/usr/bin:/bin" LIBRARY="$WORK/hide-steam-dock.dylib" "$@" \
          /bin/bash -c 'export DYLD_INSERT_LIBRARIES="$LIBRARY"; exec -a "$0" "$1" "$2"' "$program" "$WORK/signals" "$image") 2> "$WORK/stderr")"
  [ "$got" = "$expected" ] || { echo "✗ $what: expected \"$expected\", got \"$got\""; failed=1; }
  [ "$expected" = whole ] && wanted=2
  lines="$(grep -c "macOS's block" "$WORK/stderr" || true)"
  [ "$lines" = "$wanted" ] || { echo "✗ $what: $lines log lines, not $wanted"; failed=1; }
}
SHARED="CX_APPLEGPTK_LIBD3DSHARED_PATH=$WORK/shared-1.dylib"
printf '0\nC:\\Program Files (x86)\\Steam\\steamapps\\common\\Test Game\n' > "$PERMIT"
after "D3DMetal, a start without a limit" "whole" "$GAME" "$D3DMETAL" "$MARKER=1" "$SHARED"
run "… which gets no frame limit" "redirected 0 sync 0" "$GAME" "$D3DMETAL" "$MARKER=1" "$SHARED"
printf '60\nC:\\Program Files (x86)\\Steam\\steamapps\\common\\Test Game\n' > "$PERMIT"
after "D3DMetal, a start with a limit" "whole" "$GAME" "$D3DMETAL" "$MARKER=1" "$SHARED"
after "no D3DMetal loaded (DXMT, DXVK, Steam)" "lost" "$GAME" "$WORK/other/winemetal.so" "$MARKER=1" "$SHARED"
after "no marker (an anti-cheat game's environment)" "lost" "$GAME" "$D3DMETAL" "$SHARED"
after "another game than the permit's" "lost" 'C:\Program Files (x86)\Steam\steamapps\common\Overwatch\Overwatch.exe' "$D3DMETAL" "$MARKER=1" "$SHARED"
after "Rosetta doesn't serve Windows code by itself" "lost" "$GAME" "$D3DMETAL" "$MARKER=1" "CX_APPLEGPTK_LIBD3DSHARED_PATH=$WORK/shared-0.dylib"
after "Apple's bridge taken away (GameEnvironment: off)" "lost" "$GAME" "$D3DMETAL" "$MARKER=1"
rm -f "$PERMIT"
after "no permit (a game with an anti-cheat)" "lost" "$GAME" "$D3DMETAL" "$MARKER=1" "$SHARED"

if [ $failed = 0 ]; then echo "✓ the library: keeps macOS's thread block after a signal in the same processes, with a limit or without"; fi
if [ $failed = 0 ]; then echo "✓ the library: hooks D3DMetal's presents and counts them only where marker, permit, program and D3DMetal agree"; fi
exit $failed
