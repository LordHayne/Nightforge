#!/bin/bash
# Reads installed games and prints what their files say (GameKind) and the first way the way rules predict, so that the
# measure (tests/StartGuessTest) can be fed with more games (docs/ENTWURF-SMARTER-START.md, package 4, live block H7):
#   tests/StartGuessProbe/run.sh [--json] [--launch] [--time] [folder ...]
# A folder is a library whose sub-folders are games (…/steamapps/common, "Epic Games", "GOG Games"), or a place that holds
# one: it is searched for steamapps/common and the like. With none given: /Volumes/Games if mounted and the Steam and
# Nightforge folders of this Mac. Only reads; nothing is started. Not a series: scripts/run-tests.sh runs tests/*Test only.
# Output without personal paths: the game's folder name, never a path. --json: entries for tests/StartGuessTest/fixtures.
# To hold the measure's fixtures against it (features the app no longer reads, a first way nothing documents):
#   tests/StartGuessProbe/run.sh --json --launch <library folders> > probe.json && tests/StartGuessProbe/drift.py probe.json
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
OUT="$WORK/start-guess-probe"
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$OUT" $SOURCES tests/Shared/TestDefaults.swift tests/StartGuessProbe/main.swift
"$OUT" "$@"
