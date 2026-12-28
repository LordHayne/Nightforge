#!/bin/bash
# How often what Nightforge knows before a first start picks the way a game runs on: the measure for every way rule
# (docs/ENTWURF-SMARTER-START.md). Reads tests/StartGuessTest/fixtures (games.json, blind.json), profiles/way-rules.json
# and profiles/mac.json, no game folder.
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
env HOME="$WORK/home" CFFIXED_USER_HOME="$WORK/home" "$OUT" tests/StartGuessTest/fixtures/games.json profiles/way-rules.json \
  tests/StartGuessTest/fixtures/blind.json profiles/mac.json tests/StartGuessTest/fixtures/remedy-features.json
