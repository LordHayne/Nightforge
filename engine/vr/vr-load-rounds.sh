#!/bin/zsh
# VR prototype: where the time after xrEndFrame goes. Runs a game twice without a headset
# (vr-test.sh game local), once as it is and once with one pass for both eyes (VR_SINGLE_PASS=1),
# and prints both runs side by side: DXMT's own figures (translating Direct3D to Metal, time on the
# graphics unit) and the runtime's frame trace. Nothing of this ships.
#
#   engine/vr/vr-load-rounds.sh [<appid> <exe> [game arguments…]]
#   default: 2421750 GunmanContracts.exe -force-d3d11
#
#   LOCAL_SECONDS   length of each run (120)
#   STREAMER_ARGS   as in the headset rounds (--fps 72 --codec hevc --resolution 1680x1760 --mbps 60)
#   ROUNDS          which runs, in order (normal single); "relaxed" is a run with VR_RELAXED_MATH=1:
#                   the pixel shaders translated with relaxed arithmetic
#   KEEP_VIDEO=1    keep the encoded streams (about 0.9 GB a run); otherwise one picture of each stays
#   PASS_LOG=1      also what each pass of a frame costs on the graphics unit (DXMT_NF_PASS_LOG,
#                   read by pass-lines.py)
#   DXMT_NF_SHADER_DUMP=<folder>  keeps the Direct3D bytecode of the game's shaders, for shader-look.py
#
# Needs Nightforge open (its Steam carries the game), the screen unlocked and the Mac on its power
# adapter: behind the lock screen or on battery the times would not be the ones a player gets. It
# refuses otherwise and starts nothing; LOAD_ROUNDS_ANYWAY=1 skips the screen and power checks.
set -euo pipefail

HERE=${0:A:h}
VR=${NF_VR:-$HOME/Library/Caches/nightforge-vr}
LOGS=$VR/logs
(( $# )) || set -- 2421750 GunmanContracts.exe -force-d3d11
(( $# >= 2 )) || { sed -n '2,19p' "$0"; exit 2; }
appid=$1
seconds=${LOCAL_SECONDS:-120}
rounds=(${=ROUNDS:-normal single})
export STREAMER_ARGS=${STREAMER_ARGS:---fps 72 --codec hevc --resolution 1680x1760 --mbps 60}
export LOCAL_SECONDS=$seconds
[[ -n ${PASS_LOG:-} ]] && export DXMT_NF_PASS_LOG=1

# Everything that would spoil the figures, said at once and before anything starts.
problems=()
pgrep -f 'Steam.steam\.exe' > /dev/null || problems+=("Nightforge's Steam isn't running: open Nightforge first")
pgrep -f '^/bin/zsh [^ ]*vr-test\.sh' > /dev/null && problems+=("another vr-test.sh is running")
if [[ -z ${LOAD_ROUNDS_ANYWAY:-} ]]; then
  # Read whole, then looked at: a pipe into grep -q could end the reader early and hide the answer.
  session=$(ioreg -n Root -d1) power=$(pmset -g batt)
  [[ $session == *'"CGSSessionScreenIsLocked"=Yes'* ]] && problems+=("the screen is locked")
  [[ $power == *"AC Power"* ]] || problems+=("the Mac runs on battery")
fi
if (( ${#problems} )); then
  print -u2 "not started:"; print -u2 -l -- "  - "${^problems}
  exit 1
fi

typeset -A game_log trace
for round in $rounds; do
  case $round in
    normal) unset VR_SINGLE_PASS VR_RELAXED_MATH ;;
    single) unset VR_RELAXED_MATH; export VR_SINGLE_PASS=1 ;;
    relaxed) unset VR_SINGLE_PASS; export VR_RELAXED_MATH=1 ;;
    *) print -u2 "unknown round: $round (normal, single, relaxed)"; exit 2 ;;
  esac
  print "== $round: $seconds s"
  out=$(mktemp -t vr-load-round)
  # A run that ends by its own watchdog reports the signal; what counts is what it wrote.
  "$HERE/vr-test.sh" game local "$@" 2>&1 | tee "$out" || true
  log=$(sed -n 's/^starting .* (log \(.*\))$/\1/p' "$out" | tail -n 1)
  rm -f "$out"
  [[ -n $log && -f $log ]] || { print -u2 "$round: the game was not started"; exit 1; }
  stamp=${${log:t:r}##*-}
  game_log[$round]=$log
  trace[$round]=$LOGS/game-$appid-trace-$stamp.csv
  # One picture from the last seconds says what the game showed (a menu, a level, nothing).
  video=$LOGS/game-$appid-video-$stamp.bin
  if [[ -s $video && -s $video.index.csv ]]; then
    frames=$(( $(wc -l < "$video.index.csv") - 2 ))   # two header lines
    if (( frames > 0 )) && command -v ffmpeg > /dev/null; then
      ffmpeg -loglevel error -y -i "$video" -vf "select=eq(n\,$(( frames > 360 ? frames - 360 : frames / 2 )))" \
        -frames:v 1 "$LOGS/game-$appid-picture-$round-$stamp.png" || true
      print "picture: $LOGS/game-$appid-picture-$round-$stamp.png ($frames frames encoded)"
    fi
    [[ -n ${KEEP_VIDEO:-} ]] || rm -f "$video" "$video.index.csv"
  else
    print "no encoded stream: the game submitted no frame"
  fi
  sleep 10   # the game's last processes leave Nightforge's session before the next run starts
done

print
print "== DXMT and the Mac"
pairs=()
for round in $rounds; do pairs+=("$round=${game_log[$round]}"); done
python3 -I "$HERE/load-lines.py" --last $(( seconds > 80 ? 60 : seconds / 2 )) $pairs || true
for round in $rounds; do
  print
  print "== frame trace, $round"
  if [[ -s ${trace[$round]} ]]; then python3 -I "$HERE/trace-split.py" "${trace[$round]}" || true
  else print "no trace: the game began no frame"; fi
  if [[ -n ${PASS_LOG:-} ]]; then
    print
    print "== passes of a frame, $round"
    python3 -I "$HERE/pass-lines.py" "${game_log[$round]}" || true
  fi
done
