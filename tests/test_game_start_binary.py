"""game-start.exe (wrapper/game-start.c) starts a game with variables of its own, past Steam. A binary that can't be read in a
review goes into the app only as the build whose SHA-256 lies beside it, and a release stops without one: the same rule, step
for step, as for way-check.exe, whose tests look at it closely (test_way_check_binary.py).
python3 -m unittest tests/test_game_start_binary.py"""
import hashlib
import os
import pathlib
import re
import subprocess
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
FLAGS = "-O2 -Wall -Wextra -municode -mwindows -static"


def workflow(name):
    text = (ROOT / f".github/workflows/{name}.yml").read_text()
    return text[text.index("\non:\n"):]


def build_step():
    """build.sh's lines that put game-start.exe into the app."""
    text = (ROOT / "build.sh").read_text()
    start = text.index('if [ -n "$MINGW" ]; then\n  "$MINGW" ' + FLAGS + " \\\n    -o \"$OUT/Contents/Resources/game-start.exe\"")
    return text[start:text.index("\nfi\n", start) + 4]


class GameStartTests(unittest.TestCase):
    def test_the_workflow_is_way_checks(self):
        expected = workflow("way-check").replace("way-check", "game-start").replace("-Werror -mwindows", "-Werror -municode -mwindows")
        self.assertEqual(workflow("game-start"), expected)
        self.assertIn(f"x86_64-w64-mingw32-gcc {FLAGS.replace('-Wextra', '-Wextra -Werror')}", expected)

    def build(self, folder, release):
        """The step on a Mac without mingw-w64, as GitHub's is."""
        environment = {key: value for key, value in os.environ.items() if key != "NIGHTFORGE_RELEASE"}
        environment.update({"OUT": str(folder / "app"), "MINGW": ""}, **({"NIGHTFORGE_RELEASE": "1"} if release else {}))
        return subprocess.run(["/bin/bash", "-c", "set -euo pipefail\n" + build_step()], cwd=folder, env=environment,
                              capture_output=True, text=True)

    def test_only_the_build_its_checksum_names_goes_in(self):
        with tempfile.TemporaryDirectory() as temp:
            folder = pathlib.Path(temp)
            app = folder / "app/Contents/Resources"
            app.mkdir(parents=True)
            (folder / "wrapper").mkdir()
            self.assertEqual(self.build(folder, release=True).returncode, 1, "a release without it stops")
            result = self.build(folder, release=False)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("No game-start.exe yet", result.stdout)
            binary = folder / "wrapper/game-start.exe"
            binary.write_bytes(b"MZ program")
            line = folder / "wrapper/game-start.exe.sha256"
            line.write_text(hashlib.sha256(b"what was reviewed").hexdigest() + "  game-start.exe\n")
            self.assertEqual(self.build(folder, release=True).returncode, 1, "another binary than the checksum's")
            self.assertFalse((app / "game-start.exe").exists())
            line.write_text(hashlib.sha256(b"MZ program").hexdigest() + "  game-start.exe\n")
            self.assertEqual(self.build(folder, release=True).returncode, 0)
            self.assertEqual((app / "game-start.exe").read_bytes(), b"MZ program")

    def test_the_checked_in_binary_matches_its_checksum(self):
        """Once there is one; until then the release build stops (above)."""
        binary, line = ROOT / "wrapper/game-start.exe", ROOT / "wrapper/game-start.exe.sha256"
        self.assertEqual(binary.exists(), line.exists(), "both or neither")
        if binary.exists():
            self.assertEqual(line.read_text().split(), [hashlib.sha256(binary.read_bytes()).hexdigest(), "game-start.exe"])

    def test_release_check_looks_at_the_file_itself(self):
        self.assertIn('bad "wrapper/game-start.exe is missing', (ROOT / "scripts/release-check.sh").read_text())

    def test_the_app_names_the_place_and_the_program_alike(self):
        """The LaunchOptions name the program by its place, and the process list is asked for the same name."""
        swift = (ROOT / "Sources/Nightforge/GameStarter.swift").read_text()
        self.assertIn('"drive_c/Program Files/Nightforge/game-start.exe"', swift)
        self.assertIn(r'#"\nightforge\game-start.exe"#', swift)
        self.assertTrue(re.search(r'forResource: "game-start", withExtension: "exe"', swift))


if __name__ == "__main__":
    unittest.main()
