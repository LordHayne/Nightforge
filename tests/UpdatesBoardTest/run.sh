#!/bin/bash
# The ring and the list of the open updates: what loads, waits and came in, how often it redraws, the pad, and that nothing is cut off
# in small windows and large text (the pictures: $NIGHTFORGE_RENDER_OUT, a folder outside the repository): tests/UpdatesBoardTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program goes with it
OUT="$WORK/updates-board-test"
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$OUT" $SOURCES tests/Shared/TestDrives.swift tests/Shared/TestDefaults.swift tests/Shared/ModelWorld.swift tests/UpdatesBoardTest/main.swift
mkdir -p "$WORK/home"
env HOME="$WORK/home" CFFIXED_USER_HOME="$WORK/home" "$OUT"
