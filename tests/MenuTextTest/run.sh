#!/bin/bash
# Draws Nightforge's menu in a game, a game's quick menu and the update list in every text size, in German and English,
# without starting Nightforge, and checks that no button's words are cut off. The pictures go to $NIGHTFORGE_RENDER_OUT
# when it's set (a folder outside the repository), else nowhere: tests/MenuTextTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program goes with it
OUT="$WORK/menu-text-test"
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$OUT" $SOURCES tests/Shared/TestDrives.swift tests/Shared/TestDefaults.swift tests/Shared/ModelWorld.swift tests/Shared/Drawing.swift tests/MenuTextTest/main.swift
mkdir -p "$WORK/home"
env HOME="$WORK/home" CFFIXED_USER_HOME="$WORK/home" "$OUT"
