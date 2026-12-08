#!/bin/bash
# Checks when a plugged-in drive gets the "Prepare for Games" hint, that preparing makes one folder and nothing else, and what the connection says about speed. No real drive, no mounted image:
# tests/DrivePrepareTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program goes with it
OUT="$WORK/drive-prepare-test"
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$OUT" $SOURCES tests/Shared/TestDefaults.swift tests/DrivePrepareTest/main.swift
"$OUT"
