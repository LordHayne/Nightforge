#!/bin/zsh
# VR prototype (stage 1, docs/recherche/vr-prototyp.md): runs TrailBridge VR's OpenXR runtime and
# streamer on Nightforge's winecx with DXMT built by engine/vr/build-dxmt-vr.sh. Nothing of this ships.
#
#   engine/vr/vr-test.sh prepare           copy of winecx with the VR DXMT, own prefix, runtime registered
#   engine/vr/vr-test.sh pixel             D3D11 texture → IOSurface → native process, pixel by pixel
#   engine/vr/vr-test.sh selftest [n]      OpenXR frames → control socket → streamer → H.264 encoder
#   engine/vr/vr-test.sh install-client    ALVR client 20.14.1 onto the Quest over adb (the owner's OK first)
#   engine/vr/vr-test.sh headset [wired|wireless] [streamer options…]
#                                          Khronos hello_xr → runtime → streamer → ALVR client in the headset
#
# Everything lives in $NF_VR (default ~/Library/Caches/nightforge-vr): the sources (src/), the runtime
# build (runtime-build/), a copy of winecx (winecx-4.7.3/) and the prefix (prefix/). Nightforge's own
# engine, prefix and Steam are only read, never changed.
set -euo pipefail

VR=${NF_VR:-$HOME/Library/Caches/nightforge-vr}
ENGINE_SOURCE="$HOME/Library/Application Support/Nightforge/Components/winecx/4.7.3"
ENGINE=$VR/winecx-4.7.3
WINE_ROOT=$ENGINE/Libraries/Wine
WINE=$WINE_ROOT/bin/wine
PREFIX=$VR/prefix
DXMT=${NF_VR_DXMT:-$HOME/Library/Caches/nightforge-dxmt-build/out/vr}
RUNTIME=$VR/runtime-build/bin
TRAILBRIDGE=$VR/src/trailbridge
STREAMER=$TRAILBRIDGE/streamer/.build/release/basalt-streamer
PROBES=$VR/probe
LOGS=$VR/logs
mkdir -p "$PROBES" "$LOGS"

export WINEPREFIX=$PREFIX WINEARCH=win64 WINEDEBUG=${WINEDEBUG:--all} MVK_CONFIG_LOG_LEVEL=0
# As Nightforge starts a DXMT game on winecx (Engine.layerOverrides): DXMT's DLLs as natives in the prefix.
export WINEDLLOVERRIDES="dxgi,d3d11,d3d10core=n;mscoree,mshtml="
win_path() { print -r -- "Z:${1//\//\\}"; }

stop_wine() { "$WINE_ROOT/bin/wineserver" -k > /dev/null 2>&1 || true; }

