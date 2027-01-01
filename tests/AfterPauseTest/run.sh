#!/bin/bash
# The waits a pause leaves asleep (wrapper/after-pause.c, part of hide-steam-dock.dylib): the rule on made-up threads, then the
# library built with build.sh's own line, in an x86_64 program whose threads wait as Wine's do. It is stopped, gets a signal and
# runs on, as a game under the overlay does. Without the library's help the signal has to stay lost, or this proves nothing.
# tests/AfterPauseTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

line="$(sed -e ':a' -e '/\\$/N; s/\\\n//; ta' build.sh | grep '^clang .*/hide-steam-dock.dylib')"
for source in wrapper/after-pause.c wrapper/play-permit.c; do
  case "$line" in *" $source"*) ;; *) echo "✗ build.sh doesn't build $source into hide-steam-dock.dylib"; exit 1 ;; esac
done
if ! /usr/bin/arch -x86_64 /usr/bin/true 2>/dev/null; then
  echo "– the waits after a pause: skipped, no Rosetta"
  exit 0
fi
eval "$(echo "$line" | sed -e "s|-o \"\$OUT/Contents/Resources/hide-steam-dock.dylib\"|-Werror -o \"\$WORK/hide-steam-dock.dylib\"|")"
# The rule comes out of the library itself: its source needs the kernel's calls beside it.
clang -arch x86_64 -mmacosx-version-min=11.0 -O2 -Wall -Wextra -Werror -I wrapper -o "$WORK/rules" tests/AfterPauseTest/rules.c "$WORK/hide-steam-dock.dylib"
"$WORK/rules"
clang -arch x86_64 -mmacosx-version-min=11.0 -O2 -Wall -Werror -dynamiclib -install_name "$WORK/ntdll.so" -o "$WORK/ntdll.so" tests/AfterPauseTest/ntdll.c
clang -arch x86_64 -mmacosx-version-min=11.0 -O2 -Wall -Werror -o "$WORK/probe" tests/AfterPauseTest/probe.c "$WORK/ntdll.so"
FOLDER="$WORK/home/Library/Application Support/Nightforge"
mkdir -p "$FOLDER"
GAME='C:\Games\Test Game\bin\game.exe'

failed=0
# run <what> <expected> <log lines, a number or "some"> <program as argv[0], or "loader"> <probe's arguments …>
run() {
  local what="$1" expected="$2" wanted="$3" program="$4" got lines try
  shift 4
  for try in 1 2 3 4 5; do
    got="$( (env -i HOME="$WORK/home" PATH="/usr/bin:/bin" LIBRARY="$WORK/hide-steam-dock.dylib" \
            /bin/bash -c 'export DYLD_INSERT_LIBRARIES="$LIBRARY"; exec -a "$0" "$@"' "$program" "$WORK/probe" "$@") 2> "$WORK/stderr")" || got="crashed ($?)"
    lines="$(grep -c "Runs on after a pause" "$WORK/stderr" || true)"
    # On a busy machine macOS now and then ends the one wait by itself as the program runs on (1.1.2027: GitHub, and here 24 of
    # 810 runs without the library). That says nothing about the library, so once more. It wakes all of them and writes a line.
    [ "$expected" = "$UNTOUCHED" ] && [ "$got" = "$BY_ITSELF" ] && [ "$lines" = 0 ] || break
  done
  [ "$got" = "$expected" ] || { echo "✗ $what: expected \"$expected\", got \"$got\""; failed=1; }
  if [ "$wanted" = some ]; then [ "$lines" -ge 1 ] || { echo "✗ $what: no line in the log"; failed=1; }
  else [ "$lines" = "$wanted" ] || { echo "✗ $what: $lines log lines, expected $wanted"; failed=1; }; fi
}
permit() { printf '%s\nC:\\Games\\Test Game\n' "$1" > "$FOLDER/play-permit"; }
# What the probe has without the library: GitHub's machines hand on a signal they ignore (1.1.2027), and that is none of ours.
SIGNALS="$("$WORK/probe" signals)"
HELPED="signal heard, waits asked again, other waits left alone, handlers $SIGNALS, sums right"
UNTOUCHED="signal lost, waits left alone, other waits left alone, handlers $SIGNALS, sums right"
BY_ITSELF="signal heard, waits some asked again, other waits left alone, handlers $SIGNALS, sums right"

rm -f "$FOLDER/play-permit"
run "no permit (a game with an anti-cheat)" "$UNTOUCHED" 0 "$GAME" pause
permit 127
run "a permit without this part" "$UNTOUCHED" 0 "$GAME" pause
permit 129
run "another game than the permit's" "$UNTOUCHED" 0 'C:\Games\Other\game.exe' pause
run "a pause" "$HELPED" 1 "$GAME" pause
grep -q "woken (game.exe)" "$WORK/stderr" || { echo "✗ the log line doesn't name the program: $(cat "$WORK/stderr")"; failed=1; }
run "a SIGCONT without a pause before it" "$HELPED" 1 "$GAME" stray
run "50 pauses in quick succession" "$HELPED" some "$GAME" often 50
if [ $failed = 0 ]; then echo "✓ the library: after a pause the kept signal arrives, only with the permit, without a signal or a handler of its own"; fi
exit $failed
