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
#   engine/vr/vr-test.sh headset local [streamer options…]
#                                          the same without a headset: the streamer composes and encodes
#                                          for LOCAL_SECONDS (15) and keeps the encoded stream in the logs
#   engine/vr/vr-test.sh canvas            the canvas without a headset (docs/recherche/vr-prototyp.md, "Leinwand, Stufe L1"):
#                                          A canvas only (CANVAS_A s, 30), B hello_xr's picture (CANVAS_B s, 15),
#                                          C canvas again (CANVAS_C s, 10); a picture of each phase from the encoded
#                                          stream is checked in both eyes, made-up buttons must reach the right side
#   engine/vr/vr-test.sh recenter          recentering without a headset: hello_xr, made-up stick clicks (a hold of
#                                          1 s recenters, a short one and one stick do not) and a made-up
#                                          recentering of the Quest's own view (Meta button held)
#   engine/vr/vr-test.sh download <appid> <name> <installdir>
#                                          a game from the library into Nightforge's Steam (next Steam start)
#   engine/vr/vr-test.sh game <selftest|local|wired|wireless> <appid> <exe> [game arguments…]
#                                          the game in Nightforge's prefix, next to its Steam, in VR;
#                                          "local" without a headset, for LOCAL_SECONDS (120)
#
# Everything lives in $NF_VR (default ~/Library/Caches/nightforge-vr): the sources (src/), the runtime
# build (runtime-build/), a copy of winecx (winecx-4.7.3/) and the prefix (prefix/). Nightforge's engine
# is only read. Stage 2 (download, game) uses Nightforge's Steam and prefix: a download manifest, and for
# the run of a game the VR Direct3D DLLs next to its .exe, taken away again at the end.
set -euo pipefail

HERE=${0:A:h}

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
OPENCOMPOSITE=$VR/oc-build   # engine/vr/build-opencomposite-vr.sh; bin/vrclient_x64.dll inside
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
  if [[ $mode == local ]]; then
    # No headset: the streamer makes up a head pose (a game renders only with one) and composes and
    # encodes whatever the runtime submits.
    "$STREAMER" --runtime "$CONTROL" --test-head-pose "$@" >> "$log" 2>&1 &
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

# Ends the streamer: SIGINT lets it say goodbye to the headset; the self-test ignores SIGINT, so TERM
# follows after five seconds.
stop_streamer() {
  [[ -n ${STREAMER_PID:-} ]] || return 0
  kill -INT $STREAMER_PID 2>/dev/null || return 0
  for _ in {1..50}; do kill -0 $STREAMER_PID 2>/dev/null || return 0; sleep 0.1; done
  kill -TERM $STREAMER_PID 2>/dev/null || true
}

