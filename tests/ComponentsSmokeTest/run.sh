#!/bin/bash
# Compiles ComponentStore with the smoke test and runs it from the repo root (no network needed).
set -euo pipefail
cd "$(dirname "$0")/../.."

# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program goes with it
OUT="$WORK/components-smoke"
# The whole app except its entry point, plus the test driver.
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -o "$OUT" $SOURCES tests/ComponentsSmokeTest/main.swift
"$OUT"
