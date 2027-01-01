// Checks which picture console mode chooses on a TV (TVPicture.best), what it keeps of the player's answers, and the way
// through it from the change to the question and back, on a TV that's only played (TVPicture.screens) – no screen is read
// or changed. And what waits while the screens are off: the picture and console mode's opening (WaitsForScreens).
// tests/TVPictureTest/run.sh
import AppKit
import Foundation

/// A TV played to TVPicture: what it shows, what it can, and whether it's there.
@MainActor
final class PlayedTV {
    var modes: [TVPicture.Mode]
    var now: TVPicture.Mode
    var there = true
    /// macOS says no to a change.
    var refuses = false
    /// Display sleep.
    var asleep = false
    /// Every change asked for, the refused ones too; how long was waited each time; what a second look does.
    var attempts = 0
    var waited: [TimeInterval] = []
    var onLookAgain: (@MainActor () -> Void)?
    /// What happens during a wait.
    var onWait: (@MainActor () -> Void)?
    var signal: TVSignal?
    var playing = false
    var clock: TimeInterval = 10_000
    /// Every mode Nightforge set, in order; how often the player's display settings were put back, the signal read, and
    /// console mode looked at once more.
    var sets: [TVPicture.Mode] = []
    var restored = 0, signalsRead = 0, lookedAgain = 0

    init(_ now: TVPicture.Mode, offers modes: [TVPicture.Mode]) {
        (self.now, self.modes) = (now, modes)
    }

    var screens: TVPicture.Screens {
        TVPicture.Screens(
            current: { _ in self.there ? TVPicture.Setting(mode: self.now) : nil },
            all: { _ in self.there ? self.modes.map { TVPicture.Setting(mode: $0) } : [] },
            set: { _, setting in
                self.attempts += 1
                guard self.there, !self.refuses else { return false }
                self.now = setting.mode
                self.sets.append(setting.mode)
                return true
            },
            online: { $0 != kCGNullDirectDisplay && self.there },
            restore: { self.restored += 1 },
            signal: {
                self.signalsRead += 1
                return self.signal
            },
            gameRuns: { self.playing },
            hdr: { _ in "" },
            uptime: { self.clock },
            wait: {
                self.waited.append($0)
                self.onWait?()
            },
            lookAgain: {
                self.lookedAgain += 1
                self.onLookAgain?()
            },
            dark: { _ in self.asleep })
    }
}

@main
struct TVPictureTest {
    @MainActor static var failures = 0

    @MainActor static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    typealias Mode = TVPicture.Mode

    /// As large as `width` points, drawn with `pixels`.
    nonisolated static func mode(_ width: Int, _ pixels: Int, _ hz: Double, usable: Bool = true) -> Mode {
        Mode(width: width, height: width * 9 / 16, pixelWidth: pixels, pixelHeight: pixels * 9 / 16, hz: hz, usable: usable)
    }

    @MainActor static func main() async {
        ModelWorld.begin()
        choosing()
        await theWay()
        await afterAGame()
        await theQuestion()
        await screensOff()
        await theOpening()
        if failures > 0 { print("\(failures) failed"); exit(1) }
        print("TV picture: all checks passed")
    }

