"""Tests for tests/StartGuessProbe/blind-from-log.py (proposes blind.json entries from start-evidence and the log).
Cleaned example lines: invented games, no personal paths. Run: python3 -m unittest tests/test_blind_from_log.py"""

import contextlib
import importlib.util
import io
import json
import pathlib
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("blind_from_log", ROOT / "tests" / "StartGuessProbe" / "blind-from-log.py")
tool = importlib.util.module_from_spec(spec)
spec.loader.exec_module(tool)

SINCE = tool.parse_time("2026-12-13T23:13:00Z")
KIND = {"antiCheat": False, "apis": ["d3d11"], "bits": 64, "engine": "unity", "engineVersion": "2022.3", "middleware": []}


def start(at, key, name, way, **extra):
    return {"at": at, "event": "started", "game": key, "name": name, "way": way, "known": False, "kind": KIND, **extra}


def end(at, key, event, way, **extra):
    return {"at": at, "event": event, "game": key, "way": way, **extra}


PLAN_LINES = (
    "info:  [nightforge] Start plan for Alpha: dxmt, dxvk, d3dmetal; now dxmt, its files match way rule R2b\n"
    "info:  [nightforge] Start plan for Beta: d3dmetal, dxmt -dx11, dxvk -dx11; now d3dmetal, the usual first way for DirectX 12\n"
    "info:  [nightforge] Start plan for Delta: dxmt, dxvk, d3dmetal; now dxmt, the usual first way for DirectX 11\n"
    "01a4:002c:trace:loaddll:build_module Loaded L\"C:\\\\windows\\\\system32\\\\ntdll.dll\" at 00006FFFFFF20000: builtin\n"
)

EVIDENCE = [
    # Alpha: first start after the build, worked on the first way: a hit
    start("2026-12-14T09:00:00Z", "steam.1", "Alpha", "dxmt"),
    end("2026-12-14T09:03:00Z", "steam.1", "worked", "dxmt"),
    # Beta: first way failed, the second worked: a miss
    start("2026-12-14T10:00:00Z", "steam.2", "Beta", "d3dmetal"),
    end("2026-12-14T10:02:00Z", "steam.2", "failed", "d3dmetal"),
    start("2026-12-14T10:02:30Z", "steam.2", "Beta", "dxmt -dx11"),
    end("2026-12-14T10:05:00Z", "steam.2", "worked", "dxmt -dx11"),
    # Gamma: a known way (it had proven itself): not a prediction
    start("2026-12-14T11:00:00Z", "steam.3", "Gamma", "dxmt", known=True),
    end("2026-12-14T11:03:00Z", "steam.3", "worked", "dxmt"),
    # Delta: only ended, no verdict (an end Nightforge judged always says whether it had a picture)
    start("2026-12-14T12:00:00Z", "steam.4", "Delta", "dxmt"),
    end("2026-12-14T12:01:00Z", "steam.4", "ended", "dxmt", reason="quit by the player", picture=False),
    # Epsilon: seen before the build
    start("2026-12-10T12:00:00Z", "steam.5", "Epsilon", "dxmt"),
    end("2026-12-14T13:00:00Z", "steam.5", "worked", "dxmt"),
    # Zeta: a profile shaped the start
    start("2026-12-14T14:00:00Z", "steam.6", "Zeta", "dxmt", profiled=True),
    end("2026-12-14T14:03:00Z", "steam.6", "worked", "dxmt"),
    # Eta: already in games.json
    start("2026-12-14T15:00:00Z", "steam.7", "Eta", "dxmt"),
    end("2026-12-14T15:03:00Z", "steam.7", "worked", "dxmt"),
    # Theta: nothing came of it yet
    start("2026-12-14T16:00:00Z", "steam.8", "Theta", "dxmt"),
]


