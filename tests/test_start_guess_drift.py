"""Tests for tests/StartGuessProbe/drift.py (the measure's games against what the installed games show today).
Invented games, no personal paths. Run: python3 -m unittest tests/test_start_guess_drift.py"""

import contextlib
import importlib.util
import io
import json
import pathlib
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("start_guess_drift", ROOT / "tests" / "StartGuessProbe" / "drift.py")
tool = importlib.util.module_from_spec(spec)
spec.loader.exec_module(tool)


def kind(**changes):
    base = {"antiCheat": False, "apis": ["d3d11"], "bits": 64, "engine": "unity", "engineVersion": "6000.3", "middleware": ["steamworks"]}
    base.update(changes)
    return base


def probed(name, predicted, app=None, **changes):
    entry = {"name": name, "kind": kind(**changes), "predicted": predicted}
    if app is not None:
        entry["appID"] = app
    return entry


class DriftTest(unittest.TestCase):
    def test_a_game_read_as_before_says_so(self):
        game = {"name": "Alpha", "key": "steam.1", "featuresFrom": "evidence", "kind": kind(), "works": ["dxmt"], "fails": []}
        lines, missing, drifted = tool.compare([("games.json", game)], [probed("Alpha Folder", "dxmt", app=1)])
        self.assertEqual(lines, ["Alpha (games.json): as read today"])
        self.assertEqual((missing, drifted), ([], False))

    def test_new_directx_in_the_files_is_drift_and_names_the_way(self):
        # OxyRail's case: the fixture knew DirectX 11 alone, the files show the Agility SDK now, the first way got a switch.
        game = {"name": "Alpha", "key": "steam.1", "featuresFrom": "evidence", "kind": kind(), "works": ["dxmt", "dxvk"], "fails": []}
        today = probed("Whatever", "dxmt -force-d3d11", app=1, apis=["d3d12", "d3d11"], d3d12From="agility")
        lines, _, drifted = tool.compare([("games.json", game)], [today])
        self.assertTrue(drifted)
        self.assertIn("apis d3d11 → d3d11+d3d12", lines[0])
        self.assertNotIn("d3d12From", lines[0], "where DirectX 12 showed counts only where the fixture wrote it down")
        self.assertIn("today's first way dxmt -force-d3d11 isn't documented", lines[0])

    def test_the_order_of_directx_names_is_no_drift(self):
        game = {"name": "Alpha", "key": "steam.1", "kind": kind(apis=["d3d12", "d3d11"]), "works": ["dxmt"], "fails": []}
        _, _, drifted = tool.compare([("games.json", game)], [probed("x", "dxmt", app=1, apis=["d3d11", "d3d12"])])
        self.assertFalse(drifted)

    def test_a_way_documented_to_fail_is_named(self):
        game = {"name": "Alpha", "key": "steam.1", "kind": kind(), "works": ["dxvk"], "fails": ["dxmt"]}
        lines, _, drifted = tool.compare([("games.json", game)], [probed("x", "dxmt", app=1)])
        self.assertFalse(drifted)
        self.assertIn("today's first way dxmt is documented to fail", lines[0])

    def test_a_game_out_of_the_quote_has_no_way_to_compare(self):
        game = {"name": "Alpha", "key": "steam.1", "scored": False, "kind": kind(), "works": ["d3dmetal"], "fails": ["dxmt"]}
        lines, _, _ = tool.compare([("games.json", game)], [probed("x", "dxmt", app=1)])
        self.assertEqual(lines, ["Alpha (games.json): as read today"])

    def test_arguments_beside_a_directx_11_switch_dont_count(self):
        game = {"name": "Alpha", "key": "steam.1", "kind": kind(), "works": ["d3dmetal -dx12"], "fails": []}
        lines, _, _ = tool.compare([("games.json", game)], [probed("x", "d3dmetal", app=1)])
        self.assertEqual(lines, ["Alpha (games.json): as read today"])

    def test_games_without_a_number_are_found_by_their_folder(self):
        game = {"name": "Dead Planet 2 - Definitive Edition", "key": "epic.Crow", "kind": kind(), "works": ["dxmt"], "fails": []}
        lines, missing, _ = tool.compare([("games.json", game)], [probed("DeadPlanet2", "dxmt"), probed("Other", "dxmt")])
        self.assertEqual((len(lines), missing), (1, []))
        # … a short folder name matches nothing by chance, and a game that isn't there is named.
        lines, missing, _ = tool.compare([("games.json", game)], [probed("Dead", "dxmt")])
        self.assertEqual((lines, missing), ([], ["Dead Planet 2 - Definitive Edition"]))

    def test_a_rebuilt_entry_isnt_asked_for_its_libraries(self):
        game = {"name": "Alpha", "key": "steam.1", "featuresFrom": "log+doc", "kind": kind(middleware=[]), "works": ["dxmt"], "fails": []}
        lines, _, drifted = tool.compare([("games.json", game)], [probed("x", "dxmt", app=1)])
        self.assertEqual((lines, drifted), (["Alpha (games.json): as read today"], False))
        game["featuresFrom"] = "evidence"
        lines, _, drifted = tool.compare([("games.json", game)], [probed("x", "dxmt", app=1)])
        self.assertIn("middleware – → steamworks", lines[0])
        self.assertTrue(drifted, "a rule may ask what a game brings along")

    def test_where_directx_12_showed_and_a_program_of_its_own(self):
        game = {"name": "Alpha", "key": "steam.1", "kind": kind(apis=["d3d11", "d3d12"], d3d12From="import"), "works": ["dxmt"], "fails": []}
        lines, _, drifted = tool.compare([("games.json", game)], [probed("x", "dxmt", app=1, apis=["d3d11", "d3d12"], d3d12From="text")])
        self.assertIn("d3d12From import → text", lines[0])
        self.assertFalse(drifted, "no rule asks where DirectX 12 showed")
        today = probed("x", "dxmt", app=1, apis=["d3d11", "d3d12"], d3d12From="import")
        today["d3d12Program"] = True
        lines, _, drifted = tool.compare([("games.json", game)], [today])
        self.assertIn("d3d12Program False → True", lines[0])
        self.assertTrue(drifted)

    def test_a_way_that_runs_with_its_remedy_is_documented(self):
        game = {"name": "Alpha", "key": "steam.1", "kind": kind(), "works": ["d3dmetal"], "fails": ["dxmt"], "worksWithNeeds": ["dxmt"]}
        lines, _, _ = tool.compare([("blind.json", game)], [probed("x", "dxmt", app=1)])
        self.assertEqual(lines, ["Alpha (blind.json): as read today"])

    def test_an_open_prediction_says_where_todays_rules_differ(self):
        game = {"name": "Alpha", "key": "steam.1", "kind": kind(), "works": [], "fails": [], "predicted": "d3dmetal"}
        lines, _, _ = tool.compare([("blind.json", game)], [probed("x", "dxmt", app=1)])
        self.assertIn("predicted d3dmetal, today dxmt", lines[0])
        lines, _, _ = tool.compare([("blind.json", game)], [probed("x", "d3dmetal", app=1)])
        self.assertEqual(lines, ["Alpha (blind.json): as read today"])

    def test_the_command_reads_its_files_and_ends_with_1_on_drift(self):
        with tempfile.TemporaryDirectory() as folder:
            folder = pathlib.Path(folder)
            fixture = {"games": [{"name": "Alpha", "key": "steam.1", "kind": kind(), "works": ["dxmt"], "fails": []}],
                       "soft": [{"name": "Beta", "key": "steam.2", "kind": kind(), "works": ["dxmt"], "fails": []}]}
            (folder / "games.json").write_text(json.dumps(fixture), encoding="utf-8")
            (folder / "probe.json").write_text(json.dumps([probed("a", "dxmt", app=1, bits=32)]), encoding="utf-8")
            out = io.StringIO()
            with contextlib.redirect_stdout(out):
                code = tool.main([str(folder / "probe.json"), str(folder / "games.json")])
            self.assertEqual(code, 1)
            self.assertIn("bits 64 → 32", out.getvalue())
            self.assertIn("not installed, not compared: Beta", out.getvalue())

    def test_the_fixtures_of_the_measure_are_read(self):
        names = [game.get("name") for _, game in tool.fixture_games(tool.FIXTURES)]
        self.assertIn("OxyRail", names)
        self.assertIn("Gunman Contracts - Stand Alone", names, "soft entries are compared too")
        self.assertIn("Palworld", names, "and the open predictions of blind.json")


if __name__ == "__main__":
    unittest.main()