    @MainActor static func choosing() {
        let full = [60, 50, 30, 25, 24].map { mode(1920, 1920, $0) } + [mode(1920, 1920, 120)]
        let sharp60 = mode(1920, 3840, 60), sharp120 = mode(1920, 3840, 120), sharp144 = mode(1920, 3840, 144)

        // The DENON-AVR on 24.12.2026 at 15:52: 4K in the list, but not for the desktop. Nothing to change to.
        let before = full + [60, 50, 30, 25, 24].map { mode(1920, 3840, $0, usable: false) }
            + [Mode(width: 2048, height: 1080, pixelWidth: 4096, pixelHeight: 2160, hz: 60)]
        check(TVPicture.best(before, now: mode(1920, 1920, 60)) == nil, "4K that macOS doesn't offer for the desktop isn't tried")

        // The same at 15:58, once 4K was there.
        let after = full + [60, 50, 30, 25, 24].flatMap { [mode(1920, 3840, $0), mode(3840, 3840, $0)] } + [mode(3360, 6720, 60), mode(2560, 5120, 60)]
        check(TVPicture.best(after, now: mode(1920, 1920, 60)) == sharp60, "1080p at 60 Hz: 4K, as large as before")
        check(TVPicture.best(after, now: mode(1920, 1920, 120)) == sharp60, "1080p at 120 Hz: 4K at 60 Hz, the games' limit is 60 either way")
        check(TVPicture.best(after, now: mode(3840, 3840, 60)) == sharp60, "4K with everything tiny: 4K in the right size")
        check(TVPicture.best(after, now: sharp60) == nil, "there already: nothing")
        check(TVPicture.best(after, now: mode(2560, 5120, 60)) == nil, "sharp at a size the player chose: stays")

        // The Mac at the TV itself.
        let direct = after + [sharp120, sharp144]
        check(TVPicture.best(direct, now: mode(1920, 1920, 60)) == sharp120, "120 Hz before 144: 60 frames share it evenly")
        check(TVPicture.best(direct, now: sharp60) == sharp120, "4K at 60 Hz where 120 is there: 120")
        check(TVPicture.best(direct, now: sharp144) == nil, "the player's 144 Hz stay")
        check(TVPicture.best(after + [sharp144], now: mode(1920, 1920, 60)) == sharp60, "144 without 120: 60 shares evenly, 144 doesn't")
        check(TVPicture.best(full + [mode(1920, 3840, 59.94), sharp60], now: mode(1920, 1920, 60)) == sharp60, "60 before 59.94")

        // Never a picture that runs slower than 60.
        check(TVPicture.best(full + [mode(1920, 3840, 30), mode(1920, 3840, 24)], now: mode(1920, 1920, 60)) == nil, "4K at 30 Hz only: 1080p at 60 stays")
        check(TVPicture.best(full, now: mode(1920, 1920, 60)) == nil, "a TV without 4K: nothing")
        check(TVPicture.best([], now: mode(1920, 1920, 60)) == nil, "no list: nothing")

        // Not seen: the next best, then none.
        check(TVPicture.best(direct, now: mode(1920, 1920, 60), refused: [sharp120.name]) == sharp60, "120 not seen: 60, which shares evenly")
        check(TVPicture.best(after, now: mode(1920, 1920, 60), refused: [sharp60.name]) == nil, "none seen: the old one stays")

        // The same picture, as macOS names it before and after a change.
        check(sharp60.same(as: mode(1920, 3840, 59.94)), "60 and 59.94 Hz are the same picture")
        check(!sharp60.same(as: sharp120) && !sharp60.same(as: mode(1920, 1920, 60)), "another rate or fewer pixels isn't")
        // A receiver that drops the line at the change (seen on 24.12.2026, 10 to 20 seconds).
        check(!TVPicture.givesUp(drops: 0) && !TVPicture.givesUp(drops: 1), "gone once: tried once more")
        check(TVPicture.givesUp(drops: 2), "gone twice: no third time")
        check(TVPicture.answerWithin > 15 && TVPicture.dropsWithin > 20, "both leave a receiver its time")

        // The signal to the TV, as the display driver has it (the DENON-AVR on 24.12.2026).
        func entries(_ id: Int, external: Bool = true) -> [String: Any] {
            func timing(_ id: Int, _ width: Int, _ height: Int, _ hz: Double) -> [String: Any] {
                ["ID": id, "HorizontalAttributes": ["Active": width, "Total": width + 560],
                 "VerticalAttributes": ["Active": height, "PreciseSyncRate": Int(hz * 65536)]]
            }
            return ["external": external, "DPTimingModeId": id,
                    "TimingElements": [timing(210, 1920, 1080, 120), timing(223, 3840, 2160, 60), timing(230, 1920, 1080, 60)]]
        }
        let uhd = TVSignal.read(entries(223)), fast = TVSignal.read(entries(210)), small = TVSignal.read(entries(230))
        check(uhd == TVSignal(id: 223, width: 3840, height: 2160, hz: 60), "the timing in use is found among all")
        check(TVSignal.read(entries(999)) == nil && TVSignal.read(entries(223, external: false)) == nil && TVSignal.read([:]) == nil,
              "a timing that isn't listed, the Mac's own screen, nothing: no signal")
        check(TVSignal.sure(before: uhd, after: uhd, picture: sharp60), "4K before and after: the TV can't go dark, nobody is asked")
        check(!TVSignal.sure(before: fast, after: uhd, picture: sharp60), "1080p at 120 Hz before: asked")
        check(!TVSignal.sure(before: small, after: small, picture: sharp60), "a signal without room for 4K: asked")
        check(!TVSignal.sure(before: uhd, after: uhd, picture: sharp120), "a signal slower than the picture: asked")
        check(!TVSignal.sure(before: nil, after: uhd, picture: sharp60) && !TVSignal.sure(before: uhd, after: nil, picture: sharp60)
              && !TVSignal.sure(before: nil, after: nil, picture: sharp60), "unknown: asked")

        // What is kept, for each TV and picture.
        let defaults = TestDefaults.suite("tv-picture")
        TVSettings.setFullScreen(true, for: "TV A", in: defaults)
        check(!TVSettings.pictureSeen(sharp60.name, "TV A", in: defaults) && TVSettings.refusedPictures("TV A", in: defaults).isEmpty, "not asked yet")
        TVSettings.setPicture(sharp120.name, seen: false, for: "TV A", in: defaults)
        TVSettings.setPicture(sharp60.name, seen: true, for: "TV A", in: defaults)
        check(TVSettings.refusedPictures("TV A", in: defaults) == [sharp120.name], "the one not seen isn't tried again")
        check(TVSettings.pictureSeen(sharp60.name, "TV A", in: defaults), "the one seen isn't asked about again")
        check(TVSettings.refusedPictures("TV B", in: defaults).isEmpty && !TVSettings.pictureSeen(sharp60.name, "TV B", in: defaults), "another TV is asked on its own")
        check(TVSettings.fullScreen("TV A", in: defaults) == true, "the TV's other settings stay")

        check(TVPicture.allowed(defaults), "on without a word from anybody")
        defaults.set(false, forKey: TVPicture.key)
        check(!TVPicture.allowed(defaults), "the hidden way out")
    }

