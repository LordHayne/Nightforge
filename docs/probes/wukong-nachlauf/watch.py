#!/usr/bin/env python3
"""Watches a Windows game's end under Nightforge's Wine, only reading (docs/probes/wukong-nachlauf/run.sh).

Each second, until the game's process is gone (or --limit seconds): every process of Nightforge's Wine session with its
state, CPU and resident memory, for the game also its threads, and for the game's process the bytes it has read and written to disk since the
watch began (proc_pid_rusage, the same user, nothing attached). No winedbg, no signals, no sample. Lines as TSV on stdout.
"""
import argparse
import re
import ctypes
import ctypes.util
import subprocess
import sys
import time

RUSAGE_INFO_V2 = 2


class RusageInfoV2(ctypes.Structure):
    # <sys/resource.h>, struct rusage_info_v2: a uuid, then 20 uint64 fields.
    _fields_ = [("uuid", ctypes.c_uint8 * 16)] + [(f"f{i}", ctypes.c_uint64) for i in range(20)]


WINDOWS_PATH = re.compile(r"^[A-Za-z]:\\")
LIBPROC = ctypes.CDLL(ctypes.util.find_library("proc") or "/usr/lib/libproc.dylib")


def disk_bytes(pid):
    """(read, written) since the process began, or None when it can't be had (gone, another user)."""
    info = RusageInfoV2()
    if LIBPROC.proc_pid_rusage(pid, RUSAGE_INFO_V2, ctypes.byref(info)) != 0:
        return None
    return info.f16, info.f17  # ri_diskio_bytesread, ri_diskio_byteswritten


def processes():
    """Wine's processes: a Windows program (ps shows its Windows path, "C:\\…") or a wineserver."""
    out = subprocess.run(["ps", "-axww", "-o", "pid=,stat=,%cpu=,rss=,command="],
                         capture_output=True, text=True, timeout=10).stdout
    rows = []
    for line in out.splitlines():
        parts = line.split(None, 4)
        if len(parts) < 5:
            continue
        pid, stat, cpu, rss, command = parts
        if not WINDOWS_PATH.match(command) and not command.rstrip().endswith("/wineserver"):
            continue
        rows.append((int(pid), stat, cpu, rss, command))
    return rows


def threads(pid):
    """The process's threads (ps -M: a line each, after the header), "" when it's gone."""
    out = subprocess.run(["ps", "-M", "-p", str(pid)], capture_output=True, text=True, timeout=10).stdout
    lines = out.splitlines()
    return str(len(lines) - 1) if len(lines) > 1 else ""


def short(command):
    """The program's name, not its path (no user folders in the result)."""
    for token in command.replace("\\", "/").split():
        if token.lower().endswith(".exe") or token.endswith("/wineserver"):
            return token.rsplit("/", 1)[-1]
    return command.rsplit("/", 1)[-1][:40]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--game", required=True, help="part of the game's .exe name, e.g. b1-Win64-Shipping")
    parser.add_argument("--limit", type=int, default=300, help="seconds at most")
    args = parser.parse_args()
    start = time.monotonic()
    first = {}
    seen = False
    print("t\tpid\tname\tstat\tcpu\trss_kb\tthreads\tread_mb\twritten_mb", flush=True)
    while time.monotonic() - start < args.limit:
        t = time.monotonic() - start
        rows = processes()
        game_here = False
        for pid, stat, cpu, rss, command in rows:
            name = short(command)
            read = written = count = ""
            if args.game.lower() in command.lower():
                game_here = seen = True
                count = threads(pid)
                got = disk_bytes(pid)
                if got:
                    base = first.setdefault(pid, got)
                    read = f"{(got[0] - base[0]) / 1e6:.1f}"
                    written = f"{(got[1] - base[1]) / 1e6:.1f}"
            print(f"{t:.1f}\t{pid}\t{name}\t{stat}\t{cpu}\t{rss}\t{count}\t{read}\t{written}", flush=True)
        if seen and not game_here:
            print(f"{t:.1f}\t-\tgame gone\t\t\t\t\t\t", flush=True)
            return 0
        time.sleep(1)
    print(f"{time.monotonic() - start:.1f}\t-\tlimit reached\t\t\t\t\t\t", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
