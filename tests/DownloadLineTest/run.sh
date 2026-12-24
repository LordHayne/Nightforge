#!/bin/bash
# Checks Epic's and GOG's lines of downloads without either store: what waits (signed out, no network, the drive
# unplugged) keeps its place and starts nothing, what goes wrong is said once, and GOG's library takes in what it can.
# Stand-ins play legendary and gogdl, in an empty home of its own:
# tests/DownloadLineTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
DIR="$(mktemp -d)"
trap 'rm -rf "$DIR"' EXIT  # the test program and its home go with it
OUT="$DIR/download-line-test"
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$OUT" $SOURCES tests/Shared/FakeProcesses.swift tests/Shared/TestDefaults.swift tests/DownloadLineTest/main.swift
mkdir -p "$DIR/home"
HOME="$DIR/home" CFFIXED_USER_HOME="$DIR/home" "$OUT"
