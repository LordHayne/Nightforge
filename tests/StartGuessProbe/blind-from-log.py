#!/usr/bin/env python3
"""Proposes entries for tests/StartGuessTest/fixtures/blind.json from the records of real starts (docs/ENTWURF-SMARTER-START.md,
section 7, "Blinder Teil"). Only reads; writes nothing, the output is for the one who checks it.

What is blind: the first way the way rules named before anyone knew whether it works. Two files of Nightforge hold it:
  - start-evidence.jsonl: one line per event with the time, the way, `known`, `profiled`, the `kind` read from the game's files, and
    what came of the start (`worked`, `failed`, `ended`, `gaveUp`). It has the dates the log lacks.
  - wine.log: the line "Start plan for <game>: a, b, c; now a, <why>" (no time stamp). Used to check that the first plan agrees with
    the first start and to name the rule; a plan the evidence doesn't confirm makes the game "open", never "clear".

A game is a clear case when
  - its first record in the evidence is a start at or after --since (the build with the smarter start went in on 14.12.2026 00:13),
  - that start was neither `known` (the way had proven itself) nor `profiled` (a profile shaped it),
  - the way rules the start used are older than the start (`changed` of --rules is before it), and
  - the result is plain: the first way `worked` (hit), or it `failed` and a later way `worked` (miss), before anything else.
A start that only `ended` (the player quit, no verdict), an open one, or a game that is already in games.json or blind.json is listed
as "OPEN" with the reason, not proposed. An `ended` without `picture` (not judged: Nightforge ended first, or a newer start began)
counts as no end at all.

    blind-from-log.py [--since ISO] [--evidence FILE] [--log FILE ...] [--rules FILE] [--games FILE] [--blind FILE] [--json]

Without --json: readable lines. With --json: the entries for blind.json's "games" list (clear cases only), to paste after a look.
No personal path is ever printed; games are named by the name Nightforge recorded.
"""

import argparse
import datetime
import json
import os
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
SUPPORT = pathlib.Path(os.path.expanduser("~/Library/Application Support/Nightforge"))
# 14.12.2026 00:13 in Berlin (UTC+1): when the build with the smarter start went in.
DEFAULT_SINCE = "2026-12-13T23:13:00Z"

PLAN = re.compile(r"Start plan for (?P<name>.+?): (?P<ways>[^;]+); now (?P<now>[^,]+?)(?:, (?P<why>.*))?$")


def parse_time(text):
    text = text.strip()
    if text.endswith("Z"):
        text = text[:-1] + "+00:00"
    parsed = datetime.datetime.fromisoformat(text)
    return parsed if parsed.tzinfo else parsed.replace(tzinfo=datetime.timezone.utc)


def read_evidence(path):
    """Evidence lines in the order of their time; lines that aren't JSON objects with a time are skipped."""
    lines = []
    for raw in pathlib.Path(path).read_text(encoding="utf-8", errors="replace").splitlines():
        try:
            entry = json.loads(raw)
            entry["_at"] = parse_time(entry["at"])
        except (ValueError, KeyError, TypeError, AttributeError):
            continue
        if "game" in entry and "event" in entry:
            lines.append(entry)
    return sorted(lines, key=lambda e: e["_at"])


def read_plans(paths):
    """{game name: [(now way, why or None), ...]} from the "Start plan for" lines, in file order. `paths`: one log or
    several, oldest first (the log rolls over to wine.previous.log, and a plan can lie in either)."""
    plans = {}
    if not paths:
        return plans
    for path in ([paths] if isinstance(paths, (str, os.PathLike)) else paths):
        if not path or not pathlib.Path(path).exists():
            continue
        with open(path, encoding="utf-8", errors="replace") as handle:
            for raw in handle:
                at = raw.find("[nightforge] Start plan for ")
                if at < 0:
                    continue
                match = PLAN.search(raw[at + len("[nightforge] "):].rstrip("\n"))
                if match:
                    plans.setdefault(match["name"], []).append((match["now"].strip(), (match["why"] or "").strip() or None))
    return plans


def known_keys(*paths):
    """The games already in a fixture: its counted ones ("games") and those with a soft proof ("soft", games.json)."""
    keys = set()
    for path in paths:
        if path and pathlib.Path(path).exists():
            try:
                document = json.loads(pathlib.Path(path).read_text(encoding="utf-8"))
            except ValueError:
                continue
            keys.update(g.get("key") for g in document.get("games", []) + document.get("soft", []))
    return keys


