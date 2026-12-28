"""way-check.exe (wrapper/way-check.c) looks at the graphics ways without a game, and says nothing to the player – so a
release without it would go out unnoticed. As for unity-play.exe the app takes a binary that can't be read in a review only
as the build whose SHA-256 lies beside it; a release build stops without one, and the workflow that builds it proposes the
first one too. python3 -m unittest tests/test_way_check_binary.py"""
import hashlib
import os
import pathlib
import re
import subprocess
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
WORKFLOW = (ROOT / ".github/workflows/way-check.yml").read_text()
FLAGS = "-O2 -Wall -Wextra -mwindows -static"


def build_step():
    """build.sh's lines that put way-check.exe into the app."""
    text = (ROOT / "build.sh").read_text()
    start = text.index('if [ -n "$MINGW" ]; then\n  "$MINGW" ' + FLAGS + " \\\n    -o \"$OUT/Contents/Resources/way-check.exe\"")
    return text[start:text.index("\nfi\n", start) + 4]


def propose_check(name="way-check"):
    """What the workflow runs to see whether there is anything to propose."""
    workflow = (ROOT / f".github/workflows/{name}.yml").read_text()
    propose = workflow[workflow.index("      - name: Propose the rebuilt binary"):]
    run = propose[propose.index("        run: |\n") + len("        run: |\n"):propose.index(f"          branch=bot/{name}")]
    return "\n".join(line.strip() for line in run.splitlines())


class BuildTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.folder = pathlib.Path(temp.name)
        (self.folder / "wrapper").mkdir()
        self.app = self.folder / "app/Contents/Resources"
        self.app.mkdir(parents=True)

    def build(self, release):
        """The step on a Mac without mingw-w64, as GitHub's is."""
        environment = {key: value for key, value in os.environ.items() if key != "NIGHTFORGE_RELEASE"}
        environment.update({"OUT": str(self.folder / "app"), "MINGW": ""}, **({"NIGHTFORGE_RELEASE": "1"} if release else {}))
        return subprocess.run(["/bin/bash", "-c", "set -euo pipefail\n" + build_step()], cwd=self.folder, env=environment,
                              capture_output=True, text=True)

    def check_in(self, content=b"MZ program", named=None):
        (self.folder / "wrapper/way-check.exe").write_bytes(content)
        digest = hashlib.sha256(named if named is not None else content).hexdigest()
        (self.folder / "wrapper/way-check.exe.sha256").write_text(f"{digest}  way-check.exe\n")

    def test_a_release_without_it_stops(self):
        result = self.build(release=True)
        self.assertEqual(result.returncode, 1, result.stdout)
        self.assertIn("way-check.exe is missing", result.stderr)

    def test_a_release_with_another_binary_stops(self):
        self.check_in(named=b"what was reviewed")
        self.assertEqual(self.build(release=True).returncode, 1)
        self.assertFalse((self.app / "way-check.exe").exists())

    def test_a_test_build_goes_on_without_it_and_says_so(self):
        result = self.build(release=False)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("No way-check.exe yet", result.stdout)

    def test_the_build_the_checksum_names_goes_in(self):
        self.check_in()
        for release in (True, False):
            self.assertEqual(self.build(release).returncode, 0)
            self.assertEqual((self.app / "way-check.exe").read_bytes(), b"MZ program")

    def test_the_checked_in_binary_matches_its_checksum(self):
        """Once there is one; until then the release build stops (above)."""
        binary, line = ROOT / "wrapper/way-check.exe", ROOT / "wrapper/way-check.exe.sha256"
        self.assertEqual(binary.exists(), line.exists(), "both or neither")
        if binary.exists():
            self.assertEqual(line.read_text().split(), [hashlib.sha256(binary.read_bytes()).hexdigest(), "way-check.exe"])

    def test_release_check_looks_at_the_file_itself(self):
        """A Mac with mingw-w64 builds its own, so the built app proves nothing about GitHub's."""
        self.assertIn('bad "wrapper/way-check.exe is missing', (ROOT / "scripts/release-check.sh").read_text())


class WorkflowTests(unittest.TestCase):
    def test_it_builds_with_build_sh_s_flags_and_no_warning(self):
        self.assertIn(f"x86_64-w64-mingw32-gcc {FLAGS.replace('-Wextra', '-Wextra -Werror')}", WORKFLOW)
        self.assertEqual(WORKFLOW.count('- "wrapper/way-check.c"'), 2, "a push and a pull request")
        self.assertIn("sha256sum way-check.exe | tee way-check.exe.sha256", WORKFLOW)

    def test_a_pull_request_never_gets_a_token_that_writes(self):
        """Review A6: the build only reads; writing is the propose job's, on main, as a pull request."""
        build = WORKFLOW[WORKFLOW.index("  build:"):WORKFLOW.index("  propose:")]
        self.assertNotIn("write", re.sub(r"#.*", "", build).replace("persist", ""))
        self.assertIn("permissions:\n  contents: read\n", WORKFLOW, "the workflow's default only reads")
        propose = WORKFLOW[WORKFLOW.index("  propose:"):]
        self.assertIn("if: github.event_name != 'pull_request' && github.ref == 'refs/heads/main'", propose)
        self.assertIn('git push --force origin "$branch"', propose)
        self.assertIn("branch=bot/way-check", propose)

    def test_the_first_build_of_all_is_proposed_too(self):
        """"git diff" alone doesn't see a file git doesn't know: pad-answer.exe was never proposed (21.11.2026)."""
        for program in ("way-check", "pad-answer"):
            with self.subTest(program):
                with tempfile.TemporaryDirectory() as temp:
                    def git(*arguments):
                        subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@example.invalid", *arguments], cwd=temp, check=True,
                                       capture_output=True)

                    def proposed():
                        result = subprocess.run(["/bin/bash", "-e", "-c", propose_check(program) + "\necho goes on"], cwd=temp, capture_output=True, text=True)
                        self.assertEqual(result.returncode, 0, result.stderr)
                        return "goes on" in result.stdout

                    git("init", "-q")
                    git("commit", "-q", "--allow-empty", "-m", "x")
                    wrapper = pathlib.Path(temp) / "wrapper"
                    wrapper.mkdir()
                    for name in (f"{program}.exe", f"{program}.exe.sha256"):
                        (wrapper / name).write_text("1")
                    self.assertTrue(proposed(), "a file git doesn't know yet")
                    git("commit", "-q", "-m", "first")
                    self.assertFalse(proposed(), "the same again")
                    (wrapper / f"{program}.exe").write_text("2")
                    self.assertTrue(proposed(), "another build")


if __name__ == "__main__":
    unittest.main()
