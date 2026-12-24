#!/bin/bash
# Checks the rules of console mode's own pages and of its opening: tests/ConsoleSurfaceTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program goes with it
swiftc -parse-as-library -o "$WORK/test" Sources/Nightforge/ConsoleSurface.swift tests/ConsoleSurfaceTest/main.swift
"$WORK/test"
