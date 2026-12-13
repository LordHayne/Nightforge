"""Tests for scripts/build-file-detection.py and the file it made, profiles/file-detection.json (anti-cheat and launchers by file
name from SteamDB's FileDetectionRuleSets, MIT). Run: python3 -m unittest tests/test_build_file_detection.py"""

import importlib.util
import json
import pathlib
import re
import subprocess
import sys
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
SCRIPT = ROOT / "scripts" / "build-file-detection.py"
spec = importlib.util.spec_from_file_location("build_file_detection", SCRIPT)
build = importlib.util.module_from_spec(spec)
spec.loader.exec_module(build)

INI = r"""; File paths always use / as the path separator
[Evidence]
CFG = \.cfg$ ; idTech1
MUS_OGG = (?:^|/)mus\_\w++\.ogg$

[AntiCheat]
BattlEye = (?:^|/)BEService(?:_x64)?\.exe$
PunkBuster[] = (?:^|/)(?:PnkBstrA|pbsvc)\.exe$
PunkBuster[] = (?:^|/)Punkbuster(?:$|/)
XIGNCODE3 = \.xem$ ; the module

[SDK]
ZStandard = (?:^|/)zstd\.dll$

[Launcher]
Glyph = ^GlyphClient\.cfg$
Ubisoft[] = (?:^|/)UbisoftConnectInstaller\.exe$
"""


class ReadRulesTests(unittest.TestCase):
    def test_only_the_two_sections_in_the_files_order(self):
        rules = build.read_rules(INI)
        self.assertEqual(list(rules), ["antiCheat", "launcher"])
        self.assertEqual(rules["antiCheat"], {
            "BattlEye": [r"(?:^|/)BEService(?:_x64)?\.exe$"],
            "PunkBuster": [r"(?:^|/)(?:PnkBstrA|pbsvc)\.exe$", r"(?:^|/)Punkbuster(?:$|/)"],
            "XIGNCODE3": [r"\.xem$"],
        })
        self.assertEqual(rules["launcher"], {"Glyph": [r"^GlyphClient\.cfg$"], "Ubisoft": [r"(?:^|/)UbisoftConnectInstaller\.exe$"]})

    def test_other_sections_are_not_read(self):
        self.assertEqual(build.read_rules(INI.replace("[Launcher]", "Bad = (a+)+$\n[Launcher]"))["launcher"]["Glyph"],
                         [r"^GlyphClient\.cfg$"])

    def test_a_rule_beyond_the_accepted_syntax_stops_the_build(self):
        for line in [r"Bad = (?:^|/)bad\w++\.exe$", "Bad = (a+)+$", "Bad = .*", "Bad = (?=x)y", r"Bad = \d\.dll$"]:
            with self.assertRaises(ValueError, msg=line):
                build.read_rules(INI.replace("[SDK]", line + "\n[SDK]"))

    def test_broken_lines_and_names(self):
        for broken in ["BattlEye = (?:^|/)other\\.exe$",  # twice without []
                       "Not a rule", "Bad-Name = x\\.exe$"]:
            with self.assertRaises(ValueError, msg=broken):
                build.read_rules(INI.replace("[SDK]", broken + "\n[SDK]"))
        with self.assertRaises(ValueError):
            build.read_rules(INI.replace("[Launcher]", "[Other]"))  # a section missing


class SyntaxTests(unittest.TestCase):
    """The same part of the syntax as the app's (FileDetection.check, tests/FileDetectionTest)."""

    def test_accepted(self):
        for good in [r"(?:^|/)BEService(?:_x64)?\.exe$", r"\.xem$", r"^(?:GameCenter)?_chromeresources", r"(?:^|/)Punkbuster(?:$|/)",
                     r"(?:^|/)(?:EasyAntiCheat(?:_x64)?|eac_server64)\.dll$", "Adobe AIR", r"a\-b\_c"]:
            self.assertIsNotNone(build.check_pattern(good), good)
        self.assertEqual(build.check_pattern(r"(?:^|/)BEService(?:_x64)?\.exe$"), (4, "beservice"))
        self.assertEqual(build.check_pattern(r"(?:^|/)(?:EasyAntiCheat(?:_x64)?|eac_server64)\.dll$"), (6, ".dll"))
        self.assertIsNotNone(build.check_pattern("(?:a|b)" * 6))

    def test_refused(self):
        for bad in ["(a+)+$", "(?:a+)+b", "(?:a|aa)*c", "a*", "a+", "a{2,}", "a{2}", ".", ".*", "[a-z]", "(a)", "(?=a)", "(?!a)",
                    "(?<=a)b", r"\w", r"\d", r"\b", r"\1", "a??", "(?:a)?+", "(?:a", "a)", "", "ä", "a;b", "a" * 201,
                    "(?:(?:(?:(?:(?:a)))))", "(?:a|b)" * 7, "(?:a)?" * 7, "a?" * 7, None]:
            self.assertIsNone(build.check_pattern(bad), bad)


