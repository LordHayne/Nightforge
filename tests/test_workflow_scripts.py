"""Every shell script of the repository a workflow runs as a command is executable in git.

enginefix.yml called scripts/build-enginefix.sh directly while it was committed as 100644: its one run
stopped at "Permission denied" and the package was never built (2.11.2026). A script that is sourced
(". scripts/signing-lib.sh"), handed to bash, copied or only named in a text doesn't need the bit.
python3 -m unittest tests/test_workflow_scripts.py
"""
from __future__ import annotations

import os
import pathlib
import re
import subprocess
import tempfile
import textwrap
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
WORKFLOWS = ROOT / ".github" / "workflows"

# Quoted text is no command (echo "…, then scripts/build-enginefix.sh …"); an assignment keeps its name.
QUOTED = re.compile(r""""(?:[^"\\]|\\.)*"|'[^']*'""")
# Where a command begins on a line of a run block: after these, the next word is the program.
SEPARATORS = re.compile(r"&&|\|\||;|\||\$\(|(?:^|(?<=\s))(?:then|do|else|if|while|until|!)(?=\s)")
ASSIGNMENT = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*=\S*\s+")
SCRIPT = re.compile(r"^((?:\./)?[A-Za-z0-9_./-]+\.sh)(?=\s|$|\))")


def called_scripts(line: str) -> list[str]:
    """The .sh paths a line of a workflow runs as commands, as written."""
    text = line.strip()
    if text.startswith("#"):
        return []
    text = QUOTED.sub("Q", re.sub(r"^-?\s*run:\s*", "", text))
    found = []
    for segment in SEPARATORS.split(text):
        segment = segment.strip()
        while (assignment := ASSIGNMENT.match(segment)):  # JOBS="…" scripts/x.sh
            segment = segment[assignment.end():]
        if (match := SCRIPT.match(segment)):
            found.append(match.group(1))
    return found


def in_repository(path: str) -> str | None:
    """The repository file a path in a workflow names: as it stands, or below a checkout folder
    ("nightforge/scripts/build-enginefix.sh", checked out with `path: nightforge`)."""
    parts = pathlib.PurePosixPath(path.removeprefix("./")).parts
    for start in range(len(parts)):
        relative = pathlib.PurePosixPath(*parts[start:])
        if (ROOT / relative).is_file():
            return str(relative)
    return None


def is_executable(relative: str) -> bool:
    """As git has it (what a checkout gives the runner); the file's own mode when git has none."""
    listed = subprocess.run(["git", "ls-files", "-s", "--", relative], cwd=ROOT, capture_output=True, text=True)
    if listed.returncode == 0 and listed.stdout.strip():
        return listed.stdout.split()[0] == "100755"
    return os.access(ROOT / relative, os.X_OK)


def run_block(workflow: str, step: str) -> str:
    """The shell script of a step, as the runner gets it."""
    lines = (WORKFLOWS / workflow).read_text(encoding="utf-8").split(f"- name: {step}\n", 1)[1].split("        run: |\n", 1)[1].splitlines()
    body = []
    for line in lines:
        if line.strip() and not line.startswith(" " * 10):
            break
        body.append(line)
    return textwrap.dedent("\n".join(body))


