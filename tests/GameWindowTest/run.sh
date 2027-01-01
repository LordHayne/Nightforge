#!/bin/bash
# What Nightforge's library does in a game's window (wrapper/game-window.m, play-permit.c) and to Wine's list of screens
# (wrapper/one-screen.c), all part of hide-steam-dock.dylib: the rules by themselves, then the library built with build.sh's
# own line in an x86_64 program with a window far off the screen. Asked on a name of this test's own, so no game that runs
# hears it. tests/GameWindowTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
failed=0
GAME_NAME='C:\Games\Test Game\bin\game.exe'
same() { if [ "$2" = "$3" ]; then echo "✓ $1"; else echo "✗ $1: expected \"$3\", got \"$2\""; failed=1; fi; }

clang -O2 -Wall -Wextra -Werror -framework CoreGraphics -framework CoreFoundation -I wrapper -o "$WORK/rules" tests/GameWindowTest/rules.c \
  wrapper/one-screen.c wrapper/play-permit.c wrapper/d3dmetal-pace-rules.c wrapper/frame-times.c
clang -O2 -Wall -Wextra -Werror -framework CoreGraphics -framework CoreFoundation -I wrapper -o "$WORK/sharp" tests/GameWindowTest/sharp.c
same "a game's own full screen keeps 4K, and leaves it as it was" "$("$WORK/sharp" 2> "$WORK/sharp.log")" "$(cat <<'EXPECTED'
4K, the game asks for 1080p: 3840, 0 set, 0 put back
... and leaves it: 3840, 0 set, 0 put back
it asks for 720p: 1280, 1 set, 0 put back
... then 1080p: 3840, 2 set, 0 put back
... and leaves it: 3840, 2 set, 0 put back
1080p at a faster rate: 3840, 0 set, 0 put back
... and leaves it: 3840, 0 set, 0 put back
the player wants every frame: 1920, 1 set, 0 put back
... and the game leaves it: 3840, 2 set, 0 put back
... and it asks for no faster one: 3840, 0 set, 0 put back
4K at 120 Hz, the game asks for 60: 3840, 0 set, 0 put back
a TV at 1080p: 1920, 2 set, 0 put back
the way back refused: 1920, 2 set, 1 put back
no permit: 1920, 1 set, 0 put back
... as Wine does it: 1920, 1 set, 1 put back
EXPECTED
)"
same "Wine's desktop, by its name alone" "$("$WORK/sharp" 'C:\windows\system32\explorer.exe' 'C:\WINDOWS\System32\Explorer.EXE' \
  'C:\Games\Internet Explorer\iexplorer.exe' 'C:\Games\explorer.exe\game.exe' 'explorer.exe' "$GAME_NAME" '')" "1100000"
same "… and says so once" "$(grep -c 'keeps the sharp picture: 1920×1080 drawn with 3840×2160' "$WORK/sharp.log")" 1
same "the spread of the frames' times" "$("$WORK/rules" frames)" "0 1000 17 33 250 326"
same "Wine's and Steam's own programs make the list of screens, games don't" "$("$WORK/rules" \
  'C:\windows\system32\explorer.exe' 'C:\WINDOWS\system32\winedevice.exe' 'C:\Program Files (x86)\Steam\steam.exe' \
  'C:\Program Files (x86)\Steam\bin\cef\steamwebhelper.exe' 'C:\Program Files (x86)\Steam\steamapps\common\Game\game.exe' \
  'Z:\Volumes\Games\Game\game.exe' 'C:\Games\windows\game.exe' '/usr/bin/true' '')" "111100000"

HOME_DIR="$WORK/home"
FOLDER="$HOME_DIR/Library/Application Support/Nightforge"
mkdir -p "$FOLDER"
GAME='C:\Games\Test Game\bin\game.exe'
allows() { (HOME="$HOME_DIR" exec -a "$1" "$WORK/rules" permit); }
same "no permit: nothing" "$(allows "$GAME")" 0
printf '1\nC:\\Games\\Test Game\n' > "$FOLDER/play-permit"
same "the permit's game" "$(allows "$GAME")" 1
same "another game" "$(allows 'C:\Games\Other\game.exe')" 0
same "a program Wine hasn't named" "$(allows /usr/bin/true)" 0
printf '7\nC:\\Games\\Test Game\n' > "$FOLDER/play-permit"
same "every part of it" "$(allows "$GAME")" 7

