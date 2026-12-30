#!/bin/bash
# The cases of tests/CloudSyncTest with gogdl and legendary themselves, against a server of its own on 127.0.0.1. Not part of
# the test run: it needs both programs' source in the versions of components/manifest.json, and a Python with their packages.
# Run it before a new gogdl or legendary goes into the manifest.
#   python3 -m venv <env> && <env>/bin/pip install requests filelock pycryptodomex && <env>/bin/pip install --no-deps <legendary>
#   tests/CloudSyncTest/probe.sh <env>/bin/python <gogdl>
set -euo pipefail
cd "$(dirname "$0")/../.."
[ $# = 2 ] || { sed -n '2,7p' "$0"; exit 2; }
# shellcheck source=scripts/sdk-lib.sh
. scripts/sdk-lib.sh && nightforge_pick_sdk
WORK="build/cloud-sync-probe"
mkdir -p "$WORK"
SOURCES=$(ls Sources/Nightforge/*.swift | grep -v '/App.swift$')
# shellcheck disable=SC2086
swiftc -parse-as-library -o "$WORK/program" $SOURCES tests/CloudSyncTest/worlds.swift tests/CloudSyncTest/parts.swift tests/CloudSyncTest/main.swift
python3 tests/CloudSyncTest/probe.py "$1" "$2" "$WORK" "$WORK/program"
