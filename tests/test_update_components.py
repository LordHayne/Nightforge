"""An optional component (D3DMetal, pinned to a release that may not exist yet) stays out of the
list instead of stopping the nightly run for every other component."""
import contextlib
import datetime
import hashlib
import importlib.util
import io
import json
import pathlib
import re
import tempfile
import unittest
import urllib.error
from unittest import mock

SCRIPT = pathlib.Path(__file__).resolve().parent.parent / "scripts" / "update-components.py"
spec = importlib.util.spec_from_file_location("update_components", SCRIPT)
update_components = importlib.util.module_from_spec(spec)
spec.loader.exec_module(update_components)

SOURCE = {"id": "d3dmetal", "kind": "graphics", "repo": "LordHayne/Nightforge", "tagPrefix": "d3dmetal-", "tag": "d3dmetal-3.0",
          "asset": r"^nightforge-d3dmetal-.*\.tar\.gz$", "license": "LicenseRef-Apple-Game-Porting-Toolkit"}
RELEASE = {"tag_name": "d3dmetal-3.0", "draft": False, "prerelease": False,
           "assets": [{"name": "nightforge-d3dmetal-3.0.tar.gz", "size": 1234, "digest": "sha256:" + "ab" * 32,
                       "browser_download_url": "https://example.test/nightforge-d3dmetal-3.0.tar.gz"}]}


def not_found(url):
    raise urllib.error.HTTPError(url, 404, "Not Found", {}, io.BytesIO())


class OptionalComponentTests(unittest.TestCase):
    def test_a_release_that_exists_is_pinned_by_its_tag(self):
        requested = []

        def get_json(url):
            requested.append(url)
            return RELEASE

        with mock.patch.object(update_components, "get_json", get_json):
            component = update_components.build({**SOURCE, "optional": True})
        self.assertEqual((component["id"], component["version"], component["sha256"]), ("d3dmetal", "3.0", "ab" * 32))
        self.assertTrue(requested[0].endswith("/releases/tags/d3dmetal-3.0"), requested)

    def test_an_optional_one_without_its_release_is_left_out(self):
        with mock.patch.object(update_components, "get_json", not_found):
            self.assertIsNone(update_components.build({**SOURCE, "optional": True}))

    def test_without_optional_a_missing_release_still_stops_the_run(self):
        with mock.patch.object(update_components, "get_json", not_found):
            with self.assertRaises(urllib.error.HTTPError):
                update_components.build(SOURCE)

    def test_an_optional_one_with_no_stable_release_by_prefix_is_left_out(self):
        unpinned = {key: value for key, value in SOURCE.items() if key != "tag"}
        with mock.patch.object(update_components, "get_json", lambda url: []):
            self.assertIsNone(update_components.build({**unpinned, "optional": True}))
            with self.assertRaises(update_components.SourceError):
                update_components.build(unpinned)

    def test_the_shipped_sources_pin_the_final_toolkit_and_the_manifest_holds_no_beta(self):
        import json
        root = SCRIPT.parent.parent / "components"
        d3dmetal = next(s for s in json.loads((root / "sources.json").read_text())["sources"] if s["id"] == "d3dmetal")
        self.assertEqual((d3dmetal.get("tag"), d3dmetal.get("optional")), ("d3dmetal-3.0", True))
        for component in json.loads((root / "manifest.json").read_text())["components"]:
            if component["id"] == "d3dmetal":
                self.assertEqual(component["version"], "3.0")


ROOT = SCRIPT.parent.parent


def release(tag, prerelease=False, draft=False, published="2026-01-01T00:00:00Z"):
    return {"tag_name": tag, "prerelease": prerelease, "draft": draft, "published_at": published, "assets": []}


