"""`./build.sh --install` opens the test build with what an app gets from the Dock, not with the shell's environment.
`open` hands the app its own environment (man open: "Opened applications inherit environment variables just as if you
had launched the application directly through its full path"); from a coding session's shell CLAUDE_* reached Wine and
the games (14.12.2026). The app filters what it hands on as well (Sources/Nightforge/CleanEnvironment.swift)."""
import pathlib
import re
import subprocess
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent


def install_part():
    text = (ROOT / "build.sh").read_text()
    return text[text.index('if [ "${1:-}" = "--install" ]; then'):]


def code(text):
    return "\n".join(line.split("#", 1)[0] for line in text.split("\n"))


class InstallEnvironmentTests(unittest.TestCase):
    def test_the_app_is_opened_through_env_i(self):
        lines = [line.strip() for line in code(install_part()).split("\n") if re.search(r"\bopen\b", line)]
        opens = [line for line in lines if "Applications/$APP.app" in line and not line.startswith(("pgrep", "pkill", "osascript"))]
        self.assertEqual(opens, ['env -i "${clean[@]}" /usr/bin/open "$HOME/Applications/$APP.app"'])

    def test_what_the_app_gets(self):
        """Run as build.sh builds it, with /usr/bin/env in place of open: only the names a Dock start has."""
        part = install_part()
        start = part.index("clean=(")
        end = part.index('env -i "${clean[@]}"')
        script = part[start:end] + 'env -i "${clean[@]}" /usr/bin/env\n'
        environment = {"HOME": "/tmp/test-home", "USER": "test", "LOGNAME": "test", "SHELL": "/bin/zsh", "TMPDIR": "/tmp/x/",
                       "PATH": "/opt/homebrew/bin:/usr/bin:/bin", "CLAUDECODE": "1", "CLAUDE_CODE_SESSION_ID": "x",
                       "ANTHROPIC_BASE_URL": "https://example.org", "PYTHONPATH": "/tmp/py", "DYLD_LIBRARY_PATH": "/tmp/lib",
                       "LANG": "de_DE.UTF-8", "__CF_USER_TEXT_ENCODING": "0x1F5:0x0:0x3", "COMMAND_MODE": "unix2003"}
        result = subprocess.run(["/bin/bash", "-euo", "pipefail", "-c", script], env=environment, capture_output=True, text=True,
                                check=True)
        got = dict(line.split("=", 1) for line in result.stdout.splitlines())
        self.assertEqual(got, {"PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "HOME": "/tmp/test-home", "TMPDIR": "/tmp/x/", "USER": "test",
                               "LOGNAME": "test", "SHELL": "/bin/zsh", "__CF_USER_TEXT_ENCODING": "0x1F5:0x0:0x3",
                               "COMMAND_MODE": "unix2003"})

    def test_a_name_the_shell_lacks_is_left_out(self):
        part = install_part()
        script = part[part.index("clean=("):part.index('env -i "${clean[@]}"')] + 'env -i "${clean[@]}" /usr/bin/env\n'
        result = subprocess.run(["/bin/bash", "-euo", "pipefail", "-c", script], env={"HOME": "/tmp/test-home"},
                                capture_output=True, text=True, check=True)
        got = dict(line.split("=", 1) for line in result.stdout.splitlines())
        # bash fills in SHELL itself from the user's entry, as a login does.
        self.assertEqual(sorted(got), ["HOME", "PATH", "SHELL", "TMPDIR"])
        self.assertTrue(got["TMPDIR"].startswith("/"), "TMPDIR from getconf when the shell has none")

    def test_build_sh_names_are_on_the_apps_list(self):
        """What build.sh hands the app passes the app's own filter too."""
        part = install_part()
        names = re.search(r"for name in ([A-Za-z_ ]+); do", part).group(1).split() + ["PATH", "HOME", "TMPDIR"]
        swift = (ROOT / "Sources/Nightforge/CleanEnvironment.swift").read_text()
        for name in names:
            self.assertIn(f'"{name}":', swift, name)


if __name__ == "__main__":
    unittest.main()
