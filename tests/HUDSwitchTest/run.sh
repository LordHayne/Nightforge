#!/bin/bash
# The performance HUD switched while a game runs: the rules (which way shows it at once), the card in the controller
# menu, the game's environment, and Nightforge's ask against our DXMT's real code – nightforge_hud.h taken straight
# out of the patch and run as its own program (x86_64 where Rosetta is there, as Wine is):
# tests/HUDSwitchTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the programs and their settings go with it
PATCH=engine/patches/dxmt-0.80-hud-toggle.patch

# The patch's own header, the code that decides.
sed -n '/^+++ b\/src\/winemetal\/unix\/nightforge_hud.h/,/^diff --git/p' "$PATCH" | grep '^+' | grep -v '^+++' | sed 's/^+//' > "$WORK/nightforge_hud.h"
grep -q nightforge_hud_poll "$WORK/nightforge_hud.h"

if arch -x86_64 /usr/bin/true 2>/dev/null; then ARCH=(-arch x86_64); RUN=(arch -x86_64); else ARCH=(); RUN=(); fi
clang "${ARCH[@]}" -mmacosx-version-min=11.0 -Wall -Wextra -Werror -I"$WORK" -o "$WORK/stand-in" tests/HUDSwitchTest/standin.c
"${RUN[@]}" "$WORK/stand-in" --rules

SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$WORK/hud-switch-test" $SOURCES tests/Shared/TestDefaults.swift tests/HUDSwitchTest/main.swift
"$WORK/hud-switch-test" "$WORK/stand-in" "$PATCH" "${RUN[*]:-}"