    /// Whatever TVPicture does after a change has happened: its wait is nothing here.
    @MainActor static func afterTheChange() async {
        for _ in 0..<20 { await Task.yield() }
    }

    static let hd = mode(1920, 1920, 60), uhd60 = mode(1920, 3840, 60), uhd120 = mode(1920, 3840, 120), own = mode(2560, 5120, 60)

    /// From the change to the answer and back: what the TV shows at each step, and when the player is asked.
    @MainActor static func theWay() async {
        let defaults = TestDefaults.suite("tv-picture-way")
        defaults.set(true, forKey: ConsoleMode.onKey)
        var asked: [Mode] = [], gone = 0
        TVPicture.onAsk = { asked.append($0) }
        TVPicture.onGone = { gone += 1 }
        var tv = PlayedTV(hd, offers: [hd, uhd60, uhd120])
        var screen: (id: CGDirectDisplayID, key: String) = (7, "Played TV")
        func start(_ key: String, _ played: PlayedTV) {
            TVPicture.newStart()
            (tv, screen, asked, gone) = (played, (7, key), [], 0)
            TVPicture.screens = tv.screens
        }
        func follow(_ on: Bool = true) async {
            defaults.set(on, forKey: ConsoleMode.onKey)
            TVPicture.follow(consoleMode: on, tv: screen, defaults: defaults)
            await afterTheChange()
        }
        func answer(_ seen: Bool, remember: Bool = true) async {
            TVPicture.answered(seen: seen, remember: remember, defaults: defaults)
            await afterTheChange()
        }

        // Chosen, asked, no answer: the old one, the next best, asked about that – and then it rests.
        start("A", PlayedTV(hd, offers: [hd, uhd60, uhd120]))
        await follow()
        check(tv.now == uhd120 && asked == [uhd120] && TVPicture.stands, "console mode: 4K at 120 Hz, and the question (\(tv.now.name), \(asked.count))")
        await answer(false, remember: false)
        check(tv.sets == [uhd120, hd, uhd60] && asked == [uhd120, uhd60], "no answer: back, then 60 Hz, asked: \(tv.sets.map(\.name))")
        await answer(false, remember: false)
        check(tv.now == hd && tv.sets == [uhd120, hd, uhd60, hd] && asked.count == 2, "none again: the old one stays")
        check(TVSettings.refusedPictures("A", in: defaults).isEmpty, "nobody said no, so nothing is kept against the TV")
        await follow(false)
        await follow()
        check(tv.now == hd && asked.count == 2, "until the next start it rests")
        TVPicture.newStart()
        await follow()
        check(tv.now == uhd120, "at the next start it's tried again")

        // Seen: kept, given back with console mode or a quit, and not asked about again.
        start("B", PlayedTV(hd, offers: [hd, uhd60]))
        await follow()
        await answer(true)
        check(tv.now == uhd60 && TVSettings.pictureSeen(uhd60.name, "B", in: defaults), "seen: it stays, and that's kept")
        await follow(false)
        check(tv.now == hd, "console mode off: the old one")
        await follow()
        check(tv.now == uhd60 && asked == [uhd60], "on again: 4K, without a question")
        TVPicture.back("Nightforge quits")
        check(tv.now == hd && tv.restored == 0, "quitting: the old one")
        TVPicture.newStart()
        asked = []
        await follow()
        check(tv.now == uhd60 && asked.isEmpty, "the same TV at the next start: 4K, not asked")

        // "Old Picture": not tried again, not even at the next start.
        start("C", PlayedTV(hd, offers: [hd, uhd60, uhd120]))
        await follow()
        await answer(false)
        check(tv.now == uhd60 && asked == [uhd120, uhd60] && TVSettings.refusedPictures("C", in: defaults) == [uhd120.name], "no to 120: 60 instead")
        await answer(false)
        check(tv.now == hd, "no to 60 too: the old one")
        TVPicture.newStart()
        asked = []
        await follow()
        check(tv.now == hd && asked.isEmpty, "a no is kept")

        // The signal to the TV stays the same: it shows it for certain.
        start("D", PlayedTV(hd, offers: [hd, uhd60]))
        tv.signal = TVSignal(id: 1, width: 3840, height: 2160, hz: 60)
        await follow()
        check(tv.now == uhd60 && asked.isEmpty, "the same signal before and after: no question")
        start("E", PlayedTV(hd, offers: [hd, uhd60]))
        tv.signal = TVSignal(id: 1, width: 3840, height: 2160, hz: 60)
        tv.playing = true
        await follow()
        check(asked == [uhd60] && tv.signalsRead == 1, "a game began meanwhile: the signal isn't read again, so it's asked (\(tv.signalsRead))")

        // The new picture didn't hold, and a game has begun: the next best waits for the game's end.
        start("E2", PlayedTV(hd, offers: [hd, uhd60, uhd120]))
        TVPicture.follow(consoleMode: true, tv: screen, defaults: defaults)
        (tv.now, tv.playing) = (hd, true)  // before the look at whether it held
        await afterTheChange()
        check(tv.sets == [uhd120] && tv.lookedAgain == 1, "no other picture under a game, but it's asked for again: \(tv.sets.map(\.name)), \(tv.lookedAgain)")
        tv.playing = false
        await follow()
        check(tv.now == uhd60 && asked == [uhd60], "after the game: the next best, asked about")

        // The player picks a picture of their own meanwhile: it stays.
        start("F", PlayedTV(hd, offers: [hd, uhd60]))
        await follow()
        await answer(true)
        tv.now = own
        await follow(false)
        check(tv.now == own && tv.sets == [uhd60], "what the player chose isn't taken back")

        // macOS doesn't change it: nothing held, nothing asked.
        start("G", PlayedTV(hd, offers: [hd, uhd60]))
        tv.refuses = true
        await follow()
        check(tv.now == hd && asked.isEmpty && TVPicture.stands, "refused: the old one stays, and nothing waits")

        // Off and on again within the moment a change takes: looked at once more after it.
        start("H", PlayedTV(hd, offers: [hd, uhd60]))
        TVPicture.follow(consoleMode: true, tv: screen, defaults: defaults)
        TVPicture.follow(consoleMode: false, tv: screen, defaults: defaults)
        TVPicture.follow(consoleMode: true, tv: screen, defaults: defaults)
        await afterTheChange()
        check(tv.now == hd && tv.lookedAgain == 1 && asked.isEmpty, "off and on in the change: looked again (\(tv.lookedAgain))")

        // A receiver drops the line at the change, twice: no third time.
        start("I", PlayedTV(hd, offers: [hd, uhd60]))
        for drop in 1...2 {
            TVPicture.follow(consoleMode: true, tv: screen, defaults: defaults)
            tv.there = false  // before the look at whether it held
            await afterTheChange()
            check(gone == drop && asked.isEmpty && TVPicture.busy, "gone right after the change: waited for (\(gone), \(drop))")
            tv.there = true
            tv.now = hd  // back with its own picture, not with Nightforge's
            tv.clock += 5
        }
        await follow()
        check(tv.now == hd && tv.sets.count == 2, "gone twice: not a third time (\(tv.sets.count))")

        // Back with Nightforge's picture, console mode still on: still its to give back.
        start("J", PlayedTV(hd, offers: [hd, uhd60]))
        await follow()
        await answer(true)
        tv.there = false
        TVPicture.screensChanged()
        check(gone == 1, "the TV went")
        tv.clock += 100
        tv.there = true
        await follow()
        check(tv.now == uhd60 && tv.sets == [uhd60], "back with 4K: nothing to change")
        await follow(false)
        check(tv.now == hd, "console mode off: the old one")

        // Console mode off while the TV was away: it comes back with Nightforge's picture, and gives it up.
        for (name, seenAt) in [("K", true), ("L", false)] {
            start(name, PlayedTV(hd, offers: [hd, uhd60]))
            await follow()
            await answer(true)
            tv.there = false
            TVPicture.screensChanged()
            await follow(false)
            tv.there = true
            // With the window on the TV, or somewhere else.
            TVPicture.follow(consoleMode: false, tv: seenAt ? screen : nil, defaults: defaults)
            check(tv.now == hd, "back after console mode ended\(seenAt ? "" : ", the window elsewhere"): the old one, got \(tv.now.name)")
        }

        // Console mode ends just as the TV drops.
        start("M", PlayedTV(hd, offers: [hd, uhd60]))
        await follow()
        await answer(true)
        tv.there = false
        await follow(false)
        tv.there = true
        await follow(false)
        check(tv.now == hd, "off before the loss was noticed: the old one when it's back")

        // The Mac's own answers to a test: nothing is read, nothing changed.
        TVPicture.newStart()
        TVPicture.screens = .mac
        TVPicture.follow(consoleMode: true, tv: (CGMainDisplayID(), "test"), defaults: defaults)
        check(TVPicture.stands && TVPicture.screens.current(CGMainDisplayID()) == nil, "a test program doesn't see the Mac's screens")
        (TVPicture.onAsk, TVPicture.onGone) = (nil, nil)
    }

