#!/bin/bash
# Probe: are the GPU timestamps right that a game's dynamic resolution goes by? No window, no game, no Steam.
#   run.sh <work folder> d3d12|d3d11|dxmt [base loops] [frames]
# d3d12 and d3d11 run on D3DMetal, dxmt runs the Direct3D 11 program on DXMT. The work folder gets a prefix of its own,
# never Nightforge's; the installed engine is only read and run. ENGINE=<Wine folder> takes another one.
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "${1:?work folder}"; cd "$1"; WORK="$PWD"; WAY="${2:?d3d12, d3d11 or dxmt}"
PARTS="$HOME/Library/Application Support/Nightforge/Components"
W="${ENGINE:-$PARTS/winecx/4.7.3/Libraries/Wine}"; DXMT="${DXMT:-$PARTS/graphics/11.18-dxmt0.80-23/graphics}"
export WINEPREFIX="$WORK/prefix" WINEMSYNC=1 WINEDEBUG="${WINEDEBUG:--all}" ROSETTA_ADVERTISE_AVX=1
if [ ! -d "$WINEPREFIX/drive_c/windows/system32" ]; then
    WINEDLLOVERRIDES="mscoree,mshtml=" "$W/bin/wine" wineboot -i > /dev/null 2>&1; "$W/bin/wineserver" -w
fi
# DXMT's DLLs lie beside a copy of the program, without the builtin marker, or Wine takes D3DMetal's of the same name.
mkdir -p bin/d3dmetal bin/dxmt
for f in d3d11 dxgi d3d10core; do
    [ -f "bin/dxmt/$f.dll" ] || python3 - "$DXMT/x86_64-windows/$f.dll" "bin/dxmt/$f.dll" <<'PY'
import sys
data = bytearray(open(sys.argv[1], "rb").read())
at = data.find(b"Wine builtin DLL", 0, 1024)
if at >= 0: data[at:at + 16] = bytes(16)
open(sys.argv[2], "wb").write(data)
PY
done
for p in time12 time11; do
    if [ ! -f "bin/d3dmetal/$p.exe" ] || [ "$HERE/$p.cpp" -nt "bin/d3dmetal/$p.exe" ] || [ "$HERE/common.h" -nt "bin/d3dmetal/$p.exe" ]; then
        x86_64-w64-mingw32-g++ -O2 -static -Wall -Wno-missing-field-initializers -Wno-misleading-indentation -o "bin/d3dmetal/$p.exe" "$HERE/$p.cpp" -lwinmm
    fi
    cp "bin/d3dmetal/$p.exe" bin/dxmt/
done
OFF="mscoree,mshtml="
case "$WAY" in
    d3d12) cd bin/d3dmetal; PROGRAM=time12.exe; export WINEDLLOVERRIDES="$OFF;dxgi,d3d11,d3d12,d3d12core,nvapi64=b" CX_APPLEGPTK_LIBD3DSHARED_PATH="$W/lib/external/libd3dshared.dylib" ;;
    d3d11) cd bin/d3dmetal; PROGRAM=time11.exe; export WINEDLLOVERRIDES="$OFF;dxgi,d3d11,d3d12,d3d12core,nvapi64=b" CX_APPLEGPTK_LIBD3DSHARED_PATH="$W/lib/external/libd3dshared.dylib" ;;
    dxmt) cd bin/dxmt; PROGRAM=time11.exe; export WINEDLLOVERRIDES="$OFF;dxgi,d3d11,d3d10core=n" ;;
    *) echo "d3d12, d3d11 or dxmt"; exit 1 ;;
esac
echo "== $WAY, $(sysctl -n machdep.cpu.brand_string), macOS $(sw_vers -productVersion)"
"$W/bin/wine" "$PROGRAM" "${3:-64}" "${4:-40}" 2> "$WORK/$WAY.err" & P=$!
for _ in $(seq $((${LIMIT:-90} * 5))); do kill -0 $P 2> /dev/null || break; sleep 0.2; done
kill $P 2> /dev/null && echo "out of time"; wait $P || echo "exit $?"
[ -n "${KEEP:-}" ] || "$W/bin/wineserver" -k || true
