#!/usr/bin/env python3
"""Puts two groups of measuring runs side by side and names a difference only where it is larger than the spread
inside the groups. A run is one line "Play measure of <game>: …" in Nightforge's wine.log, written behind the hidden
switch gameTest.measurePlay (Sources/Nightforge/PlayMeasure.swift; how it is measured: docs/LIVETEST-0.4.md, block F).

Per group (three runs each, the middle one counts) and per figure: the median and the spread (highest minus lowest
run). The difference of the medians counts only if it is larger than the larger of the two spreads – and, so that the
rounding of the log's numbers doesn't pass for a difference, larger than one step of the figure's last digit. A group
of fewer than three runs gets no verdict. Besides the figures: what differs between the groups in the conditions the
lines carry (way, version, limit, MetalFX, power, energy mode …) – a comparison is worth something when exactly one
thing differs – and what spoils a run (battery, Low Power Mode, a hot or short of memory Mac, runs of different length).

The inputs are only read: wine.log files (or any text with the lines in it). Nothing in the output names a path.

Usage: messlauf-vergleich.py --a FILE [FILE ...] --b FILE [FILE ...] [--game NAME] [--label-a TEXT] [--label-b TEXT] [--markdown FILE|-]
"""

import argparse
import pathlib
import re
import statistics
import sys

MARKER = "Play measure of "
HEAD = re.compile(r"Play measure of (.+?): (\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ)(?:, (.*))?$")
LEAST_RUNS = 3
LENGTH_TOLERANCE = 0.10

# key, label, unit, digits, which way is better ("up", "down" or None)
FIGURES = (
    ("avg", "Ø FPS", "", 1, "up"),
    ("low1", "1-%-Tief (FPS)", "", 1, "up"),
    ("late", "Frames über dem Doppelten des Solls", " %", 1, "down"),
    ("longest", "Längster Frame", " ms", 1, "down"),
    ("gpu", "GPU-Zeit je Frame (Median)", " ms", 1, "down"),
    ("gfx", "Grafikspeicher (höchster)", " MB", 0, "down"),
    ("proc", "Prozessspeicher (höchster)", " MB", 0, "down"),
    ("cpu_avg", "CPU der Prozesse (ps, Mittel)", " %", 0, "down"),
    ("cpu_peak", "CPU der Prozesse (ps, höchster)", " %", 0, "down"),
    ("rss_peak", "Speicher der Prozesse (ps, höchster)", " MB", 0, "down"),
)

# What may differ between two groups, and what has to be the same inside one. Pairs ("a/b") count by their start.
CONDITIONS = (
    ("way", "Weg"), ("nightforge", "Nightforge"), ("engine", "Engine"), ("limit", "Limit"), ("refresh", "Bildwiederholrate"),
    ("metalfx", "MetalFX"), ("throttled", "gedrosselt"), ("mode", "Energiemodus"), ("power", "Stromquelle"), ("adapter", "Netzteil"),
    ("lowpower", "Stromsparmodus"),
)
MODES = {"automatic": "Automatisch", "low-power": "Stromsparen", "high-power": "Hohe Leistung"}


def number(text):
    try:
        return float(text)
    except ValueError:
        return None


def pair(text):
    """"nominal/fair" as ("nominal", "fair"); "?" is a state that wasn't read."""
    start, _, end = text.partition("/")
    return (None if start == "?" else start, None if end in ("", "?") else end)


def parse_run(line):
    """One line as a run, or None where it isn't one."""
    found = HEAD.search(line)
    if not found:
        return None
    run = {"game": found.group(1), "at": found.group(2), "outside": False, "noFrames": False}
    for part in (found.group(3) or "").split(", "):
        words = part.split(" ")
        key, value = words[0], " ".join(words[1:])
        if part == "outside only":
            run["outside"] = True
        elif part == "no frames":
            run["noFrames"] = True
        elif key in ("way", "nightforge", "engine", "mode"):
            run[key] = value
        elif key == "limit":
            run["limit"] = "keins" if value == "none" else value
        elif key == "refresh":
            run["refresh"] = value
        elif key == "MetalFX":
            run["metalfx"] = value
        elif key == "throttled":
            run["throttled"] = value
        elif key == "frames" and len(words) >= 4:
            run["frames"], run["seconds"] = number(words[1]), number(words[3])
        elif key in ("avg", "low1", "late", "longest", "gpu", "gfx", "proc", "target"):
            run[key] = number(words[1])
        elif key == "ps" and words[1:2] == ["samples"]:
            run["ps_samples"] = number(words[2])
        elif key == "cpu" and len(words) >= 3:
            run["cpu_" + words[1]] = number(words[2])
        elif key == "rss" and len(words) >= 3:
            run["rss_peak"] = number(words[2])
        elif key in ("thermal", "lowpower", "power", "pressure", "adapter"):
            run[key] = pair(value)
    return run


