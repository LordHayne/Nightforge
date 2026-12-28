"""Tests for scripts/build-profiles.py. Run: python3 -m unittest tests/test_build_profiles.py"""

import importlib.util
import json
import pathlib
import re
import subprocess
import sys
import tempfile
import textwrap
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
SCRIPT = ROOT / "scripts" / "build-profiles.py"
spec = importlib.util.spec_from_file_location("build_profiles", SCRIPT)
build_profiles = importlib.util.module_from_spec(spec)
spec.loader.exec_module(build_profiles)


def translate(source: str):
    with tempfile.NamedTemporaryFile("w", suffix=".py", delete=False) as file:
        file.write(textwrap.dedent(source))
    return build_profiles.translate(pathlib.Path(file.name))


class TranslateTests(unittest.TestCase):
    def test_plain_calls_become_profile_fields(self):
        profile, partial = translate('''
            """Game fix for Example"""
            from protonfixes import util

            def main() -> None:
                """Docstring is skipped."""
                util.protontricks('vcrun2019')
                util.protontricks('win7')
                util.protontricks('sound=alsa')
                util.winedll_override('dinput8', util.OverrideOrder.NATIVE_BUILTIN)
                util.append_argument('-dx11 -BattlEye')
                util.regedit_add('HKCU\\\\Software\\\\Example', 'Lang', 'REG_DWORD', '1')
                util.disable_esync()
        ''')
        self.assertFalse(partial)
        self.assertEqual(profile["name"], "Example")
        self.assertEqual(profile["winetricks"], ["vcrun2019"])
        self.assertEqual(profile["windowsVersion"], "win7")
        self.assertEqual(profile["dllOverrides"], {"dinput8": "native,builtin"})
        self.assertEqual(profile["arguments"], ["-dx11"])
        self.assertEqual(profile["registry"], [{"key": "HKCU\\Software\\Example", "name": "Lang",
                                                "type": "REG_DWORD", "value": "1"}])

    def test_registry_outside_game_settings_is_dropped(self):
        profile, _ = translate('''
            """Game fix for Example"""
            from protonfixes import util

            def main() -> None:
                util.regedit_add('HKCU\\\\Software\\\\Microsoft\\\\Windows\\\\CurrentVersion\\\\Run', 'x', 'REG_SZ', 'evil.exe')
                util.regedit_add('HKCU\\\\Software\\\\Wine\\\\Drivers', 'Audio', 'REG_SZ', '')
                util.regedit_add('HKCR\\\\exefile', 'x', 'REG_SZ', 'y')
                util.regedit_add('HKLM\\\\Software\\\\Wow6432Node\\\\Example', 'Lang', 'REG_SZ', 'en')
        ''')
        self.assertEqual([entry["key"] for entry in profile["registry"]], ["HKLM\\Software\\Wow6432Node\\Example"])

    def test_winetricks_commands_and_options_are_dropped(self):
        profile, _ = translate('''
            """Game fix for Example"""
            from protonfixes import util

            def main() -> None:
                util.protontricks('annihilate')
                util.protontricks('--self-update')
                util.protontricks('../evil.verb')
                util.protontricks('d3dcompiler_47')
        ''')
        self.assertEqual(profile["winetricks"], ["d3dcompiler_47"])

    def test_conditional_code_is_left_out_and_marked(self):
        profile, partial = translate('''
            from protonfixes import util

            def main() -> None:
                util.protontricks('d3dcompiler_47')
                if util.get_resolution():
                    util.protontricks('dotnet48')
                util.replace_command('Launcher.exe', 'Game.exe')
        ''')
        self.assertTrue(partial)
        self.assertTrue(profile["partial"])
        self.assertEqual(profile["winetricks"], ["d3dcompiler_47"])

    def test_linux_controller_keys_are_dropped(self):
        profile, _ = translate('''
            from protonfixes import util

            def main() -> None:
                util.regedit_add('HKLM\\\\System\\\\CurrentControlSet\\\\Services\\\\winebus', 'DisableHidraw', 'REG_DWORD', '1')
        ''')
        self.assertNotIn("registry", profile)


class SafetyTests(unittest.TestCase):
    """DLL overrides and start arguments come from a stranger's repository (Audit M1)."""

    def test_dll_overrides_by_bare_name_with_wines_orders(self):
        for name, order in [("d3d9", "native,builtin"), ("*dsound", "builtin"), ("vulkan-1", ""), ("xactengine3_7", "native")]:
            self.assertTrue(build_profiles.dll_override_allowed(name, order), (name, order))
        for name, order in [("ntdll", "native"), ("kernel32.dll", ""), ("winemac.drv", ""), ("..", ""), ("*", ""),
                            ("../d3d9", ""), ("D3D9", ""), ("d3d9", "native;builtin"), ("d3d9", None), (9, "")]:
            self.assertFalse(build_profiles.dll_override_allowed(name, order), (name, order))

    def test_arguments_without_paths_out_of_the_game(self):
        for argument in ["-dx11", "/dx11", "+r_renderAPI", "1", "-vomstyle=layer", "Zonematch=true", "glide_fix.conf",
                         "../bundle", "-c=../x"]:
            self.assertTrue(build_profiles.argument_allowed(argument), argument)
        for argument in ["/Users/x/game", "--ini=/etc/passwd", "C:x", "Z:\\Users", "~/x", "../../x", "x/../y", "-c=../../x",
                         "//server/x", "file:///x", "-a b", '-a"', "-a;rm", "$HOME", "%TEMP%", "-x\n", "", "a" * 65]:
            self.assertFalse(build_profiles.argument_allowed(argument), argument)

    def test_how_many_is_limited(self):
        self.assertTrue(build_profiles.arguments_allowed(["-a"] * 16))
        self.assertFalse(build_profiles.arguments_allowed(["-a"] * 17))
        self.assertFalse(build_profiles.arguments_allowed("-dx11"), "a list, not a string")
        self.assertTrue(build_profiles.overrides_allowed({f"dll{i}": "" for i in range(32)}))
        self.assertFalse(build_profiles.overrides_allowed({f"dll{i}": "" for i in range(33)}))

    def test_translation_leaves_out_what_isnt_plain(self):
        profile, partial = translate('''
            from protonfixes import util

            def main():
                util.winedll_override('ntdll', util.OverrideOrder.NATIVE)
                util.winedll_override('d3dx9_43', util.OverrideOrder.NATIVE)
                util.append_argument('--ini=/etc/passwd -nosplash')
                util.append_argument('-dx11')
        ''')
        self.assertTrue(partial)
        self.assertEqual(profile["dllOverrides"], {"d3dx9_43": "native"})
        self.assertEqual(profile["arguments"], ["-dx11"], "all of a call or none of it")

    def test_the_workflow_check_takes_todays_list_and_nothing_unsafe(self):
        workflow = (ROOT / ".github/workflows/profiles.yml").read_text()
        check = textwrap.dedent(workflow.split("python3 -I - <<'PY'\n", 1)[1].split("\n          PY\n", 1)[0])
        run = lambda folder: subprocess.run([sys.executable, "-I", "-c", check], cwd=folder, capture_output=True, text=True)
        today = run(ROOT)
        self.assertEqual(today.returncode, 0, today.stdout + today.stderr)
        for field, value in [("dllOverrides", {"ntdll": "native"}), ("arguments", ["--ini=/etc/passwd"]),
                             ("arguments", ["-x"] * 17), ("winetricks", ["win98"]),
                             ("fileEdits", [{"path": "../../x.ini", "find": "a", "replace": "b"}]),
                             ("iniSettings", [{"root": "WinAppDataLocal", "path": "x.ini", "section": "a]b", "values": {"k": "v"}}]),
                             ("resolution", {"root": "MacHome", "path": "x.cfg", "fields": {"width": 0, "height": 1}}),
                             ("saves", [{"root": "WinAppDataRoaming", "path": "", "mac": "MacAppSupport"}])]:
            with self.subTest(field=field, value=str(value)[:40]), tempfile.TemporaryDirectory() as folder:
                folder = pathlib.Path(folder)
                (folder / "scripts").mkdir()
                (folder / "profiles").mkdir()
                for script in (SCRIPT, SCRIPT.with_name("build-file-detection.py")):  # a list with "fileDetection" asks both
                    (folder / "scripts" / script.name).write_text(script.read_text())
                doc = json.loads((ROOT / "profiles/profiles.json").read_text())
                next(iter(doc["games"].values()))[field] = value
                (folder / "profiles/profiles.json").write_text(json.dumps(doc))
                result = run(folder)
                self.assertNotEqual(result.returncode, 0, "the workflow stops before anything is proposed")
                self.assertIn("AssertionError", result.stderr)
        for rules, stops in [(json.loads((ROOT / "profiles/way-rules.json").read_text()), False),
                             ({"formatVersion": 1, "changed": "2026-12-13T13:55:28Z", "rules": [{"id": "x", "when": {}, "then": {"first": "dxmt"}}]}, True)]:
            with self.subTest(way_rules=stops), tempfile.TemporaryDirectory() as folder:
                folder = pathlib.Path(folder)
                (folder / "scripts").mkdir()
                (folder / "profiles").mkdir()
                for script in (SCRIPT, SCRIPT.with_name("build-file-detection.py")):  # a list with "fileDetection" asks both
                    (folder / "scripts" / script.name).write_text(script.read_text())
                doc = json.loads((ROOT / "profiles/profiles.json").read_text())
                doc["wayRules"] = rules
                (folder / "profiles/profiles.json").write_text(json.dumps(doc))
                result = run(folder)
                self.assertEqual(result.returncode != 0, stops, result.stdout + result.stderr)
                self.assertEqual("AssertionError" in result.stderr, stops, result.stderr)


