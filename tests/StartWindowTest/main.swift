// Checks how long the curtain stays over a small window a game shows while it loads (StartWindow), with the window
// courses of real starts played through the curtain's own decision (LibraryModel.curtainStep): tests/StartWindowTest/run.sh
import CoreGraphics
import Foundation

@main
struct StartWindowTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func main() {
        TestDefaults.useWorkFolder()
        sizes()
        courses()
        questions()
        logs()
        kinds()
        learned()
        wiring()
        if failures == 0 { print("✓ StartWindow: all checks passed") }
        exit(failures == 0 ? 0 : 1)
    }

    static let macBook = CGSize(width: 1512, height: 982), tv = CGSize(width: 1920, height: 1080)

    static func sizes() {
        func small(_ size: String, _ screen: CGSize? = macBook) -> Bool { StartWindow.isSmall(size, screen: screen) }
        check(small("812×416") && small("812×416", tv), "Kingdom Come's start picture, on the MacBook and on a TV")
        check(small("960×632") && small("1028×600"), "Gunman Contracts, GTA V")
        check(!small("1280×752"), "Guardians in its own window: no start window")
        check(!small("1512×982") && !small("1512×949") && !small("1512×853") && !small("1492×970"), "the screen, or nearly")
        check(!small("812×416", nil) && !small("none") && !small(""), "no screen or no size: nothing known, no wait")
    }

    /// A stretch of a start: how long, the window, whether the game works, whether the player clicked in it.
    struct Stretch {
        /// Direct3D comes in it.
        var draws = false
        var seconds: Double, size: String?, busy = true, click = false, question = false
        init(seconds: Double, size: String?, busy: Bool = true, click: Bool = false, question: Bool = false, draws: Bool = false) {
            (self.seconds, self.size, self.busy, self.click, self.question, self.draws) = (seconds, size, busy, click, question, draws)
        }
    }

    struct Outcome: Equatable {
        var sank: Double?, size: String?, end: StartWindow.End?
        var madeWay: Double?
    }

    /// Plays a start through StartWindow and curtainStep, a look each half second as watchCurtain does it.
    static func play(_ course: [Stretch], draws: Bool = false, patience: TimeInterval = StartWindow.patience, screen: CGSize = macBook,
                     cpuKnown: Bool = true, logSays: Bool = true) -> Outcome {
        var window = StartWindow(patience: patience), now = Date(timeIntervalSince1970: 0), cpu = 0.0, elapsed = 0.0
        var steady: (size: String, since: Date)?, pictureSince: Date?, frontSince: Date?, madeWay: Double?
        var hasDirect3D = draws
        for stretch in course {
            hasDirect3D = hasDirect3D || stretch.draws
            for look in 0..<Int(stretch.seconds * 2) {
                now += 0.5
                elapsed += 0.5
                cpu += stretch.busy ? 0.4 : 0.002
                let here = stretch.size != nil
                frontSince = here || stretch.question ? (frontSince ?? now) : nil
                if let size = stretch.size { if steady?.size != size { steady = (size, now) } } else { steady = nil }
                let read = window.readsLog(stretch.size, screen: screen, now: now) && logSays ? hasDirect3D : nil
                _ = window.look(StartWindow.Look(now: now, size: stretch.size, screen: screen, cpu: cpuKnown ? cpu : nil,
                                                 playerActed: stretch.click && look == 0), draws: read)
                let picture = here && !window.waits, asks = stretch.question && !picture
                pictureSince = picture ? (pictureSince ?? now) : nil
                let step = LibraryModel.curtainStep(lowered: false, gameFront: true, nightforgeFront: false,
                                                    windowHere: asks ? picture : here, windowAnywhere: here, asks: asks,
                                                    frontFor: frontSince.map { now.timeIntervalSince($0) } ?? 0, guardOver: false,
                                                    pictureFor: pictureSince.map { now.timeIntervalSince($0) } ?? 0,
                                                    steadyFor: steady.map { now.timeIntervalSince($0.since) } ?? 0,
                                                    steadyNeeded: window.waits ? .infinity : LibraryModel.pictureSteady)
                if step == .makeWay, madeWay == nil { madeWay = elapsed }
                if step == .bringBack { check(false, "a window that is there is never fetched back") }
                if step == .lower { return Outcome(sank: elapsed, size: stretch.size, end: window.end, madeWay: madeWay) }
            }
        }
        return Outcome(sank: nil, size: nil, end: window.end, madeWay: madeWay)
    }

    static func courses() {
        // Kingdom Come, 22.12.2026: its start picture for ten seconds and more, a moment of nothing, then the game.
        let kingdom = [Stretch(seconds: 2, size: nil), Stretch(seconds: 0.5, size: "810×416"), Stretch(seconds: 12, size: "812×416"),
                       Stretch(seconds: 1, size: nil), Stretch(seconds: 10, size: "1512×982")]
        let seen = play(kingdom)
        check(seen.size == "1512×982" && seen.end == .grew, "Kingdom Come: the curtain sinks over the game, not over its start picture (\(seen))")
        check(seen.sank == 18, "two seconds after the game's own window, as ever (\(seen))")
        check(play(kingdom, patience: 0).size == "812×416", "without the wait it sank over the start picture")
        check(play(kingdom, cpuKnown: false).size == "1512×982", "no processor time known: the wait holds all the same")
        check(play(kingdom, logSays: false) == play(kingdom, patience: 0), "the log says nothing of the game: as before (\(play(kingdom, logSays: false)))")
        // Straight from one window to the next, no gap.
        check(play([Stretch(seconds: 8, size: "812×416"), Stretch(seconds: 5, size: "1920×1080")], screen: tv).size == "1920×1080", "on a TV")

        // The same game the same day at 22:25, second by second from its own log and the system's: work, 5.5 s of nothing,
        // Direct3D, the sign-in to Epic, work, the whole screen. The curtain had gone in the first pause.
        func evening(pause: Double = 5.5, signIn: Double = 3) -> [Stretch] {
            [Stretch(seconds: 2, size: nil), Stretch(seconds: 1.5, size: "812×416"), Stretch(seconds: pause, size: "812×416", busy: false),
             Stretch(seconds: 1, size: "812×416", draws: true), Stretch(seconds: signIn, size: "812×416", busy: false),
             Stretch(seconds: 2.5, size: "812×416"), Stretch(seconds: 10, size: "1512×982")]
        }
        check(play(evening()).size == "1512×982" && play(evening()).end == .grew, "Kingdom Come at 22:25: not in its pause either (\(play(evening())))")
        check(play(evening(signIn: 9)).size == "1512×982", "Direct3D is there: a slow sign-in isn't waiting for the player (\(play(evening(signIn: 9))))")
        check(play(evening(pause: 12)).end == .idle, "twelve seconds of nothing and no Direct3D: the player sees it")
        check(play(evening(signIn: 40)).end == .patience, "and with Direct3D never longer than the wait")

        // Gunman Contracts, 21.12.2026: it draws in its small window from the start.
        let gunman = play([Stretch(seconds: 30, size: "960×632")], draws: true)
        check(gunman.sank == 2.5 && gunman.end == nil, "a small window with Direct3D loaded is the game's: no wait (\(gunman))")
        // Dishonored, 14.12.2026: grows within a second, Direct3D loaded.
        let dishonored = [Stretch(seconds: 0.5, size: "750×491"), Stretch(seconds: 0.5, size: "1246×771"), Stretch(seconds: 5, size: "1512×982")]
        check(play(dishonored, draws: true).size == "1512×982" && play(dishonored).size == "1512×982", "Dishonored: over the game either way")
        check(play(dishonored).sank == play(dishonored, draws: true).sank, "and no later")
        // Guardians in its own window, Overwatch: not small, nothing changes.
        check(play([Stretch(seconds: 30, size: "1280×752")]).sank == 2.5, "a bigger window never waits")
        check(play([Stretch(seconds: 30, size: "1512×982")]).sank == 2.5, "the whole screen never waits")

        // A window that waits for the player: a launcher's Play, a licence. The game does nothing meanwhile.
        let launcher = play([Stretch(seconds: 2, size: "930×668"), Stretch(seconds: 60, size: "930×668", busy: false)])
        check(launcher.end == .idle && (launcher.sank ?? 99) <= 11, "a window that waits for a click shows within seconds (\(launcher))")
        check(play([Stretch(seconds: 60, size: "700×500", busy: false)]).sank.map { $0 <= 9.5 } == true, "idle from the start: within 9.5 s")
        // Busy behind it – a launcher with a film: the player sees it after the wait at the latest.
        let film = play([Stretch(seconds: 90, size: "1028×600")])
        check(film.end == .patience && film.sank == 20.5, "never longer than the wait (\(film))")
        check(play([Stretch(seconds: 90, size: "1028×600")], cpuKnown: false).sank == 20.5, "nor without the processor time")
        // A click means the player wants to see.
        let click = play([Stretch(seconds: 5, size: "1028×600"), Stretch(seconds: 60, size: "1028×600", click: true)])
        check(click.end == .player && click.sank == 5.5, "a click: the curtain goes at once (\(click))")
        // Short breaks in the work (a disk, the network) don't count as waiting for the player.
        let breaks = (0..<5).flatMap { _ in [Stretch(seconds: 1, size: "812×416"), Stretch(seconds: 2, size: "812×416", busy: false)] }
        check(play(breaks + [Stretch(seconds: 5, size: "1512×982")]).size == "1512×982", "two quiet seconds are no waiting")
        // Every length of a start picture: over the game while it's shorter than the wait, and never later than the wait.
        for seconds in stride(from: 0.5, through: 40, by: 0.5) {
            let outcome = play([Stretch(seconds: seconds, size: "812×416"), Stretch(seconds: 5, size: "1512×982")])
            check((outcome.sank ?? 99) <= max(seconds, 0) + 2.5 && (outcome.size == "1512×982") == (seconds <= 20),
                  "a start picture of \(seconds) s: \(outcome)")
        }
        // Once over, it's over: a small window later (a game that shrinks) isn't waited for again.
        var window = StartWindow()
        func look(_ at: Double, _ size: String?) -> Bool {
            window.look(StartWindow.Look(now: Date(timeIntervalSince1970: at), size: size, screen: macBook, cpu: at, playerActed: false), draws: false)
        }
        check(!look(0, nil) && look(1, "812×416") && look(2, nil) && !look(3, "1512×982") && !look(4, "812×416") && !window.waits, "waited for once a start")
        check(!window.readsLog("812×416", screen: macBook, now: Date(timeIntervalSince1970: 60)), "and the log isn't read again")
        // The log is read at the first picture and in a pause, not at every look.
        var quiet = StartWindow()
        func reads(_ at: Double) -> Bool { quiet.readsLog("812×416", screen: macBook, now: Date(timeIntervalSince1970: at)) }
        func still(_ at: Double, draws: Bool?) { _ = quiet.look(StartWindow.Look(now: Date(timeIntervalSince1970: at), size: "812×416", screen: macBook, cpu: 1, playerActed: false), draws: draws) }
        check(reads(0) && !quiet.readsLog("1512×982", screen: macBook, now: Date(timeIntervalSince1970: 0)), "read at a small first picture only")
        still(0, draws: false)
        check(!reads(2.5) && reads(3), "then once the game is quiet for 3 s")
        still(3, draws: true)
        check(!reads(8), "and no more once Direct3D is there")
    }

    static func questions() {
        // A box over the start picture ("no suitable graphics card"): the curtain makes way at once, as without a picture.
        let box = play([Stretch(seconds: 3, size: "812×416"), Stretch(seconds: 20, size: "812×416", question: true)])
        check(box.madeWay == 3.5, "a question with the start window: the curtain lies under it at once (\(box))")
    }

    static func logs() {
        func loaded(_ pid: String, _ path: String) -> String {
            "\(pid):0714:trace:loaddll:build_module Loaded L\"\(path.replacingOccurrences(of: "\\", with: "\\\\"))\" at 00006FFFE4F50000: native"
        }
        func draws(_ lines: [String]) -> Bool? {
            StartWindow.draws(CloserLook.read(lines.joined(separator: "\n"), gameFolder: "KingdomComeDeliverance"))
        }
        func nothingYet(_ lines: [String]) -> Bool { draws(lines) == false }
        let game = loaded("0708", #"Z:\Volumes\Games\Epic Games\KingdomComeDeliverance\Bin\Win64\KingdomCome.exe"#)
        let dxgi = loaded("0708", #"C:\windows\system32\dxgi.dll"#), gl = loaded("0708", #"C:\windows\system32\opengl32.dll"#)
        check(nothingYet([game, gl, dxgi]), "Kingdom Come at its start picture, 07:17:15: DXGI and OpenGL, no Direct3D")
        for library in ["d3d8", "d3d9", "d3d10core", "d3d11", "d3d12", "ddraw"] {
            check(!nothingYet([game, dxgi, loaded("0708", "C:\\windows\\system32\\\(library).dll")]), "\(library) loaded: the game draws")
            check(draws([game, dxgi, loaded("0708", "C:\\windows\\system32\\\(library).dll")]) == true, "\(library): said so")
        }
        check(nothingYet([loaded("0300", #"C:\Program Files (x86)\Steam\steam.exe"#), loaded("0300", #"C:\windows\system32\d3d11.dll"#), game, dxgi]),
              "Steam's Direct3D isn't the game's")
        check(draws([]) == nil && draws([loaded("0300", #"C:\windows\system32\dxgi.dll"#)]) == nil, "no line of the game's: nothing known, no wait")
    }

    static func kinds() {
        func can(_ analysis: GameAnalysis?, windows: Bool = true) -> Bool { StartWindow.canBe(windows: windows, analysis: analysis) }
        check(can(GameAnalysis(apis: [.d3d11])) && can(GameAnalysis(apis: [.d3d9, .openGL])), "a Windows game that draws with Direct3D")
        check(!can(GameAnalysis(apis: [.d3d11]), windows: false), "a Mac version never: Tomb Raider's window waits for a click")
        check(!can(GameAnalysis(apis: [.vulkan])) && !can(GameAnalysis(apis: [.openGL])) && !can(GameAnalysis()) && !can(nil),
              "no Direct3D in its files, or nothing known: no wait")
        check(!can(GameAnalysis(apis: [.d3d11], engine: .unity)), "Unity may ask for the graphics first")
    }

    static func learned() {
        let defaults = TestDefaults.suite("start-window"), game = GameID(key: "epic.Eel")!, other = GameID(key: "epic.Eel2")!
        check(StartWindow.patience(for: game, defaults) == 20, "20 s for a game not known")
        StartWindow.learn(game, grewLater: false, defaults)
        check(StartWindow.patience(for: game, defaults) == 0 && StartWindow.patience(for: other, defaults) == 20, "it stayed small: no wait any more, for this game")
        check(play([Stretch(seconds: 30, size: "1028×600")], patience: 0).sank == 2.5, "then as before")
        StartWindow.learn(game, grewLater: true, defaults)
        check(StartWindow.patience(for: game, defaults) == 40, "it went after all: longer the next time")
        check(play([Stretch(seconds: 30, size: "812×416"), Stretch(seconds: 5, size: "1512×982")], patience: 40).size == "1512×982", "which covers a slow one")
        StartWindow.forget(game, defaults)
        check(StartWindow.patience(for: game, defaults) == 20, "started over as if new")
    }

    static func wiring() {
        let model = (try? String(contentsOfFile: "Sources/Nightforge/LibraryModel.swift", encoding: .utf8)) ?? ""
        check(model.contains("let picture = here && !startWindow.waits"), "the start window is no picture")
        check(model.contains("let stands = loweredAt == nil && !picture"), "a question over it shows")
        check(model.contains("windowHere: asks ? picture : here"), "and the curtain makes way for it")
        check(model.contains("steadyNeeded: startWindow.waits ? .infinity : steadyNeeded"), "the curtain waits")
        check(model.contains("pictureSince = picture ?"), "the ceiling counts from the game's picture")
        check(model.contains("StartWindow.forget(game.gameID)"), "forgotten with the rest")
    }
}
