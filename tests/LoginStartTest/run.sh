#!/bin/bash
# Checks how a start at login is told apart and what it does, against stand-ins for macOS: tests/LoginStartTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program goes with it
swiftc -parse-as-library -o "$WORK/test" Sources/Nightforge/LoginStart.swift Sources/Nightforge/ConsoleMode.swift \
    tests/Shared/TestDefaults.swift tests/LoginStartTest/main.swift
"$WORK/test"
