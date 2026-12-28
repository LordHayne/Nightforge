"""macOS treats a bundle with the games category as a game, and with Game Mode on puts every other program on the
background role (priority 4, efficiency cores). Nightforge's curtain is full screen, so the app says it isn't one
(LSSupportsGameMode false, 21.12.2026); the category stays because the input reads it (InputRouter.frontAppIsGame).
The game's own bundle, "Nightforge Game.app", keeps true: its full-screen window gets the game its Game Mode."""
import pathlib
import plistlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent


class GameModePlistTests(unittest.TestCase):
    def test_the_app_is_no_game_for_macos_but_keeps_its_category(self):
        info = plistlib.loads((ROOT / "Resources/Info.plist").read_bytes())
        self.assertIs(info.get("LSSupportsGameMode"), False)
        self.assertEqual(info["LSApplicationCategoryType"], "public.app-category.games")

    def test_the_games_bundle_keeps_game_mode(self):
        engine = (ROOT / "Sources/Nightforge/Engine.swift").read_text()
        info = re.search(r'let info: \[String: Any\] = \[(.*?)\n\s*\]', engine[engine.index('"CFBundleName": "Nightforge Game"') - 400:], re.S)
        self.assertIsNotNone(info)
        self.assertIn('"LSSupportsGameMode": true', info.group(1))

    def test_no_other_bundle_of_ours_asks_for_game_mode(self):
        for source in (ROOT / "Sources/Nightforge").glob("*.swift"):
            if source.name != "Engine.swift":
                self.assertNotIn("LSSupportsGameMode", source.read_text(), source.name)
        self.assertNotIn("LSSupportsGameMode", (ROOT / "build.sh").read_text())


if __name__ == "__main__":
    unittest.main()
