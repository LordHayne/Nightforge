"""scripts/install.sh updates Nightforge where it already is, in /Applications or ~/Applications, and a fresh Mac
gets it where it always did, and it quits a running copy first. Run against folders of its own: a stand-in for
/Applications, a home, a local zip, an mdls that reads the "Last opened" date from a file in the app, and an osascript
whose running apps are files. A real Nightforge is never asked or quit."""
import pathlib
import plistlib
import re
import subprocess
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
SCRIPT = ROOT / "scripts" / "install.sh"

MDLS = """#!/bin/bash
for last; do :; done
cat "$last/Contents/last-used" 2>/dev/null || printf '(null)'
"""

# osascript for `application id "…" is running` and `tell application id "…" to quit`, logged in $STATE/log. An app
# runs while $STATE/<id> exists. Told to quit, it ends at once, or after the number of looks in $STATE/<id>.looks,
# or never with $STATE/<id>.stays.
OSASCRIPT = """#!/bin/bash
script="$2"
id="$(printf '%s' "$script" | sed -n 's/.*application id "\\([^"]*\\)".*/\\1/p')"
app="$STATE/$id"
case "$script" in
  *"is running"*)
    echo "running? $id" >> "$STATE/log"
    if [ -f "$app.countdown" ]; then
      left=$(( $(cat "$app.countdown") - 1 ))
      if [ "$left" -le 0 ]; then rm -f "$app" "$app.countdown"; else echo "$left" > "$app.countdown"; fi
    fi
    if [ -f "$app" ]; then echo true; else echo false; fi ;;
  *"to quit"*)
    echo "quit $id" >> "$STATE/log"
    if [ -f "$app.stays" ]; then :; elif [ -f "$app.looks" ]; then cp "$app.looks" "$app.countdown"; else rm -f "$app"; fi ;;
esac
"""

# What the review found: a tail, grep or debugger with the app's path in its arguments matches pgrep -f.
PGREP = """#!/bin/bash
echo "pgrep $*" >> "$STATE/log"
exit 0
"""


def app(folder, name="Nightforge.app", version="0.1", last_used=None):
    contents = folder / name / "Contents"
    contents.mkdir(parents=True)
    (contents / "Info.plist").write_bytes(plistlib.dumps({"CFBundleShortVersionString": version}))
    if last_used:
        (contents / "last-used").write_text(last_used)


def version(folder, name="Nightforge.app"):
    path = folder / name / "Contents" / "Info.plist"
    return plistlib.loads(path.read_bytes())["CFBundleShortVersionString"] if path.exists() else None