class PinTests(unittest.TestCase):
    """winetricks (a script run as the player) and DXMT (DLLs under Wine) no longer follow their upstream's
    newest release: a stranger's release reaches the app only through a pull request a person reads."""

    def test_every_third_party_source_is_pinned(self):
        sources = json.loads((ROOT / "components/sources.json").read_text())["sources"]
        for source in sources:
            if not source["repo"].startswith("LordHayne/"):
                self.assertIn("tag", source, f"{source['id']} follows the newest release of {source['repo']}")

    def test_the_manifest_holds_what_the_pins_say(self):
        sources = {s["id"]: s for s in json.loads((ROOT / "components/sources.json").read_text())["sources"]}
        manifest = {c["id"]: c for c in json.loads((ROOT / "components/manifest.json").read_text())["components"]}
        self.assertEqual(manifest["dxmt"]["version"], sources["dxmt"]["tag"].lstrip("v"))
        self.assertEqual(manifest["winetricks"]["version"], sources["winetricks"]["tag"])
        self.assertTrue(sources["dxvk"].get("propose") and sources["winetricks"].get("propose"))

    def test_a_pinned_source_ignores_a_newer_release(self):
        requested = []

        def get_json(url):
            requested.append(url)
            return {**release("v0.80"), "assets": [{"name": "dxmt-v0.80-builtin.tar.gz", "size": 5,
                                                    "digest": "sha256:" + "cd" * 32, "browser_download_url": "https://example.test/dxmt.tar.gz"}]}

        source = {"id": "dxmt", "kind": "graphics", "repo": "3Shain/dxmt", "tag": "v0.80", "propose": True,
                  "asset": r"^dxmt-v[0-9.]+-builtin\.tar\.gz$", "license": "LGPL-2.1-or-later"}
        with mock.patch.object(update_components, "get_json", get_json):
            component = update_components.build(source)
        self.assertEqual(component["version"], "0.80")
        self.assertTrue(any(url.endswith("/releases/tags/v0.80") for url in requested), requested)
        self.assertFalse(any("/releases?" in url for url in requested), "the list of releases isn't asked for")