class ShippedFileTests(unittest.TestCase):
    """profiles/file-detection.json as it is in the repository and the app."""

    document = json.loads((ROOT / "profiles" / "file-detection.json").read_text(encoding="utf-8"))

    def test_its_shape_and_where_it_comes_from(self):
        self.assertEqual(self.document["formatVersion"], build.FORMAT_VERSION)
        source = self.document["source"]
        self.assertEqual(source["repository"], "https://github.com/SteamDatabase/FileDetectionRuleSets")
        self.assertRegex(source["commit"], r"^[0-9a-f]{40}$")
        self.assertRegex(source["fetched"], r"^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$")
        self.assertEqual((source["license"], source["licenseFile"]), ("MIT", "LICENSE-filedetectionrulesets"))
        self.assertEqual(set(self.document) - {"about"}, {"formatVersion", "source", "antiCheat", "launcher"})

    def test_every_rule_is_one_the_app_takes(self):
        for key in ("antiCheat", "launcher"):
            names = [entry["name"] for entry in self.document[key]]
            self.assertEqual(len(names), len(set(names)), key)
            for entry in self.document[key]:
                self.assertRegex(entry["name"], r"^[A-Za-z0-9_]{1,40}$")
                self.assertTrue(1 <= len(entry["patterns"]) <= build.MAX_PATTERNS_PER_NAME, entry["name"])
                for pattern in entry["patterns"]:
                    self.assertIsNotNone(build.check_pattern(pattern), pattern)

    def test_the_builder_makes_it_again_from_its_own_rules(self):
        # The file as an ini again, read back: nothing was added or changed by hand.
        ini = "".join(f"[{section}]\n" + "".join(f"{entry['name']}{'[]' if len(entry['patterns']) > 1 else ''} = {pattern}\n"
                                                for entry in self.document[key] for pattern in entry["patterns"])
                      for section, key in build.SECTIONS.items())
        source = self.document["source"]
        rebuilt = build.document(build.read_rules(ini), source["commit"], source["commitDate"], source["fetched"])
        self.assertEqual(rebuilt, self.document)

    def test_the_licence_travels_with_it(self):
        licence = (ROOT / "profiles" / "LICENSE-filedetectionrulesets").read_text(encoding="utf-8")
        self.assertIn("MIT License", licence)
        self.assertIn("Copyright (c) 2021 SteamDB", licence)
        self.assertIn(self.document["source"]["commit"], licence)
        script = (ROOT / "build.sh").read_text(encoding="utf-8")
        self.assertIn('cp profiles/file-detection.json "$OUT/Contents/Resources/file-detection.json"', script)
        self.assertIn('cp profiles/LICENSE-filedetectionrulesets "$OUT/Contents/Resources/LICENSE-filedetectionrulesets"', script)
        self.assertIn("LICENSE-filedetectionrulesets", (ROOT / "Resources" / "THIRD_PARTY_NOTICES.txt").read_text(encoding="utf-8"))
        self.assertIn('"LICENSE-filedetectionrulesets"', (ROOT / "Sources" / "Nightforge" / "SettingsView.swift").read_text(encoding="utf-8"))

    def test_every_anti_cheat_has_its_effect_in_the_apps_table(self):
        swift = (ROOT / "Sources" / "Nightforge" / "FileDetection.swift").read_text(encoding="utf-8")
        tabled = set(re.findall(r'AntiCheatSystem\(id: "(\w+)"', swift))
        self.assertEqual({entry["name"] for entry in self.document["antiCheat"]} - tabled, set())


class CommandTests(unittest.TestCase):
    def test_writes_the_file_and_refuses_a_made_up_commit(self):
        with tempfile.TemporaryDirectory() as folder:
            rules, out = pathlib.Path(folder) / "rules.ini", pathlib.Path(folder) / "out.json"
            rules.write_text(INI, encoding="utf-8")
            base = [sys.executable, "-I", str(SCRIPT), str(rules), "--commit-date", "2026-04-02T00:58:29+02:00",
                    "--fetched", "2026-12-13T18:25:00Z", "--out", str(out)]
            refused = subprocess.run(base + ["--commit", "HEAD"], capture_output=True, text=True)
            self.assertNotEqual(refused.returncode, 0)
            self.assertFalse(out.exists())
            done = subprocess.run(base + ["--commit", "a" * 40], capture_output=True, text=True)
            self.assertEqual(done.returncode, 0, done.stderr)
            written = json.loads(out.read_text(encoding="utf-8"))
            self.assertEqual([entry["name"] for entry in written["antiCheat"]], ["BattlEye", "PunkBuster", "XIGNCODE3"])
            self.assertEqual(written["source"]["commit"], "a" * 40)


if __name__ == "__main__":
    unittest.main()
