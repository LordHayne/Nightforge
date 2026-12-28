#!/bin/bash
# Checks how "Discover" asks the stores: spacing, pauses, kept lists, a running game, a store that fails (no network):
# tests/DiscoverModelTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program and its settings go with it
OUT="$WORK/discover-model-test"
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$OUT" $SOURCES tests/Shared/TestDefaults.swift tests/DiscoverModelTest/main.swift
"$OUT"
