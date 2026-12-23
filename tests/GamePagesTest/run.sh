#!/bin/bash
# Checks what happens as a game opens a page in the browser, and draws the line that says so (the pictures:
# $NIGHTFORGE_RENDER_OUT, a folder outside the repository, if set): tests/GamePagesTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program goes with it
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$WORK/test" $SOURCES tests/Shared/TestDefaults.swift tests/GamePagesTest/main.swift
"$WORK/test"
