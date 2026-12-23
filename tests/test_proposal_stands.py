"""The nightly run leaves an open proposal alone when tonight's is the same (scripts/proposal-stands.py).
python3 -m unittest tests/test_proposal_stands.py
"""
import json
import pathlib
import subprocess
import sys
import tempfile
import unittest

SCRIPT = pathlib.Path(__file__).resolve().parent.parent / "scripts" / "proposal-stands.py"
OLD, MID, NEW = "2026-12-01T00:00:00Z", "2026-12-10T00:00:00Z", "2026-12-20T00:00:00Z"


def manifest(generated, version):
    return {"schemaVersion": 1, "generated": generated, "components": [{"id": "dxvk", "version": version}]}


class ProposalStands(unittest.TestCase):
    def stands(self, main, proposed, tonight) -> bool:
        """`main`, the bot's branch and the working tree, each a list; None: the branch lacks it."""
        with tempfile.TemporaryDirectory() as folder:
            def git(*arguments):
                subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@example.test", "-c", "commit.gpgsign=false", *arguments],
                               cwd=folder, check=True, capture_output=True)
            path = pathlib.Path(folder, "list.json")
            git("init", "-q", "-b", "main")
            path.write_text(json.dumps(main))
            git("add", "."), git("commit", "-qm", "main"), git("checkout", "-qb", "bot")
            path.unlink() if proposed is None else path.write_text(json.dumps(proposed))
            git("commit", "-qam", "proposal", "--allow-empty"), git("checkout", "-q", "main")
            path.write_text(json.dumps(tonight))
            status = subprocess.run([sys.executable, "-I", str(SCRIPT), "bot", "list.json"], cwd=folder, capture_output=True).returncode
            self.assertIn(status, (0, 1))
            return status == 0

    def test_the_same_lists_stand_whenever_they_were_made(self):
        self.assertTrue(self.stands(manifest(OLD, "3.1"), manifest(MID, "3.2"), manifest(NEW, "3.2")))

    def test_another_version_is_proposed_anew(self):
        self.assertFalse(self.stands(manifest(OLD, "3.1"), manifest(MID, "3.2"), manifest(NEW, "3.3")))
        self.assertFalse(self.stands(manifest(OLD, "3.1"), None, manifest(NEW, "3.2")))

    def test_a_stamp_the_app_would_turn_away_is_made_anew(self):
        # main got a newer list meanwhile: merged as it is, the old proposal would count as an older list.
        self.assertFalse(self.stands(manifest(MID, "3.1"), manifest(OLD, "3.2"), manifest(NEW, "3.2")))
        self.assertFalse(self.stands(manifest(MID, "3.1"), manifest(MID, "3.2"), manifest(NEW, "3.2")))

    def test_a_list_without_a_stamp_is_compared_as_it_is(self):
        old, new = {"sources": [{"id": "dxvk", "tag": "v3.1"}]}, {"sources": [{"id": "dxvk", "tag": "v3.2"}]}
        self.assertTrue(self.stands(old, new, new))
        self.assertFalse(self.stands(old, old, new))

    def test_only_the_commit_a_source_was_read_at_is_no_change(self):
        def profiles(generated, commit, games, license="GPL"):
            return {"sources": {"umu": {"commit": commit, "license": license}}, "games": games, "generated": generated}
        main = profiles(OLD, "a", {})
        self.assertTrue(self.stands(main, profiles(MID, "b", {"1": {}}), profiles(NEW, "c", {"1": {}})))
        self.assertFalse(self.stands(main, profiles(MID, "b", {"1": {}}), profiles(NEW, "c", {"1": {}, "2": {}})))
        self.assertFalse(self.stands(main, profiles(MID, "b", {"1": {}}), profiles(NEW, "c", {"1": {}}, "MIT")))


if __name__ == "__main__":
    unittest.main()