class Folders(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        root = pathlib.Path(self.temp.name)
        self.applications = root / "Applications"
        self.applications.mkdir()
        self.home = root / "home"
        self.user_apps = self.home / "Applications"
        self.home.mkdir()
        self.bin = root / "bin"
        self.bin.mkdir()
        self.state = root / "state"
        self.state.mkdir()
        for name, body in (("mdls", MDLS), ("osascript", OSASCRIPT), ("pgrep", PGREP)):
            (self.bin / name).write_text(body)
            (self.bin / name).chmod(0o755)
        release = root / "release"
        app(release, version="9.9")
        self.zip = root / "Nightforge.zip"
        subprocess.run(["ditto", "-c", "-k", "--keepParent", str(release / "Nightforge.app"), str(self.zip)], check=True)
        self.addCleanup(self.applications.chmod, 0o755)

    def run_install(self, quit=False, **extra):
        env = {"PATH": f"{self.bin}:/usr/bin:/bin:/usr/sbin:/sbin", "HOME": str(self.home), "TMPDIR": self.temp.name,
               "NIGHTFORGE_APPLICATIONS": str(self.applications), "NIGHTFORGE_ZIP": str(self.zip),
               "NIGHTFORGE_NO_OPEN": "1", "STATE": str(self.state), **extra}
        if not quit:
            env["NIGHTFORGE_NO_QUIT"] = "1"
        return subprocess.run(["bash", str(SCRIPT)], env=env, capture_output=True, text=True)

    def install(self, **extra):
        result = self.run_install(**extra)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        return result.stdout

    def log(self):
        path = self.state / "log"
        return path.read_text().splitlines() if path.exists() else []


class InstallTargetTests(Folders):
    def test_a_fresh_mac_gets_it_in_applications(self):
        self.install()
        self.assertEqual(version(self.applications), "9.9")
        self.assertFalse(self.user_apps.exists())

    def test_a_fresh_mac_without_write_access_to_applications_gets_it_in_the_home_folder(self):
        self.applications.chmod(0o555)
        self.install()
        self.assertEqual(version(self.user_apps), "9.9")

    def test_a_copy_in_the_home_folder_is_updated_there(self):
        app(self.user_apps)
        self.install()
        self.assertEqual(version(self.user_apps), "9.9")
        self.assertEqual(list(self.applications.iterdir()), [], "no second copy in /Applications")

    def test_a_copy_in_applications_is_updated_there(self):
        app(self.applications)
        self.install()
        self.assertEqual(version(self.applications), "9.9")
        self.assertFalse(self.user_apps.exists(), "no second copy in ~/Applications")

    def test_a_copy_in_applications_that_cant_be_replaced_doesnt_count(self):
        app(self.applications)
        self.applications.chmod(0o555)
        self.install()
        self.assertEqual(version(self.user_apps), "9.9")
        self.assertEqual(version(self.applications), "0.1")

    def test_with_two_copies_the_one_opened_last_is_updated(self):
        app(self.applications, last_used="2026-10-20 18:00:00 +0000")
        app(self.user_apps, last_used="2026-11-02 21:15:04 +0000")
        out = self.install()
        self.assertEqual(version(self.user_apps), "9.9")
        self.assertEqual(version(self.applications), "0.1", "the other copy stays as it was")
        self.assertIn(f"An older copy is still in {self.applications}", out)

    def test_with_two_copies_only_one_opened_that_one_is_updated(self):
        app(self.applications)
        app(self.user_apps, last_used="2026-10-20 18:00:00 +0000")
        self.install()
        self.assertEqual(version(self.user_apps), "9.9")
        self.assertEqual(version(self.applications), "0.1")

    def test_with_two_copies_never_opened_applications_wins(self):
        app(self.applications)
        app(self.user_apps)
        out = self.install()
        self.assertEqual(version(self.applications), "9.9")
        self.assertEqual(version(self.user_apps), "0.1")
        self.assertIn(f"An older copy is still in {self.user_apps}", out)

    def test_nachtschicht_in_the_home_folder_is_replaced_there(self):
        app(self.user_apps, name="Nachtschicht.app")
        self.install()
        self.assertEqual(version(self.user_apps), "9.9")
        self.assertFalse((self.user_apps / "Nachtschicht.app").exists(), "the old name goes")
        self.assertEqual(list(self.applications.iterdir()), [])

    def test_the_install_folder_set_for_testing_still_wins(self):
        app(self.user_apps)
        elsewhere = pathlib.Path(self.temp.name) / "elsewhere"
        self.install(NIGHTFORGE_INSTALL_DIR=str(elsewhere))
        self.assertEqual(version(elsewhere), "9.9")
        self.assertEqual(version(self.user_apps), "0.1")


if __name__ == "__main__":
    unittest.main()


class QuitTests(Folders):
    """A running copy is quit before its bundle is replaced, and only one that really runs."""

    NIGHTFORGE = "io.github.lordhayne.nightforge"

    def running(self, bundle_id, looks=None, stays=False):
        (self.state / bundle_id).touch()
        if looks:
            (self.state / f"{bundle_id}.looks").write_text(str(looks))
        if stays:
            (self.state / f"{bundle_id}.stays").touch()

    def test_a_path_in_another_programs_arguments_isnt_the_app(self):
        app(self.applications)
        self.install(quit=True)
        self.assertEqual(version(self.applications), "9.9")
        self.assertFalse([line for line in self.log() if line.startswith(("quit", "pgrep"))],
                         "nothing is told to quit (AppleScript would start it), and pgrep isn't asked")

    def test_a_running_nightforge_is_quit_and_waited_for(self):
        app(self.applications)
        self.running(self.NIGHTFORGE, looks=3)
        self.install(quit=True)
        self.assertEqual(version(self.applications), "9.9")
        log = self.log()
        self.assertEqual(log.count(f"quit {self.NIGHTFORGE}"), 1)
        after = log[log.index(f"quit {self.NIGHTFORGE}") + 1:]
        self.assertGreaterEqual(after.count(f"running? {self.NIGHTFORGE}"), 3, "it waits until the app has ended")
        self.assertFalse((self.state / self.NIGHTFORGE).exists())

    def test_one_that_doesnt_quit_stops_the_install_with_nothing_replaced(self):
        app(self.applications)
        self.running(self.NIGHTFORGE, stays=True)
        result = self.run_install(quit=True, NIGHTFORGE_QUIT_WAIT="2")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Nightforge didn't quit", result.stderr)
        self.assertEqual(version(self.applications), "0.1", "the running copy is still there, as it was")

    def test_a_running_nachtschicht_is_quit_too_and_replaced(self):
        app(self.user_apps, name="Nachtschicht.app")
        self.running("local.thomas.nachtschicht")
        self.install(quit=True)
        self.assertIn("quit local.thomas.nachtschicht", self.log())
        self.assertNotIn(f"quit {self.NIGHTFORGE}", self.log(), "Nightforge didn't run")
        self.assertFalse((self.user_apps / "Nachtschicht.app").exists())
        self.assertEqual(version(self.user_apps), "9.9")


class SwapTests(Folders):
    """The new app is copied beside the old one and then takes its place: whatever goes wrong, an app is there."""

    NIGHTFORGE = "io.github.lordhayne.nightforge"

    def stub(self, name, body):
        (self.bin / name).write_text(f"#!/bin/bash\n{body}\n")
        (self.bin / name).chmod(0o755)

    def assert_as_before(self, result):
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(version(self.applications), "0.1", "the old app is there, as it was")
        self.assertEqual([path.name for path in self.applications.iterdir()], ["Nightforge.app"], "and nothing beside it")

    def test_nothing_lies_around_after_an_update(self):
        app(self.applications)
        self.install()
        self.assertEqual([path.name for path in self.applications.iterdir()], ["Nightforge.app"])
        self.assertEqual(version(self.applications), "9.9")
        self.assertFalse((self.applications / "Nightforge.app" / "new").exists(), "in its place, not in the old one")

    def test_a_copy_that_fails_leaves_the_old_app_running(self):
        app(self.applications)
        (self.state / self.NIGHTFORGE).touch()
        # Half of it lands, then the disk is full.
        self.stub("ditto", 'case "$1" in -x) exec /usr/bin/ditto "$@" ;; esac\nmkdir -p "$2/Contents"\nexit 1')
        result = self.run_install(quit=True)
        self.assert_as_before(result)
        self.assertIn("Nothing was changed", result.stderr)
        self.assertNotIn(f"quit {self.NIGHTFORGE}", self.log(), "it wasn't asked to quit for it")

    def test_a_script_stopped_while_copying_leaves_the_old_app(self):
        app(self.applications)
        self.stub("ditto", 'case "$1" in -x) exec /usr/bin/ditto "$@" ;; esac\nmkdir -p "$2/Contents"\nkill -TERM $PPID\nsleep 1')
        self.assert_as_before(self.run_install())

    def test_a_script_stopped_between_the_two_renames_brings_the_old_app_back(self):
        app(self.applications)
        self.stub("mv", 'case "$1" in */new) kill -TERM $PPID; sleep 1; exit 1 ;; esac\nexec /bin/mv "$@"')
        self.assert_as_before(self.run_install())

    def test_a_new_app_that_cant_take_its_place_brings_the_old_one_back(self):
        app(self.applications)
        self.stub("mv", 'case "$1" in */new) exit 1 ;; esac\nexec /bin/mv "$@"')
        result = self.run_install()
        self.assert_as_before(result)
        self.assertIn("The one that was there stays", result.stderr)

    def test_an_old_app_that_cant_be_put_back_isnt_deleted(self):
        app(self.applications)
        self.stub("mv", 'case "$1" in */new|*/old) exit 1 ;; esac\nexec /bin/mv "$@"')
        result = self.run_install()
        self.assertNotEqual(result.returncode, 0)
        kept = list(self.applications.glob(".nightforge-install.*/old/Contents/Info.plist"))
        self.assertEqual(len(kept), 1, "it is still on the disk")
        self.assertIn(str(kept[0].parent.parent), result.stderr, "and the script says where")

    def test_nachtschicht_stays_when_the_copy_fails(self):
        app(self.user_apps, name="Nachtschicht.app")
        self.stub("ditto", 'case "$1" in -x) exec /usr/bin/ditto "$@" ;; esac\nexit 1')
        self.assertNotEqual(self.run_install().returncode, 0)
        self.assertEqual([path.name for path in self.user_apps.iterdir()], ["Nachtschicht.app"])


class OpenEnvironmentTests(Folders):
    """The app is opened with what a Dock start gives it, not with the terminal's environment (14.12.2026: CLAUDE_*
    from a coding session reached Wine). A stand-in for /usr/bin/open writes the environment it got to a file."""

    def open_with(self, **extra):
        stub = self.bin / "open-stub"
        # STATE is not in the app's environment, so the stub carries its folder in its text.
        stub.write_text(f'#!/bin/bash\nenv > "{self.state}/open-env"\necho "$@" > "{self.state}/open-args"\n')
        stub.chmod(0o755)
        self.install(NIGHTFORGE_NO_OPEN="", NIGHTFORGE_OPEN=str(stub), **extra)
        environment = dict(line.split("=", 1) for line in (self.state / "open-env").read_text().splitlines() if "=" in line)
        return environment, (self.state / "open-args").read_text().strip()

    def test_the_app_is_opened_with_an_empty_base_environment(self):
        environment, args = self.open_with(CLAUDECODE="1", CLAUDE_CODE_SESSION_ID="x", ANTHROPIC_BASE_URL="https://example.org",
                                           PYTHONPATH="/tmp/py", DYLD_LIBRARY_PATH="/tmp/lib", USER="test", LANG="de_DE.UTF-8")
        self.assertEqual(args, str(self.applications / "Nightforge.app"))
        self.assertEqual(environment["PATH"], "/usr/bin:/bin:/usr/sbin:/sbin")
        self.assertEqual(environment["HOME"], str(self.home))
        self.assertEqual(environment["USER"], "test")
        for name in ("CLAUDECODE", "CLAUDE_CODE_SESSION_ID", "ANTHROPIC_BASE_URL", "PYTHONPATH", "DYLD_LIBRARY_PATH", "LANG"):
            self.assertNotIn(name, environment, name)

    def test_the_names_are_the_ones_build_sh_hands_on(self):
        build = (ROOT / "build.sh").read_text()
        install = SCRIPT.read_text()
        pattern = r"for name in ([A-Za-z_ ]+); do"
        self.assertEqual(re.search(pattern, install).group(1), re.search(pattern, build).group(1))

    def test_no_open_leaves_it_closed(self):
        stub = self.bin / "open-stub"
        stub.write_text(f'#!/bin/bash\ntouch "{self.state}/opened"\n')
        stub.chmod(0o755)
        self.install(NIGHTFORGE_OPEN=str(stub))
        self.assertFalse((self.state / "opened").exists())
