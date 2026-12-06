#!/bin/zsh
# VR prototype (stages 1 and 2, docs/recherche/vr-prototyp.md): runs TrailBridge VR's OpenXR runtime and
# streamer on Nightforge's winecx with DXMT built by engine/vr/build-dxmt-vr.sh. Nothing of this ships.
#
#   engine/vr/vr-test.sh prepare           copy of winecx with the VR DXMT, own prefix, runtime registered
#   engine/vr/vr-test.sh pixel             D3D11 texture → IOSurface → native process, pixel by pixel
#   engine/vr/vr-test.sh selftest [n]      OpenXR frames → control socket → streamer → H.264 encoder
#   engine/vr/vr-test.sh install-client    ALVR client 20.14.1 onto the Quest over adb (the owner's OK first)
#   engine/vr/vr-test.sh headset [wired|wireless] [streamer options…]
#                                          Khronos hello_xr → runtime → streamer → ALVR client in the headset
#   engine/vr/vr-test.sh download <appid> <name> <installdir>
#                                          a game from the library into Nightforge's Steam (next Steam start)
#   engine/vr/vr-test.sh game <selftest|wired|wireless> <appid> <exe> [game arguments…]
#                                          the game in Nightforge's prefix, next to its Steam, in VR
#
# Everything lives in $NF_VR (default ~/Library/Caches/nightforge-vr): the sources (src/), the runtime
# build (runtime-build/), a copy of winecx (winecx-4.7.3/) and the prefix (prefix/). Nightforge's engine
# is only read. Stage 2 (download, game) uses Nightforge's Steam and prefix: a download manifest, and for
# the run of a game the VR Direct3D DLLs next to its .exe, taken away again at the end.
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

# Starts the streamer and waits for its control file. "selftest" needs no headset: the streamer takes
# a few frames and ends (runtime-link-selftest). Otherwise the Quest sends tracking only while it is
# worn, and the streamer gives up after a few handshakes without it: it starts again until the headset
# is on, for up to ten minutes. Sets STREAMER_PID; the log goes to $1.
start_streamer() {
  local log=$1 mode=$2; shift 2
  local deadline=$((SECONDS + 600)) attempt=0
  rm -f "$CONTROL"
  if [[ $mode == selftest ]]; then
    "$STREAMER" runtime-link-selftest --frames ${SELFTEST_FRAMES:-300} --timeout 600 --control-file "$CONTROL" >> "$log" 2>&1 &
    STREAMER_PID=$!
    for _ in {1..100}; do [[ -s $CONTROL ]] && return; sleep 0.1; done
    print -u2 "FAIL: the streamer wrote no control file"; exit 1
  fi
  print "waiting for the headset (worn, ALVR in front, StreamReady and tracking)…"
  while [[ ! -s $CONTROL ]] && (( SECONDS < deadline )); do
    attempt=$((attempt + 1))
    "$STREAMER" --$mode --runtime "$CONTROL" "$@" >> "$log" 2>&1 &
    STREAMER_PID=$!
    while [[ ! -s $CONTROL ]] && kill -0 $STREAMER_PID 2>/dev/null; do sleep 0.1; done
    [[ -s $CONTROL ]] || { print "streamer run $attempt ended without the headset; starting again"; sleep 2; }
  done
  [[ -s $CONTROL ]] || { print -u2 "FAIL: no headset session within 10 minutes"; exit 1; }
}