class ProposalTests(unittest.TestCase):
    def sources(self):
        return [
            {"id": "dxmt", "repo": "3Shain/dxmt", "tag": "v0.80", "propose": True},
            {"id": "winetricks", "repo": "Winetricks/winetricks", "tag": "20260125", "propose": True},
            {"id": "wine", "repo": "Gcenx/macOS_Wine_builds", "tag": "11.18"},
            {"id": "graphics", "repo": "LordHayne/Nightforge", "tagPrefix": "graphics-"},
        ]

    def test_only_proposed_sources_move_to_the_newest_stable_release(self):
        releases = {
            "3Shain/dxmt": [release("v0.81-rc1", prerelease=True, published="2026-06-03T00:00:00Z"),
                            release("v0.81", published="2026-06-02T00:00:00Z"), release("v0.80", published="2026-04-23T00:00:00Z")],
            "Winetricks/winetricks": [release("20260125", published="2026-01-25T00:00:00Z")],
            "Gcenx/macOS_Wine_builds": [release("11.19", published="2026-06-05T00:00:00Z")],
        }

        def get_json(url):
            repo = re.search(r"repos/([^/]+/[^/]+)/releases", url).group(1)
            return releases[repo]

        sources = self.sources()
        with mock.patch.object(update_components, "get_json", get_json):
            failed = []
            moves = update_components.propose_newer(sources, failed)
        self.assertEqual(failed, [])
        self.assertEqual(moves, [("dxmt", "v0.80", "v0.81")], "the draft/pre-release isn't proposed; the up-to-date one and the others stay")
        self.assertEqual([s.get("tag") for s in sources], ["v0.81", "20260125", "11.18", None])

    def test_nothing_is_proposed_without_a_stable_release(self):
        sources = self.sources()[:1]
        with mock.patch.object(update_components, "get_json", lambda url: [release("v0.81-rc1", prerelease=True), release("v0.82", draft=True)]):
            self.assertEqual(update_components.propose_newer(sources, []), [])
        self.assertEqual(sources[0]["tag"], "v0.80")

    def test_the_changes_in_words(self):
        before = [{"id": "dxmt", "version": "0.80", "sha256": "a"}, {"id": "winetricks", "version": "1", "sha256": "b"},
                  {"id": "old", "version": "9", "sha256": "c"}]
        after = [{"id": "dxmt", "version": "0.81", "sha256": "d"}, {"id": "winetricks", "version": "1", "sha256": "b"},
                 {"id": "d3dmetal", "version": "3.0", "sha256": "e"}]
        self.assertEqual(update_components.describe_changes(before, after),
                         ["dxmt: 0.80 -> 0.81", "d3dmetal: new, 3.0", "old: gone (was 9)"])

    def test_a_file_replaced_under_the_same_version_is_called_out(self):
        before = [{"id": "winetricks", "version": "20260125", "sha256": "a"}]
        after = [{"id": "winetricks", "version": "20260125", "sha256": "b"}]
        lines = update_components.describe_changes(before, after)
        self.assertEqual(len(lines), 1)
        self.assertIn("winetricks: 20260125 unchanged, but its file is a different one", lines[0])
        self.assertEqual(update_components.describe_changes(before, before), [])

    def test_a_proposing_run_writes_the_new_pin_and_a_plain_run_does_not(self):
        newest = release("v0.81", published="2026-06-02T00:00:00Z")
        newest["assets"] = [{"name": "dxmt-v0.81-builtin.tar.gz", "size": 7, "digest": "sha256:" + "ef" * 32,
                             "browser_download_url": "https://example.test/dxmt-v0.81-builtin.tar.gz"}]

        def get_json(url):
            if url.endswith("/releases/tags/v0.80") or url.endswith("/releases/tags/v0.81"):
                return newest if url.endswith("v0.81") else {**newest, "tag_name": "v0.80", "assets": [
                    {**newest["assets"][0], "name": "dxmt-v0.80-builtin.tar.gz", "browser_download_url": "https://example.test/dxmt-v0.80-builtin.tar.gz"}]}
            return [newest, release("v0.80")]

        with tempfile.TemporaryDirectory() as folder:
            sources, manifest = pathlib.Path(folder, "sources.json"), pathlib.Path(folder, "manifest.json")
            sources.write_text(json.dumps({"sources": [{"id": "dxmt", "kind": "graphics", "repo": "3Shain/dxmt", "tag": "v0.80", "propose": True,
                                                        "asset": r"^dxmt-v[0-9.]+-builtin\.tar\.gz$", "license": "LGPL-2.1-or-later"}]}, indent=2) + "\n")
            with mock.patch.object(update_components, "get_json", get_json), mock.patch.object(update_components, "SOURCES", sources), \
                    mock.patch.object(update_components, "MANIFEST", manifest):
                update_components.main([])
                self.assertEqual(json.loads(sources.read_text())["sources"][0]["tag"], "v0.80", "a plain run keeps the pin")
                self.assertEqual(json.loads(manifest.read_text())["components"][0]["version"], "0.80")
                update_components.main(["--propose"])
            self.assertEqual(json.loads(sources.read_text())["sources"][0]["tag"], "v0.81")
            self.assertEqual(json.loads(manifest.read_text())["components"][0]["version"], "0.81")


def tagged(tag, *names):
    return {**release(tag), "assets": [{"name": name, "size": 7, "digest": "sha256:" + hashlib.sha256(name.encode()).hexdigest(),
                                         "browser_download_url": f"https://example.test/{name}"} for name in names]}