class BlindFromLogTest(unittest.TestCase):
    def propose(self, evidence=EVIDENCE, plans=None, rules="2026-12-13T13:55:28Z", already=("steam.7",)):
        plans = tool.read_plans(self.log(PLAN_LINES)) if plans is None else plans
        events = sorted((dict(e, _at=tool.parse_time(e["at"])) for e in evidence), key=lambda e: e["_at"])
        return tool.propose(events, plans, SINCE, rules, set(already))

    def log(self, text):
        folder = tempfile.mkdtemp()
        self.addCleanup(lambda: __import__("shutil").rmtree(folder, ignore_errors=True))
        path = pathlib.Path(folder) / "wine.log"
        path.write_text(text, encoding="utf-8")
        return path

    def test_plan_lines_are_read_and_wine_lines_ignored(self):
        plans = tool.read_plans(self.log(PLAN_LINES))
        self.assertEqual(plans["Alpha"], [("dxmt", "its files match way rule R2b")])
        self.assertEqual(plans["Beta"][0][0], "d3dmetal")
        self.assertEqual(set(plans), {"Alpha", "Beta", "Delta"})
        self.assertEqual(tool.read_plans(None), {})

    def test_plan_lines_are_read_from_the_log_before_the_roll_over_too(self):
        older = self.log("info:  [nightforge] Start plan for Omega: dxmt, dxvk; now dxmt, the usual first way for DirectX 11\n")
        newer = self.log(PLAN_LINES)
        plans = tool.read_plans([older, newer, older.parent / "missing.log"])
        self.assertEqual(plans["Omega"], [("dxmt", "the usual first way for DirectX 11")])
        self.assertEqual(plans["Alpha"][0][0], "dxmt")

    def test_hit_and_miss_are_clear(self):
        clear, _ = self.propose()
        by_name = {entry["name"]: (entry, note) for entry, note in clear}
        self.assertEqual(set(by_name), {"Alpha", "Beta"})
        alpha, note = by_name["Alpha"]
        self.assertEqual((alpha["predicted"], alpha["works"], alpha["fails"]), ("dxmt", ["dxmt"], []))
        self.assertEqual(alpha["predictedOn"], "2026-12-14")
        self.assertEqual(alpha["rulesChanged"], "2026-12-13T13:55:28Z")
        self.assertEqual(alpha["kind"], KIND)
        self.assertTrue(note.startswith("hit"), note)
        self.assertIn("rule R2b", note)
        beta, note = by_name["Beta"]
        self.assertEqual((beta["predicted"], beta["works"], beta["fails"]), ("d3dmetal", ["dxmt -dx11"], ["d3dmetal"]))
        self.assertTrue(note.startswith("miss"), note)

    def test_unclear_cases_are_listed_with_reasons_not_proposed(self):
        clear, open_ = self.propose()
        text = "\n".join(open_)
        self.assertEqual(len(clear), 2)
        self.assertIn("Gamma: the first start was known", text)
        self.assertIn("Delta: the first start only ended", text)
        self.assertIn("Epsilon: seen before the build", text)
        self.assertIn("Zeta: the first start was known or shaped by a profile", text)
        self.assertIn("Eta: already in games.json or blind.json", text)
        self.assertIn("Theta: no way has worked yet", text)

    def test_an_end_not_judged_counts_as_no_end(self):
        # StartEvidence.End.picture: an `ended` without `picture` – Nightforge ended first (closeLeftOpen, with the start's own
        # time), or a newer start began – reads as no end at all: Theta stays "no way has worked yet", and a start called off
        # unjudged before the next one worked takes nothing from that worked.
        closed = end("2026-12-14T16:00:00Z", "steam.8", "ended", "dxmt", reason="Nightforge ended before the start's end was on record")
        clear, open_ = self.propose(EVIDENCE + [closed])
        self.assertIn("Theta: no way has worked yet", "\n".join(open_))
        self.assertEqual(len(clear), 2)
        kappa = [start("2026-12-14T17:00:00Z", "steam.10", "Kappa", "dxmt"),
                 end("2026-12-14T17:01:00Z", "steam.10", "ended", "dxmt", reason="a newer start of the game began before its end was on record"),
                 start("2026-12-14T17:01:00Z", "steam.10", "Kappa", "dxmt"), end("2026-12-14T17:04:00Z", "steam.10", "worked", "dxmt")]
        clear, open_ = self.propose(EVIDENCE + kappa)
        self.assertEqual([entry["name"] for entry, _ in clear if entry["name"] == "Kappa"], ["Kappa"])
        # Red proof: the same end with a picture is one: Kappa's first start only ended.
        judged = [dict(kappa[1], picture=False) if index == 1 else one for index, one in enumerate(kappa)]
        clear, open_ = self.propose(EVIDENCE + judged)
        self.assertIn("Kappa: the first start only ended", "\n".join(open_))

    def test_a_game_untouched_since_the_build_is_not_mentioned(self):
        old = [start("2026-12-01T09:00:00Z", "steam.9", "Iota", "dxmt"), end("2026-12-01T09:03:00Z", "steam.9", "worked", "dxmt")]
        clear, open_ = self.propose(EVIDENCE + old)
        self.assertFalse(any("Iota" in note for note in open_))
        self.assertEqual(len(clear), 2)

    def test_rules_newer_than_the_start_make_it_not_blind(self):
        clear, open_ = self.propose(rules="2026-12-14T09:30:00Z")
        self.assertEqual([entry["name"] for entry, _ in clear], ["Beta"])
        self.assertTrue(any("Alpha: the rules in the repository are newer" in note for note in open_))

    def test_a_plan_that_disagrees_with_the_first_start_is_not_clear(self):
        plans = {"Alpha": [("d3dmetal", "the usual first way for DirectX 12")]}
        clear, open_ = self.propose(plans=plans)
        self.assertNotIn("Alpha", [entry["name"] for entry, _ in clear])
        self.assertTrue(any("Alpha: the log's plan said 'd3dmetal'" in note for note in open_))

    def test_without_a_plan_line_the_evidence_alone_decides_and_says_so(self):
        clear, _ = self.propose(plans={})
        by_name = {entry["name"]: note for entry, note in clear}
        self.assertIn("no plan line in the log", by_name["Alpha"])

    def test_damaged_evidence_lines_are_skipped(self):
        folder = tempfile.mkdtemp()
        self.addCleanup(lambda: __import__("shutil").rmtree(folder, ignore_errors=True))
        path = pathlib.Path(folder) / "start-evidence.jsonl"
        path.write_text("not json\n[1]\n{\"at\": \"yesterday\", \"game\": \"x\", \"event\": \"started\"}\n"
                        + json.dumps(EVIDENCE[0]) + "\n", encoding="utf-8")
        events = tool.read_evidence(path)
        self.assertEqual(len(events), 1)

    def test_command_line_prints_entries_for_blind_json_without_paths(self):
        folder = pathlib.Path(tempfile.mkdtemp())
        self.addCleanup(lambda: __import__("shutil").rmtree(folder, ignore_errors=True))
        evidence = folder / "start-evidence.jsonl"
        evidence.write_text("\n".join(json.dumps(e) for e in EVIDENCE) + "\n", encoding="utf-8")
        log = self.log(PLAN_LINES)
        empty = folder / "none.json"
        empty.write_text('{"games": [{"key": "steam.7"}]}', encoding="utf-8")
        # Rules of their own, from before every start above: the repository's get a new date with every rule.
        rules = folder / "way-rules.json"
        rules.write_text('{"changed": "2026-12-13T13:55:28Z"}', encoding="utf-8")
        argv = ["--evidence", str(evidence), "--log", str(log), "--games", str(empty), "--blind", str(empty),
                "--rules", str(rules)]
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            self.assertEqual(tool.main(argv + ["--json"]), 0)
        entries = json.loads(out.getvalue())
        self.assertEqual([e["name"] for e in entries], ["Alpha", "Beta"])
        self.assertNotIn(str(folder), out.getvalue())
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            self.assertEqual(tool.main(argv), 0)
        self.assertIn("2 clear", out.getvalue())
        self.assertNotIn(str(folder), out.getvalue())
        # Rules newer than the starts: none of them can count as blind.
        rules.write_text('{"changed": "2099-01-01T00:00:00Z"}', encoding="utf-8")
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            self.assertEqual(tool.main(argv + ["--json"]), 0)
        self.assertEqual(json.loads(out.getvalue()), [])

    def test_a_soft_proof_counts_as_known(self):
        """games.json keeps games proven only before the strict count apart ("soft"); they aren't blind either."""
        folder = pathlib.Path(tempfile.mkdtemp())
        self.addCleanup(lambda: __import__("shutil").rmtree(folder, ignore_errors=True))
        games = folder / "games.json"
        games.write_text('{"games": [{"key": "steam.1"}], "soft": [{"key": "steam.2"}]}', encoding="utf-8")
        self.assertEqual(tool.known_keys(str(games), None), {"steam.1", "steam.2"})
        self.assertIn("steam.2421750", tool.known_keys(str(ROOT / "tests/StartGuessTest/fixtures/games.json")),
                      "Gunman Contracts, a soft proof, is known")

    def test_missing_evidence_file_is_an_error_not_a_crash(self):
        with contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(tool.main(["--evidence", "/nonexistent/none.jsonl"]), 1)


if __name__ == "__main__":
    unittest.main()
