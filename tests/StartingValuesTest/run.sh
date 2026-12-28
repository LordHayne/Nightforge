#!/bin/bash
# Checks a profile's starting values for a game's own settings file (StartingValues, iniSettings with "once"):
# written once before the first start, never over a player's choice, only on the Mac they are meant for.
# In throwaway folders; profiles/mac.json's entry for God of War Ragnarök is read, no game folder.
# tests/StartingValuesTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program and its folders go with it
OUT="$WORK/test-program"
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$OUT" $SOURCES tests/Shared/TestDefaults.swift tests/StartingValuesTest/main.swift
"$OUT" profiles/mac.json
