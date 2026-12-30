"""The games on the site: spiele.json is sound, and the pages show exactly what it says (scripts/site-games.py)."""

import importlib.util
import json
import pathlib
import subprocess
import sys
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
SCRIPT = ROOT / "scripts/site-games.py"
spec = importlib.util.spec_from_file_location("site_games", SCRIPT)
site_games = importlib.util.module_from_spec(spec)
spec.loader.exec_module(site_games)
GAMES = json.loads((ROOT / "site/geprueft/spiele.json").read_text(encoding="utf-8"))


class SiteGamesTest(unittest.TestCase):
    def test_pages_are_up_to_date(self):
        run = subprocess.run([sys.executable, str(SCRIPT), "--check"], capture_output=True, text=True)
        self.assertEqual(run.returncode, 0, run.stdout + run.stderr)

    def test_every_game_is_on_the_page_once(self):
        page = (ROOT / "site/geprueft/index.html").read_text(encoding="utf-8")
        self.assertEqual(page.count('class="game"'), len(GAMES))
        self.assertIn(f"<span data-games>{len(GAMES)}</span>", (ROOT / "site/index.html").read_text(encoding="utf-8"))

    def test_unsound_entries_are_refused(self):
        for change in ({"state": "limited", "de": None, "en": None},  # says it has limits, but not which
                       {"way": "vkd3d"}, {"de": "Nur deutsch.", "en": None}, {"when": "2026-13"}, {"mac": ["M9"]},
                       {"mac": ["M5"], "fps": {"value": 60, "mac": "M5 Pro"}},  # a rate of a Mac it was never on
                       {"state": "starts", "fps": {"value": 60, "mac": "M5"}}):  # a rate, but nobody saw more than the start
            with self.subTest(change):
                game = {key: value for key, value in {**GAMES[0], **change}.items() if value is not None}
                with self.assertRaises(AssertionError):
                    site_games.check_data([game] + GAMES[1:])

    def test_only_started_and_test_build_are_said(self):
        text = site_games.entry({"name": "A & B", "store": "Steam", "way": "dxmt", "state": "starts", "when": "2026-12", "mac": [], "next": True, "hue": 1})
        self.assertIn("Bisher ist nur der Start geprüft.", text)
        self.assertIn("Testbau der nächsten Version", text)
        self.assertIn('<span class="g-name">A &amp; B</span>', text)
        self.assertIn('<span class="g-mac">–</span>', text)  # nobody wrote the chip down

    def test_a_rate_names_its_mac_and_a_row_without_more_to_say_stays_plain(self):
        game = {"name": "A", "store": "Steam", "way": "d3dmetal", "state": "runs", "when": "2026-12", "mac": ["M5", "M5 Pro"], "hue": 1}
        self.assertNotIn("<details>", site_games.entry(game))
        text = site_games.entry({**game, "fps": {"value": 50, "mac": "M5", "about": True}, "controller": True})
        self.assertIn("Um 50 FPS auf dem M5.", text)
        self.assertIn("Around 50 FPS on M5.", text)
        self.assertIn('data-controller="yes"', text)


if __name__ == "__main__":
    unittest.main()