    /// A game that took the TV for itself leaves the player's own settings: Nightforge's picture comes again, over nobody's choice.
    @MainActor static func afterAGame() async {
        let defaults = TestDefaults.suite("tv-picture-game")
        defaults.set(true, forKey: ConsoleMode.onKey)
        let plain720 = mode(1280, 1280, 60)
        func begin() async -> PlayedTV {
            TVPicture.newStart()
            let tv = PlayedTV(hd, offers: [plain720, hd, uhd60])
            TVPicture.screens = tv.screens
            TVPicture.follow(consoleMode: true, tv: (7, "Game TV"), defaults: defaults)
            await afterTheChange()
            TVPicture.gameBegins()
            tv.playing = true
            return tv
        }
        func end(_ tv: PlayedTV) async {
            tv.playing = false
            TVPicture.gameEnded()
            await afterTheChange()
        }
        var tv = await begin()
        check(tv.now == uhd60 && tv.sets == [uhd60], "4K as the game begins")
        tv.now = hd
        await end(tv)
        check(tv.now == uhd60 && tv.sets == [uhd60, uhd60], "the game left 1080p: 4K again (\(tv.now.name))")
        TVPicture.back("console mode is off")
        check(tv.now == hd, "and back to the player's own with console mode")

        tv = await begin()
        await end(tv)
        check(tv.sets == [uhd60], "a game that left it alone: nothing is set")

        tv = await begin()
        tv.now = plain720
        await end(tv)
        check(tv.now == plain720 && tv.sets == [uhd60], "another picture than the one before: somebody's choice, it stays")

        // macOS takes the picture back only as the last process goes.
        tv = await begin()
        let late = tv
        late.onWait = { late.now = hd }
        await end(late)
        check(late.now == uhd60 && late.sets == [uhd60, uhd60], "a moment after the game: seen with the second look (\(late.now.name))")

        tv = await begin()
        await end(tv)
        tv.now = hd
        TVPicture.gameBegins()  // the player's own by the time the next game begins
        tv.playing = true
        await end(tv)
        check(tv.now == hd && tv.sets == [uhd60], "chosen in System Settings before the game: it stays")

        tv = await begin()
        tv.now = hd
        tv.there = false
        await end(tv)
        check(tv.sets == [uhd60], "the TV went with the game: nothing is set")

        tv = await begin()
        tv.now = hd
        TVPicture.gameEnded()  // "Restart Game": the next one plays already
        await afterTheChange()
        check(tv.now == hd && tv.sets == [uhd60], "not under a game that runs")
        TVPicture.gameBegins()
        await end(tv)
        check(tv.now == uhd60 && tv.sets == [uhd60, uhd60], "but after the one it was started again for (\(tv.now.name))")

        tv = await begin()
        tv.now = hd
        TVPicture.gameBegins()  // "Restart Game", or another way after a start that failed: no end in between
        await end(tv)
        check(tv.now == uhd60 && tv.sets == [uhd60, uhd60], "what the first run left isn't the player's choice (\(tv.now.name))")

        // The next game starts within the moment the end takes.
        tv = await begin()
        let next = tv
        next.now = plain720
        next.playing = false
        next.onWait = {
            next.onWait = nil
            next.now = hd
            TVPicture.gameBegins()
            next.playing = true
        }
        TVPicture.gameEnded()
        await afterTheChange()
        check(next.now == hd && next.sets == [uhd60], "a start right after an end: nothing under it")
        await end(next)
        check(next.now == uhd60 && next.sets == [uhd60, uhd60], "… and after it 4K again (\(next.now.name))")

        // Nightforge came back as the window went, the last process a minute later.
        tv = await begin()
        await end(tv)
        tv.now = hd
        TVPicture.restEnded()
        await afterTheChange()
        check(tv.now == uhd60 && tv.sets == [uhd60, uhd60], "the rest of a game ended in the background (\(tv.now.name))")
        tv.now = hd
        TVPicture.restEnded()
        TVPicture.gameEnded()
        await afterTheChange()
        check(tv.now == hd && tv.sets == [uhd60, uhd60], "once per game: what comes later is the player's")
        TVPicture.newStart()
    }

