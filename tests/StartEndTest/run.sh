#!/bin/bash
# Every start on record gets exactly one end (StartEvidence.begin, close, closeLeftOpen): each way out of a start, no
# second end, the closing at Nightforge's start, and that the record's readers count the same before and after it:
# tests/StartEndTest/run.sh. With NIGHTFORGE_EVIDENCE_COPY=<a copy of start-evidence.jsonl in a test folder> the copy
# is closed in place and its readers compared too – never the real record.
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program goes with it
OUT="$WORK/start-end-test"
mkdir -p "$WORK/home"
# The whole app except its entry point, plus the test driver.
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$OUT" $SOURCES tests/Shared/TestDefaults.swift tests/StartEndTest/main.swift
env HOME="$WORK/home" CFFIXED_USER_HOME="$WORK/home" "$OUT"
