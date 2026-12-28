#!/bin/bash
# The line at the foot of Settings and a game's options (RowHint.swift): which row speaks, that every hint fits two
# lines in German and English, and that the foot shows the row in focus. The pictures go to $NIGHTFORGE_RENDER_OUT when
# it's set (a folder outside the repository), else nowhere:
# tests/RowHintTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program goes with it
OUT="$WORK/row-hint-test"
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$OUT" $SOURCES tests/Shared/TestDrives.swift tests/Shared/TestDefaults.swift tests/Shared/ModelWorld.swift tests/Shared/Drawing.swift tests/RowHintTest/main.swift
mkdir -p "$WORK/home"
env HOME="$WORK/home" CFFIXED_USER_HOME="$WORK/home" "$OUT"