    /// The question the model asks: a quit that closes it is no answer.
    @MainActor static func theQuestion() async {
        TVPicture.newStart()
        let model = LibraryModel()
        model.watchTVs()  // as the app does: the question is the model's
        let tv = PlayedTV(hd, offers: [hd, uhd60])
        TVPicture.screens = tv.screens
        let key = "Question TV", store = UserDefaults.standard
        func ask() async {
            TVPicture.newStart()
            TVPicture.screens = tv.screens
            tv.now = hd
            store.set(true, forKey: ConsoleMode.onKey)
            TVPicture.follow(consoleMode: true, tv: (7, key), defaults: store)
            await afterTheChange()
        }
        await ask()
        check(model.pictureCountdown != nil && tv.now == uhd60, "the question is on its way")
        model.asksForPicture = true  // it stands (its wait for Nightforge in front doesn't end in a test)
        model.opensAfterPicture = true  // it held up the opening
        model.closeAllSheets()
        check(model.pictureCountdown == nil && !model.asksForPicture, "a quit closes it")
        check(!model.opensAfterPicture, "… and the opening it held up: not after another question, if the quit doesn't go through")
        check(!TVSettings.pictureSeen(uhd60.name, key) && TVSettings.refusedPictures(key).isEmpty, "and is no answer: nothing kept")
        check(tv.now == hd, "the old picture back")
        await ask()
        model.pictureAnswered(true)
        check(TVSettings.pictureSeen(uhd60.name, key) && tv.now == uhd60, "Yes is kept")
        await ask()
        check(model.pictureCountdown == nil, "and not asked again")
        store.removeObject(forKey: ConsoleMode.onKey)
        TVPicture.back("the test is over")
    }

