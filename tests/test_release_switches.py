"""The hidden switches for Nightforge's own tests don't reach a release: each lives in the #else of an
`#if NIGHTFORGE_RELEASE`, key and all, the release workflow looks for every one of them in the build, and
each key is long enough to be found there (Swift keeps text of up to 15 bytes in the code itself, where
`strings` doesn't see it). The finished build tracks nothing (the user, 15.11.2026)."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCES = sorted((ROOT / "Sources/Nightforge").glob("*.swift"))
KEY = re.compile(r'static let \w+Key = "([^"]+)"')


def parts(text):
    """The lines of a source by where they stand: in a release build only, in every other build only, in both."""
    release, other, both = [], [], []
    target = both
    for line in text.splitlines():
        word = line.strip()
        if word.startswith("#if NIGHTFORGE_RELEASE"):
            target = release
        elif word.startswith("#if !NIGHTFORGE_RELEASE"):
            target = other
        elif word.startswith("#else") and target is not both:
            target = other if target is release else release
        elif word.startswith("#endif") and target is not both:
            target = both
        else:
            target.append(line)
    return release, other, both


def code(line):
    """A line without its comment."""
    return line.split("//", 1)[0]


class ReleaseSwitchTests(unittest.TestCase):
    def setUp(self):
        self.keys = {}
        for source in SOURCES:
            _, other, _ = parts(source.read_text())
            for line in other:
                for key in KEY.findall(code(line)):
                    self.keys[key] = source.name

    def test_the_switches_are_found(self):
        self.assertEqual(sorted(self.keys), ["gameTest.curtainPreview", "gameTest.directLook", "gameTest.hangWatch", "gameTest.measurePlay", "gameTest.missingRosetta", "gameTest.playFrames",
                                             "gameTest.startPhases",
                                             "gameTest.steamUserInitiated", "gameTest.testFinding", "testRootQuestion"])

    def test_the_workflow_looks_for_each_of_them(self):
        workflow = (ROOT / ".github/workflows/release.yml").read_text()
        looked = re.search(r"for key in ([^;]+); do", workflow)
        self.assertIsNotNone(looked, "release.yml's step \"No test switches in a release\"")
        self.assertEqual(sorted(looked.group(1).split()), sorted(self.keys))
        self.assertIn("NIGHTFORGE_RELEASE=1 ./build.sh", workflow)

    def test_each_key_is_text_in_an_optimized_build(self):
        for key in self.keys:
            self.assertGreater(len(key.encode()), 15, key)

    def test_no_key_stands_where_a_release_is_built_from(self):
        for source in SOURCES:
            release, _, both = parts(source.read_text())
            for line in release + both:
                for key in self.keys:
                    self.assertNotIn(f'"{key}"', code(line), f"{source.name}: {line.strip()}")

    def test_a_release_answers_no(self):
        """What stands in for a switch in a release reads no settings at all."""
        for source in SOURCES:
            release, _, _ = parts(source.read_text())
            for line in release:
                self.assertNotRegex(code(line), r"defaults\.|UserDefaults\.standard", f"{source.name}: {line.strip()}")


class MeasuringRunTests(unittest.TestCase):
    """The measuring run's Mac state and `ps` samples (PlayMeasureNote) are behind `gameTest.measurePlay` and not in a
    release: a release has two empty calls, and the programs it would run – `pmset`, `ps` – and the system call it
    would make stand in the part no release is built from."""
    NOTE = ROOT / "Sources/Nightforge/PlayMeasureNote.swift"
    READS = ("/usr/bin/pmset", "kern.memorystatus_vm_pressure_level", "ProcessList.listing", "Subprocess.run", "PowerSource.reading",
             "thermalState", "Task.sleep")

    def test_a_release_has_only_the_empty_calls(self):
        release, other, _ = parts(self.NOTE.read_text())
        text = "\n".join(code(line) for line in release)
        self.assertIn("static func began(", text)
        self.assertIn("static func ended(", text)
        for word in self.READS:
            self.assertNotIn(word, text)
        self.assertEqual([line for line in release if "{" in line and "}" not in line and "enum" not in line], [])
        self.assertIn("/usr/bin/pmset", "\n".join(other))

    def test_nothing_else_reads_the_mac_for_it(self):
        for source in SOURCES:
            if source == self.NOTE:
                continue
            text = "\n".join(code(line) for line in source.read_text().splitlines())
            # PowerMenu has its own `pmset sleepnow`; what is looked for is the reading of the settings.
            # Hardware.readEnergyMode is FramePacing's own once-per-start read of the energy mode (also in a release).
            if source.name != "Hardware.swift":
                self.assertNotIn('["-g"]', text, f"{source.name} reads pmset for the measuring run")
            self.assertNotIn("kern.memorystatus_vm_pressure_level", text, f"{source.name} reads the memory pressure for the measuring run")

    def test_every_call_stands_under_the_switch(self):
        calls = 0
        for source in SOURCES:
            if source == self.NOTE:
                continue
            text = source.read_text()
            for found in re.finditer(r"PlayMeasureNote\.(began|ended)\(", text):
                calls += 1
                self.assertIn("measuresPlay()", text[max(0, found.start() - 600):found.start()], f"{source.name}: {found.group(0)} without the switch")
        self.assertEqual(calls, 2)

    def test_no_new_switch_key_the_run_has_the_one_of_play_measuring(self):
        for source in (ROOT / "Sources/Nightforge/PlayMeasure.swift", self.NOTE):
            self.assertNotRegex(source.read_text(), r"UserDefaults|defaults\.(bool|object|string)")

    def test_a_game_with_a_cheat_protection_gets_no_hud_variables(self):
        model = (ROOT / "Sources/Nightforge/LibraryModel.swift").read_text()
        self.assertIn("Engine.setFrameLog(GameTest.logsFrames(handsOff: handsOff))", model)
        self.assertIn("!handsOff && (", (ROOT / "Sources/Nightforge/GameTest.swift").read_text())


if __name__ == "__main__":
    unittest.main()
