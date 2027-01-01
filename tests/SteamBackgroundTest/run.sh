#!/bin/bash
# Checks what the background Steam keeps from Nightforge: hide-steam-dock.dylib in the data folder
# (DockHider) and the Guide button's setting in localconfig.vdf (SteamGuideButton):
# tests/SteamBackgroundTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program goes with it
OUT="$WORK/steam-background-test"
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$OUT" $SOURCES tests/Shared/FakeProcesses.swift tests/SteamBackgroundTest/main.swift
"$OUT"

# Steam's tray icon: the library hides the menu bar item winemac makes of it, a game's stays (three
# Steam icons at once on 27.10.). x86_64 like Wine, so it needs Rosetta – and a menu bar.
if ! /usr/bin/arch -x86_64 /usr/bin/true 2>/dev/null; then
  echo "– Steam's tray icon: skipped, no Rosetta"
  exit 0
fi
PROBE="nightforge-tray-probe"
# The hidden item's state goes into the probe's own defaults, by the probe's name.
trap 'rm -rf "$WORK"; defaults delete "$PROBE" >/dev/null 2>&1 || true; rm -f "$HOME/Library/Preferences/$PROBE.plist"' EXIT
clang -arch x86_64 -mmacosx-version-min=11.0 -dynamiclib -framework AppKit -Wall \
  -o "$WORK/hide-steam-dock.dylib" wrapper/hide-steam-dock.m
clang -arch x86_64 -mmacosx-version-min=11.0 -fobjc-arc -framework AppKit -Wall \
  -o "$WORK/$PROBE" tests/SteamBackgroundTest/tray-probe.m
as_program() { (DYLD_INSERT_LIBRARIES="$WORK/hide-steam-dock.dylib" exec -a "$1" "$WORK/$PROBE"); }
# A game's Dock icon with its last window (Wukong's 48 s end, 23.11.2026): three probes side by side, 12 s each.
clang -arch x86_64 -mmacosx-version-min=11.0 -fobjc-arc -framework AppKit -Wall \
  -o "$WORK/nightforge-dock-probe" tests/SteamBackgroundTest/dock-probe.m
dock_probe() { (DYLD_INSERT_LIBRARIES="$WORK/hide-steam-dock.dylib" exec -a 'C:\Games\Hades\Hades.exe' "$WORK/nightforge-dock-probe" "$1") > "$WORK/dock-$1"; }
dock_probe ends & dock_probe again & dock_probe closes &
# Wine's desktop asks for the Dock as a game's full screen ends: never an app macOS gives the front to (1.1.2027).
(DYLD_INSERT_LIBRARIES="$WORK/hide-steam-dock.dylib" exec -a 'C:\windows\system32\explorer.exe' "$WORK/nightforge-dock-probe" again) > "$WORK/dock-desktop" &
steam="$(as_program 'C:\Program Files (x86)\Steam\steam.exe')"
game="$(as_program 'C:\Games\Hades\Hades.exe')"
explorer="$(as_program 'C:\windows\system32\explorer.exe')"
if [ "$steam" = "no item" ] || [ "$game" = "no item" ]; then
  echo "– Steam's tray icon and a game's Dock icon: skipped, no menu bar here"
  wait
  exit 0
fi
failed=0
[ "$steam" = "hidden nightforge.steam-tray.0" ] || { echo "✗ Steam's tray icon should be hidden, under its own name: $steam"; failed=1; }
[ "$game" = "shown Item-0" ] || { echo "✗ a game's tray icon should stay as it is: $game"; failed=1; }
[ "$explorer" = "hidden nightforge.steam-tray.0" ] || { echo "✗ explorer.exe makes the item of a tray icon: it should be hidden: $explorer"; failed=1; }
[ $failed = 0 ] && echo "✓ Steam's tray icon (made in explorer.exe) stays out of the menu bar, a game's own process keeps its"
wait
for want in "ends accessory" "again regular" "closes accessory" "desktop accessory"; do
  mode="${want% *}"; got="$(cat "$WORK/dock-$mode" 2>/dev/null || true)"
  [ "$got" = "${want#* }" ] || { echo "✗ a game's Dock icon, window $mode: ${want#* } wanted, $got seen"; failed=1; }
done
[ $failed = 0 ] && echo "✓ a game's Dock icon goes with its last window, a window shown again keeps it"
exit $failed