    /// The rule, and the picture's way: nothing is changed or asked while the screens are off, and a change macOS refuses on a
    /// screen that's on is tried once more, not again.
    @MainActor static func screensOff() async {
        var waiting = WaitsForScreens()
        let now = (waiting.pictureAsked(dark: false), waiting.openingAsked(dark: false))
        check(now == (true, true) && !waiting.waits, "screens on: at once")
        let off = (waiting.pictureAsked(dark: true), waiting.openingAsked(dark: true))
        check(off == (false, false) && waiting.waits, "screens off: both wait")
        var due = waiting.woke(dark: true, consoleMode: true)
        check(due == (false, false) && waiting.waits, "still off: it keeps waiting")
        due = waiting.woke(dark: false, consoleMode: true)
        check(due == (true, true) && !waiting.waits, "on: the picture and the opening")
        due = waiting.woke(dark: false, consoleMode: true)
        check(due == (false, false), "a second waking: nothing")
        _ = (waiting.pictureAsked(dark: true), waiting.openingAsked(dark: true))
        waiting.gameBegan()
        due = waiting.woke(dark: false, consoleMode: true)
        check(due == (true, false), "a game began: no opening, the picture follows it")
        _ = (waiting.pictureAsked(dark: true), waiting.openingAsked(dark: true))
        due = waiting.woke(dark: false, consoleMode: false)
        check(due == (false, false) && !waiting.waits, "console mode off meanwhile: neither")

        let defaults = TestDefaults.suite("tv-picture-dark")
        var asked: [Mode] = []
        TVPicture.onAsk = { asked.append($0) }
        let screen: (id: CGDirectDisplayID, key: String) = (7, "Dark TV")
        var tv = PlayedTV(hd, offers: [hd, uhd60])
        func start(_ played: PlayedTV) {
            TVPicture.newStart()
            GameDisplay.unseen = WaitsForScreens()
            (tv, asked) = (played, [])
            TVPicture.screens = tv.screens
        }
        func look(_ on: Bool = true) {
            defaults.set(on, forKey: ConsoleMode.onKey)
            TVPicture.follow(consoleMode: on, tv: screen, defaults: defaults)
        }
        func follow(_ on: Bool = true) async {
            look(on)
            await afterTheChange()
        }

        // Installed at night: no change into the dark, the same as at a start once the screens are on.
        start(PlayedTV(hd, offers: [hd, uhd60]))
        tv.asleep = true
        await follow()
        check(tv.attempts == 0 && tv.signalsRead == 0 && asked.isEmpty && GameDisplay.unseen.waits, "screens off: nothing tried, it waits")
        tv.asleep = false
        check(GameDisplay.unseen.woke(dark: false, consoleMode: true).picture, "due once they're on")
        await follow()
        check(tv.now == uhd60 && asked == [uhd60], "4K and the question")
        tv.asleep = true
        await follow()
        check(!GameDisplay.unseen.waits && tv.attempts == 1, "a picture that stands waits for nothing")

        // Refused with the screens on: once more after a moment, then quiet until the next start.
        start(PlayedTV(hd, offers: [hd, uhd60]))
        tv.refuses = true
        tv.onLookAgain = { look() }
        look()
        check(!TVPicture.stands, "the opening waits for the second try")
        await afterTheChange()
        check(tv.attempts == 2 && tv.waited == [TVPicture.triesAgain] && TVPicture.stands, "refused: once more (\(tv.attempts), \(tv.waited))")
        await follow(false)
        await follow()
        check(tv.attempts == 2 && tv.lookedAgain == 1, "then not again (\(tv.attempts))")
        TVPicture.connected()
        await follow()
        check(tv.attempts == 4, "until a TV is connected (\(tv.attempts))")
        await follow()
        TVPicture.newStart()
        await follow()
        check(tv.attempts == 6, "or the next start (\(tv.attempts))")

        // Refused once, taken the second time.
        start(PlayedTV(hd, offers: [hd, uhd60]))
        tv.refuses = true
        tv.onLookAgain = {
            tv.refuses = false
            look()
        }
        await follow()
        check(tv.now == uhd60 && tv.attempts == 2 && asked == [uhd60], "the second try stands (\(tv.now.name))")
    }

