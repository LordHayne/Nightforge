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
                       {"way": "vkd3d"}, {"de": "Nur deutsch.", "en": None}, {"when": "2026-13"}):
            with self.subTest(change):
                game = {key: value for key, value in {**GAMES[0], **change}.items() if value is not None}
                with self.assertRaises(AssertionError):
                    site_games.check_data([game] + GAMES[1:])

    def test_only_started_and_test_build_are_said(self):
        text = site_games.entry({"name": "A & B", "store": "Steam", "way": "dxmt", "state": "starts", "when": "2026-12", "next": True, "hue": 1})
        self.assertIn("Bisher ist nur der Start geprüft.", text)
        self.assertIn("Testbau der nächsten Version", text)
        self.assertIn("<h2>A &amp; B</h2>", text)


if __name__ == "__main__":
    unittest.main()
