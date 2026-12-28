#!/bin/bash
# Checks what "Discover" reads from the stores' answers, what it asks them, and how it rates and merges games (no network):
# tests/DiscoverStoresTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program and its settings go with it
OUT="$WORK/discover-stores-test"
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$OUT" $SOURCES tests/Shared/TestDefaults.swift tests/DiscoverStoresTest/main.swift
"$OUT"