headset() {
  local mode=${1:-wired}
  shift || true
  CONTROL=$PROBES/control-headset STREAMER_PID= HOLD_PID=
  cleanup() {
    [[ -n ${CLEANED:-} ]] && return; CLEANED=1   # once, whether from EXIT or a signal
    stop_streamer
    stop_wine
    [[ -n ${HOLD_PID:-} ]] && kill $HOLD_PID 2>/dev/null || true   # what kept hello_xr's stdin open
    rm -f "$CONTROL" "$PROBES/hello-xr-stdin"
  }
  CLEANED=
  trap cleanup EXIT
  trap 'cleanup; exit 130' INT TERM   # after a signal, stop instead of going on
  local stamp=$(date +%H%M%S)
  if [[ $mode == local ]]; then
    set -- --record-video "$LOGS/local-video-$stamp.bin" "$@"
    print "local run: stream copy in $LOGS/local-video-$stamp.bin"
  fi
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
  # A local run ends by itself: closing hello_xr's stdin is its way out.
  [[ $mode == local ]] && { ( sleep ${LOCAL_SECONDS:-15}; kill $HOLD_PID 2>/dev/null ) & }
  DXMT_BASALT_IOSURFACE=1 DXMT_NF_LOAD_LOG=1 BASALT_CONTROL=$(win_path "$control") \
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
#   game <selftest|local|wired|wireless> <appid> <exe in the game's folder> [game arguments…]
#   (streamer options in STREAMER_ARGS, frames for selftest in SELFTEST_FRAMES, seconds for local in
#   LOCAL_SECONDS, VR_SINGLE_PASS=1 and VR_RELAXED_MATH=1 below)
#
# "local" runs the game without a headset: the streamer makes up a head pose, composes and encodes as
# for a headset and keeps the encoded stream in the logs (about 4 MB a second at the default 30 Mbit/s).
# Nobody is there to end the game, so it is ended after LOCAL_SECONDS; DXMT's lines on where a frame's
# time goes ([nightforge-vr], in the game's log) are printed as a summary.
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
  PLACED=() PLACED_DIRS=() PINGS=() OC_DIR= OC_LOG=$LOGS/opencomposite-$appid-$stamp.log
  # Wine in Nightforge's session: its prefix, msync like its wineserver.
  nf_wine() { env WINEPREFIX="$NF_PREFIX" WINEMSYNC=1 WINEDEBUG=-all WINEDLLOVERRIDES= "$WINE" "$@"; }
  XR_KEY='HKLM\Software\Khronos\OpenXR\1'   # global: cleanup runs after game() has returned
  cleanup() {
    [[ -n ${CLEANED:-} ]] && return; CLEANED=1   # once, whether from EXIT or a signal
    [[ -n ${GAME_PID:-} ]] && kill $GAME_PID 2>/dev/null && sleep 2
    [[ -n ${GAME_PID:-} ]] && kill -9 $GAME_PID 2>/dev/null || true
    stop_streamer
    local file
    for file in "${PINGS[@]}"; do kill $file 2>/dev/null || true; done
    for file in "${PLACED[@]}"; do rm -f "$file"; done
    # OpenComposite logs to %LOCALAPPDATA%\OpenComposite\logs: moved out to $LOGS, its folder removed.
    if [[ -n ${OC_DIR:-} && -d $OC_DIR ]]; then
      [[ -f $OC_DIR/logs/opencomposite.log ]] && mv "$OC_DIR/logs/opencomposite.log" "$OC_LOG"
      rmdir "$OC_DIR/logs" "$OC_DIR" 2>/dev/null || true
    fi
    for file in "${PLACED_DIRS[@]}"; do rmdir "$file" 2>/dev/null || true; done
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
  # An OpenVR game (openvr_api.dll in its folder) reaches the OpenXR runtime through OpenComposite:
  # VR_OVERRIDE makes openvr_api.dll load OpenComposite's bin/vrclient_x64.dll instead of SteamVR's.
  local -a openvr=()
  if [[ -n $(print -l "${exe_path:h}"/**/openvr_api.dll(N.)) ]]; then
    [[ -f $OPENCOMPOSITE/bin/vrclient_x64.dll ]] || { print -u2 "OpenVR game: run engine/vr/build-opencomposite-vr.sh first"; exit 1; }
    openvr=(VR_OVERRIDE="$(win_path "$OPENCOMPOSITE")")
    print "OpenVR game: through OpenComposite"
    # Older openvr_api.dll (Unity 5.6's, for one) needs OpenVR's path registry before it looks at
    # VR_OVERRIDE ("PathRegistryNotFound", 110). Without SteamVR in the prefix there is none: one for the
    # run, pointing at OpenComposite, with config and logs outside the prefix.
    local user local_appdata vrpath
    for user in "$NF_PREFIX"/drive_c/users/*(N/); do [[ ${user:t} != Public ]] && break; done
    local_appdata=$user/AppData/Local vrpath=$user/AppData/Local/openvr/openvrpaths.vrpath
    [[ -e $local_appdata/OpenComposite ]] || OC_DIR=$local_appdata/OpenComposite
    if [[ -d $local_appdata && ! -e $vrpath ]]; then
      if [[ ! -d ${vrpath:h} ]]; then mkdir "${vrpath:h}"; PLACED_DIRS+=("${vrpath:h}"); fi
      mkdir -p "$VR/openvr/config" "$VR/openvr/logs"
      /usr/bin/python3 -I -c 'import json, sys
json.dump({"config": [sys.argv[2]], "external_drivers": None, "jsonid": "vrpathreg", "log": [sys.argv[3]],
           "runtime": [sys.argv[1]], "version": 1}, open(sys.argv[4], "w"), indent="\t")' \
        "$(win_path "$OPENCOMPOSITE")" "$(win_path "$VR/openvr/config")" "$(win_path "$VR/openvr/logs")" "$vrpath"
      PLACED+=("$vrpath")
    fi
  fi
  # VR_DXMT_CACHE: another folder for DXMT's translated shaders, for a run whose DXMT translates them
  # differently (DXMT_NF_MATH); the usual cache would hand back the usual translation.
  local dxmt_cache=${VR_DXMT_CACHE:-$VR/dxmt-cache}
  # VR_RELAXED_MATH=1: DXMT lets the graphics unit's compiler rearrange the arithmetic of every pixel
  # shader, not only of those whose bytecode says "refactoring allowed" (dxmt-0.80-vr-shader-probe.patch).
  # Unity's Shader Model 4.0 shaders don't say it. Relaxed, the menu of Gunman Contracts needs 14.0
  # instead of 15.9 ms a frame on the graphics unit (8.12.). These translations get a cache of their own;
  # a game's first round with the switch translates and compiles its shaders anew.
  local -a relaxed_math=()
  if [[ -n ${VR_RELAXED_MATH:-} ]]; then
    relaxed_math=(DXMT_NF_MATH=relaxed)
    dxmt_cache=${VR_DXMT_CACHE:-$VR/dxmt-cache-relaxed}
    print "pixel shaders with relaxed arithmetic"
  fi
  mkdir -p "$dxmt_cache"
  # Nightforge writes a dxmt.conf next to the game before each of its starts, with the player's frame
  # limit (60 FPS lock), MetalFX and shader preparation. Read in a VR run, the 60 held game and stream
  # at 60 instead of the headset's 72 (6.12.). The VR run reads its own file; Nightforge's stays as it is.
  print -r -- "# VR run (engine/vr/vr-test.sh): the OpenXR runtime paces frames at the headset's rate.
d3d11.preferredMaxFrameRate = 0" > "$VR/dxmt-vr.conf"
  # VR_SINGLE_PASS=1: Unity draws both eyes in one pass again (TrailBridge's DXMT patch turns that off,
  # because in some games lighting and fog then reach one eye only). Half the draw calls where it works.
  local -a single_pass=()
  [[ -n ${VR_SINGLE_PASS:-} ]] && single_pass=(DXMT_BASALT_ARRAY_INDEX_FROM_ANY_SHADER=1) && print "single pass for both eyes"
  local -a streamer_args=(${=STREAMER_ARGS:-})
  [[ $mode == local ]] && streamer_args=(--record-video "$LOGS/game-$appid-video-$stamp.bin" $streamer_args)
  start_streamer "$LOGS/game-$appid-streamer-$stamp.log" $mode $streamer_args
  cd "$bin"
  print "starting ${exe:t} (log $LOGS/game-$appid-$stamp.log)"
  env WINEPREFIX="$NF_PREFIX" WINEMSYNC=1 WINEDEBUG=${GAME_WINEDEBUG:--all} \
    WINEDLLOVERRIDES="dxgi,d3d11,d3d10core,d3d12,d3d12core=n;physxupdateloader,physxupdateloader64=" \
    ROSETTA_ADVERTISE_AVX=1 CX_APPLEGPTK_LIBD3DSHARED_PATH="$WINE_ROOT/lib/external/libd3dshared.dylib" \
    DXMT_SHADER_CACHE_PATH="$dxmt_cache" DXMT_CONFIG_FILE="$(win_path "$VR/dxmt-vr.conf")" DXMT_NF_LOAD_LOG=1 \
    SteamAppId=$appid SteamGameId=$appid \
    DXMT_BASALT_IOSURFACE=1 BASALT_CONTROL="$(win_path "$CONTROL")" \
    BASALT_FRAME_TRACE="$(win_path "$LOGS/game-$appid-trace-$stamp.csv")" "${openvr[@]}" "${single_pass[@]}" \
    "${relaxed_math[@]}" \
    "$WINE" "./${exe:t}" "$@" < /dev/null > "$LOGS/game-$appid-$stamp.log" 2>&1 &
  GAME_PID=$!
  # The player is in the headset, away from the Mac: display and Mac stay awake while the game runs.
  caffeinate -d -i -w $GAME_PID &
  # Once a second: how busy the graphics unit is (IOAccelerator's own figure, readable without admin
  # rights) and the CPU share of game and streamer. Tells a graphics unit at its limit from a game
  # that waits somewhere else.
  ( while kill -0 $GAME_PID 2>/dev/null; do
      print -r -- "$(date +%H:%M:%S) gpu=$(ioreg -r -d 1 -c IOAccelerator | sed -n 's/.*"Device Utilization %"=\([0-9]*\).*/\1/p' | head -n 1)" \
        "game_cpu=$(ps -o %cpu= -p $GAME_PID | tr -d ' ') streamer_cpu=$(ps -o %cpu= -p $STREAMER_PID 2>/dev/null | tr -d ' ')"
      sleep 1
    done > "$LOGS/game-$appid-load-$stamp.log" 2>&1 ) &
  PINGS+=($!)
  if [[ $mode == wireless ]]; then
    # Four pings a second to the headset and to the router for the whole round: when the stream breaks
    # off, they tell a radio dropout (and on which side of the router) from an ALVR client that stalled.
    local quest router target
    for _ in {1..30}; do
      quest=$(sed -n 's/.*video stream connected to \([0-9.]*\):.*/\1/p' "$LOGS/game-$appid-streamer-$stamp.log" | head -n 1)
      [[ -n $quest ]] && break; sleep 0.1
    done
    router=$(route -n get default 2>/dev/null | awk '/gateway:/{print $2}')
    for target in "quest $quest" "router $router"; do
      [[ -n ${target#* } ]] || continue
      ping --apple-time -i 0.25 ${target#* } > "$LOGS/game-$appid-ping-${target% *}-$stamp.log" 2>&1 &
      PINGS+=($!)
    done
  fi
  if [[ $mode == selftest ]]; then
    # The streamer ends after its frames; the game is ended then (cleanup).
    local peer=0
    wait $STREAMER_PID || peer=$?
    STREAMER_PID=
    kill -0 $GAME_PID 2>/dev/null && print "game still running after the streamer's frames"
    # SELFTEST_LINGER=<s>: leave the game running that long, without the streamer. The self-test ends
    # when the first OpenXR session does; Unity 5.6 (OpenVR) ended its first session at once in one try.
    local linger=$((SECONDS + ${SELFTEST_LINGER:-0}))
    while (( SECONDS < linger )) && kill -0 $GAME_PID 2>/dev/null; do sleep 1; done
    tail -3 "$LOGS/game-$appid-streamer-$stamp.log"
    print "streamer $peer"
    return $peer
  fi
  if [[ $mode == local ]]; then
    ( sleep ${LOCAL_SECONDS:-120}; kill $GAME_PID 2>/dev/null; sleep 3; kill -9 $GAME_PID 2>/dev/null ) &
    PINGS+=($!)
  fi
  local rc=0
  wait $GAME_PID || rc=$?
  GAME_PID=
  print "game ended ($rc)"
  if [[ $mode == local ]]; then
    # The last lines are the settled state; the first ones cover loading.
    print "DXMT, once a second (last 12 of $(grep -c 'nightforge-vr\]' "$LOGS/game-$appid-$stamp.log") lines):"
    grep 'nightforge-vr\]' "$LOGS/game-$appid-$stamp.log" | tail -n 12 || true
  fi
}

# The canvas without a headset. The streamer runs with --canvas and a made-up head pose; its standard
# input is a FIFO that the test feed (basalt-streamer canvas-feed, standing in for Nightforge's window)
# and this function write to. Phase A: only the canvas. Phase B: hello_xr submits frames (a game's
# picture, no Steam needed). Phase C: hello_xr is gone, the canvas is back. In every phase a made-up
# button line goes in: in A and C it must come out on the channel (NF-CANVAS button), in B it must go
# to the runtime. One picture of each phase is taken from the recorded stream and checked.
canvas() {
  typeset -g control=$PROBES/control-canvas fifo=$PROBES/canvas-in
  local stamp=$(date +%H%M%S)
  local log=$LOGS/canvas-streamer-$stamp.log video=$LOGS/canvas-video-$stamp.bin
  typeset -g feed_pid= hold_pid= fd=   # globals: cleanup runs after this function has returned
  local -a streamer_args=(${=STREAMER_ARGS:---fps 72 --codec hevc --resolution 1680x1760 --mbps 60})
  cleanup() {
    [[ -n ${CLEANED:-} ]] && return; CLEANED=1
    stop_streamer
    [[ -n $feed_pid ]] && kill $feed_pid 2>/dev/null || true
    [[ -n $hold_pid ]] && kill $hold_pid 2>/dev/null || true
    [[ -n $fd ]] && exec {fd}>&- || true
    stop_wine
    rm -f "$control" "$fifo" "$PROBES/hello-xr-stdin"
  }
  CLEANED= CONTROL=$control STREAMER_PID=
  trap cleanup EXIT
  trap 'cleanup; exit 130' INT TERM
  rm -f "$control" "$fifo"; mkfifo "$fifo"
  "$STREAMER" canvas-feed > "$fifo" 2> "$LOGS/canvas-feed-$stamp.log" &
  feed_pid=$!
  "$STREAMER" --runtime "$control" --test-head-pose --canvas --record-video "$video" $streamer_args \
    < "$fifo" > "$log" 2>&1 &
  STREAMER_PID=$!
  exec {fd}>"$fifo"   # a second writer for the made-up buttons
  for _ in {1..100}; do [[ -s $control ]] && break; sleep 0.1; done
  [[ -s $control ]] || { print -u2 "FAIL: the streamer wrote no control file"; exit 1; }
  print "A: canvas only, ${CANVAS_A:-30} s"
  sleep 3
  print -u $fd -r -- "test-button 0x1234 on"
  sleep $(( ${CANVAS_A:-30} - 3 ))
  print "B: hello_xr, ${CANVAS_B:-15} s"
  local stdin=$PROBES/hello-xr-stdin
  rm -f "$stdin"; mkfifo "$stdin"
  sleep 86400 > "$stdin" &
  hold_pid=$!
  ( sleep ${CANVAS_B:-15}; kill $hold_pid 2>/dev/null ) &
  ( cd "$PROBES" && DXMT_BASALT_IOSURFACE=1 BASALT_CONTROL=$(win_path "$control") \
      "$WINE" ./khr_hello_xr_d3d11.exe --graphics D3D11 --space Local --verbose \
      < "$stdin" > "$LOGS/canvas-hello-xr-$stamp.log" 2>&1 ) &
  local hello_pid=$!
  sleep 8
  print -u $fd -r -- "test-button 0x1234 off"
  wait $hello_pid || true
  hold_pid=
  stop_wine
  print "C: canvas again, ${CANVAS_C:-10} s"
  sleep 3
  print -u $fd -r -- "test-button 0x1234 on"
  sleep $(( ${CANVAS_C:-10} - 3 ))
  stop_streamer
  for _ in {1..50}; do kill -0 $STREAMER_PID 2>/dev/null || break; sleep 0.1; done
  STREAMER_PID=

  # What happened, from the streamer's log.
  local rc=0
  print -r -- "--- switches"; grep -E '^NF-CANVAS session|^canvas: showing' "$log" || true
  print -r -- "--- test buttons"; grep -E '^canvas: test button|^NF-CANVAS (button|reset)' "$log" || true
  print -r -- "--- stats"; grep '^canvas stats' "$log" || true
  # Frames encoded when the game appeared (a) and went away (b): the phases in the recording.
  local a b total
  a=$(sed -n 's/^canvas: showing game .*, \([0-9]*\) frames encoded so far$/\1/p' "$log" | head -n 1)
  b=$(sed -n 's/^canvas: showing canvas .*, \([0-9]*\) frames encoded so far$/\1/p' "$log" | tail -n 1)
  total=$(( $(wc -l < "$video.index.csv") - 2 ))
  print "phases in the recording: canvas 0-${a:-?}, game ${a:-?}-${b:-?}, canvas ${b:-?}-$total"
  if [[ -z $a || -z $b ]] || (( a >= b )); then print -u2 "FAIL: no switch to the game and back"; return 1; fi
  local -a checks=("$((a / 2)) canvas A" "$(( (a + b) / 2 )) game B" "$(( b + (total - b) / 2 )) canvas C")
  local entry
  for entry in $checks; do
    local frame=${entry%% *} want=${${entry#* }%% *} name=${entry##* }
    ffmpeg -loglevel error -y -i "$video" -vf "select=eq(n\,$frame)" -frames:v 1 "$LOGS/canvas-picture-$name-$stamp.png" || true
    print "picture $name: $LOGS/canvas-picture-$name-$stamp.png"
    python3 -I "$HERE/canvas-check.py" "$video" $frame $want || rc=1
  done
  # Buttons: on in A and C on the channel, in B at the runtime.
  [[ $(grep -c '^NF-CANVAS button 0x1234 on' "$log") == 2 ]] || { print "FAIL: buttons A/C not on the channel"; rc=1; }
  grep -q '^canvas: test button goes to the game' "$log" || { print "FAIL: the button in B did not go to the runtime"; rc=1; }
  (( rc == 0 )) && print "PASS: canvas, game, canvas; buttons on the right side" || print "FAIL: see above"
  return $rc
}

# Recentering without a headset (patches/trailbridge-recenter-sticks-height-log.patch and
# trailbridge-streamer-recenter-quest.patch): the streamer makes up a head pose and takes the stick
# clicks as made-up buttons, the way ALVR's client sends them; hello_xr keeps a session on LOCAL.
# Four holds: both 1 s (recenters), both 0.3 s (does not), the left alone 1 s (does not), both 1 s
# again (recenters a second time). Then a made-up recentering of the Quest's own view, as ALVR's
# PlayspaceSync reports it: the game recenters once more.
recenter() {
  typeset -g control=$PROBES/control-recenter fifo=$PROBES/recenter-in
  local stamp=$(date +%H%M%S)
  local log=$LOGS/recenter-streamer-$stamp.log xr=$LOGS/recenter-hello-xr-$stamp.log
  typeset -g hold_pid= fd=
  cleanup() {
    [[ -n ${CLEANED:-} ]] && return; CLEANED=1
    [[ -n $hold_pid ]] && kill $hold_pid 2>/dev/null || true
    stop_streamer
    [[ -n $fd ]] && exec {fd}>&- || true
    stop_wine
    rm -f "$control" "$fifo" "$PROBES/hello-xr-stdin"
  }
  CLEANED= CONTROL=$control STREAMER_PID=
  trap cleanup EXIT
  trap 'cleanup; exit 130' INT TERM
  rm -f "$control" "$fifo"; mkfifo "$fifo"
  # --canvas only for its input channel: made-up buttons come in on standard input.
  "$STREAMER" --runtime "$control" --test-head-pose --canvas --fps 72 --codec hevc --resolution 1680x1760 \
    < "$fifo" > "$log" 2>&1 &
  STREAMER_PID=$!
  exec {fd}>"$fifo"
  for _ in {1..100}; do [[ -s $control ]] && break; sleep 0.1; done
  [[ -s $control ]] || { print -u2 "FAIL: the streamer wrote no control file"; exit 1; }
  local stdin=$PROBES/hello-xr-stdin
  rm -f "$stdin"; mkfifo "$stdin"
  sleep 86400 > "$stdin" &
  hold_pid=$!
  ( cd "$PROBES" && DXMT_BASALT_IOSURFACE=1 BASALT_CONTROL=$(win_path "$control") \
      "$WINE" ./khr_hello_xr_d3d11.exe --graphics D3D11 --space Local --verbose \
      < "$stdin" > "$xr" 2>&1 ) &
  local hello_pid=$!
  for _ in {1..300}; do grep -q '^canvas: showing game' "$log" && break; sleep 0.1; done
  grep -q '^canvas: showing game' "$log" || { print -u2 "FAIL: hello_xr sent no frame within 30 s"; exit 1; }
  sleep 2
  local left=0xdfc8a61273cf2569 right=0x00ac9a92f4453d61   # ALVR's ids of the two stick clicks
  hold() {   # hold <seconds> <path…>: press the paths one after the other, hold, let go
    local seconds=$1 p; shift
    for p in "$@"; do print -u $fd -r -- "test-button $p on"; sleep 0.1; done
    sleep $seconds
    for p in "$@"; do print -u $fd -r -- "test-button $p off"; done
    sleep 1
  }
  local -a counts=()
  print "both sticks 1 s";        hold 1 $left $right;   counts+=$(grep -c 'recentered LOCAL' "$xr" || true)
  print "both sticks 0.3 s";      hold 0.3 $left $right; counts+=$(grep -c 'recentered LOCAL' "$xr" || true)
  print "the left stick alone 1 s"; hold 1 $left;        counts+=$(grep -c 'recentered LOCAL' "$xr" || true)
  print "both sticks 1 s again";  hold 1 $right $left;   counts+=$(grep -c 'recentered LOCAL' "$xr" || true)
  print "the Quest recenters its view"; print -u $fd -r -- "test-recenter"; sleep 1.5
  counts+=$(grep -c 'recentered LOCAL' "$xr" || true)
  kill $hold_pid 2>/dev/null || true; hold_pid=
  wait $hello_pid || true
  print -r -- "--- runtime"; grep -E 'Basalt OpenXR: (recentered|.*thumbstick|right system|the Quest)' "$xr" || true
  print -r -- "--- streamer"; grep -E '^input: |^canvas: test recentering' "$log" || true
  local clicks=$(grep -c 'thumbstick click' "$xr" || true)
  print "recenters after each step: ${(j:, :)counts} (want 1, 1, 1, 2, 3); stick clicks at the runtime: $clicks (want 14)"
  [[ ${(j:,:)counts} == 1,1,1,2,3 && $clicks == 14 ]] && { print "PASS: recentering with both sticks and from the Quest"; return 0; }
  print "FAIL: see above"; return 1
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
  canvas) canvas ;;
  recenter) recenter ;;
  *) sed -n '2,24p' "$0"; exit 2 ;;
esac