class OneSourceFailsTests(unittest.TestCase):
    """Upstream renamed its files (Wine 11.18, 30.11.2026) and the nightly run stopped there: nothing else was
    proposed. One source that can't be looked at keeps its entry and pin, the others go on, the run ends red."""

    SOURCES = [
        {"id": "wine", "kind": "engine", "repo": "o/wine", "tag": "11.18", "asset": r"^wine-[0-9.]+-old\.tar\.xz$", "license": "MIT"},
        {"id": "dxvk", "kind": "graphics", "repo": "o/dxvk", "tag": "v3.1", "asset": r"^dxvk-[0-9.]+\.tar\.gz$", "license": "MIT", "propose": True},
        {"id": "dxmt", "kind": "graphics", "repo": "o/dxmt", "tag": "v0.80", "asset": r"^dxmt-v[0-9.]+\.tar\.gz$", "license": "MIT", "propose": True},
    ]
    LISTED = [{"id": id, "version": version, "sha256": digit * 64, "size": 1, "license": "MIT", "url": f"https://example.test/listed-{id}"}
              for id, version, digit in (("wine", "11.18", "1"), ("dxvk", "3.1", "2"), ("dxmt", "0.80", "3"))]

    TUESDAY, MONDAY = "2026-12-22", "2026-12-21"

    def run_with(self, releases, arguments=("--propose",), day=TUESDAY):
        """`releases`: tag -> release of each repo, newest first; a repo that is an exception raises it."""
        clock = datetime.datetime.fromisoformat(day + "T12:00:00+00:00")

        def get_json(url):
            repo, rest = re.search(r"repos/([^/]+/[^/]+)/releases(.*)", url).groups()
            if isinstance(releases[repo], Exception):
                raise releases[repo]
            if rest.startswith("/tags/"):
                return releases[repo][rest.removeprefix("/tags/")]
            return list(releases[repo].values())

        with tempfile.TemporaryDirectory() as folder:
            sources, manifest = pathlib.Path(folder, "sources.json"), pathlib.Path(folder, "manifest.json")
            sources.write_text(json.dumps({"sources": self.SOURCES}, indent=2) + "\n")
            manifest.write_text(json.dumps({"schemaVersion": 1, "generated": "2026-01-01T00:00:00Z", "components": self.LISTED}))
            output = io.StringIO()
            with mock.patch.object(update_components, "get_json", get_json), mock.patch.object(update_components, "SOURCES", sources), \
                    mock.patch.object(update_components, "MANIFEST", manifest), mock.patch.object(update_components, "now", lambda: clock), \
                    contextlib.redirect_stdout(output):
                status = update_components.main(list(arguments))
            tags = {s["id"]: s["tag"] for s in json.loads(sources.read_text())["sources"]}
            return status, tags, json.loads(manifest.read_text()), output.getvalue()

    def releases(self):
        return {
            "o/wine": {"11.18": tagged("11.18", "wine-11.18-new.tar.xz")},
            "o/dxvk": {"v3.2": tagged("v3.2", "dxvk-3.2.tar.gz"), "v3.1": tagged("v3.1", "dxvk-3.1.tar.gz")},
            "o/dxmt": {"v0.80": tagged("v0.80", "dxmt-v0.80.tar.gz")},
        }

    def test_the_others_are_still_proposed_and_the_run_ends_red(self):
        status, tags, manifest, output = self.run_with(self.releases())
        self.assertEqual(status, update_components.INCOMPLETE)
        self.assertEqual(tags, {"wine": "11.18", "dxvk": "v3.2", "dxmt": "v0.80"})
        components = {c["id"]: c for c in manifest["components"]}
        self.assertEqual(list(components), ["wine", "dxvk", "dxmt"])
        self.assertEqual(components["wine"], self.LISTED[0], "the entry stays as the list had it")
        self.assertEqual(components["dxvk"]["version"], "3.2")
        self.assertIn("proposed: dxvk v3.1 -> v3.2", output)
        self.assertIn("FAILED wine (o/wine): 11.18: expected one asset", output)

    def test_a_proposed_release_without_its_file_is_not_pinned_and_red_when_new_and_on_mondays(self):
        # DXMT 0.81 (8.12.2026) had its file under another name: the run was red every single day.
        releases = self.releases()
        releases["o/wine"] = {"11.18": tagged("11.18", "wine-11.18-old.tar.xz")}
        releases["o/dxvk"]["v3.2"] = {**tagged("v3.2", "dxvk-renamed.zip"), "published_at": "2026-12-08T10:00:00Z"}
        for day, red in (("2026-12-08", True), ("2026-12-09", True), ("2026-12-10", False), ("2026-12-13", False),
                         (self.MONDAY, True), (self.TUESDAY, False)):
            status, tags, manifest, output = self.run_with(releases, day=day)
            self.assertEqual(status, update_components.INCOMPLETE if red else 0, day)
            self.assertEqual(tags["dxvk"], "v3.1")
            self.assertEqual([c for c in manifest["components"] if c["id"] == "dxvk"], [self.LISTED[1]])
            self.assertNotIn("proposed: dxvk", output)
            self.assertIn(("FAILED" if red else "SKIPPED") + " dxvk (o/dxvk): v3.2: expected one asset", output)

    def test_a_repository_that_does_not_answer_is_a_warning_and_red_on_mondays(self):
        releases = self.releases()
        releases["o/wine"] = {"11.18": tagged("11.18", "wine-11.18-old.tar.xz")}
        busy = urllib.error.HTTPError("https://example.test", 503, "Unavailable", {}, io.BytesIO())
        for trouble in (urllib.error.URLError("timed out"), TimeoutError("timed out"), busy):
            releases["o/dxmt"] = trouble
            for day, red in ((self.TUESDAY, False), (self.MONDAY, True)):
                status, tags, manifest, output = self.run_with(releases, day=day)
                self.assertEqual(status, update_components.INCOMPLETE if red else 0, (trouble, day))
                self.assertEqual((tags["dxvk"], tags["dxmt"]), ("v3.2", "v0.80"))
                self.assertEqual([c for c in manifest["components"] if c["id"] == "dxmt"], [self.LISTED[2]])
                self.assertIn(("FAILED" if red else "SKIPPED") + " dxmt (o/dxmt)", output)

    def test_a_release_that_is_gone_is_red_every_day(self):
        releases = self.releases()
        releases["o/wine"] = urllib.error.HTTPError("https://example.test", 404, "Not Found", {}, io.BytesIO())
        status, _, manifest, output = self.run_with(releases)
        self.assertEqual(status, update_components.INCOMPLETE)
        self.assertIn(self.LISTED[0], manifest["components"])
        self.assertIn("FAILED wine (o/wine)", output)

    def test_a_run_without_a_failure_ends_green(self):
        releases = self.releases()
        releases["o/wine"] = {"11.18": tagged("11.18", "wine-11.18-old.tar.xz")}
        status, tags, _, output = self.run_with(releases)
        self.assertEqual(status, 0)
        self.assertEqual(tags["dxvk"], "v3.2")
        self.assertNotIn("FAILED", output)
        self.assertNotIn("SKIPPED", output)


