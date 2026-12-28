"""A LibraryView drawn in a test starts none of the app's watchers, and the app itself starts them as before: the
library's onAppear goes through LibraryModel.libraryAppeared, which does everything the old onAppear did unless
`watchersOff` is set, and only tests/Shared/ModelWorld.swift ever sets it."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
MODEL = (ROOT / "Sources/Nightforge/LibraryModel.swift").read_text()
VIEW = (ROOT / "Sources/Nightforge/LibraryView.swift").read_text()


def body(text, signature):
    start = text.index(signature)
    return text[start:text.index("\n    }\n", start)]


class LibraryWatcherTests(unittest.TestCase):
    def test_the_view_hands_its_appearance_to_the_model(self):
        self.assertIn(".onAppear { model.libraryAppeared() }", VIEW)
        self.assertNotIn("model.startInput()", VIEW)

    def test_the_app_starts_what_it_started_before(self):
        appeared = body(MODEL, "func libraryAppeared()")
        for call in ["startInput()", "reload()", "startBackgroundSteam()", "takeMigrationNotice()", "GameTestRun.watch(self)"]:
            self.assertIn(call, appeared)
        self.assertIn("guard !Self.watchersOff else { return }", appeared)

    def test_purchases_are_looked_for_from_each_return_on(self):
        """A game bought in the browser shows at once (Thomas, 23.12.2026): the watch begins when Nightforge comes to the
        front, before the stores are asked, ends when it leaves, and reads again when either Steam's files move on."""
        begin = MODEL.index("self?.watchPurchases()")
        self.assertLess(MODEL.rindex("didBecomeActiveNotification", 0, begin), begin)
        self.assertLess(begin, MODEL.index("self?.refreshStores()", begin))
        self.assertIn("if purchaseWatch == nil, NSApp.isActive { watchPurchases() }", body(MODEL, "func libraryAppeared()"))
        watch = body(MODEL, "private func watchPurchases()")
        self.assertIn("guard !Self.watchersOff else { return }", watch)
        self.assertLess(watch.index("fromBrowser = browserInFront > returnedAt"), watch.index("returnedAt = Date()"))
        look = body(MODEL, "private func lookForPurchases()")
        self.assertLess(look.index("guard PurchaseWatch.looks("), look.index("refreshStores()"))
        self.assertIn("reload(quiet: true)", look)
        self.assertIn("[Engine.steamRoot, MacSteam.root]", MODEL)
        scan = body(MODEL, "private func rescan() async")
        self.assertLess(scan.index("steamCatalogSeen = "), scan.index("await store.library()"))
        gone = MODEL.index("self?.stopWatchingPurchases()")
        self.assertIn("didResignActiveNotification", MODEL[gone - 250:gone])

    def test_input_itself_looks_at_the_switch(self):
        self.assertIn("guard !inputStarted, !Self.watchersOff else { return }", MODEL)

    def test_only_the_tests_world_sets_it(self):
        setters = []
        for source in list((ROOT / "Sources").rglob("*.swift")) + list((ROOT / "tests").rglob("*.swift")):
            if re.search(r"watchersOff\s*=\s*(?!=)", source.read_text().replace("static var watchersOff = false", "")):
                setters.append(source.relative_to(ROOT).as_posix())
        self.assertEqual(setters, ["tests/Shared/ModelWorld.swift"])

    def test_the_render_test_asks_whether_anything_started(self):
        text = (ROOT / "tests/TextScaleRenderTest/main.swift").read_text()
        self.assertIn("model.inputStarted", text)
        self.assertIn("model.steamStartup == nil", text)


if __name__ == "__main__":
    unittest.main()
