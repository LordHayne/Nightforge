#!/bin/bash
# Prints which shader caches Nightforge would take away on this Mac (ShaderTidy), now, in a day and in eight days:
#   tests/ShaderTidyProbe/run.sh [--four]
# Only reads, with the app's own rule: nothing is deleted, no list is written. --four: as if a game may use an imported
# D3DMetal 4. Not a series: scripts/run-tests.sh runs tests/*Test only.
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program goes with it
OUT="$WORK/shader-tidy-probe"
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$OUT" $SOURCES tests/ShaderTidyProbe/main.swift
"$OUT" "$@"