    /// The opening, asked for with the screens off, plays once when they're on – not after a game, not without console mode.
    @MainActor static func theOpening() async {
        // Set up and signed in, so no first start stands in front.
        let config = Engine.steamRoot.appendingPathComponent("config", isDirectory: true)
        try? FileManager.default.createDirectory(at: config, withIntermediateDirectories: true)
        try? "\"users\" { \"1\" { \"AccountName\" \"someone\" } }"
            .write(to: config.appendingPathComponent("loginusers.vdf"), atomically: true, encoding: .utf8)
        UserDefaults.standard.set(true, forKey: ConsoleMode.onKey)
        let model = LibraryModel()
        model.watchTVs()
        check(model.consoleMode && !model.showsFirstStart, "a set-up Mac in console mode")
        let tv = PlayedTV(hd, offers: [hd])
        TVPicture.screens = tv.screens
        GameDisplay.unseen = WaitsForScreens()
        let opening = ConsoleOpening.shared
        func woke(asleep: Bool = false) async {
            tv.asleep = asleep
            GameDisplay.screensWoke()
            await afterTheChange()
        }
        func askedInTheDark() {
            tv.asleep = true
            model.openConsole(atStart: true)
        }

        askedInTheDark()
        check(opening.phase == .none && GameDisplay.unseen.waits, "screens off: no opening into the dark")
        await woke(asleep: true)
        check(opening.phase == .none && GameDisplay.unseen.waits, "still off: it keeps waiting")
        await woke()
        check(opening.phase == .showing && !GameDisplay.unseen.waits, "on: it plays")
        opening.skip()
        await woke()
        check(opening.phase == .none, "a second waking: not again")

        askedInTheDark()
        GameDisplay.unseen.gameBegan()
        await woke()
        check(opening.phase == .none, "a game began meanwhile: none")

        askedInTheDark()
        UserDefaults.standard.set(false, forKey: ConsoleMode.onKey)
        await woke()
        check(opening.phase == .none && !GameDisplay.unseen.waits, "console mode off meanwhile: none")
    }
}