class Steps(unittest.TestCase):
    """Steps that decide between red, a warning and another try, run against stand-ins for every program they call."""

    def outcome(self, script: str, programs: dict[str, str], **environment) -> tuple[int, str, str]:
        """Exit code, what it said, and the stand-ins called one per line."""
        with tempfile.TemporaryDirectory() as folder:
            root = pathlib.Path(folder)
            (root / "scripts").mkdir()
            for name, body in programs.items():
                path = root / (name if "/" in name else f"bin/{name}")
                path.parent.mkdir(exist_ok=True)
                path.write_text(f'#!/bin/bash\necho "{path.name} $*" >> "$CALLS"\n{body}\n')
                path.chmod(0o755)
            done = subprocess.run(["bash", "-e", "-c", script], cwd=root, capture_output=True, text=True, timeout=30, env={
                "PATH": f"{root}/bin:/usr/bin:/bin", "CALLS": str(root / "calls"), "RUNNER_TEMP": folder, "GITHUB_OUTPUT": str(root / "output"), **environment})
            written = (root / "output").read_text() if (root / "output").exists() else ""
            return done.returncode, done.stdout + written, (root / "calls").read_text()

    def signatures(self, event: str, signed_at: int):
        """`signed_at`: the look at which the signature is there."""
        check = f'[ "$(grep -c check-signatures "$CALLS")" -ge {signed_at} ]'
        return self.outcome(run_block("signatures.yml", "Online lists are signed"),
                            {"scripts/check-signatures.sh": check, "sleep": "", "git": ""}, GITHUB_EVENT_NAME=event)

    def test_a_push_to_main_waits_half_an_hour_for_its_signature(self):
        status, _, calls = self.signatures("push", 1)
        self.assertEqual((status, calls.count("sleep 60")), (0, 0))
        status, _, calls = self.signatures("push", 5)
        self.assertEqual((status, calls.count("sleep 60"), calls.count("git fetch --quiet --depth 1 origin main")), (0, 4, 4))
        status, _, calls = self.signatures("push", 99)
        self.assertEqual((status, calls.count("sleep 60")), (1, 30))

    def test_a_pull_request_without_a_signature_is_red_at_once(self):
        for event in ("pull_request", "workflow_dispatch"):
            status, _, calls = self.signatures(event, 99)
            self.assertEqual((status, calls.count("sleep"), calls.count("check-signatures.sh")), (1, 0, 1), event)
        self.assertIn("check-signatures.sh pull-request", self.signatures("pull_request", 1)[2])

    def fetched(self, event: str, weekday: int, answers_at: int):
        curl = f'[ "$(grep -c "^curl.*highball" "$CALLS")" -ge {answers_at} ] || [[ "$*" != *highball* ]]'
        return self.outcome(run_block("profiles.yml", "Fetch umu-protonfixes, the anti-cheat list and Highball"),
                            {"curl": curl, "git": "", "sleep": "", "date": f"echo {weekday}"}, GITHUB_EVENT_NAME=event)

    def test_a_profile_source_that_does_not_answer_is_a_warning_at_night_and_red_on_mondays(self):
        self.assertEqual(self.fetched("schedule", 2, 1)[:2], (0, "complete=true\n"))
        self.assertEqual(self.fetched("schedule", 2, 3)[:2], (0, "complete=true\n"))
        status, said, _ = self.fetched("schedule", 2, 99)
        self.assertEqual(status, 0)
        self.assertIn("::warning::", said)
        self.assertNotIn("complete=true", said, "nothing is built or proposed from half the sources")
        for event, weekday in (("schedule", 1), ("pull_request", 2), ("push", 2)):
            status, said, _ = self.fetched(event, weekday, 99)
            self.assertEqual(status, 1, event)
            self.assertIn("::error::", said)

    def published(self, there: bool, same: bool):
        """KosmicKrisp's version is Mesa's commit: is that release there, and from the sources of today?"""
        return self.outcome(run_block("kosmickrisp.yml", "Publish release"),
                            {"gh": f'[ "$2" != view ] || {"echo abc123" if there else "exit 1"}',
                             "git": f'[ "$1" != diff ] || exit {0 if same else 1}'},
                            VERSION="1-abc", ARCHIVE="x.tar.gz", GITHUB_REPOSITORY="o/r", GITHUB_SHA="def456")

    def test_a_package_published_already_is_red_only_when_its_sources_changed(self):
        status, _, calls = self.published(there=False, same=False)
        self.assertEqual((status, calls.count("gh release create kosmickrisp-1-abc x.tar.gz")), (0, 1), "a new one is published")
        status, said, calls = self.published(there=True, same=True)
        self.assertEqual((status, calls.count("gh release create")), (0, 0), "nothing new: nothing to do")
        self.assertIn("::notice::", said)
        self.assertIn("git diff --quiet abc123 def456 -- scripts/build-kosmickrisp.sh scripts/kosmickrisp", calls)
        status, said, calls = self.published(there=True, same=False)
        self.assertEqual((status, calls.count("gh release create")), (1, 0), "other patches under the old version")
        self.assertIn("::error::", said)

    def test_nothing_after_an_incomplete_fetch_runs(self):
        build = (WORKFLOWS / "profiles.yml").read_text(encoding="utf-8").split("        id: fetch\n", 1)[1]
        steps, propose = build.split("\n  propose:\n")
        for step in steps.split("      - name: ")[1:]:
            self.assertIn("steps.fetch.outputs.complete == 'true'", step.split("run: ")[0], step.splitlines()[0])
        self.assertIn("needs.build.outputs.complete == 'true'", propose.split("steps:")[0])


