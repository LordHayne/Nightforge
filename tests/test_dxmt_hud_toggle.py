"""engine/patches/dxmt-0.80-hud-toggle.patch shows or hides Apple's Metal HUD while a game runs, when Nightforge asks
(HUDSwitch.swift). DXMT itself isn't built here, so this checks what a review of the patch would: the LGPL marks of
docs/ENTSCHEIDUNG-DXMT-LGPL.md, that only winemetal changes, that it stays off unless the game has Nightforge's
variable, that a layer is touched only on the main thread and only after an ask, and that Nightforge and the patch use
the same names. Its decisions run in tests/HUDSwitchTest against the app (nightforge_hud.h as it is)."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
PATCHES = ROOT / "engine" / "patches"
PATCH = PATCHES / "dxmt-0.80-hud-toggle.patch"
HEADER = "src/winemetal/unix/nightforge_hud.h"
UNIX = "src/winemetal/unix/winemetal_unix.c"


def files_in(text):
    return re.findall(r"^diff --git a/(\S+) b/", text, re.M)


def added(text, path):
    """The lines the patch adds to one file."""
    part = text.split(f"diff --git a/{path} b/{path}\n", 1)[1].split("\ndiff --git ", 1)[0]
    return [line[1:] for line in part.splitlines() if line.startswith("+") and not line.startswith("+++")]


class HUDTogglePatchTests(unittest.TestCase):
    def setUp(self):
        self.text = PATCH.read_text()

    def test_only_winemetal_changes(self):
        self.assertEqual(files_in(self.text), [HEADER, UNIX])
        self.assertNotIn("\n-", self.text.split("diff --git", 1)[1].replace("\n---", ""), "it only adds")

    def test_head_and_files_carry_the_licence(self):
        head = self.text.split("diff --git", 1)[0]
        self.assertIn("LGPL-2.1-or-later", head)
        self.assertIn("December 2026", head)
        for path in (HEADER, UNIX):
            marks = [line for line in added(self.text, path) if "Changed by Nightforge" in line]
            self.assertTrue(any("December 2026" in line and "DXMT_HUD_TOGGLE" in line for line in marks), path)
            self.assertTrue(any("LGPL-2.1-or-later" in line for line in added(self.text, path)), path)

    def test_off_unless_the_game_has_the_variable(self):
        header = "\n".join(added(self.text, HEADER))
        self.assertIn('#define NIGHTFORGE_HUD_FLAG "DXMT_HUD_TOGGLE"', header)
        self.assertIn('if (!flag || strcmp(flag, "1") != 0)\n    return;', header)
        # Nothing is done before the first ask: the layers stay as Metal made them.
        unix = "\n".join(added(self.text, UNIX))
        self.assertIn("getenv(NIGHTFORGE_HUD_FLAG)", unix)
        self.assertIn("if (!change)\n    return;", unix)

    def test_the_layer_is_set_on_the_main_thread_keeping_the_rest(self):
        unix = "\n".join(added(self.text, UNIX))
        self.assertIn("dispatch_async(dispatch_get_main_queue(), ^{", unix)
        self.assertIn("[layer.developerHUDProperties mutableCopy]", unix)
        self.assertIn('properties[@"mode"] = shown ? @"default" : @"disabled";', unix)
        # Before the frame takes its drawable.
        part = self.text.split(f"diff --git a/{UNIX} b/{UNIX}\n", 1)[1]
        self.assertRegex(part, r"\+  nightforge_hud_follow\(\(CAMetalLayer \*\)params->handle\);\n   params->ret = \(obj_handle_t\)\[\(CAMetalLayer \*\)params->handle nextDrawable\];")

    def test_nightforge_asks_on_the_name_the_patch_reads(self):
        header = "\n".join(added(self.text, HEADER))
        swift = (ROOT / "Sources" / "Nightforge" / "HUDSwitch.swift").read_text()
        self.assertIn('#define NIGHTFORGE_HUD_NAME "io.github.lordhayne.nightforge.hud"', header)
        self.assertIn('static let defaultName = "io.github.lordhayne.nightforge.hud"', swift)
        self.assertIn('static let variable = "DXMT_HUD_TOGGLE"', swift)
        self.assertIn("state == 1 ? 1 : state == 2 ? 0 : -1", header)
        self.assertIn("shown ? 1 : 2", swift)

    def test_applies_before_the_wine11_metal_view(self):
        # Both change winemetal_unix.c; checked on 13.12.2026 against DXMT v0.80 (589adb7) in this order, which is the
        # workflow's and scripts/build-dxmt-local.sh's (glob, name order).
        names = sorted(p.name for p in PATCHES.glob("dxmt-*.patch"))
        self.assertLess(names.index(PATCH.name), names.index("dxmt-0.80-wine11-metal-view.patch"))
        self.assertIn("engine/patches/dxmt-*.patch", (ROOT / ".github" / "workflows" / "graphics.yml").read_text())


if __name__ == "__main__":
    unittest.main()