if ! /usr/bin/arch -x86_64 /usr/bin/true 2>/dev/null; then
  echo "– the library in a process: skipped, no Rosetta"
  exit $failed
fi
line="$(sed -e ':a' -e '/\\$/N; s/\\\n//; ta' build.sh | grep '^clang .*/hide-steam-dock.dylib')"
for source in wrapper/play-permit.c wrapper/game-window.m wrapper/one-screen.c wrapper/frame-watch.m wrapper/frame-times.c wrapper/sharp-picture.c; do
  case "$line" in *" $source"*) ;; *) echo "✗ build.sh doesn't build $source into hide-steam-dock.dylib"; exit 1 ;; esac
done
NAME="io.github.lordhayne.nightforge.hud-test.$$"
eval "$(echo "$line" | sed -e "s|-o \"\$OUT/Contents/Resources/hide-steam-dock.dylib\"|-o \"\$WORK/hide-steam-dock.dylib\" -DNIGHTFORGE_HUD_NAME='\"$NAME\"' -DNIGHTFORGE_FRAME_LINE_SECONDS=3|")"
clang -arch x86_64 -fobjc-arc -mmacosx-version-min=13.0 -O2 -Wall -framework AppKit -framework Metal -framework QuartzCore \
  -o "$WORK/host" tests/GameWindowTest/host.m

# Wine's desktop asks for every screen, and doesn't get them. Only asked under that name: under another they'd go black here.
echo '#include <CoreGraphics/CoreGraphics.h>
#include <stdio.h>
int main(void) {
    CGError answer = CGCaptureAllDisplays();
    if (answer == kCGErrorSuccess) CGReleaseAllDisplays();
    puts(answer == kCGErrorSuccess ? "took them" : "refused");
}' | clang -arch x86_64 -mmacosx-version-min=13.0 -framework CoreGraphics -Wno-deprecated-declarations -x c -o "$WORK/desktop" -
same "Wine's desktop never takes the screens" "$(env -i HOME="$HOME_DIR" PATH="/usr/bin:/bin" LIBRARY="$WORK/hide-steam-dock.dylib" \
  /bin/bash -c 'export DYLD_INSERT_LIBRARIES="$LIBRARY"; exec -a "$0" "$1"' 'C:\windows\system32\explorer.exe' "$WORK/desktop" 2> "$WORK/desktop.log")" "refused"
same "… and the log says so" "$(grep -c "Wine's desktop wanted the screens for itself: refused" "$WORK/desktop.log" || true)" 1

# play <file> <program name> [VAR=value …]: the window for 7 s; the display asked for at 2 s and away again at 5 s, counted
# from the window: the first x86_64 program takes GitHub's Mac longer than that to start.
play() {
  local out="$1" program="$2"
  shift 2
  (env -i HOME="$HOME_DIR" PATH="/usr/bin:/bin" LIBRARY="$WORK/hide-steam-dock.dylib" "$@" \
    /bin/bash -c 'export DYLD_INSERT_LIBRARIES="$LIBRARY"; exec -a "$0" "$1" 7' "$program" "$WORK/host") > "$out" 2> "$out.log" &
  local host=$!
  for _ in $(seq 300); do if grep -Eqx 'up|no-metal' "$out" || ! kill -0 "$host" 2>/dev/null; then break; fi; sleep 0.1; done
  sleep 2; notifyutil -s "$NAME" 1 -p "$NAME" > /dev/null
  sleep 3; notifyutil -s "$NAME" 2 -p "$NAME" > /dev/null
  wait "$host" || true
}
printf '1\nC:\\Games\\Test Game\n' > "$FOLDER/play-permit"
play "$WORK/line" "$GAME"
if grep -qx no-metal "$WORK/line"; then echo "– the window: skipped, no Metal here"; exit $failed; fi
if grep -Eq '^line [1-9][0-9]* FPS$' "$WORK/line"; then echo "✓ started without Apple's display: Nightforge's line, with a rate"; else echo "✗ no line with a rate:"; cat "$WORK/line"; failed=1; fi
same "… and it goes again" "$(tail -1 "$WORK/line")" "no line, hud -"
play "$WORK/hud" "$GAME" MTL_HUD_ENABLED=1
hud="$(grep -c '^line' "$WORK/hud" || true) $(tail -1 "$WORK/hud")"
# In a virtual Mac (GitHub's) Apple's display ends the program it is on. Only where it does that without Nightforge's library
# too is there nothing to look at.
if [ "$hud" != "0 no line, hud disabled" ] && ! env -i HOME="$HOME_DIR" PATH="/usr/bin:/bin" MTL_HUD_ENABLED=1 "$WORK/host" 3 > /dev/null 2>&1; then
  echo "– started with it: skipped, Apple's display ends the program here without Nightforge's library too"
