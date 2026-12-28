// Checks the watch over a game once the curtain is down (GameStage): a game that shrank into the Dock
// or lost the front comes back, a player who went elsewhere is left alone, and Nightforge's page
// never stays over a picture: tests/GameStageTest/run.sh
import AppKit

@main
struct GameStageTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static let start = Date(timeIntervalSince1970: 1_000_000)

    static func look(_ at: TimeInterval, front: Bool = true, here: Bool = false, anywhere: Bool = true, handsOff: Bool = false,
                     acted: Bool = false, guarded: Bool = false) -> GameStage.Look {
        GameStage.Look(gameFront: front, windowHere: here, windowAnywhere: anywhere || here, handsOff: handsOff, playerActed: acted,
                       guarded: guarded, now: start.addingTimeInterval(at))
    }

    /// In front with its picture once: what a stage starts from.
    static func playing() -> GameStage {
        var stage = GameStage()
        _ = stage.step(look(0, here: true))
        return stage
    }

    static func stage() {
        var never = GameStage()
        check(never.step(look(0)) == .wait && never.step(look(100)) == .wait, "no picture yet: the start's business, not the stage's")

        // The Forest on 6.11.: in front for macOS, its window in the Dock.
        var shrunk = playing()
        check(shrunk.step(look(1)) == .wait, "just gone: it may come back by itself")
        check(shrunk.step(look(1 + GameStage.patience - 0.5)) == .wait, "a moment more")
        check(shrunk.step(look(1 + GameStage.patience)) == .bringBack, "still gone: fetched back, though it counts as in front")
        check(shrunk.step(look(1 + GameStage.patience + 1)) == .wait, "not at every look")
        check(shrunk.step(look(1 + GameStage.patience + GameStage.retryAfter)) == .bringBack, "again after a while")
        check(shrunk.tries == 2, "tries counted")

        var hopeless = playing()
        var at = 1.0
        _ = hopeless.step(look(at))
        var fetched = 0
        var last = GameStage.Step.wait
        while at < 60, last != .gaveUp {
            at += 1
            last = hopeless.step(look(at))
            if last == .bringBack { fetched += 1 }
        }
        check(fetched == GameStage.maxTries && last == .gaveUp, "it won't come: a few tries, then no more flipping of the front")
        check(hopeless.step(look(at + 100)) == .wait, "and left alone")
        hopeless.again()
        _ = hopeless.step(look(at + 101))
        check(hopeless.step(look(at + 105)) == .bringBack, "Switch to Game or Continue Playing: all tries again")

        // The tries count anew once it stayed.
        var back = playing()
        _ = back.step(look(1))
        _ = back.step(look(1 + GameStage.patience))
        _ = back.step(look(5, here: true))
        check(back.tries == 1, "back in front, the try still counts")
        _ = back.step(look(5 + GameStage.settled, here: true))
        check(back.tries == 0, "it stayed: the tries count from zero")

        // Who has the front.
        var stolen = playing()
        _ = stolen.step(look(1, front: false, here: true))
        check(stolen.step(look(1 + GameStage.patience, front: false, here: true)) == .bringBack, "another app took the front by itself: the game gets it back")

        var player = playing()
        _ = player.step(look(1, front: false, here: true, acted: true))
        check(player.left, "⌘-Tab or a click: the player went")
        check(player.step(look(30, front: false, here: true)) == .wait, "and stays gone as long as they like")
        _ = player.step(look(31, here: true))
        check(!player.left, "back in the game: looked after again")

        var quit = playing()
        quit.playerLeft()
        check(quit.step(look(30, front: false)) == .wait, "Go to Nightforge: left alone, without any key or click (the pad)")

        // What holds it.
        var ending = playing()
        _ = ending.step(look(1, front: false, anywhere: false))
        check(ending.step(look(30, front: false, anywhere: false)) == .wait, "no window of a picture's size anywhere: ending or building its screen")
        var overlay = playing()
        _ = overlay.step(look(1, handsOff: true))
        check(overlay.step(look(30, handsOff: true)) == .wait, "the overlay or a question of macOS's has the front")
        var guarded = playing()
        _ = guarded.step(look(1, front: false, here: true, guarded: true))
        check(guarded.step(look(30, front: false, here: true, guarded: true)) == .wait, "another app in the curtain's guard time: its watch raises the curtain")
        var shrunkGuarded = playing()
        _ = shrunkGuarded.step(look(1, guarded: true))
        check(shrunkGuarded.step(look(1 + GameStage.patience, guarded: true)) == .bringBack, "shrunk in the guard time: that watch can't see it, this one does")
        var seen = GameStage()
        seen.pictureSeen()
        _ = seen.step(look(1))
        check(seen.step(look(1 + GameStage.patience)) == .bringBack, "gone right as the curtain sank, before any look of its own")
    }

    static func window(_ number: Int, owner: pid_t, _ width: Int = 1512, _ height: Int = 949, layer: Int = 0) -> [String: Any] {
        [kCGWindowNumber as String: number as NSNumber, kCGWindowOwnerPID as String: owner as NSNumber,
         kCGWindowLayer as String: layer as NSNumber, kCGWindowAlpha as String: 1.0 as NSNumber,
         kCGWindowBounds as String: ["X": 0 as NSNumber, "Y": 0 as NSNumber, "Width": width as NSNumber, "Height": height as NSNumber]]
    }

    /// Valheim on 7.11.: a Mac version's windows lie at the page's level.
    static func page() {
        let game: Set<pid_t> = [7]
        let over = [window(10, owner: 1), window(20, owner: 7), window(30, owner: 1, 2000, 1000)]
        check(GameProcesses.pageCovers(over, page: 10, pids: game), "the page in front of the game's picture")
        check(!GameProcesses.pageCovers(over, page: 30, pids: game), "behind it, as it should be")
        check(!GameProcesses.pageCovers(over, page: 99, pids: game), "not on this Space")
        check(!GameProcesses.pageCovers([window(10, owner: 1), window(20, owner: 7, 400, 300)], page: 10, pids: game), "over a small window of the game's: no picture")
        check(!GameProcesses.pageCovers([window(20, owner: 7, layer: 27), window(10, owner: 1), window(21, owner: 7)], page: 10, pids: game),
              "its full-screen window above the page, an old one under it: all well")
    }

    /// The page right under a game over the whole screen, and nowhere near one in a window.
    static func underGame() {
        let screen = CGRect(x: 0, y: 0, width: 1512, height: 982)
        let game: Set<pid_t> = [7]
        let shieldLevel = Int(CGShieldingWindowLevel())
        check(GameProcesses.pictureLevel([window(20, owner: 7, 1512, 982, layer: 26)], pids: game, screen: screen) == 26, "ABZU's window over the screen, L26")
        check(GameProcesses.pictureLevel([window(20, owner: 7, 1512, 982, layer: shieldLevel + 2), window(21, owner: 7, 1512, 982, layer: shieldLevel)],
                                         pids: game, screen: screen) == shieldLevel + 2, "Overwatch over its shield: its window's level, not the shield's")
        check(GameProcesses.pictureLevel([window(21, owner: 7, 1512, 982, layer: shieldLevel)], pids: game, screen: screen) == nil, "only the shield: no picture to lie under")
        check(GameProcesses.pictureLevel([window(20, owner: 7, 900, 500, layer: 26)], pids: game, screen: screen) == nil, "a small window doesn't cover the screen")
        check(GameProcesses.pictureLevel([window(20, owner: 9, 1512, 982, layer: 26)], pids: game, screen: screen) == nil, "another program's window says nothing")
        let statusBar = NSWindow.Level.statusBar.rawValue
        check(GameBackdrop.pageLevel(underGameAt: 26) == statusBar, "right under Wine's full-screen level, over every normal window")
        check(GameBackdrop.pageLevel(underGameAt: shieldLevel + 2) == statusBar, "the same with a shield: there when the shield goes")
        check(GameBackdrop.pageLevel(underGameAt: 0) == nil, "a Mac game or a window at the normal level: the page stays out of it")
        check(GameBackdrop.pageLevel(underGameAt: statusBar) == nil, "not at the game's own level")
        check(GameBackdrop.pageLevel(underGameAt: nil) == nil, "no window over the screen: nothing changes")
    }

    /// A game ending: ABZU at 16:05 on 8.11. and the ways that look like it and aren't.
    static func ending() {
        let on = playing()
        func went(front: Bool = false, here: Bool = false, handsOff: Bool = false, acted: Bool = false, guarded: Bool = false) -> Bool {
            on.pictureWent(look(1, front: front, here: here, handsOff: handsOff, acted: acted, guarded: guarded))
        }
        check(went(), "Steam's Wine in front, the picture gone: the curtain comes")
        check(!went(front: true), "still the active app with its window gone (The Forest minimised): it gets fetched, no curtain")
        check(!went(here: true), "another app in front, the picture still there: nothing ended")
        check(!went(acted: true), "⌘-Tab or a click elsewhere: the player went")
        check(!went(handsOff: true), "the overlay is open: the player has the front for a reason")
        check(!went(guarded: true), "the curtain's watch still guards the front")
        check(!GameStage().pictureWent(look(1, front: false)), "no picture yet: no end of one")
        var left = playing()
        left.playerLeft()
        check(!left.pictureWent(look(1, front: false)), "Go to Nightforge: the game is left alone")

        check(GameStage.curtainEnds(cameBack: true, waited: 1), "back with its picture: the curtain goes at once")
        check(!GameStage.curtainEnds(cameBack: false, waited: GameStage.endingPatience - 1), "still ending: the curtain stays")
        check(GameStage.curtainEnds(cameBack: false, waited: GameStage.endingPatience), "not ending after all: never stuck")
        // No window left after 10 s, only a process ending in its own time (the Wukong benchmark's helper, 22.11.2026):
        // Nightforge comes back, the end is followed in the background.
        check(GameStage.endingPatience == 10, "10 s, the user's choice; also the gap between two loading screens")
        check(GameStage.endsInBackground(cameBack: false, windowAnywhere: false, waited: GameStage.endingPatience),
              "no window anywhere after 10 s: back to Nightforge")
        check(!GameStage.endsInBackground(cameBack: false, windowAnywhere: false, waited: GameStage.endingPatience - 1),
              "before that the curtain stays")
        check(!GameStage.endsInBackground(cameBack: false, windowAnywhere: true, waited: 60),
              "a window of the game's somewhere (minimised, another Space): it runs on, Nightforge stays behind it")
        check(!GameStage.endsInBackground(cameBack: true, windowAnywhere: true, waited: 60), "back with its picture")

        func exit(curtainUp: Bool = false, sawPicture: Bool = true, judged: Bool = false, others: Bool = false) -> Bool {
            LibraryModel.exitRaisesCurtain(curtainUp: curtainUp, sawPicture: sawPicture, judged: judged, othersRunning: others)
        }
        check(exit(), "the game's process ended behind the page: the curtain at once")
        check(!exit(curtainUp: true), "the curtain is up already, its stage stays what it is")
        check(!exit(sawPicture: false), "before its first picture: a launcher handing over, the start's own curtain")
        check(!exit(judged: true), "an early end is the start's to tell")
        check(!exit(others: true), "another game still runs")
    }

    /// The game's own full screen hides its picture after the curtain went (Overwatch, 21.11.2026).
    static func ownFullScreen() {
        let wait = GameStage.hiddenPatience
        var hidden = playing()
        check(!hidden.hiddenByOwnFullScreen(look(30), onlyOwnShield: true), "only its shield: not at once")
        check(!hidden.hiddenByOwnFullScreen(look(30 + wait - 1), onlyOwnShield: true), "not yet")
        check(hidden.hiddenByOwnFullScreen(look(30 + wait), onlyOwnShield: true), "its shield alone for \(wait) s, the game in front: said")
        check(hidden.hiddenByOwnFullScreen(look(30 + wait + 5), onlyOwnShield: true), "and as long as it stands")

        var proper = playing()
        check(!proper.hiddenByOwnFullScreen(look(40, here: true), onlyOwnShield: false)
              && !proper.hiddenByOwnFullScreen(look(40 + wait, here: true), onlyOwnShield: false),
              "proper full screen: its window over its shield, picture here – never")
        var away = playing()
        check(!away.hiddenByOwnFullScreen(look(40, front: false), onlyOwnShield: true)
              && !away.hiddenByOwnFullScreen(look(40 + wait, front: false), onlyOwnShield: true),
              "the player sent it away (⌘-Tab, another app in front): never")
        var acted = playing()
        _ = acted.hiddenByOwnFullScreen(look(40), onlyOwnShield: true)
        check(!acted.hiddenByOwnFullScreen(look(45, acted: true), onlyOwnShield: true)
              && !acted.hiddenByOwnFullScreen(look(40 + wait), onlyOwnShield: true)
              && !acted.hiddenByOwnFullScreen(look(45 + wait), onlyOwnShield: true)
              && acted.hiddenByOwnFullScreen(look(40 + 2 * wait), onlyOwnShield: true), "a ⌘ or a click: the count starts again at the next look")
        var blink = playing()
        _ = blink.hiddenByOwnFullScreen(look(40), onlyOwnShield: true)
        _ = blink.hiddenByOwnFullScreen(look(44, here: true), onlyOwnShield: false)
        check(!blink.hiddenByOwnFullScreen(look(40 + wait), onlyOwnShield: true), "its picture back in between: from the start again")
        var guarded = playing()
        check(!guarded.hiddenByOwnFullScreen(look(40, guarded: true), onlyOwnShield: true)
              && !guarded.hiddenByOwnFullScreen(look(40 + wait, guarded: true), onlyOwnShield: true),
              "the curtain's watch still guards the front: it says it itself")
        var overlay = playing()
        check(!overlay.hiddenByOwnFullScreen(look(40 + wait, handsOff: true), onlyOwnShield: true), "under the overlay: nothing")
        var never = GameStage()
        check(!never.hiddenByOwnFullScreen(look(0), onlyOwnShield: true) && !never.hiddenByOwnFullScreen(look(wait), onlyOwnShield: true),
              "no picture yet: the curtain's watch has it")
    }

    /// The game in front with no window left (the Wukong benchmark, 22.11.2026 19:36): the curtain after 3 s.
    static func dark() {
        var stage = playing()
        func gone(_ at: TimeInterval, shield: Bool = false, acted: Bool = false, handsOff: Bool = false, anywhere: Bool = false) -> Bool {
            stage.wentDark(look(at, anywhere: anywhere, handsOff: handsOff, acted: acted), onlyOwnShield: shield)
        }
        check(!gone(1) && !gone(3.5), "in front with no window: not before 3 s")
        check(gone(4), "3 s: its picture counts as gone, the curtain comes")
        check(!gone(5), "once, then it starts over")
        var other = playing()
        check(!other.wentDark(look(1, anywhere: false, acted: true), onlyOwnShield: false)
              && other.wentDark(look(4.5, anywhere: false, acted: true), onlyOwnShield: false), "the game's own Quit, a click, doesn't hold it back")
        var shielded = playing()
        check(!shielded.wentDark(look(1, anywhere: false), onlyOwnShield: true) && !shielded.wentDark(look(20, anywhere: false), onlyOwnShield: true),
              "its own full screen's shield: that's hiddenByOwnFullScreen's, not an end")
        var minimised = playing()
        check(!minimised.wentDark(look(1), onlyOwnShield: false) && !minimised.wentDark(look(20), onlyOwnShield: false),
              "a window of its somewhere (minimised): not gone")
        var asked = playing()
        check(!asked.wentDark(look(1, anywhere: false, handsOff: true), onlyOwnShield: false)
              && !asked.wentDark(look(20, anywhere: false, handsOff: true), onlyOwnShield: false), "the overlay or a question: hands off")
        var away = playing()
        check(!away.wentDark(look(1, front: false, anywhere: false), onlyOwnShield: false)
              && !away.wentDark(look(20, front: false, anywhere: false), onlyOwnShield: false), "another app in front: pictureWent's case")
        var never = GameStage()
        check(!never.wentDark(look(1, anywhere: false), onlyOwnShield: false) && !never.wentDark(look(20, anywhere: false), onlyOwnShield: false),
              "before its first picture: the start's curtain has it")
        var back = playing()
        _ = back.wentDark(look(1, anywhere: false), onlyOwnShield: false)
        _ = back.wentDark(look(2, here: true), onlyOwnShield: false)
        check(!back.wentDark(look(3.5, anywhere: false), onlyOwnShield: false), "its window back in between: the count starts again")
    }

    /// Deliver Us Mars on 13.12.2026: the library showed between two loading screens, the process alive all along.
    static func gap() {
        // Its window goes after the first picture, another app (Nightforge) has the front.
        var stage = playing()
        check(stage.pictureWent(look(5, front: false, anywhere: false)), "window gone, another app in front, nobody asked: the dark stage")
        // It holds for the whole gap up to 10 s, however the loading screens come and go.
        for waited in [1.0, 5, 9.5, 9.9] {
            check(!GameStage.curtainEnds(cameBack: false, waited: waited), "after \(waited) s without a window: the dark stage stays")
            check(!GameStage.endsInBackground(cameBack: false, windowAnywhere: false, waited: waited),
                  "after \(waited) s Nightforge's library doesn't come")
        }
        check(GameStage.curtainEnds(cameBack: false, waited: 10), "10 s: never stuck")
        check(GameStage.endsInBackground(cameBack: false, windowAnywhere: false, waited: 10), "10 s with no window at all: the way back")
        check(GameStage.curtainEnds(cameBack: true, waited: 4), "the second loading screen's window is there: the dark stage goes behind it at once")
        // A game that never showed a picture isn't this one's.
        check(!GameStage().pictureWent(look(5, front: false, anywhere: false)), "no first picture yet: the start's own curtain")
        // In front with no window: it takes 3 s, then the same dark stage.
        var front = playing()
        check(!front.wentDark(look(1, anywhere: false), onlyOwnShield: false) && front.wentDark(look(4, anywhere: false), onlyOwnShield: false),
              "the game in front, its window gone: the dark stage after 3 s")
    }

    /// Dying Light's Mac version on 13.12.2026 (wine.log): its window 1920×1080 on L2147483628 – the level of its own
    /// capture's shield – after 1920×1080 on L0. "Picture none" read it as hidden by its own full screen.
    static func macOwnScreen() {
        let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let pid: Int32 = 13268
        let shield = Int(CGShieldingWindowLevel())
        func window(_ level: Int, _ width: Double, _ height: Double, owner: Int32 = pid, alpha: Double = 1) -> [String: Any] {
            [kCGWindowOwnerPID as String: NSNumber(value: owner), kCGWindowLayer as String: NSNumber(value: level),
             kCGWindowAlpha as String: NSNumber(value: alpha),
             kCGWindowBounds as String: ["X": 0, "Y": 0, "Width": width, "Height": height] as [String: Any]]
        }
        let own: Set<pid_t> = [pid]
        // L0 as before: a picture without any help.
        check(GameProcesses.showsWindow([window(0, 1920, 1080)], pids: own), "1920×1080 on L0: a picture")
        // Dying Light's two windows at the stage's look: the thin bar L2147483628 clear, then 1920×1080 on L2147483628.
        let atShield = [window(shield, 1920, 44, alpha: 0), window(shield, 1920, 1080)]
        check(!GameProcesses.showsWindow(atShield, pids: own), "a Windows game: a window on the shield's level is the shield, not a picture")
        check(GameProcesses.onlyShield(atShield, pids: own), "… and that is what 'only its shield' read as: the false alarm")
        check(GameProcesses.showsWindow(atShield, pids: own, ownScreen: screen), "a Mac version: its own window in the screen's size on that level is its picture")
        check(!GameProcesses.onlyShield(atShield, pids: own, ownScreen: screen), "… so there is no hiding by its own full screen")
        check(!GameProcesses.showsWindow([window(shield, 1920, 44, alpha: 0)], pids: own, ownScreen: screen), "the clear thin bar alone is none")
        check(!GameProcesses.showsWindow([window(shield, 800, 600)], pids: own, ownScreen: screen), "a small window on that level: not the screen's size")
        check(!GameProcesses.showsWindow([window(shield, 1920, 1080, owner: 99)], pids: own, ownScreen: screen), "another process's shield: never")
        // The stage with those values: here, so the hint never comes.
        var stage = playing()
        check(!stage.hiddenByOwnFullScreen(look(30, here: true), onlyOwnShield: false)
              && !stage.hiddenByOwnFullScreen(look(30 + GameStage.hiddenPatience + 1, here: true), onlyOwnShield: false),
              "Dying Light: its picture counts, 'Full screen is hiding the game' stays away")
    }

    /// The game's windows as a "Curtain look" line in wine.log lists them ("1920×44 L2147483628 clear, 1920×1080 L2147483628,
    /// 6 hidden"): those on the screen, at `origin`, owned by `pid`. The hidden ones aren't on the screen.
    static func listed(_ text: String, pid: Int32, origin: CGPoint = .zero) -> [[String: Any]] {
        text.components(separatedBy: ", ").compactMap { part in
            let fields = part.split(separator: " ")
            let size = fields.first?.split(separator: "×") ?? []
            guard fields.count >= 2, fields[1].hasPrefix("L"), let level = Int(fields[1].dropFirst()), size.count == 2,
                  let width = Double(size[0]), let height = Double(size[1])
            else { return nil }
            return [kCGWindowOwnerPID as String: NSNumber(value: pid), kCGWindowLayer as String: NSNumber(value: level),
                    kCGWindowAlpha as String: NSNumber(value: fields.contains("clear") ? 0 : 1),
                    kCGWindowBounds as String: ["X": origin.x, "Y": origin.y, "Width": width, "Height": height] as [String: Any]]
        }
    }

    /// Dying Light's Mac version on 13.12.2026, both runs (00:19:42 and 00:20:28), from the lines of wine.log: the curtain sank
    /// over its picture on L0, a second later the same windows lay on the shield's level, and ten seconds on the curtain said
    /// "Full screen is hiding the game" over a game that played. Replayed look by look as the stage sees them.
    static func dyingLightFromLog() {
        let shieldLevel = Int(CGShieldingWindowLevel())
        check(shieldLevel == 2_147_483_628, "the level in the log is the shield's: \(shieldLevel)")
        let tv = CGRect(x: 0, y: 0, width: 1920, height: 1080)  // "display 3 1920×1080 at 60 Hz", the main one then
        for pid: Int32 in [12998, 13268] {
            let own: Set<pid_t> = [pid]
            let down = listed("1920×44 L0 clear, 1920×1080 L0, 6 hidden", pid: pid)
            let raised = listed("1920×44 L2147483628 clear, 1920×1080 L2147483628, 6 hidden", pid: pid)
            check(down.count == 2 && raised.count == 2, "both lines read: two windows on the screen each")
            check(GameProcesses.showsWindow(down, pids: own), "\(pid): curtain down over 1920×1080 on L0")
            // The cause: before package 5 a window on the shield's level was never a picture, so only the shield stood.
            check(!GameProcesses.showsWindow(raised, pids: own) && GameProcesses.onlyShield(raised, pids: own),
                  "\(pid): read as a Windows game's, the raised picture is 'only its shield' – the false alarm's cause")
            var before = playing()
            var saidBefore = false
            for second in 0...30 {
                let here = GameProcesses.showsWindow(raised, pids: own)
                saidBefore = saidBefore || before.hiddenByOwnFullScreen(look(Double(second), here: here),
                                                                        onlyOwnShield: GameProcesses.onlyShield(raised, pids: own))
            }
            check(saidBefore, "\(pid): so the stage said it within 30 s, as at 00:19:53 and 00:20:39")
            // Now: the Mac version's picture counts on that level, and the hint never comes for a Mac version at all.
            var stage = playing()
            var said = false
            for second in 0...60 {
                let here = GameProcesses.showsWindow(raised, pids: own, ownScreen: tv)
                said = said || stage.hiddenByOwnFullScreen(look(Double(second), here: here),
                                                           onlyOwnShield: GameProcesses.onlyShield(raised, pids: own, ownScreen: tv),
                                                           macVersion: true)
            }
            check(!said, "\(pid): a minute of it, the hint stays away")
            var unknownScreen = playing()
            var saidUnknown = false
            for second in 0...60 {
                // Nightforge's screen unknown, the picture read as only the shield again: the Mac version still gets no hint.
                saidUnknown = saidUnknown || unknownScreen.hiddenByOwnFullScreen(look(Double(second)), onlyOwnShield: true, macVersion: true)
            }
            check(!saidUnknown, "\(pid): even where its picture isn't recognised, a Mac version gets no hint")
            check(GameProcesses.fillsScreen(raised, pids: own, screen: tv, ownScreen: tv)
                  && !GameProcesses.fillsScreen(raised, pids: own, screen: tv), "over the whole screen: as a Mac version, not as a Windows game")
        }
        // Under the curtain the same: never for a Mac version.
        check(LibraryModel.fullScreenHidesPicture(hides: true, gameFront: true, broughtBack: 2, hiddenFor: 20),
              "a Windows game hidden by its own capture: said under the curtain, as for Overwatch")
        check(!LibraryModel.fullScreenHidesPicture(hides: true, gameFront: true, broughtBack: 2, hiddenFor: 20, macVersion: true),
              "a Mac version: never")
        // Overwatch-like: a Windows game with only its shield still gets the hint on the stage.
        var overwatch = playing()
        let shieldOnly = listed("1512×982 L2147483628", pid: 7)
        check(GameProcesses.onlyShield(shieldOnly, pids: [7]), "a Windows game's shield alone")
        check(!overwatch.hiddenByOwnFullScreen(look(30), onlyOwnShield: true)
              && overwatch.hiddenByOwnFullScreen(look(30 + GameStage.hiddenPatience), onlyOwnShield: true),
              "a Windows game: the hint as before")
        // The Mac version on another screen than Nightforge's: measured by the display it lies on.
        let macBook = CGRect(x: 0, y: 0, width: 1512, height: 982)
        let onTV = listed("1920×1080 L2147483628", pid: 5, origin: CGPoint(x: 1512, y: 0))[0]
        check(!GameProcesses.ownScreenPicture(onTV, macBook, displays: []), "measured by Nightforge's screen alone: not its picture")
        check(GameProcesses.ownScreenPicture(onTV, macBook, displays: [CGRect(x: 1512, y: 0, width: 1920, height: 1080)]),
              "by the display it lies on: its picture")
        check(!GameProcesses.ownScreenPicture(onTV, nil, displays: [CGRect(x: 1512, y: 0, width: 1920, height: 1080)]),
              "a Windows game (no own screen): never")
    }

    static func main() {
        gap()
        macOwnScreen()
        dyingLightFromLog()
        stage()
        page()
        underGame()
        ending()
        ownFullScreen()
        dark()
        print(failures == 0 ? "GameStageTest: all good" : "GameStageTest: \(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}