class AskAgainTests(unittest.TestCase):
    def asked(self, *answers):
        """What answered() makes of these answers, and how long it waited in all."""
        left, waited = list(answers), []

        def ask():
            answer = left.pop(0)
            if isinstance(answer, Exception):
                raise answer
            return answer

        with mock.patch.object(update_components.time, "sleep", waited.append):
            try:
                return update_components.answered(ask), waited
            except Exception as error:
                return error, waited

    def test_a_bad_moment_is_waited_out_and_a_plain_no_is_not(self):
        slow, gone = TimeoutError("timed out"), urllib.error.HTTPError("https://example.test", 404, "Not Found", {}, io.BytesIO())
        self.assertEqual(self.asked("list"), ("list", []))
        self.assertEqual(self.asked(slow, slow, "list"), ("list", [5, 20]))
        self.assertEqual(self.asked(slow, slow, slow), (slow, [5, 20]))
        self.assertEqual(self.asked(gone, "list"), (gone, []))


class DXMTFileNameTests(unittest.TestCase):
    """3Shain dropped "-builtin" from the file name with 0.81 (8.12.2026); what's inside is laid out as before."""

    def test_the_shipped_pattern_takes_both_names(self):
        source = next(s for s in json.loads((ROOT / "components/sources.json").read_text())["sources"] if s["id"] == "dxmt")
        for name in ("dxmt-v0.80-builtin.tar.gz", "dxmt-v0.81.tar.gz"):
            self.assertRegex(name, source["asset"])
        for name in ("dxmt-v0.81-debug.tar.gz", "dxmt-v0.81.zip", "xdxmt-v0.81.tar.gz"):
            self.assertNotRegex(name, source["asset"])

    def test_the_licence_goes_with_the_pinned_version(self):
        # MIT up to 0.80, LGPL from 0.81 on. The licence here is a fixed text, so a nightly run that moved the pin
        # by itself would list one version with the other's licence – and shipping LGPL parts is a decision.
        source = next(s for s in json.loads((ROOT / "components/sources.json").read_text())["sources"] if s["id"] == "dxmt")
        lgpl = tuple(int(part) for part in source["tag"].lstrip("v").split(".")) >= (0, 81)
        self.assertEqual(source["license"], "LGPL-2.1-or-later" if lgpl else "MIT")
        if not lgpl:
            self.assertFalse(source.get("propose"), "0.81 would come along with the next pull request")