def read_runs(paths):
    """Every run in the files, in the order they stand. A file that can't be read is an error, not silence."""
    runs = []
    for path in paths:
        text = pathlib.Path(path).read_text(encoding="utf-8", errors="replace")
        for line in text.splitlines():
            if MARKER in line:
                run = parse_run(line[line.index(MARKER):])
                if run:
                    runs.append(run)
    return runs


def step(digits):
    return 10 ** -digits


def spread(values):
    return max(values) - min(values) if values else 0.0


def summary(runs, key):
    """The median, the spread and the count of a figure over a group's runs; None where no run has it."""
    values = [run.get(key) for run in runs if run.get(key) is not None]
    if not values:
        return None
    return {"median": statistics.median(values), "spread": spread(values), "n": len(values), "values": values}


def verdict(a, b, digits, better):
    """What a difference of two groups is: ("none", why) where nothing can be said, ("gleich", …) or ("real", sign)
    with sign +1 where B is higher. Larger than both spreads and than one step of the last digit, or it isn't one."""
    if a is None or b is None:
        return "none", "nicht in beiden Gruppen gemessen"
    if a["n"] < LEAST_RUNS or b["n"] < LEAST_RUNS:
        return "none", f"keine Aussage: weniger als {LEAST_RUNS} Läufe"
    difference = b["median"] - a["median"]
    limit = max(a["spread"], b["spread"], step(digits))
    if abs(difference) > limit + 1e-9:
        return "real", 1 if difference > 0 else -1
    return "within", "innerhalb der Streuung"


def verdict_text(kind, detail, better):
    if kind in ("none", "within"):
        return detail
    if better is None:
        return "B höher" if detail > 0 else "B niedriger"
    good = (detail > 0) == (better == "up")
    return ("B besser" if good else "B schlechter") + (" (höher)" if detail > 0 else " (niedriger)")


def cell(value, digits, unit):
    if value is None:
        return "–"
    return f"{value:.{digits}f}".replace(".", ",") + unit


def condition(run, key):
    """The value a run has of a condition, as text; None where the line doesn't say."""
    value = run.get(key)
    if isinstance(value, tuple):
        value = value[0]
    if value is None:
        return None
    return MODES.get(value, value) if key == "mode" else value


def conditions_of(runs):
    """Per condition the values a group's runs have (without the ones that don't say)."""
    found = {}
    for key, _ in CONDITIONS:
        found[key] = sorted({condition(run, key) for run in runs if condition(run, key) is not None})
    return found


def differences(a_runs, b_runs):
    """(what differs between the groups, what is uneven inside a group)."""
    a, b = conditions_of(a_runs), conditions_of(b_runs)
    between, inside = [], []
    for key, label in CONDITIONS:
        for name, values in (("A", a[key]), ("B", b[key])):
            if len(values) > 1:
                inside.append(f"Gruppe {name}: {label} uneinheitlich ({', '.join(values)})")
        if len(a[key]) == 1 and len(b[key]) == 1 and a[key] != b[key]:
            between.append((label, a[key][0], b[key][0]))
    return between, inside


def states(runs, key):
    """The start and the end of a state per run, as "start → end" with how often it came."""
    counts = {}
    for run in runs:
        value = run.get(key)
        if not value:
            continue
        start, end = value
        text = f"{start or '?'} → {end or '?'}"
        counts[text] = counts.get(text, 0) + 1
    return ", ".join(f"{text}{f' ×{count}' if count > 1 else ''}" for text, count in sorted(counts.items()))


