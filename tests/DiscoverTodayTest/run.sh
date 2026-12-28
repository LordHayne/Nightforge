#!/bin/bash
# Checks what "Discover" picks for the day, what it says of a game, and where the pad goes on its pages (no window, no network):
# tests/DiscoverTodayTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program and its settings go with it
OUT="$WORK/discover-today-test"
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$OUT" $SOURCES tests/Shared/TestDefaults.swift tests/DiscoverTodayTest/main.swift
"$OUT"
