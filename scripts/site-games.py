#!/usr/bin/env python3
"""Writes the games of site/geprueft/spiele.json into the site and the README: the list on geprueft/, a few of its rows on
the landing page and in the README, and their number wherever a page names it. The pages stay plain HTML, readable without
JavaScript.

An entry says what was seen on a Mac, never what someone else reports (docs/LAEUFT-LISTE.md):
  state  runs (played, or its way is proven) · limited (runs, "de"/"en" say what's off) · starts (only the start was seen)
  way    mac · dxmt · d3dmetal · wined3d · dxvk
  when   year and month of the newest test · mac  the chips it was seen on, empty where nobody wrote it down
  fps    frames a second seen in the game itself, on which chip ("about": roughly) – never from a menu
  controller  true: played with a controller, not what the store says about it
  next   true: seen with a test build of the coming version, not with the released one

Usage: site-games.py [--check]   (--check changes nothing and fails when a page is out of date)
"""

import html
import json
import pathlib
import re
import sys

SITE = pathlib.Path(__file__).resolve().parent.parent / "site"
STATES = {"runs": ("Läuft", "Runs"), "limited": ("Läuft mit Abstrichen", "Runs with limits"), "starts": ("Startet", "Starts")}
WAYS = {"mac": ("Mac-Version", "Mac version"), "dxmt": ("DXMT",) * 2, "d3dmetal": ("D3DMetal",) * 2,
        "wined3d": ("WineD3D",) * 2, "dxvk": ("DXVK",) * 2}
CHIPS = ("M5", "M5 Pro")
STORES = ("Steam", "Epic", "GOG", "Battle.net")
MONTHS = {"10": ("Okt.", "Oct"), "11": ("Nov.", "Nov"), "12": ("Dez.", "Dec")}
ONLY_STARTED = ("Bisher ist nur der Start geprüft.", "Only the start has been tested so far.")
CONTROLLER = ("Mit Controller gespielt.", "Played with a controller.")
NEXT = ("Geprüft mit einem Testbau der nächsten Version.", "Tested with a build of the coming version.")
# The rows on the landing page and in the README, in this order.
FRONT = ("God of War Ragnarök", "Hogwarts Legacy", "Overwatch", "No Man’s Sky", "It Takes Two")
README = ("God of War Ragnarök", "Black Myth: Wukong Benchmark Tool", "GTFO", "OxyRail", "Overcooked! 2", "The Forest",
          "Hogwarts Legacy", "Overwatch", "No Man’s Sky", "Control", "It Takes Two", "Valheim", "REANIMAL")


def both(pair):
    return "".join(f'<span lang="{lang}">{html.escape(text, quote=False)}</span>' for lang, text in zip(("de", "en"), pair))


def rate(game):
    """"60 FPS", as measured; None where nobody did."""
    fps = game.get("fps")
    return tuple(f"{about if fps.get('about') else ''}{fps['value']} FPS" for about in ("um ", "around ")) if fps else None


def result(game):
    fps = rate(game)
    return f'<span class="state {game["state"]}">{both(STATES[game["state"]])}</span>' + (f'<span class="fps">{both(fps)}</span>' if fps else "")


def notes(game):
    lines = [(game["de"], game["en"])] if "de" in game else []
    if "fps" in game:
        chip = game["fps"]["mac"]
        lines.insert(0, tuple(f"{fps} {on} {chip}." for fps, on in zip(rate(game), ("auf dem", "on"))))
        lines[0] = (lines[0][0][0].upper() + lines[0][0][1:], lines[0][1][0].upper() + lines[0][1][1:])
    if game.get("controller"):
        lines.append(CONTROLLER)
    if game["state"] == "starts":
        lines.append(ONLY_STARTED)
    if game.get("next"):
        lines.append(NEXT)
    return lines


def month(game):
    year, number = game["when"].split("-")
    return tuple(f"{name} {year}" for name in MONTHS[number])


