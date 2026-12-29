#!/bin/bash
# Draws the picture behind console mode's pages (ConsoleBackdrop) on a made-up Mac without starting Nightforge, goes from
# game to game and checks that nothing on the way is darker than the darker of the two: tests/ConsoleBackdropTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program goes with it
OUT="$WORK/console-backdrop-test"
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$OUT" $SOURCES tests/Shared/TestDrives.swift tests/Shared/TestDefaults.swift tests/Shared/ModelWorld.swift tests/ConsoleBackdropTest/main.swift
mkdir -p "$WORK/home"
env HOME="$WORK/home" CFFIXED_USER_HOME="$WORK/home" "$OUT"
