// Checks which picture console mode chooses on a TV (TVPicture.best), what it keeps of the player's answers, and the way
// through it from the change to the question and back, on a TV that's only played (TVPicture.screens) – no screen is read
// or changed: tests/TVPictureTest/run.sh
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
            wait: {},
            lookAgain: { self.lookedAgain += 1 })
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
        await theQuestion()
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
        model.closeAllSheets()
        check(model.pictureCountdown == nil && !model.asksForPicture, "a quit closes it")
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
}
