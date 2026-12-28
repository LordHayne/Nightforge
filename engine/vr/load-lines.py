#!/usr/bin/env python3
"""Summarises what a VR run without a headset wrote about its load.

  python3 -I engine/vr/load-lines.py [--last N] <name>=<game log> [<name>=<game log> …]

Reads DXMT's "[nightforge-vr]" lines from each game log (one a second, DXMT_NF_LOAD_LOG=1) and, if it
lies next to it, vr-test.sh's game-<appid>-load-<stamp>.log (the whole graphics unit's utilisation,
CPU share of game and streamer). Takes the last N lines (60), where the game has settled, and prints
the median with p10 and p90 of every figure, the runs side by side.
"""
import os
import re
import sys

FRAME = re.compile(
    r"\[nightforge-vr\] (?P<fps>[\d.]+) frames/s \| per frame: encode (?P<encode>-?[\d.]+) ms, "
    r"GPU (?P<gpu>[\d.]+) ms, waits: present (?P<present>[\d.]+) commit (?P<commit>[\d.]+) "
    r"sync (?P<sync>[\d.]+) ms \((?P<syncs>[\d.]+)x\), (?P<passes>[\d.]+) passes, "
    r"(?P<buffers>[\d.]+) buffers \| GPU busy (?P<busy>[\d.]+) % \(sum (?P<sum>[\d.]+) %\)")
NO_PRESENT = re.compile(
    r"\[nightforge-vr\] no Present \| (?P<buffers_s>[\d.]+) buffers/s \| "
    r"GPU busy (?P<busy>[\d.]+) % \(sum (?P<sum>[\d.]+) %\)")
SYSTEM = re.compile(r"gpu=(?P<system_gpu>\d*) game_cpu=(?P<game_cpu>[\d.,]*) streamer_cpu=(?P<streamer_cpu>[\d.,]*)")

ROWS = [
    ("fps", "frames/s (DXMT, by Present)"),
    ("buffers_s", "command buffers/s (no Present)"),
    ("encode", "DXMT translates, ms per frame"),
    ("gpu", "GPU works, ms per frame"),
    ("busy", "GPU busy with the game, %"),
    ("sum", "  the same, overlaps counted, %"),
    ("present", "game thread waits: present, ms"),
    ("commit", "game thread waits: commit, ms"),
    ("sync", "game thread waits: sync, ms"),
    ("syncs", "  syncs per frame"),
    ("passes", "render passes per frame"),
    ("buffers", "command buffers per frame"),
    ("system_gpu", "graphics unit, whole Mac, %"),
    ("game_cpu", "game, CPU % of one core"),
    ("streamer_cpu", "streamer, CPU % of one core"),
]


def number(text):
    return float(text.replace(",", ".")) if text else None


def collect(path, pattern, last):
    """The named figures of the last `last` matching lines, and how many lines matched at all."""
    rows = []
    if os.path.exists(path):
        with open(path, errors="replace") as lines:
            for line in lines:
                match = pattern.search(line)
                if match:
                    rows.append({key: number(value) for key, value in match.groupdict().items()})
    figures = {}
    for row in rows[-last:]:
        for key, value in row.items():
            if value is not None:
                figures.setdefault(key, []).append(value)
    return figures, len(rows)


def percentile(values, share):
    ordered = sorted(values)
    return ordered[min(len(ordered) - 1, int(share * len(ordered)))]


def cell(values):
    if not values:
        return "–"
    return f"{percentile(values, 0.5):7.1f} ({percentile(values, 0.1):.1f}–{percentile(values, 0.9):.1f})"


def main(arguments):
    last = 60
    if arguments[:1] == ["--last"]:
        last, arguments = int(arguments[1]), arguments[2:]
    if not arguments:
        print(__doc__.strip(), file=sys.stderr)
        return 2
    runs = []
    for argument in arguments:
        name, _, path = argument.rpartition("=")
        figures, lines = collect(path, FRAME, last)
        if not lines:
            figures, lines = collect(path, NO_PRESENT, last)
        # game-<appid>-<stamp>.log -> game-<appid>-load-<stamp>.log
        folder, base = os.path.split(path)
        head, _, stamp = base.rpartition("-")
        system, _ = collect(os.path.join(folder, f"{head}-load-{stamp}"), SYSTEM, last)
        figures.update(system)
        runs.append((name or base, figures, lines))
    width = max(22, *(len(name) for name, _, _ in runs)) + 2
    print(f"{'median (p10–p90) of the last ' + str(last) + ' s':<36}" + "".join(f"{name:>{width}}" for name, _, _ in runs))
    print(f"{'DXMT lines in the log':<36}" + "".join(f"{lines:>{width}}" for _, _, lines in runs))
    for key, label in ROWS:
        if any(key in figures for _, figures, _ in runs):
            print(f"{label:<36}" + "".join(f"{cell(figures.get(key)):>{width}}" for _, figures, _ in runs))
    if not any(lines for _, _, lines in runs):
        print("no [nightforge-vr] lines: was the run started with DXMT_NF_LOAD_LOG=1 and the VR DXMT?")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