class WayRuleTests(unittest.TestCase):
    """profiles/way-rules.json goes into the signed list only as the app reads it (WayRule.parse in WayRules.swift)."""

    RULES = ROOT / "profiles" / "way-rules.json"

    @staticmethod
    def document(*rules, **fields):
        return {"formatVersion": 1, "changed": "2026-12-13T13:55:28Z", "rules": list(rules)} | fields

    @staticmethod
    def rule(when, then=None, **fields):
        return {"id": "x", "when": when, "then": {"first": "dxmt"} if then is None else then} | fields

    def test_the_rules_in_the_repository_go_out(self):
        document = json.loads(self.RULES.read_text())
        self.assertEqual(build_profiles.way_rules_problems(document), [])
        self.assertEqual([r["id"] for r in document["rules"]][:3], ["R1", "R2b", "reflex-module"])
        reflex = document["rules"][2]
        self.assertEqual((reflex["when"], reflex["then"]), ({"files": ["GfxPluginNVIDIAReflex.dll"]},
                                                           {"dllsOff": ["nvapi64", "nvngx"], "on": ["dxmt", "dxvk"]}))
        self.assertTrue(reflex["measured"]["on"] and reflex["about"], "a remedy rule only with its evidence")
        r1 = document["rules"][0]
        self.assertEqual((r1["when"].get("engine"), r1["when"].get("engineFrom"), r1["then"]), ("unreal", "4.26", {"first": "d3dmetal"}),
                         "R1's bound is data, changed by an update of the list")

    def test_a_stamp_from_date_u(self):
        stamp = json.loads(self.RULES.read_text())["changed"]
        self.assertRegex(stamp, r"^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$")
        for changed in ("13.12.2026", "2026-12-13", None, 20261213):
            self.assertTrue(build_profiles.way_rules_problems(self.document(changed=changed)), changed)

    def test_rules_the_app_reads(self):
        good = [self.rule({"engine": "unreal", "engineFrom": "4.26", "engineBelow": "5", "apisAll": ["d3d12"]}, {"first": "d3dmetal"}),
                self.rule({"apisAny": ["d3d10", "d3d11"], "apisNone": ["vulkan"], "bits": 32}, {"add": ["wined3d"]}),
                self.rule({"middleware": ["physx3"], "launcher": "EA app", "d3d12Program": False, "pcgwDirectX": ["11", "12"]},
                          {"first": "dxvk", "add": ["dxmt"]}, about="a note", measured={"wins": []}),
                self.rule({"pcgwDirectXNot": ["12"]}),
                self.rule({"files": ["GfxPluginNVIDIAReflex.dll"]}, {"dllsOff": ["nvapi64", "nvngx"], "on": ["dxmt", "dxvk"]}),
                self.rule({"files": ["a.dll", "b.dll"], "engine": "unity"}, {"avx": False}),
                self.rule({"bits": 64}, {"first": "dxvk", "dllsOff": ["nvapi"], "on": ["dxvk"], "avx": False})]
        self.assertEqual(build_profiles.way_rules_problems(self.document(*[dict(r, id=f"r{i}") for i, r in enumerate(good)])), [])
        self.assertEqual(build_profiles.way_rules_problems(self.document()), [], "a list without rules")

    def test_what_the_app_would_leave_out_stops_the_build(self):
        for rule in [self.rule({}), self.rule({"engine": "unreal"}, {}),
                     self.rule({"engine": "cryengine"}), self.rule({"engine": "unreal", "sourceEngine": 2}),
                     self.rule({"engineFrom": "4.x"}), self.rule({"engineFrom": 4.26}), self.rule({"engineFrom": "5", "engineBelow": "4.26"}),
                     self.rule({"apisAll": ["d3d13"]}), self.rule({"apisAll": []}), self.rule({"apisAny": "d3d11"}),
                     self.rule({"bits": "64"}), self.rule({"bits": True}), self.rule({"bits": 16}),
                     self.rule({"d3d12Program": 1}), self.rule({"middleware": [""]}), self.rule({"launcher": "x" * 65}),
                     self.rule({"pcgwDirectXNot": []}),
                     self.rule({"bits": 64}, {"first": "automatic"}), self.rule({"bits": 64}, {"first": "vkd3d"}),
                     self.rule({"bits": 64}, {"add": []}), self.rule({"bits": 64}, {"add": ["dxmt", "metal4"]}),
                     self.rule({"bits": 64}, {"first": "dxmt", "env": {"A": "1"}}),
                     self.rule({"files": []}, {"avx": False}), self.rule({"files": "a.dll"}, {"avx": False}),
                     self.rule({"files": ["Plugins/a.dll"]}, {"avx": False}), self.rule({"files": ["*.dll"]}, {"avx": False}),
                     self.rule({"files": ["a\\b.dll"]}, {"avx": False}), self.rule({"files": ["a.dll"] * 9}, {"avx": False}),
                     self.rule({"files": ["x" * 65]}, {"avx": False}),
                     self.rule({"bits": 64}, {"dllsOff": ["nvapi64"]}), self.rule({"bits": 64}, {"dllsOff": ["nvapi64"], "on": []}),
                     self.rule({"bits": 64}, {"dllsOff": ["nvapi64"], "on": ["metal4"]}),
                     self.rule({"bits": 64}, {"dllsOff": ["d3d11"], "on": ["dxmt"]}), self.rule({"bits": 64}, {"dllsOff": ["dxgi"], "on": ["dxmt"]}),
                     self.rule({"bits": 64}, {"dllsOff": ["kernel32"], "on": ["dxmt"]}), self.rule({"bits": 64}, {"dllsOff": ["NVAPI64"], "on": ["dxmt"]}),
                     self.rule({"bits": 64}, {"dllsOff": ["nvapi64.dll"], "on": ["dxmt"]}), self.rule({"bits": 64}, {"dllsOff": [], "on": ["dxmt"]}),
                     self.rule({"bits": 64}, {"on": ["dxmt"]}), self.rule({"bits": 64}, {"first": "dxmt", "on": ["dxmt"]}),
                     self.rule({"bits": 64}, {"avx": True}), self.rule({"bits": 64}, {"avx": 0}), self.rule({"bits": 64}, {"avx": "false"}),
                     self.rule({"bits": 64}, {"runtimes": ["vcrun2019"]}), self.rule({"bits": 64}, {"avx": False, "runtimes": ["vcrun2019"]}),
                     self.rule({"bits": 64}, script="rm -rf"), dict(self.rule({"bits": 64}), id="a b"), dict(self.rule({"bits": 64}), id=""),
                     "R1"]:
            with self.subTest(rule=str(rule)[:80]):
                self.assertTrue(build_profiles.way_rules_problems(self.document(rule)))
        twice = self.rule({"bits": 64})
        self.assertTrue(build_profiles.way_rules_problems(self.document(twice, twice)), "an id twice")
        for fields in ({"formatVersion": 2}, {"formatVersion": "1"}, {"formatVersion": True}, {"rules": {}}, {"extra": 1}):
            with self.subTest(fields=fields):
                self.assertTrue(build_profiles.way_rules_problems(self.document() | fields))
        self.assertTrue(build_profiles.way_rules_problems([]))

    def test_the_lists_are_the_apps(self):
        source = (ROOT / "Sources/Nightforge/WayRules.swift").read_text()

        def swift_list(name):
            found = re.search(r"static let " + name + r"(?:: \[\w+\])? = \[(.*?)\]", source, re.S)
            return re.findall(r'"?\.?([A-Za-z0-9]+)"?', found.group(1)) if found else None

        self.assertEqual(swift_list("conditions"), build_profiles.WAY_RULE_CONDITIONS)
        self.assertEqual(swift_list("actions"), build_profiles.WAY_RULE_ACTIONS)
        self.assertEqual(set(swift_list("layers")), build_profiles.WAY_RULE_LAYERS)
        self.assertEqual(swift_list("remedyDlls"), build_profiles.WAY_RULE_REMEDY_DLLS)
        self.assertIn(f"static let maxFiles = {build_profiles.WAY_RULE_MAX_FILES}", source)
        self.assertIn(f"static let supportedFormat = {build_profiles.WAY_RULES_FORMAT}", source)
        analysis = (ROOT / "Sources/Nightforge/GameAnalysis.swift").read_text()
        apis = re.search(r"enum API: String.*?\{\s*case ([^\n]+)", analysis, re.S).group(1)
        self.assertEqual({a.strip() for a in apis.split(",")}, build_profiles.WAY_RULE_APIS)
        engines = re.search(r"enum GameEngine: String.*?\{\s*case ([^\n]+)", analysis, re.S).group(1)
        self.assertEqual({e.strip() for e in engines.split(",")}, build_profiles.WAY_RULE_ENGINES)

    def test_the_builder_puts_them_into_the_list_and_refuses_broken_ones(self):
        with tempfile.TemporaryDirectory() as folder:
            root = pathlib.Path(folder)
            (root / "umu/gamefixes-steam").mkdir(parents=True)
            (root / "mac.json").write_text(json.dumps({"games": {}}))
            command = [sys.executable, "-I", str(SCRIPT), str(root / "umu"), "--mac", str(root / "mac.json"), "--out", str(root / "out.json")]
            subprocess.run(command, check=True, capture_output=True)
            self.assertEqual(json.loads((root / "out.json").read_text())["wayRules"], json.loads(self.RULES.read_text()),
                             "profiles/way-rules.json as it is")
            (root / "rules.json").write_text(json.dumps(self.document(self.rule({"engine": "unreal"}, {"first": "vkd3d"}))))
            (root / "out.json").unlink()
            result = subprocess.run(command + ["--way-rules", str(root / "rules.json")], capture_output=True, text=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("way rules", result.stderr)
            self.assertFalse((root / "out.json").exists(), "nothing written")
            (root / "rules.json").write_text("{")
            self.assertNotEqual(subprocess.run(command + ["--way-rules", str(root / "rules.json")], capture_output=True).returncode, 0)


class FileDetectionListTests(unittest.TestCase):
    """profiles/file-detection.json goes into the signed list as "fileDetection", checked as the app reads it (FileDetection.parse)."""

    FILE = ROOT / "profiles" / "file-detection.json"

    def command(self, root):
        (root / "umu/gamefixes-steam").mkdir(parents=True)
        (root / "mac.json").write_text(json.dumps({"games": {}}))
        return [sys.executable, "-I", str(SCRIPT), str(root / "umu"), "--mac", str(root / "mac.json"), "--out", str(root / "out.json")]

    def test_the_file_in_the_repository_goes_out(self):
        self.assertEqual(build_profiles.file_detection_problems(json.loads(self.FILE.read_text())), [])

    def test_the_builder_puts_it_into_the_list_with_its_licence(self):
        with tempfile.TemporaryDirectory() as folder:
            root = pathlib.Path(folder)
            subprocess.run(self.command(root), check=True, capture_output=True)
            made = json.loads((root / "out.json").read_text())
            self.assertEqual(made["fileDetection"], json.loads(self.FILE.read_text()), "profiles/file-detection.json as it is")
            licence = (ROOT / "profiles/LICENSE-filedetectionrulesets").read_text()
            self.assertEqual(made["fileDetectionLicense"], licence)
            self.assertIn("MIT License", made["fileDetectionLicense"])
            self.assertEqual(made["sources"]["file-detection"]["license"], "MIT")

    def test_what_the_app_would_refuse_stops_the_build(self):
        good = json.loads(self.FILE.read_text())
        broken = {
            "unsafe pattern": lambda d: d["antiCheat"][0].update(patterns=["(a+)+$"]),
            "newer format": lambda d: d.update(formatVersion=2),
            "too many rules": lambda d: d["antiCheat"].extend({"name": f"G{i}", "patterns": [f"x{i}"]} for i in range(201)),
            "name twice": lambda d: d["antiCheat"].append(dict(d["antiCheat"][0])),
            "bad name": lambda d: d["launcher"][0].update(name="a b"),
            "no patterns": lambda d: d["launcher"][0].update(patterns=[]),
            "section missing": lambda d: d.pop("launcher"),
            "too big": lambda d: d.update(pad="x" * (256 << 10)),
            "no commit": lambda d: d["source"].update(commit="main"),
        }
        for what, change in broken.items():
            with self.subTest(what), tempfile.TemporaryDirectory() as folder:
                root = pathlib.Path(folder)
                document = json.loads(json.dumps(good))
                change(document)
                self.assertTrue(build_profiles.file_detection_problems(document), what)
                (root / "fd.json").write_text(json.dumps(document))
                result = subprocess.run(self.command(root) + ["--file-detection", str(root / "fd.json")], capture_output=True, text=True)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("file detection", result.stderr)
                self.assertFalse((root / "out.json").exists(), "nothing written")
        with tempfile.TemporaryDirectory() as folder:
            root = pathlib.Path(folder)
            (root / "fd.json").write_text("{")
            self.assertNotEqual(subprocess.run(self.command(root) + ["--file-detection", str(root / "fd.json")], capture_output=True).returncode, 0)


class FileRuleTests(unittest.TestCase):
    """The game's own files: fileEdits, iniSettings, resolution and saves (review of 3.11.2026)."""

    def test_paths_stay_under_their_root(self):
        for path in ("Saved/Config/Windows/Engine.ini", "2K Games/Mafia II/Saves/videoconfig.cfg", "a\\b.ini"):
            self.assertTrue(build_profiles.relative_path_allowed(path), path)
        for path in ("../x.ini", "a/../../b", "a\\..\\b", "/etc/hosts", "\\\\server\\x", "C:\\x.ini", "~/x", "a\nb", "", "x" * 300):
            self.assertFalse(build_profiles.relative_path_allowed(path), repr(path))
        self.assertTrue(build_profiles.relative_path_allowed("", empty=True))

    def test_roots_from_the_apps_list(self):
        self.assertTrue(build_profiles.root_allowed("WinAppDataLocal", build_profiles.WINDOWS_ROOTS))
        self.assertTrue(build_profiles.root_allowed("gameinstall", build_profiles.WINDOWS_ROOTS))
        self.assertTrue(build_profiles.root_allowed(None, build_profiles.WINDOWS_ROOTS, optional=True))
        for root in ("MacHome", "/", "WinSystem32", None, 3):
            self.assertFalse(build_profiles.root_allowed(root, build_profiles.WINDOWS_ROOTS), root)
        self.assertFalse(build_profiles.root_allowed("WinAppDataLocal", build_profiles.MAC_ROOTS))

    def test_file_edits(self):
        ok = {"root": "WinAppDataLocal", "path": "Voyage/Saved/Config/Windows/GameUserSettings.ini",
              "find": "bUseRayTracing=True", "replace": "bUseRayTracing=False"}
        self.assertTrue(build_profiles.file_edits_allowed([ok, {**ok, "root": None, "once": True}]))
        for bad in ({**ok, "replace": "bUseRayTracing=True, again"},      # grows the file at every start
                    {**ok, "find": ""}, {**ok, "root": "MacAppSupport"}, {**ok, "path": "../Engine.ini"},
                    {**ok, "once": "yes"}, {**ok, "find": "a\x00b"}):
            self.assertFalse(build_profiles.file_edits_allowed([bad]), bad)
        self.assertFalse(build_profiles.file_edits_allowed([ok] * 33))

    def test_ini_settings(self):
        ok = {"root": "WinAppDataLocal", "path": "Sega/SonicMania/Settings.ini", "section": "Video", "values": {"windowed": "n"}}
        self.assertTrue(build_profiles.ini_settings_allowed([ok]))
        for bad in ({**ok, "section": "Video]\n[Other"}, {**ok, "values": {"a=b": "1"}}, {**ok, "values": {"k": "1\nx=2"}},
                    {**ok, "values": {}}, {**ok, "root": None}, {**ok, "path": "/etc/x.ini"}, {**ok, "section": ""}):
            self.assertFalse(build_profiles.ini_settings_allowed([bad]), bad)

    def test_starting_values(self):
        """iniSettings with "once": written a single time before a game's first start (StartingValues in the app)."""
        ok = {"root": "GameInstall", "path": "settings.ini", "section": "Settings", "once": True,
              "values": {"PresetQuality": "High", "FrameRateLimit": "{frameLimit}"},
              "untouched": {"PresetQuality": "Low"}, "mac": {"chip": 5, "gpuCores": 16, "memoryGB": 24, "maxScreenPixels": 2073600}}
        plain = {"root": "WinAppDataLocal", "path": "Sega/SonicMania/Settings.ini", "section": "Video", "values": {"windowed": "n"}}
        self.assertTrue(build_profiles.ini_settings_allowed([ok, plain]))
        self.assertTrue(build_profiles.ini_settings_allowed([{**ok, "root": "gameinstall"}]))
        self.assertTrue(build_profiles.ini_settings_allowed([{k: v for k, v in ok.items() if k not in ("untouched", "mac")}]))
        self.assertTrue(build_profiles.ini_settings_allowed([{**plain, "once": False}, {**plain, "values": {"guid": "{0A1B}", "text": "a {b} c"}}]))
        # After a slow session (SlowPlay in the app).
        self.assertTrue(build_profiles.ini_settings_allowed([{**ok, "whenSlow": True}, {**ok, "whenSlow": False}]))
        for bad in (
                {**ok, "whenSlow": 1}, {**ok, "whenSlow": "yes"}, {**ok, "whenSlow": True, "untouched": None},
                {**plain, "whenSlow": True},
                # Nightforge up to 0.3.7 would set these at every start: it knows the root and not "once".
                {**ok, "root": "WinAppDataLocal"}, {**plain, "once": True},
                {**ok, "once": "yes"}, {**ok, "once": 1},
                # What belongs to starting values, on an entry set at every start.
                {**plain, "values": {"limit": "{frameLimit}"}}, {**plain, "untouched": {"windowed": "y"}}, {**plain, "mac": {"chip": 5}},
                {**ok, "once": False},
                # A name in braces the app doesn't know switches the entry off there.
                {**ok, "values": {"FrameRateLimit": "{framelimit}"}}, {**ok, "values": {"x": "{screenRate}"}}, {**ok, "values": {"x": "{}"}},
                {**ok, "untouched": {}}, {**ok, "untouched": {"a=b": "1"}}, {**ok, "untouched": {"k": "1\nx=2"}}, {**ok, "untouched": ["Low"]},
                {**ok, "mac": {}}, {**ok, "mac": {"cores": 16}}, {**ok, "mac": {"gpuCores": "16"}}, {**ok, "mac": {"gpuCores": 0}},
                {**ok, "mac": {"memoryGB": 24.0}}, {**ok, "mac": {"chip": True}}, {**ok, "mac": [5, 16, 24]},
                {**ok, "mac": {"maxScreenPixels": 0}}, {**ok, "mac": {"maxScreenPixels": "1920x1080"}}):
            self.assertFalse(build_profiles.ini_settings_allowed([bad]), bad)

    def test_steps_for_several_macs(self):
        """Several "once" entries for one file: the app takes the first that fits, so the largest Mac comes first."""
        def step(path="settings.ini", **mac):
            entry = {"root": "GameInstall", "path": path, "section": "Settings", "once": True, "values": {"PresetQuality": "Low"}}
            return {**entry, "mac": mac} if mac else entry
        large, small = step(chip=5, gpuCores=16, memoryGB=24), step(chip=1, memoryGB=8)
        for good in ([large, small], [large, small, step()], [step(chip=4, gpuCores=16), step(chip=1, gpuCores=24)],
                     [step(chip=5, maxScreenPixels=2073600), step(chip=5)], [small, step(path="other.ini", chip=5, memoryGB=16)],
                     [large, {**small, "estimated": True}], [small, {**large, "whenSlow": True, "untouched": {"PresetQuality": "Low"}}]):
            self.assertTrue(build_profiles.ini_settings_allowed(good), good)
        for bad in ([small, large], [step(), large], [large, large], [large, step(chip=5, gpuCores=20, memoryGB=24)],
                    [step(chip=5), step(chip=5, maxScreenPixels=2073600)], [large, {**small, "root": "gameinstall"}, step(chip=2, memoryGB=16)],
                    [{**small, "estimated": 1}], [{**small, "estimated": "yes"}], [{**step(), "estimated": True}],
                    [{"root": "WinAppDataLocal", "path": "a.ini", "section": "S", "values": {"k": "v"}, "estimated": True}]):
            self.assertFalse(build_profiles.ini_settings_allowed(bad), bad)

    def test_starting_values_names_match_the_app(self):
        """What the app fills in and what it reads of a Mac, by the names in its sources."""
        source = (ROOT / "Sources" / "Nightforge" / "StartingValues.swift").read_text()
        for placeholder in build_profiles.INI_PLACEHOLDERS:
            self.assertIn(f'= "{placeholder}"', source, placeholder)
        profiles = (ROOT / "Sources" / "Nightforge" / "Profiles.swift").read_text()
        needs = profiles[profiles.index("struct MacNeeds"):]
        needs = needs[:needs.index("}")]
        self.assertEqual(set(re.findall(r"var (\w+): Int\?", needs)), set(build_profiles.INI_MAC_NEEDS))
        self.assertEqual({"once", "untouched", "mac", "whenSlow", "estimated"},
                         set(re.findall(r"var (\w+):", profiles[profiles.index("struct IniSetting"):profiles.index("struct MacNeeds")])))

    def test_resolution(self):
        fields = {"root": "WinAppDataLocal", "path": "2K Games/Mafia II/Saves/videoconfig.cfg",
                  "fields": {"width": 2, "height": 3, "fullscreen": 4}}
        ini = {"path": "settings.ini", "section": "Display", "keys": {"width": "ResX", "height": "ResY"}, "fullscreenOn": ["1", "true"]}
        self.assertTrue(build_profiles.resolution_allowed(fields))
        self.assertTrue(build_profiles.resolution_allowed(ini))
        for bad in ({**fields, "fields": {"width": 2}}, {**fields, "fields": {"width": 2, "height": True}},
                    {**fields, "keys": {"width": "a", "height": "b"}, "section": "S"}, {**ini, "keys": {"width": "a=b", "height": "c"}},
                    {**fields, "root": "MacCaches"}, {**fields, "path": "../x"}, {**ini, "fullscreenOn": ["\n"]}):
            self.assertFalse(build_profiles.resolution_allowed(bad), bad)

    def test_saves(self):
        ok = {"root": "WinAppDataRoaming", "path": "7DaysToDie/Saves", "mac": "MacAppSupport"}
        self.assertTrue(build_profiles.saves_allowed([ok, {**ok, "pattern": "*.sav", "recursive": False, "macPath": "7 Days"}]))
        self.assertTrue(build_profiles.saves_allowed([{**ok, "path": "", "pattern": "*.sav"}]), "a pattern of its own in a whole root")
        self.assertTrue(build_profiles.saves_allowed([{**ok, "path": "", "recursive": False}]), "the root's own files only")
        self.assertTrue(build_profiles.saves_allowed([{**ok, "root": "GameInstall", "path": ""}]), "the game's folder as a whole")
        for bad in ({**ok, "path": ""}, {**ok, "path": "/", "pattern": "*"}, {**ok, "mac": "WinAppDataLocal"},
                    {**ok, "root": "MacAppSupport"}, {**ok, "path": "../Other"}, {**ok, "macPath": "/Users"},
                    {**ok, "pattern": "a/b"}, {**ok, "recursive": "yes"}):
            self.assertFalse(build_profiles.saves_allowed([bad]), bad)

    def test_mac_profiles_are_checked_before_they_go_into_the_list(self):
        shipped = json.loads((ROOT / "profiles/mac.json").read_text())["games"]
        self.assertEqual(build_profiles.mac_problems(shipped), [])
        problems = build_profiles.mac_problems({
            "1": {"winetricks": ["win98", "vcrun2019"]}, "2": {"saves": [{"root": "WinAppDataLocal", "path": "", "mac": "MacAppSupport"}]},
            "3": {"fileEdits": [{"path": "x.ini", "find": "a", "replace": "aa"}]}, "4": {"arguments": ["--config=/etc/x"]},
            "5": {"registry": [{"key": "HKCU\\Software\\Microsoft\\x"}]}, "6": {"windowsVersion": "win95"},
            "7": {"ownAntiCheat": "yes"}, "8": {"ownAntiCheat": 1}, "9": {"ownAntiCheat": True}, "10": {"ownAntiCheat": False},
            "11": {"fullscreenHint": "Borderless"}, "12": {"fullscreenHint": {"de": "Randlos"}}, "13": {"fullscreenHint": {"en": "a\nb"}},
            "14": {"fullscreenHint": {"en": "Options › Video › Borderless Windowed", "de": "Optionen › Video › Randloses Fenster"}},
        })
        self.assertEqual(problems, ["1: winetricks 'win98' (say windowsVersion)", "2: saves", "3: fileEdits", "4: arguments",
                                    "5: registry", "6: windowsVersion", "7: ownAntiCheat", "8: ownAntiCheat",
                                    "11: fullscreenHint", "12: fullscreenHint", "13: fullscreenHint"])
        # Overwatch's full screen hid its picture (15.11.2026): where to set a borderless window, and only for it.
        self.assertEqual([key for key, profile in shipped.items() if profile.get("fullscreenHint")], ["2357570"])
        # Overwatch brings a cheat protection of its own: the list that ships says so, and nothing else does without a source.
        self.assertEqual([key for key, profile in shipped.items() if profile.get("ownAntiCheat")], ["2357570"])

    def test_winetricks_verbs_the_app_wont_run_dont_get_through(self):
        self.assertFalse(build_profiles.safe_verb("dsound"))
        self.assertFalse(build_profiles.safe_verb("isolate_home"))
        self.assertTrue(build_profiles.safe_verb("vcrun2019"))
        self.assertEqual(build_profiles.mac_problems({"1": {"winetricks": ["dsound", "sandbox", "d3dx9"]}}),
                         ["1: winetricks 'dsound' (changes every game in the shared prefix)",
                          "1: winetricks 'sandbox' (changes every game in the shared prefix)"])

    def test_the_lists_are_the_apps(self):
        """Engine.swift's winetricksCommands, windowsVersionVerbs and sharedPrefixUnsafeVerbs: nothing the app
        refuses may pass the builder and the workflow (it would be signed and then quietly do nothing). Once the
        app has the Windows versions too, the lists are the same."""
        engine = (ROOT / "Sources/Nightforge/Engine.swift").read_text()

        def swift_set(name):
            found = re.search(r"static let " + name + r": Set<String> = (windowsVersionVerbs\.union\()?\[(.*?)\]", engine, re.S)
            return (set(re.findall(r'"([a-z0-9_]+)"', found.group(2))), bool(found.group(1))) if found else (None, False)

        commands, _ = swift_set("winetricksCommands")
        versions, _ = swift_set("windowsVersionVerbs")
        unsafe, includes_versions = swift_set("sharedPrefixUnsafeVerbs")
        self.assertEqual(commands, build_profiles.WINETRICKS_COMMANDS)
        self.assertIsNotNone(unsafe, "Engine.sharedPrefixUnsafeVerbs is where the app keeps them")
        refused = unsafe | (versions if includes_versions and versions else set())
        self.assertLessEqual(refused, build_profiles.SHARED_PREFIX_UNSAFE_VERBS, "the app refuses these, the builder must too")
        if versions is not None:
            self.assertEqual(versions, build_profiles.WINDOWS_VERSION_VERBS)
            self.assertEqual(refused, build_profiles.SHARED_PREFIX_UNSAFE_VERBS)

    def test_the_builder_refuses_a_mac_json_that_breaks_them(self):
        with tempfile.TemporaryDirectory() as folder:
            root = pathlib.Path(folder)
            (root / "umu/gamefixes-steam").mkdir(parents=True)
            (root / "mac.json").write_text(json.dumps({"games": {"1": {"iniSettings": [
                {"root": "WinAppDataLocal", "path": "../../.ssh/config", "section": "x", "values": {"a": "b"}}]}}}))
            out = root / "profiles.json"
            run = subprocess.run([sys.executable, "-I", str(SCRIPT), str(root / "umu"), "--mac", str(root / "mac.json"), "--out", str(out)],
                                 capture_output=True, text=True)
            self.assertEqual(run.returncode, 1, run.stdout)
            self.assertIn("1: iniSettings", run.stderr)
            self.assertFalse(out.exists(), "nothing is written")


class AntiCheatTests(unittest.TestCase):
    def test_only_games_that_cant_run_are_blocked(self):
        blocks = build_profiles.anticheat_blocks([
            {"name": "PUBG", "status": "Broken", "anticheats": ["BattlEye", "VAC"], "storeIds": {"steam": "578080"}},
            {"name": "Elden Ring", "status": "Supported", "anticheats": ["Easy Anti-Cheat"], "storeIds": {"steam": "1245620"}},
            {"name": "Only VAC", "status": "Denied", "anticheats": ["VAC"], "storeIds": {"steam": "1"}},
            {"name": "Fortnite", "status": "Denied", "anticheats": ["Easy Anti-Cheat"], "storeIds": {}},
        ])
        self.assertEqual(blocks, {
            "578080": {"name": "PUBG", "antiCheat": ["BattlEye"]},
            "1245620": {"name": "Elden Ring", "antiCheatOnline": ["Easy Anti-Cheat"]},
        })

    def test_highball_reports_only_name_a_usable_layer(self):
        reports = build_profiles.highball_reports({"games": [
            {"steam_appid": 1088850, "renderer": "d3dmetal", "status": "verified-local", "lastVerified": "2026-09-13", "notes": "x"},
            {"steam_appid": 990080, "renderer": "d3dmetal", "status": "community", "lastVerified": None},
            {"steam_appid": 42, "renderer": "wined3d", "status": "community"},
            {"steam_appid": 43, "renderer": None, "status": "community"},
            {"steam_appid": None, "renderer": "dxmt", "status": "community"},
            {"steam_appid": 44, "renderer": "dxmt", "status": "blocked-anticheat"},
        ]})
        self.assertEqual(reports, {
            "990080": {"graphics": "d3dmetal", "status": "community"},
            "1088850": {"graphics": "d3dmetal", "status": "verified-local", "date": "2026-09-13"},
        })

    def test_reports_from_the_same_engine_stack(self):
        reports = build_profiles.same_stack_reports([
            {"steam_appid": "516750", "renderer": "d3dmetal", "rating": "5", "engine": "x64-crossover26.3-r12"},
            {"steam_appid": "516750", "renderer": "d3dmetal", "rating": "4", "engine": "x64-crossover26.3-r5"},
            {"steam_appid": "516750", "renderer": "dxmt", "rating": "5", "engine": "x64-crossover26.3-r9"},
            {"steam_appid": "7", "renderer": "dxmt", "rating": "5", "engine": "x64-sikarugir10.0_6-r21"},
            {"steam_appid": "8", "renderer": "dxmt", "rating": "5", "engine": "x64-crossover26.3-r9"},
            {"steam_appid": "8", "renderer": "d3dmetal", "rating": "5", "engine": "x64-crossover26.3-r9"},
            {"steam_appid": "9", "renderer": "dxvk", "rating": "4", "engine": "x64-crossover26.3-r9"},
            {"steam_appid": "9", "renderer": "dxvk", "rating": "1", "engine": "x64-crossover26.3-r9"},
            {"steam_appid": "10", "renderer": "wined3d", "rating": "5", "engine": "x64-crossover26.3-r9"},
        ])
        self.assertEqual(reports, {"516750": {"graphics": "d3dmetal", "status": "same-stack", "reports": 2}})

    def test_an_anticheat_the_player_may_switch_off_costs_only_online_play(self):
        # Rockstar lets the player turn BattlEye off for GTA V's story; the same status for another game stays a block.
        denied = {"status": "Denied", "anticheats": ["BattlEye"]}
        blocks = build_profiles.anticheat_blocks([
            {"name": "Grand Theft Auto V", **denied, "storeIds": {"steam": "271590"}},
            {"name": "PUBG: Battlegrounds", **denied, "storeIds": {"steam": "578080"}},
        ])
        self.assertEqual(blocks["271590"], {"name": "Grand Theft Auto V", "antiCheatOnline": ["BattlEye"]})
        self.assertEqual(blocks["578080"], {"name": "PUBG: Battlegrounds", "antiCheat": ["BattlEye"]})

    def test_the_list_never_switches_gta_battleye_off_itself(self):
        # The switch stays the player's: the list only stops blocking the game.
        games = json.loads((pathlib.Path(__file__).parent.parent / "profiles" / "profiles.json").read_text(encoding="utf-8"))["games"]
        self.assertEqual(games["271590"].get("antiCheatOnline"), ["BattlEye"])
        self.assertNotIn("antiCheat", games["271590"])
        self.assertNotIn("arguments", games["271590"])

    def test_supported_loses_online_play_only_through_a_linux_module(self):
        # Proton runs Easy Anti-Cheat and BattlEye through their Linux module, which a Mac lacks;
        # every other anti-cheat runs inside Wine, on a Mac as well.
        blocks = build_profiles.anticheat_blocks([
            {"name": "Overwatch 2", "status": "Supported", "anticheats": ["Warden"], "storeIds": {"steam": "2357570"}},
            {"name": "Battlefield 4", "status": "Supported", "anticheats": ["PunkBuster", "FairFight"], "storeIds": {"steam": "1238860"}},
            {"name": "Call of Duty: Black Ops", "status": "Supported", "anticheats": ["Treyarch Anti-Cheat", "PunkBuster"],
             "storeIds": {"steam": "42700"}},
            {"name": "Elden Ring", "status": "Supported", "anticheats": ["Easy Anti-Cheat"], "storeIds": {"steam": "1245620"}},
            {"name": "DayZ", "status": "Supported", "anticheats": ["BattlEye"], "storeIds": {"steam": "221100"}},
            {"name": "THE FINALS", "status": "Supported", "anticheats": ["Easy Anti-Cheat", "Denuvo Anti-Cheat", "AnyBrain"],
             "storeIds": {"steam": "2073850"}},
        ])
        self.assertEqual(blocks, {
            "1245620": {"name": "Elden Ring", "antiCheatOnline": ["Easy Anti-Cheat"]},
            "221100": {"name": "DayZ", "antiCheatOnline": ["BattlEye"]},
            "2073850": {"name": "THE FINALS", "antiCheatOnline": ["Easy Anti-Cheat", "Denuvo Anti-Cheat", "AnyBrain"]},
        })

    def test_epic_games_are_blocked_by_namespace(self):
        blocks = build_profiles.epic_anticheat_blocks([
            {"name": "Fortnite", "status": "Denied", "anticheats": ["Easy Anti-Cheat"], "storeIds": {"epic": {"namespace": "fn", "slug": "fortnite"}}},
            {"name": "PUBG", "status": "Broken", "anticheats": ["BattlEye"],
             "storeIds": {"steam": "578080", "epic": {"namespace": "9361c8c6d2f34b42b5f2f61093eedf48"}}},
            {"name": "Back 4 Blood", "status": "Supported", "anticheats": ["Easy Anti-Cheat"], "storeIds": {"epic": {"namespace": "57df"}}},
            {"name": "Paladins", "status": "Running", "anticheats": ["Easy Anti-Cheat"], "storeIds": {"epic": {"namespace": "badb"}}},
            {"name": "Warframe", "status": "Supported", "anticheats": ["Unknown (Custom)"], "storeIds": {"epic": {"namespace": "244a"}}},
            {"name": "Splitgate", "status": "Supported", "anticheats": ["EQU8"], "storeIds": {"epic": {"namespace": "47cb"}}},
            {"name": "Wildgate", "status": "Running", "anticheats": ["Easy Anti-Cheat"], "storeIds": {"epic": {"namespace": "0ad0"}}},
            {"name": "Odd", "status": "Denied", "anticheats": ["BattlEye"], "storeIds": {"epic": {"namespace": "../x"}}},
        ], titles={"wildgate": "3504780"})
        self.assertEqual(blocks, {
            "epic.fn": {"name": "Fortnite", "antiCheat": ["Easy Anti-Cheat"]},
            "epic.9361c8c6d2f34b42b5f2f61093eedf48": {"name": "PUBG", "antiCheat": ["BattlEye"], "steam": "578080"},
            "epic.57df": {"name": "Back 4 Blood", "antiCheatOnline": ["Easy Anti-Cheat"]},
            "epic.badb": {"name": "Paladins", "antiCheatOnline": ["Easy Anti-Cheat"]},
            "epic.0ad0": {"name": "Wildgate", "antiCheatOnline": ["Easy Anti-Cheat"], "steam": "3504780"},
        })

    def test_an_epic_game_that_only_exists_online_stays_a_full_block(self):
        # Fortnite is "Supported" with Easy Anti-Cheat now: online-only for a game with an offline mode, but Fortnite has none.
        blocks = build_profiles.epic_anticheat_blocks([
            {"name": "Fortnite", "status": "Supported", "anticheats": ["Easy Anti-Cheat"], "storeIds": {"epic": {"namespace": "fn"}}},
            {"name": "Back 4 Blood", "status": "Supported", "anticheats": ["Easy Anti-Cheat"], "storeIds": {"epic": {"namespace": "57df"}}},
        ])
        self.assertEqual(blocks, {
            "epic.fn": {"name": "Fortnite", "antiCheat": ["Easy Anti-Cheat"]},
            "epic.57df": {"name": "Back 4 Blood", "antiCheatOnline": ["Easy Anti-Cheat"]},
        })

    def test_running_loses_online_play_through_a_linux_module_too(self):
        # "Running" under Proton with Easy Anti-Cheat or BattlEye means through their Linux module as
        # well; "Planned" doesn't run there yet.
        blocks = build_profiles.anticheat_blocks([
            {"name": "ARC Raiders", "status": "Running", "anticheats": ["Easy Anti-Cheat"], "storeIds": {"steam": "1808500"}},
            {"name": "The Isle", "status": "Running", "anticheats": ["BattlEye"], "storeIds": {"steam": "376210"}},
            {"name": "HELLDIVERS 2", "status": "Running", "anticheats": ["nProtect GameGuard"], "storeIds": {"steam": "553850"}},
            {"name": "Due Process", "status": "Planned", "anticheats": ["Easy Anti-Cheat"], "storeIds": {"steam": "753650"}},
        ])
        self.assertEqual(blocks, {
            "1808500": {"name": "ARC Raiders", "antiCheatOnline": ["Easy Anti-Cheat"]},
            "376210": {"name": "The Isle", "antiCheatOnline": ["BattlEye"]},
            "753650": {"name": "Due Process", "antiCheat": ["Easy Anti-Cheat"]},
        })

    def test_server_side_anticheat_never_stops_a_start(self):
        blocks = build_profiles.anticheat_blocks([
            {"name": "Crysis", "status": "Broken", "anticheats": ["PunkBuster"], "storeIds": {"steam": "17300"}},
            {"name": "Only FairFight", "status": "Denied", "anticheats": ["FairFight"], "storeIds": {"steam": "2"}},
            {"name": "Rainbow Six Siege", "status": "Denied", "anticheats": ["FairFight", "BattlEye"], "storeIds": {"steam": "359550"}},
            {"name": "War Rock", "status": "Broken", "anticheats": ["PunkBuster", "Easy Anti-Cheat"], "storeIds": {"steam": "880850"}},
        ])
        self.assertEqual(blocks, {
            "17300": {"name": "Crysis", "antiCheatOnline": ["PunkBuster"]},
            "2": {"name": "Only FairFight", "antiCheatOnline": ["FairFight"]},
            "359550": {"name": "Rainbow Six Siege", "antiCheat": ["FairFight", "BattlEye"]},
            "880850": {"name": "War Rock", "antiCheat": ["PunkBuster", "Easy Anti-Cheat"]},
        })

    def test_a_full_block_isnt_shrunk_by_a_second_entry(self):
        blocks = build_profiles.anticheat_blocks([
            {"name": "Post Scriptum", "status": "Denied", "anticheats": ["Easy Anti-Cheat"], "storeIds": {"steam": "736220"}},
            {"name": "Squad 44", "status": "Running", "anticheats": ["Easy Anti-Cheat"], "storeIds": {"steam": "736220"}},
        ])
        self.assertEqual(blocks, {"736220": {"name": "Post Scriptum", "antiCheat": ["Easy Anti-Cheat"]}})

    def test_entries_without_steam_id_by_slug_or_exact_name(self):
        titles = {"warhammer 40 000 space marine 2": "2183900", "counter strike 2": "730"}
        blocks = build_profiles.anticheat_blocks([
            {"name": "Warhammer 40,000: Space Marine 2", "slug": "w", "status": "Broken", "anticheats": ["Easy Anti-Cheat"], "storeIds": {}},
            {"name": "EA SPORTS FC™ 26", "slug": "ea-sports-fc26", "status": "Denied", "anticheats": ["EA anticheat"], "storeIds": {}},
            {"name": "EA SPORTS™ FC 26 (FACEIT)", "slug": "x", "status": "Broken", "anticheats": ["FACEIT"], "storeIds": {}},
            # Counter-Strike 2's own entry says how it runs; a second one without an ID doesn't override it.
            {"name": "Counter-Strike 2", "slug": "cs2", "status": "Supported", "anticheats": ["VAC"], "storeIds": {"steam": "730"}},
            {"name": "Counter-Strike 2", "slug": "cs2-faceit", "status": "Denied", "anticheats": ["FACEIT"], "storeIds": {}},
        ], titles)
        self.assertEqual(blocks, {
            "2183900": {"name": "Warhammer 40,000: Space Marine 2", "antiCheat": ["Easy Anti-Cheat"]},
            "3405690": {"name": "EA SPORTS FC™ 26", "antiCheat": ["EA anticheat"]},
            "730": {"name": "Counter-Strike 2", "antiCheat": ["VAC"]},
        })

    def test_every_listed_game_is_in_the_index_whatever_its_status(self):
        """The app's index (ProfileStore.antiCheatListed): a game AreWeAntiCheatYet has as running gets no profile, and its
        files mustn't block it (AntiCheatWay.listsKnow). Steam by app ID, also by name; Epic by namespace."""
        listed = build_profiles.anticheat_listed([
            {"name": "Marvel Rivals", "status": "Running", "anticheats": ["NetEase Anti-Cheat Expert"], "storeIds": {"steam": "2767030"}},
            {"name": "PUBG", "status": "Broken", "anticheats": ["BattlEye"], "storeIds": {"steam": "578080"}},
            {"name": "Fortnite", "status": "Supported", "anticheats": ["Easy Anti-Cheat"],
             "storeIds": {"epic": {"namespace": "fn", "slug": "fortnite"}}},
            {"name": "Destiny 2", "status": "Denied", "anticheats": ["BattlEye"], "storeIds": {}},
            {"name": "Nowhere", "status": "Running", "anticheats": ["EQU8"], "storeIds": {"epic": {"namespace": "../x"}}},
        ], {"destiny 2": "1085660"})
        self.assertEqual(listed, ["578080", "1085660", "2767030", "epic.fn"])

    def test_only_counter_strike_2_is_marked_for_vac(self):
        """VAC alone is harmless everywhere but Counter-Strike 2 (Steam app 730): there a player can't join a server."""
        blocks = build_profiles.anticheat_blocks([
            {"name": "Counter-Strike 2", "slug": "cs2", "status": "Supported", "anticheats": ["VAC"], "storeIds": {"steam": "730"}},
            {"name": "Team Fortress 2", "slug": "tf2", "status": "Supported", "anticheats": ["VAC"], "storeIds": {"steam": "440"}},
        ])
        self.assertEqual(blocks, {"730": {"name": "Counter-Strike 2", "antiCheat": ["VAC"]}})

    def test_the_app_blocks_the_same_vac_games(self):
        """The app keeps the same set (ProfileStore.blockedDespiteVAC) for a list that came before it (the one of 5.12.2026
        doesn't block Counter-Strike 2): both sides say the same app IDs, and the block it makes is the list's ("VAC")."""
        source = (ROOT / "Sources/Nightforge/Profiles.swift").read_text()
        found = re.search(r"static let blockedDespiteVAC: Set<Int> = \[([^\]]*)\]", source)
        self.assertIsNotNone(found, "ProfileStore.blockedDespiteVAC is no longer in Profiles.swift")
        self.assertEqual(set(re.findall(r"\d+", found.group(1))), build_profiles.BLOCKED_DESPITE_VAC)
        self.assertIn('AntiCheatBlock(antiCheat: ["VAC"]', source)

    def test_geforce_now_ids_come_from_the_file_kept_by_hand(self):
        good = {"from": "2026-11-15", "ids": {"1085660": "d176d1e5-2f3a-4b5c-8d9e-0123456789ab",
                                              "epic.abc": "0a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d"},
                "titles": {"destiny 2": "1085660"}}
        with tempfile.TemporaryDirectory() as folder:
            path = pathlib.Path(folder) / "geforce-now.json"

            def read(document):
                path.write_text(json.dumps(document) if not isinstance(document, str) else document)
                return build_profiles.read_geforce_now(path)

            self.assertEqual(read(good), (good["ids"], good["titles"], "2026-11-15"))
            for broken in ({**good, "ids": {"1085660": "javascript:alert(1)"}}, {**good, "ids": {"../x": good["ids"]["1085660"]}},
                           {**good, "titles": {"Destiny 2": "1085660"}}, {**good, "titles": {"destiny 2": "x"}},
                           {k: v for k, v in good.items() if k != "from"}, "not json", [1, 2]):
                self.assertIsNone(read(broken), broken)
            self.assertIsNone(build_profiles.read_geforce_now(pathlib.Path(folder) / "missing.json"))

    def test_the_kept_file_holds_every_id_the_list_has(self):
        """profiles/geforce-now.json, as the repository has it: readable, and no GeForce Now link of today's list is lost."""
        kept = build_profiles.read_geforce_now(ROOT / "profiles" / "geforce-now.json")
        self.assertIsNotNone(kept)
        ids, _, since = kept
        self.assertEqual(since, "2026-11-15")
        listed = json.loads((ROOT / "profiles" / "profiles.json").read_text(encoding="utf-8"))["games"]
        own = json.loads((ROOT / "profiles" / "mac.json").read_text(encoding="utf-8"))["games"]
        for key, game in listed.items():
            # A link profiles/mac.json sets itself comes from there.
            if game.get("geforceNow") and "geforceNow" not in own.get(key, {}):
                self.assertEqual(ids.get(key), game["geforceNow"], key)

    def test_nothing_asks_nvidia_any_more(self):
        """The maintainer's decision of 22.11.2026: no fetch of GeForce Now's catalog, in no workflow and no script."""
        self.assertFalse((ROOT / "scripts" / "fetch-geforce-now.py").exists())
        for path in [*(ROOT / ".github" / "workflows").glob("*.yml"), *(ROOT / "scripts").glob("*.py"), *(ROOT / "scripts").glob("*.sh")]:
            text = path.read_text(encoding="utf-8")
            self.assertNotIn("games.geforce.com", text, path)
            self.assertNotIn("fetch-geforce-now", text, path)

    def test_mac_profiles_reach_the_gog_versions_they_name(self):
        games = {"50130": {"dllOverrides": {"xaudio2_7": "native"}, "source": "umu"}}
        build_profiles.merge_mac(games, {
            "50130": {"name": "Mafia II (Classic)", "graphics": "wined3d", "gog": ["1816059595", "../x"]},
            "3907790": {"name": "OxyRail", "graphics": "dxmt"},
        })
        mafia = {"dllOverrides": {"xaudio2_7": "native"}, "name": "Mafia II (Classic)", "graphics": "wined3d", "source": "umu+mac"}
        self.assertEqual(games, {
            "50130": mafia,
            "gog.1816059595": mafia,
            "3907790": {"name": "OxyRail", "graphics": "dxmt", "source": "mac"},
        })

    def test_games_that_dont_start_yet_get_their_geforce_now_id(self):
        games = {}
        build_profiles.merge_mac(games, {
            "2357570": {"name": "Overwatch", "notYet": "Hangs under Rosetta.", "note": "Tested on M5"},
            "3907790": {"name": "OxyRail", "graphics": "dxmt"},
            "1": {"name": "Own", "notYet": "Not yet.", "geforceNow": "gOwn"},
        })
        build_profiles.link_geforce_now(games, {"2357570": "gOverwatch", "3907790": "gOxy", "1": "gOther"})
        # The reason and the test note reach the list as they are; only a game that is held back gets the id.
        self.assertEqual(games["2357570"], {"name": "Overwatch", "notYet": "Hangs under Rosetta.", "note": "Tested on M5",
                                            "source": "mac", "geforceNow": "gOverwatch"})
        self.assertNotIn("geforceNow", games["3907790"])
        self.assertEqual(games["1"]["geforceNow"], "gOwn")


class BuildTests(unittest.TestCase):
    def test_a_run_from_all_sources(self):
        with tempfile.TemporaryDirectory() as folder:
            root = pathlib.Path(folder)
            fixes = root / "umu" / "gamefixes-steam"
            fixes.mkdir(parents=True)
            for app_id, argument in (("1361210", "-eac-untrusted"), ("678950", "-eac-nop-loaded")):
                (fixes / f"{app_id}.py").write_text(f"from protonfixes import util\n\ndef main() -> None:\n"
                                                     f"    util.append_argument('{argument}')\n")
            anticheat = [
                {"name": "Darktide", "status": "Running", "anticheats": ["Easy Anti-Cheat"], "storeIds": {"steam": "1361210"}},
                {"name": "DRAGON BALL FighterZ", "status": "Broken", "anticheats": ["Easy Anti-Cheat"], "storeIds": {"steam": "678950"}},
                {"name": "ARC Raiders", "status": "Running", "anticheats": ["Easy Anti-Cheat"], "storeIds": {"steam": "1808500"}},
            ]
            arc, war, ow = ("aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002",
                            "aaaaaaaa-0000-4000-8000-000000000003")
            catalog = {"from": "2026-11-15", "ids": {"1808500": arc, "1867240": war, "2357570": ow},
                       "titles": {"arc raiders": "1808500"}}
            mac = {"games": {"1867240": {"name": "WARDOGS", "antiCheat": ["Elytra"]},
                             "2357570": {"name": "Overwatch", "notYet": "Hangs under Rosetta."}}}
            for name, content in (("anticheat.json", anticheat), ("gfn.json", catalog), ("mac.json", mac)):
                (root / name).write_text(json.dumps(content))
            subprocess.run([sys.executable, "-I", str(SCRIPT), str(root / "umu"), "--anticheat", str(root / "anticheat.json"),
                            "--geforcenow", str(root / "gfn.json"), "--mac", str(root / "mac.json"), "--out", str(root / "out.json")],
                           check=True, capture_output=True)
            games = json.loads((root / "out.json").read_text())["games"]
        # Its profile starts Darktide in untrusted mode, as umu does: online play isn't lost.
        self.assertNotIn("antiCheatOnline", games["1361210"])
        # -eac-nop-loaded starts it without the anti-cheat: it runs, only online play is gone.
        self.assertEqual((games["678950"].get("antiCheat"), games["678950"].get("antiCheatOnline")), (None, ["Easy Anti-Cheat"]))
        self.assertEqual(games["1808500"], {"name": "ARC Raiders", "source": "anticheat", "antiCheatOnline": ["Easy Anti-Cheat"],
                                            "geforceNow": arc})
        # A block from profiles/mac.json gets its GeForce Now link as well.
        self.assertEqual(games["1867240"]["geforceNow"], war)
        # … and a game that doesn't start yet keeps its reason beside it.
        self.assertEqual(games["2357570"], {"name": "Overwatch", "notYet": "Hangs under Rosetta.", "source": "mac",
                                            "geforceNow": ow})



class EnvironmentTests(unittest.TestCase):
    """A profile's "environment": Wine's and CrossOver's own switches only, with plain values."""

    def test_the_switches_recall_sets_pass(self):
        self.assertTrue(build_profiles.environment_allowed(
            {"WINE_SIMULATE_WRITECOPY": "1", "CX_HACK_FILESYSTEM_TYPE": "1", "CX_ACTIVE_GRAPHICS_BACKEND": "dxmt"}))

    def test_anything_that_can_load_code_or_name_a_path_is_refused(self):
        for environment in ({"DYLD_INSERT_LIBRARIES": "/tmp/x.dylib"}, {"WINE_SIMULATE_WRITECOPY": "/tmp"},
                            {"CX_ACTIVE_GRAPHICS_BACKEND": "dxmt; rm -rf ~"}, {"WINEDLLOVERRIDES": "d3d11=n"},
                            {"WINE_SIMULATE_WRITECOPY": 1}, ["WINE_SIMULATE_WRITECOPY"], {"WINE_SIMULATE_WRITECOPY": ""}):
            self.assertFalse(build_profiles.environment_allowed(environment), environment)

    def test_the_app_allows_the_same_names(self):
        swift = (SCRIPT.parent.parent / "Sources/Nightforge/GameEnvironment.swift").read_text(encoding="utf-8")
        block = swift[swift.index("static let allowed"):swift.index("]\n", swift.index("static let allowed"))]
        import re
        # Digits too: D3DM_VENDOR_ID went unseen with [A-Z_]+, and the builder turned down what the app allows.
        self.assertEqual(set(re.findall(r'^\s*"([A-Z0-9_]+)":', block, re.M)), build_profiles.ENVIRONMENT_NAMES)
        self.assertTrue(build_profiles.environment_allowed({"D3DM_VENDOR_ID": "0x10de", "D3DM_DEVICE_ID": "0x2684"}),
                        "NVIDIA's card for DLSS (Satisfactory), as GameEnvironment.allowed lets it through")



class SignedListFollowsMacTests(unittest.TestCase):
    """The signed list is sometimes changed by hand between builds (two anti-cheat blocks on 23.11.2026, which
    AreWeAntiCheatYet doesn't have): what profiles/mac.json says about anti-cheat must be in it as well, or the next
    build and the list in players' hands would disagree."""

    def test_every_anticheat_answer_of_mac_json_is_in_profiles_json(self):
        mac = json.loads((ROOT / "profiles/mac.json").read_text(encoding="utf-8"))["games"]
        listed = json.loads((ROOT / "profiles/profiles.json").read_text(encoding="utf-8"))["games"]
        for key, own in mac.items():
            for field in ("antiCheat", "antiCheatOnline"):
                if field in own:
                    self.assertIn(key, listed, key)
                    self.assertEqual(listed[key].get(field), own[field], f"{key}: {field}")

    def test_the_blocks_of_23_11_have_a_reason_and_no_way_around(self):
        mac = json.loads((ROOT / "profiles/mac.json").read_text(encoding="utf-8"))["games"]
        for key in ("1867240", "4080220"):  # WARDOGS, EA SPORTS FC 27
            self.assertTrue(mac[key]["antiCheat"], key)
            self.assertIn("gamingonlinux.com", mac[key]["note"], key)
            self.assertNotIn("arguments", mac[key], "a block never comes with a start that leaves the cheat protection out")


if __name__ == "__main__":
    unittest.main()