class Triggers(unittest.TestCase):
    def test_no_workflow_waits_for_an_event_github_blocks(self):
        """Public repositories don't get pull_request_target any more: the run ends before it starts (since 5.12.2026)."""
        for workflow in sorted(WORKFLOWS.glob("*.yml")):
            self.assertNotRegex(workflow.read_text(encoding="utf-8"), r"(?m)^  pull_request_target:", workflow.name)

    def test_a_pull_request_is_checked_with_the_tools_of_main(self):
        steps = (WORKFLOWS / "signatures.yml").read_text(encoding="utf-8").split("    steps:\n", 1)[1]
        first, second = steps.split("uses: actions/checkout@")[1:3]
        self.assertIn("ref: ${{ github.base_ref || github.sha }}", first)
        self.assertNotIn("path:", first.split("- name:")[0])
        self.assertIn("ref: ${{ github.event.pull_request.head.sha }}", second)
        self.assertIn("path: pull-request", second)

    def test_a_push_with_paths_names_its_branches(self):
        """GitHub doesn't look at `paths` for a tag: every release built three packages again (until 23.12.2026)."""
        seen = 0
        for workflow in sorted(WORKFLOWS.glob("*.yml")):
            push = re.search(r"^  push:\n((?:(?: {4,}.*)?\n)+)", workflow.read_text(encoding="utf-8"), re.M)
            if push and "    paths:" in push[1]:
                seen += 1
                self.assertIn("    branches:", push[1], workflow.name)
        self.assertGreater(seen, 5, "the triggers are found at all")


class WorkflowScripts(unittest.TestCase):
    def test_lines(self):
        self.assertEqual(called_scripts("        run: scripts/run-tests.sh"), ["scripts/run-tests.sh"])
        self.assertEqual(called_scripts('JOBS="$(sysctl -n hw.ncpu)" scripts/build-kosmickrisp.sh "$A" "$B"'),
                         ["scripts/build-kosmickrisp.sh"])
        self.assertEqual(called_scripts('nightforge/scripts/build-enginefix.sh winecx work "$originals"'),
                         ["nightforge/scripts/build-enginefix.sh"])
        self.assertEqual(called_scripts("set -e && ./build.sh"), ["./build.sh"])
        self.assertEqual(called_scripts("out=$(scripts/check-signatures.sh)"), ["scripts/check-signatures.sh"])
        self.assertEqual(called_scripts("if ! scripts/check-signatures.sh pull-request; then exit 1; fi"),
                         ["scripts/check-signatures.sh"])
        for line in ['. scripts/signing-lib.sh', 'bash scripts/x.sh', 'cp nightforge/scripts/build-enginefix.sh "$s/"',
                     'echo "Then, on the maintainer\'s Mac: \\`scripts/sign-lists.sh $branch\\`"', '# scripts/build-enginefix.sh does',
                     '      - "scripts/build-kosmickrisp.sh"', 'curl -fsSL https://x/main/scripts/install.sh | bash',
                     '"To rebuild: unpack it, then scripts/build-enginefix.sh <that folder> <work folder>" \\']:
            self.assertEqual(called_scripts(line), [], line)

    def test_every_called_script_is_executable(self):
        called = {}
        for workflow in sorted(WORKFLOWS.glob("*.yml")):
            for number, line in enumerate(workflow.read_text(encoding="utf-8").splitlines(), 1):
                for path in called_scripts(line):
                    if (relative := in_repository(path)):
                        called.setdefault(relative, f"{workflow.name}:{number}")
        self.assertIn("scripts/run-tests.sh", called, "the workflows' commands are found at all")
        missing = {path: where for path, where in called.items() if not is_executable(path)}
        self.assertEqual(missing, {}, "run as a command, but not executable in git (git update-index --chmod=+x …)")


if __name__ == "__main__":
    unittest.main()
