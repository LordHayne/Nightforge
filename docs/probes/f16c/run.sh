#!/bin/bash
# Probe: does Rosetta run F16C, FMA and AVX2 right and fast, on macOS and in our Wine? And what does a reverb in half
# floats cost of a sound block? Own prefix in the work folder given ($1), never Nightforge's; no Steam, no game.
#   run.sh <work folder>
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
cd "${1:?work folder}"
export SDKROOT="${SDKROOT:-/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk}"
FLAGS="-O2 -ffp-contract=off -mf16c -mavx2 -mfma"
# shellcheck disable=SC2086
clang -arch x86_64 $FLAGS "$HERE/probe.c" -o probe-mac
clang -arch x86_64 -O2 "$HERE/reverb.c" -o reverb
# shellcheck disable=SC2086
x86_64-w64-mingw32-gcc $FLAGS "$HERE/probe.c" -o probe.exe -static
export ROSETTA_ADVERTISE_AVX=1
echo "== macOS"; ./probe-mac
W="$HOME/Library/Application Support/Nightforge/Components/winecx/4.7.3/Libraries/Wine/bin"
export WINEPREFIX="$PWD/prefix" WINEDEBUG=-all WINEDLLOVERRIDES="mscoree,mshtml=" WINEMSYNC=1
mkdir -p prefix
[ -d prefix/drive_c ] || "$W/wine64" wineboot -i > /dev/null 2>&1
cp probe.exe prefix/drive_c/
echo "== Wine"; "$W/wine64" 'C:\probe.exe' 2> /dev/null | tr -d '\r'
"$W/wineserver" -k || true
echo "== reverb"; ./reverb
echo "== without the hint"; env -u ROSETTA_ADVERTISE_AVX ./probe-mac
