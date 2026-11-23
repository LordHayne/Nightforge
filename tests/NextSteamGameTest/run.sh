#!/bin/bash
# Checks whose settings a background Steam takes in console mode (NextSteamGame) and Steam's class of service behind its
# test switch (SteamQoS): tests/NextSteamGameTest/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT  # the test program and its settings go with it
swiftc -parse-as-library -o "$WORK/test" Sources/Nightforge/NextSteamGame.swift Sources/Nightforge/SteamQoS.swift \
  tests/Shared/TestDefaults.swift tests/NextSteamGameTest/main.swift
"$WORK/test"
