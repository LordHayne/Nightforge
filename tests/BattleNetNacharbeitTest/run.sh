#!/bin/bash
# Checks the Battle.net follow-up (0.3.8): the stage that follows Blizzard's window, the free games' cards, the first download:
# tests/BattleNetNacharbeitTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program and its home go with it
OUT="$WORK/battlenet-nacharbeit-test"
# The whole app except its entry point, plus the test driver.
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$OUT" $SOURCES tests/Shared/TestDefaults.swift tests/BattleNetNacharbeitTest/main.swift
"$OUT" "$@"
