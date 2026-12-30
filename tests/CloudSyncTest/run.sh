#!/bin/bash
# Checks when a save goes to GOG's or Epic's cloud and when one comes from there, without either store: the clouds and the
# programs that speak to them are made up, in throwaway folders and an empty home:
# tests/CloudSyncTest/run.sh
# The same cases with gogdl and legendary themselves: tests/CloudSyncTest/probe.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
DIR="$(mktemp -d)"
trap 'rm -rf "$DIR"' EXIT  # the test program and its home go with it
OUT="$DIR/cloud-sync-test-program"
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$OUT" $SOURCES tests/CloudSyncTest/worlds.swift tests/CloudSyncTest/parts.swift tests/CloudSyncTest/main.swift
mkdir -p "$DIR/cloud-sync-test/tmp"
HOME="$DIR/cloud-sync-test" CFFIXED_USER_HOME="$DIR/cloud-sync-test" TMPDIR="$DIR/cloud-sync-test/tmp/" "$OUT"
