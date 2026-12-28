"""engine/patches/dxmt-0.80-release-shader-ir.patch lets DXMT drop a shader's parsed IR once nothing translates it
(Overwatch, docs/KOMPATIBILITAET-0.4.md fix 6). DXMT itself isn't built here, so this checks what a review of the
patch would: the LGPL marks of docs/ENTSCHEIDUNG-DXMT-LGPL.md, that it stays off unless asked for, that every task
reading a second shader's IR holds it, and that Nightforge writes the same line the patch reads."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
PATCHES = ROOT / "engine" / "patches"
PATCH = PATCHES / "dxmt-0.80-release-shader-ir.patch"


def files_in(text):
    return re.findall(r"^diff --git a/(\S+) b/", text, re.M)


def added(text, path):
    """The lines the patch adds to one file."""
    part = text.split(f"diff --git a/{path} b/{path}\n", 1)[1].split("\ndiff --git ", 1)[0]
    return [line[1:] for line in part.splitlines() if line.startswith("+") and not line.startswith("+++")]


class ReleaseShaderIRPatchTests(unittest.TestCase):
    def setUp(self):
        self.text = PATCH.read_text()

    def test_head_names_licence_and_origin(self):
        head = self.text.split("diff --git", 1)[0]
        self.assertIn("LGPL-2.1-or-later", head)
        self.assertIn("https://github.com/NerRobDog/dxmt", head)
        self.assertIn("Nightforge, November 2026", head)

    def test_every_changed_source_file_is_marked(self):
        sources = [path for path in files_in(self.text) if path.endswith(".cpp")]
        self.assertEqual(len(sources), 2)
        for path in sources:
            marks = [l for l in added(self.text, path) if "Changed by Nightforge" in l]
            self.assertTrue(any("DXMT_RELEASE_SHADER_IR" in l and "LGPL-2.1-or-later" in l for l in marks), path)

    def test_off_unless_asked_for(self):
        cache = "\n".join(added(self.text, "src/d3d11/d3d11_pipeline_cache.cpp"))
        self.assertIn("bool release_ir_ = false;", cache)
        self.assertNotIn('getOption<bool>("d3d11.releaseShaderIR", true)', cache)
        self.assertIn('getEnvVar("DXMT_RELEASE_SHADER_IR")', cache)
        self.assertIn('"d3d11.releaseShaderIR"', cache)

    def test_tasks_reading_two_shaders_hold_both(self):
        shader = "\n".join(added(self.text, "src/d3d11/d3d11_shader.cpp"))
        for other in ["variant.vertex_shader_handle", "variant.hull_shader_handle", "variant.geometry_shader_handle"]:
            self.assertIn(f"variant_digest, {other});", shader)
        self.assertEqual(shader.count("variant_digest, variant."), 4)

    def test_no_translation_without_ir(self):
        shader = "\n".join(added(self.text, "src/d3d11/d3d11_shader.cpp"))
        # Both ways to translate (the draw's and early translation's) first make sure the IR is there.
        self.assertIn("!ir_ensure())", shader)
        self.assertIn("|| !ir_ensure())", shader)

    def test_applies_after_prepare_shaders(self):
        # The workflow and scripts/build-dxmt-local.sh apply dxmt-*.patch in glob (name) order.
        names = sorted(p.name for p in PATCHES.glob("dxmt-*.patch"))
        self.assertLess(names.index("dxmt-0.80-prepare-shaders.patch"), names.index(PATCH.name))
        self.assertIn("engine/patches/dxmt-*.patch", (ROOT / ".github" / "workflows" / "graphics.yml").read_text())

    def test_nightforge_writes_the_line_the_patch_reads(self):
        engine = (ROOT / "Sources" / "Nightforge" / "Engine.swift").read_text()
        self.assertIn('"d3d11.releaseShaderIR = True"', engine)


if __name__ == "__main__":
    unittest.main()