else
  same "started with it: hidden and never a line of Nightforge's" "$hud" "0 no line, hud disabled"
fi
printf '8\nC:\\Games\\Test Game\n' > "$FOLDER/play-permit"
play "$WORK/frames" "$GAME"
if grep -q '^\[nightforge-frames\] game.exe: at [0-9]* watching, 5 of 5 calls that build shaders$' "$WORK/frames.log"; then
  echo "✓ measuring: Metal has every call the watch wants"; else echo "✗ measuring:"; grep nightforge-frames "$WORK/frames.log" || true; failed=1; fi
if grep -Eq '^\[nightforge-frames\] game.exe: at [0-9]+ 3 s, .* asked [1-9][0-9]* times, 1% within [0-9]+, 99% within [0-9]+, 99.9% within [0-9]+, longest gap [0-9]+ ms, seen after [0-9]+ to [0-9]+ ms, waited [0-9.]+ ms a frame, at most [0-9]+ ms, made ready in [0-9.]+ ms a frame, memory: graphics [1-9][0-9]* MB of [0-9]+, process [1-9][0-9]*, free [1-9][0-9]*, back from the disk [0-9]+, out to it [0-9]+ MB$' "$WORK/frames.log"; then
  echo "✓ … and its line comes for what the game asked for, shown or not"; else echo "✗ no line of what the game asked for:"; grep nightforge-frames "$WORK/frames.log" || true; failed=1; fi
# The 10-bit picture blue first, before the window shows: only with D3DMetal in the process (a framework of its name, empty as
# it is), the marker of the game's start and the permit's word. Three at once: nobody asks for the display here.
mkdir -p "$WORK/D3DMetal.framework"
echo 'int nightforge_test_stand_in;' | clang -arch x86_64 -mmacosx-version-min=13.0 -x c -dynamiclib -o "$WORK/D3DMetal.framework/D3DMetal" -
printf '0\nC:\\Games\\Test Game\n' > "$FOLDER/d3dmetal-pace"
printf '18\nC:\\Games\\Test Game\n' > "$FOLDER/play-permit"
play "$WORK/other-way" "$GAME" HOST_PICTURE=1 NIGHTFORGE_D3DMETAL_PACE=1 &
play "$WORK/direct" "$GAME" HOST_PICTURE=1 HOST_LOADS="$WORK/D3DMetal.framework/D3DMetal" NIGHTFORGE_D3DMETAL_PACE=1 &
play "$WORK/unmarked" "$GAME" HOST_PICTURE=1 HOST_LOADS="$WORK/D3DMetal.framework/D3DMetal" &
wait
printf '2\nC:\\Games\\Test Game\n' > "$FOLDER/play-permit"
play "$WORK/way-out" "$GAME" HOST_PICTURE=1 HOST_LOADS="$WORK/D3DMetal.framework/D3DMetal" NIGHTFORGE_D3DMETAL_PACE=1
picture() { grep -oE '^\[nightforge-display\] game.exe: at [0-9]+ .* format [0-9]+ .* space [^ ]+ sync 1 pictures [23] transaction 0 scale [0-9.]+ of [0-9.]+$' "$WORK/$1.log" | grep -oE 'format [0-9]+|space [^ ]+' | sort -u | tr '\n' ' ' || true; }
same "how the picture reaches the screen; without D3DMetal it stays as it is" "$(picture other-way)" "format 90 space SRGB "
same "with D3DMetal: blue first, its colour space stays" "$(picture direct)" "format 94 space SRGB "
same "… said once in the log" "$(grep -c 'the 10-bit picture blue first' "$WORK/direct.log" || true)" 1
same "D3DMetal in a process Nightforge didn't mark: as it is" "$(picture unmarked)" "format 90 space SRGB "
same "the permit without it (the way out): as it is" "$(picture way-out)" "format 90 space SRGB "
rm "$FOLDER/play-permit"
play "$WORK/without" "$GAME"
same "no permit (an anti-cheat): asked, and nothing happens" "$(tr '\n' '|' < "$WORK/without")" "up|no line, hud -|"
exit $failed
