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
same() { if [ "$2" = "$3" ]; then echo "✓ $1"; else echo "✗ $1: expected \"$3\", got \"$2\""; failed=1; fi; }

clang -O2 -Wall -Wextra -Werror -framework CoreGraphics -I wrapper -o "$WORK/rules" tests/GameWindowTest/rules.c \
  wrapper/one-screen.c wrapper/play-permit.c wrapper/d3dmetal-pace-rules.c wrapper/frame-times.c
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
for source in wrapper/play-permit.c wrapper/game-window.m wrapper/one-screen.c wrapper/frame-watch.m wrapper/frame-times.c; do
  case "$line" in *" $source"*) ;; *) echo "✗ build.sh doesn't build $source into hide-steam-dock.dylib"; exit 1 ;; esac
done
NAME="io.github.lordhayne.nightforge.hud-test.$$"
eval "$(echo "$line" | sed -e "s|-o \"\$OUT/Contents/Resources/hide-steam-dock.dylib\"|-o \"\$WORK/hide-steam-dock.dylib\" -DNIGHTFORGE_HUD_NAME='\"$NAME\"' -DNIGHTFORGE_FRAME_LINE_SECONDS=3|")"
clang -arch x86_64 -fobjc-arc -mmacosx-version-min=13.0 -O2 -Wall -framework AppKit -framework Metal -framework QuartzCore \
  -o "$WORK/host" tests/GameWindowTest/host.m

# play <file> <program name> [VAR=value …]: the window for 7 s; the display asked for at 2 s and away again at 5 s.
play() {
  local out="$1" program="$2"
  shift 2
  (env -i HOME="$HOME_DIR" PATH="/usr/bin:/bin" LIBRARY="$WORK/hide-steam-dock.dylib" "$@" \
    /bin/bash -c 'export DYLD_INSERT_LIBRARIES="$LIBRARY"; exec -a "$0" "$1" 7' "$program" "$WORK/host") > "$out" 2> "$out.log" &
  local host=$!
  sleep 2; notifyutil -s "$NAME" 1 -p "$NAME" > /dev/null
  sleep 3; notifyutil -s "$NAME" 2 -p "$NAME" > /dev/null
  wait "$host" || true
}
printf '1\nC:\\Games\\Test Game\n' > "$FOLDER/play-permit"
play "$WORK/line" "$GAME"
if grep -qx no-metal "$WORK/line"; then echo "– no Metal here: the window skipped"; exit $failed; fi
if grep -Eq '^line [1-9][0-9]* FPS$' "$WORK/line"; then echo "✓ started without Apple's display: Nightforge's line, with a rate"; else echo "✗ no line with a rate:"; cat "$WORK/line"; failed=1; fi
same "… and it goes again" "$(tail -1 "$WORK/line")" "no line, hud -"
play "$WORK/hud" "$GAME" MTL_HUD_ENABLED=1
same "started with it: hidden and never a line of Nightforge's" "$(grep -c '^line' "$WORK/hud" || true) $(tail -1 "$WORK/hud")" "0 no line, hud disabled"
printf '8\nC:\\Games\\Test Game\n' > "$FOLDER/play-permit"
play "$WORK/frames" "$GAME"
if grep -q '^\[nightforge-frames\] game.exe: at [0-9]* watching, 5 of 5 calls that build shaders$' "$WORK/frames.log"; then
  echo "✓ measuring: Metal has every call the watch wants"; else echo "✗ measuring:"; grep nightforge-frames "$WORK/frames.log" || true; failed=1; fi
if grep -Eq '^\[nightforge-frames\] game.exe: at [0-9]+ 3 s, .* asked [1-9][0-9]* times, 99% within [0-9]+, 99.9% within [0-9]+, longest gap [0-9]+ ms, waited [0-9.]+ ms a frame, at most [0-9]+ ms$' "$WORK/frames.log"; then
  echo "✓ … and its line comes for what the game asked for, shown or not"; else echo "✗ no line of what the game asked for:"; grep nightforge-frames "$WORK/frames.log" || true; failed=1; fi
# Everything of the two tries but D3DMetal: a game on another way keeps its colour space and format.
printf '50\nC:\\Games\\Test Game\n' > "$FOLDER/play-permit"
play "$WORK/look" "$GAME" HOST_PICTURE=1
if grep -Eq '^\[nightforge-display\] game.exe: at [0-9]+ .* format 90 .* space SRGB sync 1 pictures [23] transaction 0 scale [0-9.]+ of [0-9.]+$' "$WORK/look.log"; then
  echo "✓ how the picture reaches the screen, with its format and colour space; without D3DMetal both stay"; else echo "✗ the look:"; grep nightforge-display "$WORK/look.log" || true; failed=1; fi
# With a framework of its name in the process, empty as it is, both tries take hold.
mkdir -p "$WORK/D3DMetal.framework"
echo 'int nightforge_test_stand_in;' | clang -arch x86_64 -mmacosx-version-min=13.0 -x c -dynamiclib -o "$WORK/D3DMetal.framework/D3DMetal" -
play "$WORK/tries" "$GAME" HOST_PICTURE=1 HOST_LOADS="$WORK/D3DMetal.framework/D3DMetal"
if grep -Eq '^\[nightforge-display\] game.exe: at [0-9]+ .* format 94 .* space none ' "$WORK/tries.log"; then
  echo "✓ with D3DMetal: blue first, and no colour space"; else echo "✗ the tries:"; grep nightforge-display "$WORK/tries.log" || true; failed=1; fi
rm "$FOLDER/play-permit"
play "$WORK/without" "$GAME"
same "no permit (an anti-cheat): asked, and nothing happens" "$(tr '\n' '|' < "$WORK/without")" "up|no line, hud -|"
exit $failed
