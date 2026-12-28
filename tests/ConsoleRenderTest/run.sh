#!/bin/bash
# Draws console mode's home page, library and opening on a made-up Mac without starting Nightforge, and checks that the
# opening's N lands on the header's, that nothing runs off the screen (TV, MacBook, larger text) and what the shelves do.
# Pictures: $NIGHTFORGE_RENDER_OUT (a folder outside the repository), if set: tests/ConsoleRenderTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program goes with it
OUT="$WORK/console-render-test"
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$OUT" $SOURCES tests/Shared/TestDrives.swift tests/Shared/TestDefaults.swift tests/Shared/ModelWorld.swift tests/ConsoleRenderTest/main.swift
mkdir -p "$WORK/home"
env HOME="$WORK/home" CFFIXED_USER_HOME="$WORK/home" "$OUT"