prepare() {
  [[ -f $DXMT/x86_64-unix/winemetal.so ]] || { print -u2 "No VR DXMT at $DXMT: run engine/vr/build-dxmt-vr.sh"; exit 1; }
  [[ -f $RUNTIME/basalt_openxr.dll ]] || { print -u2 "No runtime at $RUNTIME (see docs/recherche/vr-prototyp.md)"; exit 1; }
  if [[ ! -x $WINE ]]; then
    cp -cR "$ENGINE_SOURCE" "$ENGINE"   # APFS clone: no space taken, the original stays untouched
  fi
  # winemetal belongs to the engine; the Direct3D front ends go into the prefix below.
  cp "$DXMT/x86_64-windows/winemetal.dll" "$WINE_ROOT/lib/wine/x86_64-windows/winemetal.dll"
  cp "$DXMT/x86_64-unix/winemetal.so" "$WINE_ROOT/lib/wine/x86_64-unix/winemetal.so"
  if [[ ! -f $PREFIX/system.reg ]]; then
    mkdir -p "$PREFIX"
    "$WINE" wineboot.exe -u > "$LOGS/wineboot.log" 2>&1
    stop_wine
    # Windows' user folders link into the Mac's home; this prefix gets folders of its own.
    for link in "$PREFIX"/drive_c/users/*/*(N@); do rm "$link"; mkdir "$link"; done
  fi
  # DXMT's DLLs as natives: Wine's "builtin" stamp at 0x40 removed, as Engine.writeAsNative does.
  for dll in d3d11 dxgi d3d10core; do
    /usr/bin/python3 -I -c '
import sys
data = bytearray(open(sys.argv[1], "rb").read())
marker = b"Wine builtin DLL"
if data[0x40:0x40 + len(marker)] == marker: data[0x40:0x40 + len(marker)] = bytes(len(marker))
open(sys.argv[2], "wb").write(data)' "$DXMT/x86_64-windows/$dll.dll" "$PREFIX/drive_c/windows/system32/$dll.dll"
  done
  "$WINE" reg.exe add 'HKLM\Software\Khronos\OpenXR\1' /v ActiveRuntime /t REG_SZ \
    /d "$(win_path "$RUNTIME/basalt_openxr.json")" /f > /dev/null
  for exe in loader_smoke d3d11_runtime_smoke dxmt_iosurface_probe dxmt_iosurface_pixel_source khr_hello_xr_d3d11; do
    cp "$RUNTIME/$exe.exe" "$PROBES/"
  done
  stop_wine
  print "prepared: engine $ENGINE, prefix $PREFIX, DXMT $DXMT"
}

pixel() {
  cc -O2 -framework IOSurface -framework CoreFoundation -I "$TRAILBRIDGE/runtime/tests" \
    -o "$PROBES/iosurface_readback" "$TRAILBRIDGE/runtime/tests/native/iosurface_readback.c"
  local done_file=$PROBES/pixel-done out=$LOGS/pixel-source.log
  rm -f "$done_file" "$out"
  cd "$PROBES"
  DXMT_BASALT_IOSURFACE=1 BASALT_DONE_FILE=$(win_path "$done_file") "$WINE" ./dxmt_iosurface_pixel_source.exe > "$out" 2>&1 &
  local pid=$!
  for _ in {1..300}; do
    grep -q '^BASALT_IOSURFACE_ID=' "$out" 2>/dev/null && break
    kill -0 $pid 2>/dev/null || { cat "$out" >&2; print -u2 "FAIL: the Wine side ended without an IOSurface"; exit 1; }
    sleep 0.1
  done
  local id=$(grep -m1 '^BASALT_IOSURFACE_ID=' "$out" | cut -d= -f2 | tr -d '\r')
  "$PROBES/iosurface_readback" "$id"
  touch "$done_file"
  wait $pid
}

selftest() {
  local frames=${1:-21} control=$PROBES/control-selftest
  rm -f "$control"
  "$STREAMER" runtime-link-selftest --frames "$frames" --timeout 120 --control-file "$control" > "$LOGS/selftest-streamer.log" 2>&1 &
  local pid=$!
  for _ in {1..100}; do [[ -s $control ]] && break; sleep 0.1; done
  cd "$PROBES"
  local smoke=0
  DXMT_BASALT_IOSURFACE=1 BASALT_EXPECT_IOSURFACE=1 BASALT_CONTROL=$(win_path "$control") \
    "$WINE" ./d3d11_runtime_smoke.exe > "$LOGS/selftest-smoke.log" 2>&1 || smoke=$?
  local peer=0
  wait $pid || peer=$?
  tail -5 "$LOGS/selftest-streamer.log"
  print "smoke $smoke, streamer $peer"
  (( smoke == 0 && peer == 0 ))
}

headset() {
  local mode=${1:-wired}
  shift || true
  CONTROL=$PROBES/control-headset STREAMER_PID= HOLD_PID=
  rm -f "$CONTROL"
  cleanup() {
    [[ -n ${STREAMER_PID:-} ]] && kill -INT $STREAMER_PID 2>/dev/null || true
    stop_wine
    [[ -n ${HOLD_PID:-} ]] && kill $HOLD_PID 2>/dev/null || true   # what kept hello_xr's stdin open
    rm -f "$CONTROL" "$PROBES/hello-xr-stdin"
  }
  trap cleanup EXIT INT TERM
  local stamp=$(date +%H%M%S) deadline=$((SECONDS + 600)) attempt=0
  # The Quest sends tracking only while it is worn; the streamer gives up after a few handshakes
  # without it. Start it again until the headset is on, for up to ten minutes.
  print "waiting for the headset (worn, ALVR in front, StreamReady and tracking)…"
  while [[ ! -s $CONTROL ]] && (( SECONDS < deadline )); do
    attempt=$((attempt + 1))
    "$STREAMER" --$mode --runtime "$CONTROL" "$@" >> "$LOGS/headset-streamer-$stamp.log" 2>&1 &
    STREAMER_PID=$!
    while [[ ! -s $CONTROL ]] && kill -0 $STREAMER_PID 2>/dev/null; do sleep 0.1; done
    [[ -s $CONTROL ]] || { print "streamer run $attempt ended without the headset; starting again"; sleep 2; }
  done
  [[ -s $CONTROL ]] || { print -u2 "FAIL: no headset session within 10 minutes"; exit 1; }
  local control=$CONTROL
  cd "$PROBES"
  # hello_xr waits on stdin for its exit; a FIFO held open by a sleep keeps it from ending at once
  # (a pipe from sleep would keep the shell waiting after hello_xr is gone; cleanup ends the sleep).
  # The runtime writes every frame's timings (wait, begin, end, GPU, handed to the streamer) to the
  # trace. Ctrl-C ends the run, or the left controller's menu button if it reaches hello_xr.
  local stdin=$PROBES/hello-xr-stdin
  rm -f "$stdin"; mkfifo "$stdin"
  sleep 86400 > "$stdin" &
  HOLD_PID=$!
  DXMT_BASALT_IOSURFACE=1 BASALT_CONTROL=$(win_path "$control") \
    BASALT_FRAME_TRACE=$(win_path "$LOGS/frame-trace-$stamp.csv") \
    "$WINE" ./khr_hello_xr_d3d11.exe --graphics D3D11 --space Local --verbose \
    < "$stdin" > "$LOGS/headset-hello-xr-$stamp.log" 2>&1
}

# ALVR's client 20.14.1 from its GitHub release, checked against the digest GitHub lists for it.
install_client() {
  local apk=$VR/alvr-client-20.14.1/alvr_client_android.apk
  print "be68feeb02665e3d69f1cdbcabf38ea4d15c42868a7ec6b5e698dbefee4e4e36  $apk" | shasum -a 256 -c -
  adb install -r "$apk"
}

case ${1:-} in
  prepare) prepare ;;
  pixel) pixel ;;
  selftest) shift; selftest "$@" ;;
  headset) shift; headset "$@" ;;
  install-client) install_client ;;
  *) sed -n '2,13p' "$0"; exit 2 ;;
esac
