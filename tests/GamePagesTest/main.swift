// Checks what happens as a game opens a page in the browser (GamePages), and draws the line that says so:
// tests/GamePagesTest/run.sh
import AppKit
import SwiftUI

@main
@MainActor
struct GamePagesTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func step(_ change: (inout GamePages.Look) -> Void = { _ in }) -> GamePages.Step {
        var look = GamePages.Look(curtainUp: false, sawPicture: true), pages = GamePages()
        change(&look)
        return pages.browserCame(look)
    }

    static func rules() {
        // God of War, 23.12.2026: its picture stood, the curtain had just sunk, nobody had touched anything.
        check(step() == .fetch, "a page of the game's own: the game comes back")
        check(step { $0.curtainUp = true; $0.sawPicture = false; $0.page = true } == .later, "under the curtain: said once it has sunk")
        // My Time at Sandrock, 1.1.2027: macOS gave the player's Chrome the front while the game built its full screen.
        check(step { $0.curtainUp = true; $0.sawPicture = false; $0.page = false } == .leave, "a browser without a page of the game's: no word of one")
        check(step { $0.page = false } == .leave, "nor while it plays: the stage brings it back as from any app")
        check(step { $0.page = true } == .fetch, "a page it did open: back, and said")
        check(step { $0.curtainUp = true; $0.sawPicture = false } == .leave, "a Mac version under the curtain: it can't be known, so nothing is claimed")
        check(step { $0.sawPicture = false } == .leave, "no picture yet and no curtain: nothing to come back to")
        check(step { $0.playerActed = true } == .leave, "⌘-Tab or a click on the browser: the player's own choice")
        check(step { $0.left = true } == .leave, "the player had left the game: the browser is theirs")
        check(step { $0.handsOff = true } == .leave, "the overlay, or a window over the game: hands off")
        check(step { $0.ending = true } == .leave, "a game that ends opens its page over Nightforge, as it likes")
        check(step { $0.ending = true; $0.curtainUp = true } == .leave, "nor is it said under the curtain of its end")

        var pages = GamePages()
        let look = GamePages.Look(curtainUp: false, sawPicture: true)
        let steps = (0..<5).map { _ in pages.browserCame(look) }
        check(steps == [.fetch, .fetch, .fetch, .leave, .leave], "three times at most: \(steps)")
        check(GamePageNote.seconds > OverlayHold.seconds * 2, "time to read it and still hold the buttons")
    }

    static func line() {
        let folder = ProcessInfo.processInfo.environment["NIGHTFORGE_RENDER_OUT"].flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0) }
        func draw(_ game: String, permission: Bool = false, chord: String?, width: CGFloat? = nil, _ name: String) -> CGSize {
            let line = GamePageLine(game: game, permission: permission, chord: chord).frame(maxWidth: width).padding(24).background(Color(white: 0.35))
            let renderer = ImageRenderer(content: line)
            renderer.scale = 2
            guard let image = renderer.cgImage else { check(false, "\(name): no picture"); return .zero }
            if let folder {
                try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?
                    .write(to: folder.appendingPathComponent("\(name).png"))
            }
            return CGSize(width: image.width / 2, height: image.height / 2)
        }
        let pad = draw("God of War Ragnarök", chord: "L3 + R3", "seite-geoeffnet-pad")
        let mouse = draw("God of War Ragnarök", chord: nil, "seite-geoeffnet-maus")
        let long = draw("Warhammer 40,000: Space Marine 2 – Anniversary Collector's Edition", chord: "LS + RS", width: 620, "seite-geoeffnet-lang")
        let asks = draw("Spirit of the North", permission: true, chord: "L3 + R3", "erlaubnis-pad")
        check(asks.height == pad.height && asks.width > mouse.width, "a permission at Epic, in one line as well: \(asks)")
        // The real panel's view, not a drawing of the line: it was 0 × 0 there, and every drawing looked right (1.1.2027).
        for (permission, chord) in [(false, nil), (false, "L3 + R3"), (true, "L3 + R3")] as [(Bool, String?)] {
            let (view, size) = GamePageNote.line(game: "Cat Quest", permission: permission, chord: chord)
            check(size.width > 200 && size.height > 40 && size.height < 80, "the line has a size on the screen: \(size)")
            view.frame = NSRect(origin: .zero, size: size)
            view.layoutSubtreeIfNeeded()
            check(view.frame.size == size, "and keeps it in its panel: \(view.frame.size)")
        }
        check(pad.width > mouse.width, "without a pad no buttons are named: \(pad) \(mouse)")
        check(pad.height == mouse.height, "one line either way: \(pad) \(mouse)")
        check(long.width <= 620 + 48 && long.height == pad.height, "a long name is cut, never wrapped: \(long)")
    }

    /// The places that call it, by their text: none of them runs without a game.
    static func hooks() {
        func source(_ name: String) -> String { (try? String(contentsOfFile: "Sources/Nightforge/\(name).swift", encoding: .utf8)) ?? "" }
        let model = source("LibraryModel"), router = source("InputRouter")
        check(model.contains("case .raiseAgain where fetchingFromPage:"), "the curtain stays down while the game comes back")
        check(model.contains("page: PageCatch.page(windowsGame: game.platform == .windows, builtIn: game.bottle.isBuiltIn)"), "only a page the game did open is said")
        check(model.contains("PurchaseWatch.isBrowser(app), browserCame(app) { return }"), "nor does it come for a picture that went")
        check(router.contains("} else if GamePageNote.isShown {\n                model?.showGamePage()"), "L3 + R3 shows the page while the line stands")
        check(router.contains("GamePageNote.holdBegan()"), "and the line waits for the hold")
        // Shown from the in-game menu, the page lay under Nightforge a moment later (Spirit of the North, 1.1.2027).
        check(model.contains("await giveFront(to: app, opened: true)"), "a page macOS has opened in front is left there")
        check(model.components(separatedBy: "showingPage = true").count == 3 && model.components(separatedBy: "showingPage = false").count == 4
              && model.contains("if showingPage {\n            stage.playerLeft()\n            return false"), "nor is the game fetched over a page the player asked for")
        check(GamePages.hidesBrowser(consoleMode: true, browserInFront: true) && !GamePages.hidesBrowser(consoleMode: false, browserInFront: true)
              && !GamePages.hidesBrowser(consoleMode: true, browserInFront: false), "only on the TV, and only a browser is hidden as the game comes back")
        // A game that minimises itself behind the page lost the front on its way back (Cat Quest, 1.1.2027).
        var way = GamePages.Return()
        check((0..<2).allSatisfy { _ in way.look(gameFront: true, picture: true) == .wait } && way.look(gameFront: true, picture: true) == .done,
              "the curtain goes once the game stands there, not at its first picture")
        way = GamePages.Return()
        _ = way.look(gameFront: true, picture: true)
        _ = way.look(gameFront: true, picture: false)
        check(way.look(gameFront: true, picture: true) == .wait, "its window gone again: counted anew")
        way = GamePages.Return()
        let away = (0..<40).map { _ in way.look(gameFront: false, picture: false) }
        check(away.filter { $0 == .again }.count == GamePages.Return.fetches && away[7] == .again && !away.contains(.done),
              "another app in front for most of a second: fetched again, twice at most: \(away)")
        check((0..<30).allSatisfy { _ in way.look(gameFront: true, picture: false) == .wait }, "in front and still building its window: left alone")
        check(model.components(separatedBy: "await backFromPage(to: pids, from: ").count == 4, "the same way back from the line, the stage and the in-game menu")
        check(model.contains("comingBack: fetchingFromPage || pictureWentAt != nil)"), "the browser's window isn't fetched right back")
        check(model.components(separatedBy: "await handFocus(to: pids, again: true, from: ").count == 3 && model.contains("        hideBrowser(page)\n        InputRouter.hidePointerForGame()") && model.contains("if app.isHidden { app.unhide() }  // a browser"),
              "with Nightforge in front, just before the game gets it; “Show page” brings it back")
        check(LibraryModel.handsOnAgain(front: 7, me: 7, playerActed: false) && !LibraryModel.handsOnAgain(front: 8, me: 7, playerActed: false)
              && !LibraryModel.handsOnAgain(front: nil, me: 7, playerActed: false) && !LibraryModel.handsOnAgain(front: 7, me: 7, playerActed: true),
              "the front goes on to the page once more only when it fell back to Nightforge by itself")
    }

    /// Console mode: the page waits instead of taking the TV (PageCatch, 24.12.2026).
    static func caught() {
        func takes(_ console: Bool = true, windows: Bool = true, picture: Bool = true, allowed: Bool = true) -> Bool {
            PageCatch.takes(consoleMode: console, windowsGame: windows, picture: picture, allowed: allowed)
        }
        check(takes(), "a Windows game with its picture on, in console mode")
        check(!takes(false) && !takes(windows: false) && !takes(picture: false) && !takes(allowed: false),
              "not at a desk, not for a Mac version, not for a launcher before the first picture, not switched off")

        check(PageCatch.address("https://example.com/a?b=c#d\n")?.host == "example.com", "a web page")
        for bad in ["", "file:///etc/passwd", "steam://run/1", "https://", "https://me:secret@example.com/", "https://example.com/a b",
                    "https://example.com/" + String(repeating: "a", count: PageCatch.longest)] {
            check(PageCatch.address(bad) == nil, "never opened: \(bad.prefix(40))")
        }
        check(PageCatch.registryText(script: "/A b/open-page.sh").hasSuffix(#""Browsers"="\"/A b/open-page.sh\",/usr/bin/open""#), "the script in quotes (Wine ends it at a space otherwise), then macOS's own")
        for odd in [nil, "/a,b/x.sh", "/a\"b/x.sh", "/ä/x.sh", "/" + String(repeating: "a", count: 250)] as [String?] {
            check(PageCatch.registryText(script: odd).hasSuffix("\"Browsers\"=-"), "a path Wine's list can't hold: Wine's own choice (\(odd?.prefix(20) ?? "none"))")
        }
        let own = TestDefaults.suite("page-catch")
        check(PageCatch.says("steam.1", defaults: own) && !PageCatch.says("steam.1", defaults: own) && PageCatch.says("steam.2", defaults: own),
              "the line comes once per game")
        // Epic asks once whether a game may know who plays, and Spirit of the North took no button until then (1.1.2027).
        let asks = ["https://epicgames.com/id/authorize?client_id=x", "https://www.epicgames.com/id/login?x=y", "https://www.epicgames.com/activate?userCode=x", "https://EpicGames.com/id"]
        let others = ["https://www.epicgames.com/store/p/x", "https://store.epicgames.com/id-software", "https://epicgames.com", "https://epicgames.com.evil.org/id/x", "https://notepicgames.com/id/x", "https://pss-cloud.net/id/x"]
        check(asks.allSatisfy { PageCatch.asksPermission(URL(string: $0)!, of: .epic) }, "Epic's sign-in pages ask for the player's permission")
        check(!others.contains { PageCatch.asksPermission(URL(string: $0)!, of: .epic) }, "no other page does")
        check(!PageCatch.asksPermission(URL(string: asks[0])!, of: .steam), "nor one of a game from another store")
        check(PageCatch.says("epic.1", needed: true, defaults: own) && PageCatch.says("epic.1", needed: true, defaults: own), "a permission is said at every start")
        check(!PageCatch.says("epic.2", needed: true, test: true, defaults: own) && !PageCatch.says("epic.3", test: true, defaults: own) && PageCatch.says("epic.3", defaults: own),
              "in a game test nobody reads it: nothing is said, and the player hears it later")

        // The script itself, with a stand-in for macOS's `open`.
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent("nightforge pages \(UUID().uuidString)")
        defer { try? fm.removeItem(at: folder) }
        check(PageCatch.install(in: folder) && PageCatch.install(in: folder), "the script is put there, twice does no harm")
        let opened = folder.appendingPathComponent("in the browser"), stand = folder.appendingPathComponent("open.sh")
        try? "#!/bin/sh\nprintf '%s\\n' \"$@\" >> \"${0%/*}/in the browser\"\n".write(to: stand, atomically: true, encoding: .utf8)
        try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: stand.path)
        func run(_ address: String) -> String {
            try? fm.removeItem(at: opened)
            let process = Process()
            process.executableURL = folder.appendingPathComponent(PageCatch.scriptName)
            process.arguments = [address]
            process.environment = ["NIGHTFORGE_OPEN": stand.path, "PATH": "/usr/bin:/bin"]
            guard (try? process.run()) != nil else { return "didn't run" }
            process.waitUntilExit()
            return ((try? String(contentsOf: opened, encoding: .utf8)) ?? "").trimmingCharacters(in: .newlines)
        }
        let page = "https://example.com/a?b=$(touch x)&c='d'"
        let note = folder.appendingPathComponent(PageCatch.noteName)
        check(run(page) == page && PageCatch.taken(in: folder) == nil, "no game plays: the browser, as ever")
        try? "\(getpid())\n".write(to: note, atomically: true, encoding: .utf8)
        check(run("https://example.com/a?b=c") == "" && PageCatch.taken(in: folder)?.absoluteString == "https://example.com/a?b=c",
              "a game plays in console mode: nothing opens, the page waits")
        check(PageCatch.taken(in: folder) == nil, "… and is taken once")
        // What another program could have left there instead of a page: never waited for, never read whole, always gone after.
        let left = folder.appendingPathComponent(PageCatch.pageName)
        let elsewhere = folder.appendingPathComponent("elsewhere")
        try? "https://example.com/\n".write(to: elsewhere, atomically: true, encoding: .utf8)
        for (what, put) in [("a pipe nobody writes to", { _ = mkfifo(left.path, 0o600) }),
                            ("a link", { try? fm.createSymbolicLink(at: left, withDestinationURL: elsewhere) }),
                            ("a huge file", { try? Data(count: 4_000_000).write(to: left) })] as [(String, () -> Void)] {
            put()
            check(PageCatch.taken(in: folder) == nil && (try? fm.attributesOfItem(atPath: left.path)) == nil, "no page: \(what)")
        }
        check(fm.fileExists(atPath: elsewhere.path), "what the link led to stays")
        let mark = folder.appendingPathComponent(PageCatch.openedName)
        check((try? fm.attributesOfItem(atPath: mark.path)) != nil, "the page that went to the browser left a mark")
        try? fm.removeItem(at: mark)
        check(!PageCatch.opened(in: folder), "no mark, no page")
        check(run("https://example.com/") == "" && !PageCatch.opened(in: folder), "a page kept for the menu leaves none: no browser comes for it")
        check(run("mailto:me@example.com") == "mailto:me@example.com" && !PageCatch.opened(in: folder), "what is no web page goes on, without a mark")
        for gone in ["", "0\n", "1\n", "abc\n", "99999999\n"] {
            try? gone.write(to: note, atomically: true, encoding: .utf8)
            check(run(page) == page, "a note left by a Nightforge that is gone counts for nothing: \(gone.debugDescription)")
        }
        check(PageCatch.opened(in: folder) && !PageCatch.opened(in: folder, now: Date().addingTimeInterval(PageCatch.browserComesWithin + 5)),
              "the mark counts for as long as a browser takes to come")
        check(((try? String(contentsOf: mark, encoding: .utf8)) ?? "x").isEmpty, "and holds no address")
        try? fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -600)], ofItemAtPath: mark.path)
        check(!PageCatch.opened(in: folder) && run(page) == page && PageCatch.opened(in: folder), "the next page makes an old mark new")
        check(PageCatch.page(windowsGame: true, builtIn: true, allowed: true, opened: true) == true
              && PageCatch.page(windowsGame: true, builtIn: true, allowed: true, opened: false) == false, "a Windows game's pages are known")
        check(PageCatch.page(windowsGame: false, builtIn: true, allowed: true, opened: true) == nil && PageCatch.page(windowsGame: true, builtIn: false, allowed: true, opened: true) == nil
              && PageCatch.page(windowsGame: true, builtIn: true, allowed: false, opened: true) == nil, "a Mac version's, another bottle's and those without the script aren't")
    }

    static func main() {
        rules()
        caught()
        line()
        hooks()
        print(failures == 0 ? "✓ GamePagesTest" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}
