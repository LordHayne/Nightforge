#!/bin/bash
# How often the files alone pick the way a game runs on: the measure for every rule that picks a way from the
# files (docs/ENTWURF-SMARTER-START.md). Reads only tests/StartGuessTest/fixtures/games.json, no game folder.
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
OUT="$WORK/start-guess-test"
mkdir -p "$WORK/home"
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$OUT" $SOURCES tests/Shared/TestDefaults.swift tests/StartGuessTest/main.swift
env HOME="$WORK/home" CFFIXED_USER_HOME="$WORK/home" "$OUT" tests/StartGuessTest/fixtures/games.json
