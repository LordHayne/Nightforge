"""Nightforge Helper's "Local Network" mode (wrapper/nightforge-helper.c --local-network, LocalNetworkQuestion.swift).

Only as a dry run, which counts the addresses and opens no socket: for real, macOS would put its question on this Mac
for whatever runs the tests."""
import os
import pathlib
import subprocess
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
SDK = pathlib.Path("/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk")


class LocalNetworkAskTests(unittest.TestCase):
    def test_dry_run_counts_addresses_and_says_so_by_its_exit_code(self):
        env = dict(os.environ)
        if "SDKROOT" not in env and SDK.is_dir():
            env["SDKROOT"] = str(SDK)
        with tempfile.TemporaryDirectory() as folder:
            helper = pathlib.Path(folder) / "nightforge-helper"
            command = ["clang", "-arch", "arm64", "-mmacosx-version-min=14.0", "-O2", "-Wall", "-Werror", "-o", str(helper),
                       "wrapper/nightforge-helper.c"]
            built = subprocess.run(command, cwd=ROOT, env=env, capture_output=True, text=True)
            self.assertEqual(built.returncode, 0, built.stderr)
            done = subprocess.run([str(helper), "--local-network", "--dry-run"], capture_output=True, text=True, timeout=30)
            tried = int(done.stdout.strip())
            # Three made-up addresses for each interface; a Mac without a network has none.
            self.assertEqual(tried % 3, 0, done.stdout)
            self.assertEqual(done.returncode, 0 if tried else 2, done.stderr)

    def test_the_app_and_the_helper_name_the_same_argument(self):
        swift = (ROOT / "Sources/Nightforge/LocalNetworkQuestion.swift").read_text()
        self.assertIn('static let argument = "--local-network"', swift)
        self.assertIn('strcmp(argv[1], "--local-network")', (ROOT / "wrapper/nightforge-helper.c").read_text())


if __name__ == "__main__":
    unittest.main()
