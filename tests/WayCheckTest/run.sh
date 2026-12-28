#!/bin/bash
# The look at the graphics ways without a game: what its answers mean, when it runs, and what a failed way changes
# (docs/ENTWURF-SELBSTTEST.md): tests/WayCheckTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program goes with it, and its folder of scratch files
OUT="$WORK/way-check-test"
mkdir -p "$WORK/home"
# The Windows program, where this Mac can build it: as build.sh does, no warning let through.
if command -v x86_64-w64-mingw32-gcc >/dev/null; then
  x86_64-w64-mingw32-gcc -O2 -Wall -Wextra -Werror -mwindows -static -o "$WORK/way-check.exe" wrapper/way-check.c
else
  echo "– building wrapper/way-check.c: skipped, no mingw-w64"
fi
# The whole app except its entry point, plus the test driver.
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$OUT" $SOURCES tests/Shared/TestDefaults.swift tests/WayCheckTest/main.swift
env HOME="$WORK/home" CFFIXED_USER_HOME="$WORK/home" "$OUT"
