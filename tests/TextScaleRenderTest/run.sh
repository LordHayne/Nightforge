#!/bin/bash
# Draws the game's options with "Advanced" open, Settings and the library at 1920 × 1080 in every text size
# (1, 1.18, the TV's two) without starting Nightforge, and checks that nothing reaches past its dialog.
# The pictures go to $NIGHTFORGE_RENDER_OUT when it's set (a folder outside the repository), else nowhere:
# tests/TextScaleRenderTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program goes with it
OUT="$WORK/text-scale-render-test"
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$OUT" $SOURCES tests/Shared/TestDrives.swift tests/Shared/TestDefaults.swift tests/Shared/ModelWorld.swift tests/Shared/Drawing.swift tests/TextScaleRenderTest/main.swift
mkdir -p "$WORK/home"
env HOME="$WORK/home" CFFIXED_USER_HOME="$WORK/home" "$OUT"