class WineFileNameTests(unittest.TestCase):
    """Gcenx names its builds "…-macos-x64.tar.xz" since 30.11.2026, "…-osx64.tar.xz" before."""

    def wine(self, file, key="components"):
        return next(c for c in json.loads((ROOT / "components" / file).read_text())[key] if c["id"] == "wine")

    def test_the_shipped_pattern_takes_both_names_of_the_devel_build_and_no_staging_one(self):
        pattern = re.compile(self.wine("sources.json", "sources")["asset"])
        for name in ("wine-devel-11.18-osx64.tar.xz", "wine-devel-11.18-macos-x64.tar.xz"):
            self.assertRegex(name, pattern)
        for name in ("wine-staging-11.18-macos-x64.tar.xz", "wine-staging-11.18-osx64.tar.xz"):
            self.assertNotRegex(name, pattern)

    def test_the_workflows_that_fetch_wine_ask_for_the_file_the_list_names(self):
        wine = self.wine("manifest.json")
        listed = wine["url"].rsplit("/", 1)[1]
        for workflow, variable in (("graphics.yml", "$WINE_VERSION"), ("gamepad.yml", "$GCENX_WINE")):
            text = (ROOT / ".github/workflows" / workflow).read_text()
            names = re.findall(re.escape("/download/" + variable + "/") + r"([^\s\"]+)", text)
            self.assertEqual([n.replace(variable, wine["version"]) for n in names], [listed], workflow)


class WorkflowTests(unittest.TestCase):
    def test_a_failed_source_still_gets_a_pull_request_and_a_red_run(self):
        workflow = (ROOT / ".github/workflows/components.yml").read_text()
        update, propose = workflow.split("\n  propose:\n")
        self.assertIn(f'"$status" = {update_components.INCOMPLETE}', update)
        self.assertLess(update.index("s/^SKIPPED /::warning::/p"), update.index('"$status" = 3'), "a warning in every run")
        self.assertIn("incomplete: ${{ steps.rebuild.outputs.incomplete }}", update)
        red = propose.index("needs.update.outputs.incomplete == 'true'")
        self.assertGreater(red, propose.index("gh pr create"), "red only after the pull request")
        self.assertIn("exit 1", propose[red:])

    def test_the_nightly_run_proposes_and_never_pushes_to_main(self):
        workflow = (ROOT / ".github/workflows/components.yml").read_text()
        self.assertIn("update-components.py --propose", workflow)
        self.assertIn("gh pr create", workflow)
        self.assertIn("pull-requests: write", workflow)
        for line in workflow.splitlines():
            if re.match(r"\s*git push\b", line):
                self.assertRegex(line, r'origin "\$branch"', "a push goes to the bot's branch only: " + line)


if __name__ == "__main__":
    unittest.main()