def classify(events, since, rules_changed, plans, already):
    """One game's events (in time order) -> (clear entry or None, note: the verdict or the reason it isn't clear)."""
    first = events[0]
    name = next((e.get("name") for e in events if e.get("name")), first["game"])
    if first["game"] in already:
        return None, f"{name}: already in games.json or blind.json"
    if first["event"] != "started":
        return None, f"{name}: the first record isn't a start"
    if first["_at"] < since:
        return None, f"{name}: seen before the build ({first['at']})"
    if first.get("known") or first.get("profiled"):
        return None, f"{name}: the first start was known or shaped by a profile, not a prediction of the rules"
    if rules_changed and rules_changed > first["_at"]:
        return None, f"{name}: the rules in the repository are newer than the start; use the `changed` of the list the build carried"
    predicted = first.get("way")
    if not predicted:
        return None, f"{name}: the first start names no way"
    plan = plans.get(name)
    if plan and not any(now == predicted for now, _ in plan):
        return None, f"{name}: the log's plan said '{plan[0][0]}', the first start used '{predicted}'"
    works, fails = [], []
    for event in events[1:]:
        way = event.get("way")
        # An end without `picture` wasn't judged – Nightforge ended first, or a newer start began (StartEvidence.End.picture):
        # it says nothing, as no end did before 21.12.2026.
        if event["event"] == "ended" and event.get("picture") is None:
            continue
        if event["event"] == "worked" and way:
            works.append(way)
            break
        if event["event"] == "failed" and way:
            if way not in fails:
                fails.append(way)
        elif event["event"] in ("ended", "gaveUp") and not fails:
            return None, f"{name}: the first start only ended ({event.get('reason') or 'no verdict'}), no result"
    if not works:
        return None, f"{name}: no way has worked yet" + (f" (failed: {', '.join(fails)})" if fails else "")
    why = next((w for now, w in plan if now == predicted and w), None) if plan else None
    why = why or "no plan line in the log"
    day = first["_at"].astimezone(datetime.timezone.utc).strftime("%Y-%m-%d")
    entry = {
        "name": name,
        "key": first["game"],
        "featuresFrom": "evidence",
        "kind": first.get("kind", {}),
        "predicted": predicted,
        "predictedOn": day,
        "rulesChanged": None,
        "works": works,
        "fails": fails,
        "proof": f"start-evidence of {day} on this Mac, first start on '{predicted}' (plan: {why}), result by LaunchHealth",
    }
    return entry, ("hit" if predicted in works else "miss") + f" ({why})"


def propose(evidence, plans, since, rules_changed_text, already):
    """-> (clear: [(entry, note)], open: [note]) for the games the evidence has records of since `since`."""
    rules_changed = parse_time(rules_changed_text) if rules_changed_text else None
    by_game = {}
    for event in evidence:
        by_game.setdefault(event["game"], []).append(event)
    clear, open_ = [], []
    for events in by_game.values():
        if events[-1]["_at"] < since:
            continue
        entry, note = classify(events, since, rules_changed, plans, already)
        if entry:
            entry["rulesChanged"] = rules_changed_text
            clear.append((entry, note))
        else:
            open_.append(note)
    return clear, open_


def main(argv=None):
    parser = argparse.ArgumentParser(description="Proposes blind.json entries from start-evidence.jsonl and wine.log (read only).")
    parser.add_argument("--since", default=DEFAULT_SINCE)
    parser.add_argument("--evidence", default=str(SUPPORT / "start-evidence.jsonl"))
    parser.add_argument("--log", action="append",
                        help="a Wine log with the plan lines; repeat for several, oldest first (default: wine.previous.log, wine.log)")
    parser.add_argument("--rules", default=str(ROOT / "profiles" / "way-rules.json"))
    parser.add_argument("--games", default=str(ROOT / "tests/StartGuessTest/fixtures/games.json"))
    parser.add_argument("--blind", default=str(ROOT / "tests/StartGuessTest/fixtures/blind.json"))
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args(argv)
    since = parse_time(args.since)
    if not pathlib.Path(args.evidence).exists():
        print("no start-evidence.jsonl there", file=sys.stderr)
        return 1
    logs = args.log or [str(SUPPORT / "Logs" / "wine.previous.log"), str(SUPPORT / "Logs" / "wine.log")]
    rules = json.loads(pathlib.Path(args.rules).read_text(encoding="utf-8")).get("changed")
    clear, open_ = propose(read_evidence(args.evidence), read_plans(logs), since, rules, known_keys(args.games, args.blind))
    if args.json:
        print(json.dumps([entry for entry, _ in clear], indent=1, ensure_ascii=False, sort_keys=True))
        return 0
    print(f"starts since {args.since}: {len(clear)} clear, {len(open_)} not proposed (rules of {rules})")
    for entry, note in clear:
        print(f"CLEAR  {entry['name']} | predicted {entry['predicted']} | works {entry['works']} fails {entry['fails']} | {note}")
    for note in open_:
        print(f"OPEN   {note}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
