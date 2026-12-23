#!/usr/bin/env python3
"""Compares the games of the measure (tests/StartGuessTest/fixtures) with what Nightforge reads from the installed
games today, so that the quote isn't counted on features the app no longer reads (OxyRail stood there with DirectX 11
alone for ten days after its files had begun to show DirectX 12, 23.12.2026).

    tests/StartGuessProbe/run.sh --json --launch <library folders> > probe.json
    tests/StartGuessProbe/drift.py probe.json [games.json blind.json ...]

Reads only its arguments. Prints one line per game found in both: what differs (fixture → today), and for an open
prediction of blind.json whether today's rules would pick another way. Games that aren't installed are named at the end.
Ends with 1 where a feature that a way rule may ask differs (engine, version, width, DirectX, launcher, what the game
brings along), else with 0. An entry rebuilt from logs and docs ('log+doc') never knew what the game brings along and
is compared without it."""

import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
FIXTURES = [ROOT / "tests" / "StartGuessTest" / "fixtures" / name for name in ("games.json", "blind.json")]
# What a way rule may ask of a game's files (WayRule.conditions) and what keeps the rules from a game; a difference here
# can change the first way. Where DirectX 12 showed (d3d12From) is compared only where the fixture wrote it down.
DECIDING = ["engine", "engineVersion", "bits", "apis", "launcher", "antiCheat"]
D3D11_SWITCHES = {"-dx11", "-d3d11", "-force-d3d11"}


def plain(name):
    """A name as a folder may spell it: letters and digits only."""
    return re.sub(r"[^a-z0-9]", "", name.lower())


def way_class(way):
    """As tests/StartGuessTest compares ways: the layer and a DirectX 11 switch."""
    parts = way.split()
    return " ".join(parts[:1] + [part for part in parts[1:] if part in D3D11_SWITCHES])


def fixture_games(paths):
    games = []
    for path in paths:
        document = json.loads(pathlib.Path(path).read_text(encoding="utf-8"))
        for part in ("games", "soft"):
            for game in document.get(part) or []:
                games.append((pathlib.Path(path).name, game))
    return games


def find(game, probed):
    """The installed game a fixture entry means: by Steam's number, else by a name one of which holds the other."""
    key = game.get("key", "")
    if key.startswith("steam."):
        for entry in probed:
            if str(entry.get("appID")) == key[len("steam."):]:
                return entry
    name = plain(game.get("name", ""))
    for entry in probed:
        folder = plain(entry.get("name", ""))
        if len(folder) >= 6 and (folder in name or name in folder):
            return entry
    return None


def shown(value):
    if isinstance(value, list):
        return "+".join(str(item) for item in value) or "–"
    return "–" if value is None else str(value)


def differences(game, entry):
    """(deciding, other): the features that differ, as text."""
    then, now = game.get("kind", {}), entry.get("kind", {})
    deciding = []
    for feature in DECIDING:
        before, after = then.get(feature), now.get(feature)
        if feature == "apis":
            before, after = sorted(before or []), sorted(after or [])
        if before != after:
            deciding.append(f"{feature} {shown(before)} → {shown(after)}")
    if bool(game.get("d3d12Program")) != bool(entry.get("d3d12Program")):
        deciding.append(f"d3d12Program {shown(bool(game.get('d3d12Program')))} → {shown(bool(entry.get('d3d12Program')))}")
    # A rebuilt entry ('log+doc') never knew what the game brings along: nothing to compare there.
    if game.get("featuresFrom") != "log+doc" and sorted(then.get("middleware") or []) != sorted(now.get("middleware") or []):
        deciding.append(f"middleware {shown(sorted(then.get('middleware') or []))} → {shown(sorted(now.get('middleware') or []))}")
    other = []
    if then.get("d3d12From") is not None and then.get("d3d12From") != now.get("d3d12From"):
        other.append(f"d3d12From {shown(then.get('d3d12From'))} → {shown(now.get('d3d12From'))}")
    return deciding, other


def verdict(game, entry):
    """What today's first way is against the fixture: a documented way, a failing one, or another than predicted."""
    today = entry.get("predicted")
    # A game kept out of the quote (an anti-cheat, no way judged) has no first way to hold against the probe's.
    if not today or game.get("scored") is False:
        return None
    way = way_class(today)
    if not game.get("works") and not game.get("fails"):
        predicted = game.get("predicted")
        return None if predicted is None or way_class(predicted) == way else f"predicted {predicted}, today {today}"
    if way in {way_class(item) for item in game.get("works", []) + (game.get("worksWithNeeds") or [])}:
        return None
    if way in {way_class(item) for item in game.get("fails", [])}:
        return f"today's first way {today} is documented to fail"
    return f"today's first way {today} isn't documented"


def compare(games, probed):
    """(lines, missing, drifted): the report, the fixture games not installed, whether a deciding feature differs."""
    lines, missing, drifted = [], [], False
    for source, game in games:
        entry = find(game, probed)
        if entry is None:
            missing.append(game.get("name", "?"))
            continue
        deciding, other = differences(game, entry)
        way = verdict(game, entry)
        if deciding:
            drifted = True
        notes = deciding + other + ([way] if way else [])
        lines.append(f"{game.get('name', '?')} ({source}): " + ("; ".join(notes) if notes else "as read today"))
    return lines, missing, drifted


def main(arguments):
    if not arguments or arguments[0] in ("-h", "--help"):
        print(__doc__)
        return 2
    probed = json.loads(pathlib.Path(arguments[0]).read_text(encoding="utf-8"))
    lines, missing, drifted = compare(fixture_games(arguments[1:] or FIXTURES), probed)
    for line in lines:
        print(line)
    if missing:
        print("not installed, not compared: " + ", ".join(missing))
    return 1 if drifted else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
