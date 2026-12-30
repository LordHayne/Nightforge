"""A game in a bottle of the player's own (CrossOver) sets nothing up in Nightforge's Windows environment."""
import pathlib
import re
import unittest

MODEL = pathlib.Path(__file__).resolve().parent.parent / "Sources/Nightforge/LibraryModel.swift"


class OwnBottleTests(unittest.TestCase):
    def test_a_bottle_of_the_players_own_gets_no_runtimes(self):
        """`wine` is CrossOver's there, the prefix would be Nightforge's: nothing is asked or installed first."""
        text = MODEL.read_text(encoding="utf-8")
        body = text[text.index("{", text.index("func installRuntimes(")) + 1:]
        first = next(line.strip() for line in body.splitlines() if line.strip() and not line.strip().startswith("//"))
        self.assertTrue(re.fullmatch(r"guard game\.bottle\.isBuiltIn else \{ return \}", first), first)


if __name__ == "__main__":
    unittest.main()
