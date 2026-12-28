#!/bin/bash
# Reads Nightforge's pages, sheets and settings the way VoiceOver does, without starting Nightforge, and checks that everything
# to press or to change has a name, and a switch or a choice its state: tests/VoiceOverTest/run.sh. What VoiceOver would find,
# line by line: $NIGHTFORGE_VOICE_OUT (a folder outside the repository), if set.
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program goes with it
OUT="$WORK/voice-over-test"
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$OUT" $SOURCES tests/Shared/TestDrives.swift tests/Shared/TestDefaults.swift tests/Shared/ModelWorld.swift tests/VoiceOverTest/main.swift
mkdir -p "$WORK/home"
env HOME="$WORK/home" CFFIXED_USER_HOME="$WORK/home" "$OUT"
