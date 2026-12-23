"""The games on the site: spiele.json is sound, and the pages show exactly what it says (scripts/site-games.py)."""

import importlib.util
import json
import pathlib
import subprocess
import sys

import pytest

ROOT = pathlib.Path(__file__).resolve().parent.parent
SCRIPT = ROOT / "scripts/site-games.py"
spec = importlib.util.spec_from_file_location("site_games", SCRIPT)
site_games = importlib.util.module_from_spec(spec)
spec.loader.exec_module(site_games)
GAMES = json.loads((ROOT / "site/geprueft/spiele.json").read_text())


def test_pages_are_up_to_date():
    run = subprocess.run([sys.executable, str(SCRIPT), "--check"], capture_output=True, text=True)
    assert run.returncode == 0, run.stdout + run.stderr


def test_every_game_is_on_the_page_once():
    page = (ROOT / "site/geprueft/index.html").read_text()
    assert page.count('class="game"') == len(GAMES)
    assert f"<span data-games>{len(GAMES)}</span>" in (ROOT / "site/index.html").read_text()


@pytest.mark.parametrize("change", [
    {"state": "limited", "de": None, "en": None},  # says it has limits, but not which
    {"way": "vkd3d"},
    {"de": "Nur deutsch.", "en": None},
    {"when": "2026-13"},
])
def test_unsound_entries_are_refused(change):
    game = {key: value for key, value in {**GAMES[0], **change}.items() if value is not None}
    with pytest.raises(AssertionError):
        site_games.check_data([game] + GAMES[1:])


def test_only_started_and_test_build_are_said():
    game = {"name": "A & B", "store": "Steam", "way": "dxmt", "state": "starts", "when": "2026-12", "next": True, "hue": 1}
    text = site_games.entry(game)
    assert "Bisher ist nur der Start geprüft." in text and "Testbau der nächsten Version" in text
    assert "<h2>A &amp; B</h2>" in text