def entry(game):
    name = html.escape(game["name"], quote=False)
    pad = '<svg class="i pad" aria-hidden="true"><use href="#i-pad"/></svg>' if game.get("controller") else ""
    said = " ".join(both(line) for line in notes(game))
    head = (f'<span class="g-name">{name}{pad}</span><span class="g-result">{result(game)}</span><span class="g-facts"><span class="g-store">{game["store"]}</span>'
            f'<span class="g-way">{both(WAYS[game["way"]])}</span><span class="g-mac">{", ".join(game["mac"]) or "–"}</span>'
            f'<span class="g-when">{both(month(game))}</span></span>')
    row = (f'          <details><summary class="row">{head}</summary><p class="said">{said}</p></details>' if said
           else f'          <div class="row">{head}</div>')
    return "\n".join([
        f'        <li class="game" data-name="{html.escape(game["name"].lower())}" data-way="{game["way"]}" data-store="{game["store"]}"'
        f' data-controller="{"yes" if game.get("controller") else ""}" data-when="{game["when"]}">', row, '        </li>'])


def front(game):
    name = html.escape(game.get("short", game["name"]), quote=False)
    return f'        <li><span>{name}</span><span>{both(rate(game) or STATES[game["state"]])}</span></li>'


def readme_row(game):
    way = "Mac version" if game["way"] == "mac" else f'Windows · {WAYS[game["way"]][1]}'
    said = (rate(game)[1] + (f' on {game["fps"]["mac"]}' if len(game["mac"]) > 1 else "") if "fps" in game else "Runs") + (f'. {game["en"]}' if "en" in game else "")
    return f'| {game["name"]} | {game["store"]} | {way} | {", ".join(game["mac"])} | {said.rstrip(".")} | {month(game)[1]} |'


def check_data(games):
    names = [game["name"] for game in games]
    assert names == sorted(names, key=str.lower), "spiele.json: sort the games by name"
    assert len(set(names)) == len(names), "spiele.json: a game is in it twice"
    for game in games:
        assert game["state"] in STATES and game["way"] in WAYS and game["store"] in STORES, game["name"]
        assert game["when"].split("-")[1] in MONTHS, f'{game["name"]}: name the month in MONTHS'
        assert ("de" in game) == ("en" in game), f'{game["name"]}: a note needs both languages'
        assert game["state"] != "limited" or "de" in game, f'{game["name"]}: say what is off'
        assert set(game["mac"]) <= set(CHIPS), f'{game["name"]}: name the chip in CHIPS'
        if "fps" in game:
            assert game["fps"]["mac"] in game["mac"] and game["state"] != "starts", f'{game["name"]}: a rate needs its Mac, and more than a start'
    assert not set(FRONT + README) - set(names), "a game of the landing page or the README is missing"


def filled(page, games):
    by_name = {game["name"]: game for game in games}
    parts = {"games": "\n".join(entry(game) for game in games),
             "front": "\n".join(front(by_name[name]) for name in FRONT),
             "tested": "\n".join(["| Game | Store | Way | Mac | Result | Tested |", "|---|---|---|---|---|---|",
                                 *(readme_row(by_name[name]) for name in README)])}
    for mark, body in parts.items():
        page = re.sub(rf"(<!-- {mark}:[^\n]*-->\n).*?([ ]*<!-- /{mark} -->)", lambda m: m[1] + body + "\n" + m[2], page, flags=re.S)
    return re.sub(r"(<span data-games>)\d*(</span>)", rf"\g<1>{len(games)}\2", page)


def main():
    games = json.loads((SITE / "geprueft/spiele.json").read_text(encoding="utf-8"))
    check_data(games)
    stale = []
    for path in [*sorted(SITE.rglob("index.html")), SITE.parent / "README.md"]:
        old = path.read_text(encoding="utf-8")
        new = filled(old, games)
        if new != old:
            stale.append(str(path.relative_to(SITE.parent)))
            if "--check" not in sys.argv[1:]:
                path.write_text(new, encoding="utf-8")
    if stale:
        print(("out of date, run scripts/site-games.py: " if "--check" in sys.argv[1:] else "written: ") + ", ".join(stale))
    return 1 if stale and "--check" in sys.argv[1:] else 0


if __name__ == "__main__":
    sys.exit(main())
