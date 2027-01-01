#!/bin/bash
# Checks a crash right after the first picture that only Wine's log tells of (PictureCrash; SOMA, 30.12.2026): whose the line is,
# when an end counts as the game's crash and when it may be the player's or a launcher's, what the way and the record take from
# it, and that the start loop, the watch and the game test ask the one rule: tests/PictureCrashTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program goes with it
OUT="$WORK/picture-crash-test"
mkdir -p "$WORK/home"
# The whole app except its entry point, plus the test driver.
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$OUT" $SOURCES tests/Shared/TestDefaults.swift tests/PictureCrashTest/main.swift
env HOME="$WORK/home" CFFIXED_USER_HOME="$WORK/home" "$OUT"
