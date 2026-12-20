#!/bin/bash
# Whether self-healing arrives: games played Play after Play in a simulated world, with the app's own decisions and a clock
# of the test's (docs/ENTWURF-SMARTER-START.md 2.6). Reads tests/StartGuessTest/fixtures/games.json and
# profiles/way-rules.json; starts no game.
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
OUT="$WORK/start-journey-test"
mkdir -p "$WORK/home"
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$OUT" $SOURCES tests/Shared/TestDefaults.swift tests/StartJourneyTest/World.swift \
  tests/StartJourneyTest/Laws.swift tests/StartJourneyTest/main.swift
env HOME="$WORK/home" CFFIXED_USER_HOME="$WORK/home" "$OUT" tests/StartGuessTest/fixtures/games.json profiles/way-rules.json
