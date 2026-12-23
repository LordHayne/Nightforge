#!/usr/bin/env python3
"""Writes the games of site/geprueft/spiele.json into the site: every cover on geprueft/, a row of them on the
landing page, and their number wherever a page names it. The pages stay plain HTML, readable without JavaScript.

An entry says what was seen on a Mac, never what someone else reports (docs/LAEUFT-LISTE.md):
  state  runs (played, or its way is proven) · limited (runs, "de"/"en" say what's off) · starts (only the start was seen)
  way    mac · dxmt · d3dmetal · wined3d · dxvk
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
WAYS = {
    "mac": ("Mac-Version", "Mac version"),
    "dxmt": ("Windows-Version über DXMT", "Windows version through DXMT"),
    "d3dmetal": ("Windows-Version über D3DMetal", "Windows version through D3DMetal"),
    "wined3d": ("Windows-Version über WineD3D", "Windows version through WineD3D"),
    "dxvk": ("Windows-Version über DXVK", "Windows version through DXVK"),
}
STORES = ("Steam", "Epic", "GOG", "Battle.net")
MONTHS = {"10": ("Oktober", "October"), "11": ("November", "November"), "12": ("Dezember", "December")}
ONLY_STARTED = ("Bisher ist nur der Start geprüft.", "Only the start has been tested so far.")
NEXT = ("Geprüft mit einem Testbau der nächsten Version.", "Tested with a build of the coming version.")
# The covers on the landing page, in this order.
FRONT = ("Hogwarts Legacy", "Overwatch", "No Man’s Sky", "Control", "It Takes Two", "Valheim", "REANIMAL", "Metal Gear Solid V: The Phantom Pain")


def both(pair):
    return "".join(f'<span lang="{lang}">{html.escape(text, quote=False)}</span>' for lang, text in zip(("de", "en"), pair))


def cover(game):
    tag = "Mac" if game["way"] == "mac" else game["store"]
    return (f'<span class="cover" style="--h:{game["hue"]}"><span class="cover-tag">{tag}</span>'
            f'<span class="cover-name">{html.escape(game.get("short", game["name"]), quote=False)}</span></span>')


def notes(game):
    lines = [(game["de"], game["en"])] if "de" in game else []
    if game["state"] == "starts":
        lines.append(ONLY_STARTED)
    if game.get("next"):
        lines.append(NEXT)
    return lines


def entry(game):
    year, month = game["when"].split("-")
    name = html.escape(game["name"], quote=False)
    kind = "mac" if game["way"] == "mac" else "windows"
    facts = [(("Store", "Store"), (game["store"],) * 2), (("Fassung", "Version"), WAYS[game["way"]]),
             (("Geprüft", "Tested"), tuple(f"{m} {year}" for m in MONTHS[month]))]
    return "\n".join([
        f'        <li class="game" data-name="{html.escape(game["name"].lower())}" data-kind="{kind}" data-store="{game["store"]}">',
        '          <details>',
        f'            <summary>{cover(game)}<span class="state {game["state"]}">{both(STATES[game["state"]])}</span></summary>',
        '            <div class="sheet">',
        f'              <h2>{name}</h2>',
        *(f'              <p>{both(line)}</p>' for line in notes(game)),
        '              <dl>' + "".join(f"<div><dt>{both(what)}</dt><dd>{both(value)}</dd></div>" for what, value in facts) + '</dl>',
        '            </div>',
        '          </details>',
        '        </li>'])


def check_data(games):
    names = [game["name"] for game in games]
    assert names == sorted(names, key=str.lower), "spiele.json: sort the games by name"
    assert len(set(names)) == len(names), "spiele.json: a game is in it twice"
    for game in games:
        assert game["state"] in STATES and game["way"] in WAYS and game["store"] in STORES, game["name"]
        assert game["when"].split("-")[1] in MONTHS, f'{game["name"]}: name the month in MONTHS'
        assert ("de" in game) == ("en" in game), f'{game["name"]}: a note needs both languages'
        assert game["state"] != "limited" or "de" in game, f'{game["name"]}: say what is off'
    assert not set(FRONT) - set(names), "a game of the landing page is missing"


def filled(page, games):
    by_name = {game["name"]: game for game in games}
    parts = {"games": "\n".join(entry(game) for game in games),
             "covers": "\n".join(f"        <li>{cover(by_name[name])}</li>" for name in FRONT)}
    for mark, body in parts.items():
        page = re.sub(rf"(<!-- {mark}:[^\n]*-->\n).*?([ ]*<!-- /{mark} -->)", lambda m: m[1] + body + "\n" + m[2], page, flags=re.S)
    return re.sub(r"(<span data-games>)\d*(</span>)", rf"\g<1>{len(games)}\2", page)


def main():
    games = json.loads((SITE / "geprueft/spiele.json").read_text(encoding="utf-8"))
    check_data(games)
    stale = []
    for path in sorted(SITE.rglob("index.html")):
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