def warnings(name, runs):
    """What spoils a group's runs for a comparison."""
    found = []
    if any("battery" in (run.get("power") or ()) for run in runs):
        found.append(f"Gruppe {name}: ein Lauf auf Akku")
    if any("on" in (run.get("lowpower") or ()) for run in runs):
        found.append(f"Gruppe {name}: ein Lauf im Stromsparmodus")
    hot = [run for run in runs if any(state in ("serious", "critical") for state in (run.get("thermal") or ()))]
    if hot:
        found.append(f"Gruppe {name}: {len(hot)} Lauf/Läufe mit Wärmezustand „serious“ oder „critical“")
    warm = [run for run in runs if (run.get("thermal") or (None,))[0] not in (None, "nominal")]
    if warm:
        found.append(f"Gruppe {name}: {len(warm)} Lauf/Läufe begannen auf einem schon warmen Mac")
    pressed = [run for run in runs if any(state not in (None, "normal") for state in (run.get("pressure") or ()))]
    if pressed:
        found.append(f"Gruppe {name}: {len(pressed)} Lauf/Läufe bei Speicherdruck über „normal“")
    lengths = [run["frames"] for run in runs if run.get("frames")]
    if lengths and (max(lengths) - min(lengths)) > LENGTH_TOLERANCE * statistics.median(lengths):
        found.append(f"Gruppe {name}: die Läufe sind unterschiedlich lang ({int(min(lengths))} bis {int(max(lengths))} Frames), "
                     "die Strecke war nicht dieselbe")
    if len(runs) < LEAST_RUNS:
        found.append(f"Gruppe {name}: nur {len(runs)} Lauf/Läufe, für ein Urteil braucht es {LEAST_RUNS}")
    return found


def compare(a_runs, b_runs):
    """Everything the two outputs say, as data."""
    rows = []
    for key, label, unit, digits, better in FIGURES:
        a, b = summary(a_runs, key), summary(b_runs, key)
        if a is None and b is None:
            continue
        kind, detail = verdict(a, b, digits, better)
        rows.append({"key": key, "label": label, "unit": unit, "digits": digits, "a": a, "b": b, "kind": kind,
                     "text": verdict_text(kind, detail, better), "difference": (b["median"] - a["median"]) if a and b else None})
    between, inside = differences(a_runs, b_runs)
    notes = warnings("A", a_runs) + warnings("B", b_runs) + inside
    if len(between) > 1:
        notes.append("Mehr als eine Bedingung unterscheidet sich: ein Unterschied in den Zahlen lässt sich keiner Ursache allein zuschreiben")
    if not between and a_runs and b_runs:
        notes.append("Keine Bedingung unterscheidet sich, soweit die Zeilen sie nennen: gleiche Läufe, dann zeigt die Tabelle die Streuung")
    states_rows = [(label, states(a_runs, key), states(b_runs, key))
                   for key, label in (("thermal", "Wärmezustand Anfang → Ende"), ("pressure", "Speicherdruck Anfang → Ende"),
                                      ("power", "Stromquelle Anfang → Ende"), ("adapter", "Netzteil Anfang → Ende"))]
    states_rows = [row for row in states_rows if row[1] or row[2]]
    return {"rows": rows, "between": between, "notes": notes, "states": states_rows, "counts": (len(a_runs), len(b_runs))}


def figure_cells(row):
    a, b = row["a"], row["b"]
    unit, digits = row["unit"], row["digits"]
    return [row["label"],
            cell(a and a["median"], digits, unit), cell(a and a["spread"], digits, unit),
            cell(b and b["median"], digits, unit), cell(b and b["spread"], digits, unit),
            cell(row["difference"], digits, unit) if row["difference"] is not None else "–", row["text"]]


def header(label_a, label_b):
    return ["Messwert", f"{label_a}: Median", "Streuung", f"{label_b}: Median", "Streuung", "Unterschied", "Urteil"]


