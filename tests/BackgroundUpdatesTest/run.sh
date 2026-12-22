#!/bin/bash
# Checks the background updates' planner and runner with a stand-in for legendary and gogdl: tests/BackgroundUpdatesTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program goes with it
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$WORK/test" $SOURCES tests/Shared/TestDefaults.swift tests/BackgroundUpdatesTest/main.swift
"$WORK/test"
