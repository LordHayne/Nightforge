#!/bin/bash
# Probe: where a game's process spends the seconds after its last window (Black Myth: Wukong, 23.11.2026: window gone
# 19:05:53, process gone 19:06:51). Goes beside docs/probes/wukong-nachlauf (claude/start-schneller-04), which watches
# CPU, disk and threads; this one looks inside, with macOS' `sample`.
#
# Only reads. `sample` stops nothing and attaches no debugger; no winedbg (it can hang a game for good), no signals,
# nothing started or ended. Never for a game with anti-cheat (Nightforge's ownAntiCheat list, Overwatch among them).
#
#   docs/probes/nachlauf-sample/run.sh [<output folder>] [<exe name part>]
#
# Start it while the game runs. It waits for Nightforge's line that the game has no window left, then samples the
# game's process 5 s at once and again every 15 s until it's gone (at most 5 min). Results: <output folder>/sample-N.txt
# (home folders masked) and log.txt.
set -euo pipefail
OUT="${1:-$PWD/nachlauf-sample-$(date +%Y%m%d-%H%M%S)}"
GAME="${2:-b1-Win64-Shipping}"
LOG="$HOME/Library/Application Support/Nightforge/Logs/wine.log"
mkdir -p "$OUT"
game_pid() { ps -axww -o pid=,command= | grep -v -e grep -e "$0" | grep -i -- "$GAME" | grep -i '\.exe' | awk 'NR==1 {print $1}'; }
mask() { sed -E -e "s#/Users/[^/ ]+#/Users/~#g" -e "s#$(id -un)#~#g"; }
for _ in $(seq 1 600); do [ -n "$(game_pid)" ] && break; sleep 1; done
pid="$(game_pid)"
[ -n "$pid" ] || { echo "no process of $GAME within 10 min" | tee "$OUT/log.txt"; exit 1; }
lines_before=$(wc -l < "$LOG" 2>/dev/null || echo 0)
echo "game process seen $(date +%H:%M:%S)" | tee "$OUT/log.txt"
until tail -n +"$((lines_before + 1))" "$LOG" 2>/dev/null | grep -a -q 'no window left'; do
  kill -0 "$pid" 2>/dev/null || { echo "gone before its window, $(date +%H:%M:%S)" >> "$OUT/log.txt"; exit 0; }
  sleep 1
done
echo "no window left $(date +%H:%M:%S)" | tee -a "$OUT/log.txt"
n=0
start=$(date +%s)
while kill -0 "$pid" 2>/dev/null && [ $(( $(date +%s) - start )) -lt 300 ]; do
  n=$((n + 1))
  echo "sample $n at $(date +%H:%M:%S)" >> "$OUT/log.txt"
  /usr/bin/sample "$pid" 5 -mayDie 2>/dev/null | mask > "$OUT/sample-$n.txt" || true
  sleep 15
done
echo "process gone $(date +%H:%M:%S)" >> "$OUT/log.txt"
tail -n +"$((lines_before + 1))" "$LOG" | grep -a '\[nightforge\]' | mask >> "$OUT/log.txt" || true
echo "done: $OUT"
