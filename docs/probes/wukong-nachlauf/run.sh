#!/bin/bash
# Probe: why Black Myth: Wukong (Benchmark Tool) needs ~48 s to end after its window has gone (ROADMAP-0.4, engine point 2).
# Seen on 23.11.2026 in wine.log: window gone 19:05:53, "no window left" 19:06:03, "The rest of the game ended" 19:06:51.
#
# Only reads: ps each second, the game's disk bytes (proc_pid_rusage), Nightforge's log lines of those seconds.
# No winedbg (it can hang the game for good, see the notes on winedbg), no sample, no signals, nothing started or ended.
#
#   docs/probes/wukong-nachlauf/run.sh [<output folder>] [<exe name part>]
#
# Start it while the benchmark runs, before its window closes; it waits for the game's process to appear, then follows it
# until it is gone (at most 5 min). Results: <output folder>/watch.tsv and log.txt. What they answer: README.md in
# this folder.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="${1:-$PWD/wukong-nachlauf-$(date +%Y%m%d-%H%M%S)}"
GAME="${2:-b1-Win64-Shipping}"
LOG="$HOME/Library/Application Support/Nightforge/Logs/wine.log"
mkdir -p "$OUT"
for _ in $(seq 1 600); do
  if ps -axww -o command= | grep -v grep | grep -qi -- "$GAME"; then break; fi
  sleep 1
done
lines_before=$(wc -l < "$LOG" 2>/dev/null || echo 0)
echo "watch begins $(date +%H:%M:%S)" | tee "$OUT/log.txt"
/usr/bin/python3 -I "$HERE/watch.py" --game "$GAME" --limit 300 > "$OUT/watch.tsv"
echo "watch ends $(date +%H:%M:%S)" >> "$OUT/log.txt"
# Nightforge's own lines of those seconds, without Wine's trace lines.
tail -n +"$((lines_before + 1))" "$LOG" | grep -a '\[nightforge\]' >> "$OUT/log.txt" || true
echo "done: $OUT"