def terminal(result, game, label_a, label_b):
    """A small table for the terminal."""
    lines = [f"{game}: {label_a} ({result['counts'][0]} Läufe) gegen {label_b} ({result['counts'][1]} Läufe)", ""]
    table = [header(label_a, label_b)] + [figure_cells(row) for row in result["rows"]]
    widths = [max(len(line[index]) for line in table) for index in range(len(table[0]))]
    for number_, line in enumerate(table):
        lines.append("  ".join(text.ljust(widths[index]) if index in (0, 6) else text.rjust(widths[index]) for index, text in enumerate(line)).rstrip())
        if number_ == 0:
            lines.append("  ".join("-" * width for width in widths))
    lines += ["", "Bedingungen, die sich unterscheiden: " + ("; ".join(f"{label}: {a} → {b}" for label, a, b in result["between"]) or "keine")]
    lines += [f"{label}: {a or '–'} | {b or '–'}" for label, a, b in result["states"]]
    lines += [""] + [f"! {note}" for note in result["notes"]]
    return "\n".join(lines).rstrip() + "\n"


def markdown(result, game, label_a, label_b):
    """The same as Markdown."""
    escape = lambda text: text.replace("|", "\\|")
    lines = [f"## Messlauf-Vergleich: {escape(game)}", "",
             f"{escape(label_a)} ({result['counts'][0]} Läufe) gegen {escape(label_b)} ({result['counts'][1]} Läufe). Je Gruppe zählt der mittlere Lauf "
             "(Median); die Streuung ist der Abstand zwischen dem höchsten und dem niedrigsten Lauf. Ein Unterschied wird nur genannt, "
             "wenn er größer ist als die größere der beiden Streuungen.", "",
             "| " + " | ".join(header(escape(label_a), escape(label_b))) + " |", "|---|---:|---:|---:|---:|---:|---|"]
    lines += ["| " + " | ".join(figure_cells(row)) + " |" for row in result["rows"]]
    lines += ["", "**Bedingungen, die sich unterscheiden:** " + ("; ".join(f"{label}: {escape(a)} → {escape(b)}" for label, a, b in result["between"]) or "keine")]
    if result["states"]:
        lines += ["", f"| Zustand des Macs | {escape(label_a)} | {escape(label_b)} |", "|---|---|---|"]
        lines += [f"| {label} | {a or '–'} | {b or '–'} |" for label, a, b in result["states"]]
    if result["notes"]:
        lines += [""] + [f"- {note}" for note in result["notes"]]
    return "\n".join(lines) + "\n"


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--a", nargs="+", required=True, help="wine.log files (or text with the lines) of the first group, one run per line")
    parser.add_argument("--b", nargs="+", required=True, help="the same for the second group")
    parser.add_argument("--game", help="the game's name as the lines say it (needed where the files hold several games)")
    parser.add_argument("--label-a", default="A", help="what group A stands for (\"DXMT\")")
    parser.add_argument("--label-b", default="B", help="what group B stands for (\"D3DMetal\")")
    parser.add_argument("--markdown", metavar="FILE", help="also write the table as Markdown to FILE; \"-\" prints it instead of the terminal table")
    options = parser.parse_args(argv)
    try:
        a_all, b_all = read_runs(options.a), read_runs(options.b)
    except OSError as error:
        print(f"! {error.strerror or error}: {pathlib.Path(error.filename).name if error.filename else ''}", file=sys.stderr)
        return 2
    games = sorted({run["game"] for run in a_all + b_all})
    game = options.game
    if not game:
        if len(games) > 1:
            print("! Die Dateien enthalten mehrere Spiele, --game wählt eines: " + "; ".join(games), file=sys.stderr)
            return 2
        game = games[0] if games else None
    a_runs, b_runs = [run for run in a_all if run["game"] == game], [run for run in b_all if run["game"] == game]
    if not a_runs or not b_runs:
        print(f"! Keine Läufe gefunden (A: {len(a_runs)}, B: {len(b_runs)}) – gesucht sind Zeilen \"Play measure of …\" im Protokoll", file=sys.stderr)
        return 2
    result = compare(a_runs, b_runs)
    if options.markdown == "-":
        sys.stdout.write(markdown(result, game, options.label_a, options.label_b))
        return 0
    sys.stdout.write(terminal(result, game, options.label_a, options.label_b))
    if options.markdown:
        pathlib.Path(options.markdown).write_text(markdown(result, game, options.label_a, options.label_b), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