headset() {
  local mode=${1:-wired}
  shift || true
  CONTROL=$PROBES/control-headset STREAMER_PID= HOLD_PID=
  cleanup() {
    [[ -n ${CLEANED:-} ]] && return; CLEANED=1   # once, whether from EXIT or a signal
    [[ -n ${STREAMER_PID:-} ]] && kill -INT $STREAMER_PID 2>/dev/null || true
    stop_wine
    [[ -n ${HOLD_PID:-} ]] && kill $HOLD_PID 2>/dev/null || true   # what kept hello_xr's stdin open
    rm -f "$CONTROL" "$PROBES/hello-xr-stdin"
  }
  CLEANED=
  trap cleanup EXIT
  trap 'cleanup; exit 130' INT TERM   # after a signal, stop instead of going on
  local stamp=$(date +%H%M%S)
  start_streamer "$LOGS/headset-streamer-$stamp.log" $mode "$@"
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

# Stage 2: a game from the player's library, downloaded by Nightforge's own Steam. Nightforge offers
# no download for VR-only games; this writes the manifest Engine.requestDownload would (StateFlags 1026,
# "update required"), and Steam fetches the game at its next start. Never overwrites a manifest.
NF_STEAM="$HOME/Library/Application Support/Nightforge/Prefix/drive_c/Program Files (x86)/Steam"
request_download() {
  local appid=$1 name=$2 dir=$3 manifest="$NF_STEAM/steamapps/appmanifest_$1.acf"
  [[ -e $manifest ]] && { print "$name: manifest already there"; return; }
  printf '"AppState"\n{\n\t"appid"\t\t"%s"\n\t"Universe"\t\t"1"\n\t"name"\t\t"%s"\n\t"StateFlags"\t\t"1026"\n\t"installdir"\t\t"%s"\n\t"LastUpdated"\t\t"0"\n\t"SizeOnDisk"\t\t"0"\n\t"buildid"\t\t"0"\n\t"AutoUpdateBehavior"\t\t"0"\n\t"AllowOtherDownloadsWhileRunning"\t\t"0"\n\t"ScheduledAutoUpdate"\t\t"0"\n}\n' \
    "$appid" "$name" "$dir" > "$manifest.tmp"
  mv "$manifest.tmp" "$manifest"
  print "$name: Steam downloads it at its next start"
}

# Stage 2: a game in Nightforge's prefix, next to Nightforge's running Steam: SteamAPI finds Steam only
# in the same Wine session, and two sessions can't share a prefix. The game runs on the winecx copy
# (the same build as Nightforge's engine, only winemetal differs), so it gets the VR winemetal while
# Steam keeps Nightforge's. msync as in Nightforge's sessions (Engine.environment): every process of a
# session has to agree with its wineserver. The VR Direct3D DLLs go next to the .exe for the run only:
# Wine looks there before system32, where Nightforge's DXMT stays, and they come out again at the end.
# The OpenXR runtime goes into the prefix's registry (HKLM\Software\Khronos\OpenXR\1) for the run only:
# the loader ignores XR_RUNTIME_JSON in an elevated process, and every Wine process is one. The value
# before (none in Nightforge's prefix) comes back at the end. The end never stops the wineserver: it
# carries Nightforge's Steam.
#
#   game <selftest|wired|wireless> <appid> <exe in the game's folder> [game arguments…]
#   (streamer options in STREAMER_ARGS, frames for selftest in SELFTEST_FRAMES)
NF_PREFIX="$HOME/Library/Application Support/Nightforge/Prefix"
game() {
  local mode=$1 appid=$2 exe=$3; shift 3
  local manifest="$NF_STEAM/steamapps/appmanifest_$appid.acf"
  [[ -f $manifest ]] || { print -u2 "No manifest for $appid in Nightforge's Steam"; exit 1; }
  local dir=$(sed -n 's/^[[:space:]]*"installdir"[[:space:]]*"\(.*\)"[[:space:]]*$/\1/p' "$manifest" | head -n 1)
  local exe_path="$NF_STEAM/steamapps/common/$dir/$exe"
  [[ -f $exe_path ]] || { print -u2 "Not installed: $exe_path"; exit 1; }
  pgrep -f 'Steam.steam\.exe' > /dev/null || { print -u2 "Nightforge's Steam isn't running: open Nightforge first"; exit 1; }
  local bin=${exe_path:h} stamp=$(date +%H%M%S)
  CONTROL=$PROBES/control-game STREAMER_PID= GAME_PID= RUNTIME_SET= RUNTIME_BEFORE=
  PLACED=()
  # Wine in Nightforge's session: its prefix, msync like its wineserver.
  nf_wine() { env WINEPREFIX="$NF_PREFIX" WINEMSYNC=1 WINEDEBUG=-all WINEDLLOVERRIDES= "$WINE" "$@"; }
  XR_KEY='HKLM\Software\Khronos\OpenXR\1'   # global: cleanup runs after game() has returned
  cleanup() {
    [[ -n ${CLEANED:-} ]] && return; CLEANED=1   # once, whether from EXIT or a signal
    [[ -n ${GAME_PID:-} ]] && kill $GAME_PID 2>/dev/null && sleep 2
    [[ -n ${GAME_PID:-} ]] && kill -9 $GAME_PID 2>/dev/null || true
    [[ -n ${STREAMER_PID:-} ]] && kill -INT $STREAMER_PID 2>/dev/null || true
    local file
    for file in "${PLACED[@]}"; do rm -f "$file"; done
    if [[ -n ${RUNTIME_SET:-} ]]; then
      if [[ -n ${RUNTIME_BEFORE:-} ]]; then
        nf_wine reg.exe add "$XR_KEY" /v ActiveRuntime /t REG_SZ /d "$RUNTIME_BEFORE" /f > /dev/null 2>&1 || true
      else
        nf_wine reg.exe delete "$XR_KEY" /v ActiveRuntime /f > /dev/null 2>&1 || true
      fi
    fi
    rm -f "$CONTROL"
  }
  CLEANED=
  trap cleanup EXIT
  trap 'cleanup; exit 130' INT TERM   # after a signal, stop instead of going on
  RUNTIME_BEFORE=$(nf_wine reg.exe query "$XR_KEY" /v ActiveRuntime 2>/dev/null | tr -d '\r' | sed -n 's/^.*ActiveRuntime[[:space:]]*REG_SZ[[:space:]]*//p' || true)
  RUNTIME_SET=1
  nf_wine reg.exe add "$XR_KEY" /v ActiveRuntime /t REG_SZ /d "$(win_path "$RUNTIME/basalt_openxr.json")" /f > /dev/null
  local dll
  for dll in d3d11 dxgi d3d10core; do
    [[ -e $bin/$dll.dll ]] && { print -u2 "$bin/$dll.dll is the game's own: not replaced"; exit 1; }
    /usr/bin/python3 -I -c '
import sys
data = bytearray(open(sys.argv[1], "rb").read())
marker = b"Wine builtin DLL"
if data[0x40:0x40 + len(marker)] == marker: data[0x40:0x40 + len(marker)] = bytes(len(marker))
open(sys.argv[2], "wb").write(data)' "$DXMT/x86_64-windows/$dll.dll" "$bin/$dll.dll"
    PLACED+=("$bin/$dll.dll")
  done
  # Started outside Steam, SteamAPI would ask Steam to start the game itself (on Nightforge's engine).
  if [[ ! -e $bin/steam_appid.txt ]]; then print $appid > "$bin/steam_appid.txt"; PLACED+=("$bin/steam_appid.txt"); fi
  mkdir -p "$VR/dxmt-cache"
  # Nightforge writes a dxmt.conf next to the game before each of its starts, with the player's frame
  # limit (60 FPS lock), MetalFX and shader preparation. Read in a VR run, the 60 held game and stream
  # at 60 instead of the headset's 72 (6.12.). The VR run reads its own file; Nightforge's stays as it is.
  print -r -- "# VR run (engine/vr/vr-test.sh): the OpenXR runtime paces frames at the headset's rate.
d3d11.preferredMaxFrameRate = 0" > "$VR/dxmt-vr.conf"
  start_streamer "$LOGS/game-$appid-streamer-$stamp.log" $mode ${=STREAMER_ARGS:-}
  cd "$bin"
  print "starting ${exe:t} (log $LOGS/game-$appid-$stamp.log)"
  env WINEPREFIX="$NF_PREFIX" WINEMSYNC=1 WINEDEBUG=${GAME_WINEDEBUG:--all} \
    WINEDLLOVERRIDES="dxgi,d3d11,d3d10core,d3d12,d3d12core=n;physxupdateloader,physxupdateloader64=" \
    ROSETTA_ADVERTISE_AVX=1 CX_APPLEGPTK_LIBD3DSHARED_PATH="$WINE_ROOT/lib/external/libd3dshared.dylib" \
    DXMT_SHADER_CACHE_PATH="$VR/dxmt-cache" DXMT_CONFIG_FILE="$(win_path "$VR/dxmt-vr.conf")" \
    SteamAppId=$appid SteamGameId=$appid \
    DXMT_BASALT_IOSURFACE=1 BASALT_CONTROL="$(win_path "$CONTROL")" \
    BASALT_FRAME_TRACE="$(win_path "$LOGS/game-$appid-trace-$stamp.csv")" \
    "$WINE" "./${exe:t}" "$@" < /dev/null > "$LOGS/game-$appid-$stamp.log" 2>&1 &
  GAME_PID=$!
  # The player is in the headset, away from the Mac: display and Mac stay awake while the game runs.
  caffeinate -d -i -w $GAME_PID &
  if [[ $mode == selftest ]]; then
    # The streamer ends after its frames; the game is ended then (cleanup).
    local peer=0
    wait $STREAMER_PID || peer=$?
    STREAMER_PID=
    kill -0 $GAME_PID 2>/dev/null && print "game still running after the streamer's frames"
    tail -3 "$LOGS/game-$appid-streamer-$stamp.log"
    print "streamer $peer"
    return $peer
  fi
  local rc=0
  wait $GAME_PID || rc=$?
  GAME_PID=
  print "game ended ($rc)"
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
  download) shift; request_download "$@" ;;
  game) shift; game "$@" ;;
  *) sed -n '2,18p' "$0"; exit 2 ;;
esac
