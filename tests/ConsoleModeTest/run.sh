#!/bin/bash
# Checks console mode's rules: tests/ConsoleModeTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program goes with it
swiftc -parse-as-library -o "$WORK/test" Sources/Nightforge/ConsoleMode.swift Sources/Nightforge/ConsoleFront.swift tests/Shared/TestDefaults.swift tests/ConsoleModeTest/main.swift
"$WORK/test"
