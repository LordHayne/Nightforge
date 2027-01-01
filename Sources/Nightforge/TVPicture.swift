import AppKit

/// The best picture the TV can show, in console mode (Thomas at his new TV, 24.12.2026: he didn't find where macOS keeps a
/// TV's resolution, and played at 1080p although 4K was there). Nightforge chooses it by itself: 4K that looks like
/// 1920 × 1080, so MetalFX has the TV's own pixels to scale up to and texts are sharp.
///
/// It comes back by itself, whatever happens: the change is made for Nightforge's lifetime only (`forAppOnly`), so macOS
/// takes it back when Nightforge quits or crashes, and the player's own setting is never written over. Nightforge gives it
/// back when console mode ends.
///
/// When the signal to the TV stays the same, it shows the new picture for certain (TVSignal). Otherwise no program can see
/// whether it does: once for each TV and picture the player is asked (`onAsk`), and without an answer the old one is back
/// until the next start. Nothing here goes by the size or the name the TV gives: a
/// receiver in between tells its own (a DENON-AVR said 55 inches for a TV of 65). HDR, the colour format and its range stay
/// as macOS has them: there is no public call for them, and its list has every mode once, whatever the colours.
@MainActor
enum TVPicture {
    /// A picture mode as macOS lists it: the page's size in points, the picture's own in pixels.
    struct Mode: Equatable {
        var width: Int, height: Int
        var pixelWidth: Int, pixelHeight: Int
        var hz: Double
        /// macOS offers it for the desktop. What it lists besides may not reach the TV.
        var usable = true

        /// Names it for the player's answer (TVSettings) and the log.
        var name: String { "\(pixelWidth)×\(pixelHeight) at \(Int(hz.rounded())) Hz" }

        /// The same picture, whatever macOS says of its rate after the comma.
        func same(as other: Mode) -> Bool {
            width == other.width && height == other.height && pixelWidth == other.pixelWidth && pixelHeight == other.pixelHeight
                && abs(hz - other.hz) < 0.5
        }
    }

    /// A mode as a screen has it or can take it; `handle` is what macOS sets (nil for a test's TV).
    struct Setting {
        var mode: Mode
        var handle: CGDisplayMode?
    }

    /// What the flow asks of the Mac. A test plays a TV instead (`screens`): no screen is read or changed there
    /// (tests/TVPictureTest).
    struct Screens {
        var current: @MainActor (CGDirectDisplayID) -> Setting?
        var all: @MainActor (CGDirectDisplayID) -> [Setting]
        var set: @MainActor (CGDirectDisplayID, Setting) -> Bool
        var online: @MainActor (CGDirectDisplayID) -> Bool
        /// The player's own display settings, when the one before can't be set.
        var restore: @MainActor () -> Void
        var signal: @MainActor () -> TVSignal?
        var gameRuns: @MainActor () -> Bool
        /// For the log.
        var hdr: @MainActor (CGDirectDisplayID) -> String
        var uptime: @MainActor () -> TimeInterval
        /// The time the TV has for the change (`settles`), and before a change macOS refused is tried once more.
        var wait: @MainActor (TimeInterval) async -> Void
        /// Console mode was off and on again while the TV changed, or macOS refused the change: looked at once more.
        var lookAgain: @MainActor () -> Void
        /// Nobody can see it: no screen is on, this one isn't, or the lock screen is up.
        var dark: @MainActor (CGDirectDisplayID?) -> Bool
    }
    static var screens = Screens.mac

    /// Always on, without a row in Settings (Heinzel for Thomas, 24.12.2026: few menu items, no option where Nightforge can
    /// choose). `defaults write … console.tvPicture -bool false` is the hidden way out.
    nonisolated static let key = "console.tvPicture"
    nonisolated static func allowed(_ defaults: UserDefaults = .standard) -> Bool { defaults.object(forKey: key) as? Bool ?? true }

    /// The mode to change to, nil when the TV has the best one already or none that is better. 4K at the size of 1920 × 1080,
    /// at 60 Hz or more; 120 Hz goes before 144, as 60 frames share it evenly. The page keeps its size, so nothing moves.
    /// A sharp picture at another size is the player's own choice and stays.
    nonisolated static func best(_ modes: [Mode], now: Mode, refused: Set<String> = []) -> Mode? {
        func rank(_ mode: Mode) -> (Int, Double) { (Int(mode.hz.rounded()) % 60 == 0 ? 1 : 0, mode.hz) }
        let sharp = modes.filter {
            $0.usable && $0.width == 1920 && $0.height == 1080 && $0.pixelWidth == 3840 && $0.pixelHeight == 2160 && $0.hz >= 59
                && !refused.contains($0.name)
        }
        guard let top = sharp.max(by: { rank($0) < rank($1) }) else { return nil }
        guard now.pixelWidth > now.width else { return top }
        return now.width == top.width && now.pixelWidth == top.pixelWidth && top.hz > now.hz + 1 ? top : nil
    }

    /// How long the TV has for the change before the page's opening plays, and before the first look whether it held.
    nonisolated static let settles: TimeInterval = 2
    /// A change macOS refused is tried once more this much later, then not again before a TV is connected or the next start.
    nonisolated static let triesAgain: TimeInterval = 5
    /// How long the question stands before the old picture is back: a receiver takes its time, too.
    nonisolated static let answerWithin = 20
    /// A TV gone this soon after a change went because of it. After the second time that picture rests until the next start,
    /// or a receiver that drops the line at every change would have Nightforge change it for ever.
    nonisolated static let dropsWithin: TimeInterval = 30
    nonisolated static func givesUp(drops: Int) -> Bool { drops >= 2 }
    /// How often the question waits half a second for a free moment.
    nonisolated static let looks = 120

    private struct Held {
        let display: CGDirectDisplayID
        let tv: String
        let mode: Mode
        let before: Setting
        var since: TimeInterval
    }
    private static var held: Held?
    /// The TV went with Nightforge's picture on it: it may come back with it.
    private static var gone: Held?
    private static var goneAt = -TimeInterval.infinity
    /// Until the next start: the pictures that brought no answer, or didn't hold, for each TV, and how often each took the TV away.
    private static var resting: [String: Set<String>] = [:]
    private static var drops: [String: Int] = [:]
    /// How often macOS refused each TV's change on a screen that was on.
    private static var refusals: [String: Int] = [:]
    private static var changing = false
    /// Console mode was off and on again within the moment a change takes: looked at once more after it.
    private static var again = false
    private static var looked = false
    /// Nightforge's picture stood on the TV as the game began. Until the look after its end is done (`gameEnded`).
    private static var stoodAtStart = false
    /// Which game's begin or end was the last one: an end's second look is over once another game has begun.
    private static var round = 0
    /// The last game is over and was looked after, but some of its processes may still be ending (`restEnded`).
    private static var restMayEnd = false

    /// The picture stands: the opening may play. Not before the first look at the start (GameDisplay.follow), when the
    /// window is where it will be.
    static var stands: Bool { looked && !busy }
    /// The TV is changing its picture, or went over it and hasn't come back yet.
    static var busy: Bool {
        changing || gone.map { goneAt - $0.since < dropsWithin && screens.uptime() - goneAt < ScreenSteady.returns($0.tv) } == true
    }
    /// Asks the player, set by the model (ConsoleTV).
    static var onAsk: (@MainActor (Mode) -> Void)?
    /// The TV went while the player was asked.
    static var onGone: (@MainActor () -> Void)?

    /// Console mode begins or ends, Nightforge starts in it, or a TV is connected during it. Never while a game runs, and
    /// not at every change of the screens: a mode the player picks in System Settings meanwhile stays.
    static func follow(consoleMode: Bool, tv: (id: CGDirectDisplayID, key: String)?, defaults: UserDefaults = .standard) {
        defer { looked = true }
        let on = consoleMode && allowed(defaults)
        // Nobody to see it: nothing is changed or asked, and it's still open once the screens are on (GameDisplay.screensWoke).
        if on, held == nil, !GameDisplay.unseen.pictureAsked(dark: screens.dark(tv?.id)) {
            return GameLog.note("TV picture: the screens are off, it waits for them")
        }
        // The TV went with Nightforge's picture and is back with it: still Nightforge's to take back, also when console mode
        // ended while it was away – Nightforge's window needn't be on it then.
        if held == nil, !changing, let gone {
            let display = tv.map { $0.key == gone.tv ? $0.id : kCGNullDirectDisplay } ?? (on ? kCGNullDirectDisplay : gone.display)
            if screens.online(display), screens.current(display)?.mode.same(as: gone.mode) == true {
                self.gone = nil
                held = Held(display: display, tv: gone.tv, mode: gone.mode, before: gone.before, since: screens.uptime())
                GameLog.note("TV picture: \(gone.mode.name) is back with the TV")
                if on {
                    if !TVSettings.pictureSeen(gone.mode.name, gone.tv, in: defaults) { onAsk?(gone.mode) }
                    return
                }
            }
        }
        guard on else { return back("console mode is off") }
        guard held == nil else { return }
        guard !changing else {
            again = true
            return
        }
        guard let tv, let now = screens.current(tv.id) else { return }
        gone = nil
        guard refusals[tv.key, default: 0] < 2 else { return }
        let modes = screens.all(tv.id)
        let refused = TVSettings.refusedPictures(tv.key, in: defaults).union(resting[tv.key] ?? [])
        guard let best = best(modes.map(\.mode), now: now.mode, refused: refused),
              let wanted = modes.first(where: { $0.mode == best })
        else {
            return GameLog.note("TV picture: \(now.mode.name)\(now.mode.pixelWidth > now.mode.width ? ", sharp," : "") stays, "
                                + "\(refused.isEmpty ? "macOS offers nothing better" : "not again: \(refused.sorted().joined(separator: ", "))")\(screens.hdr(tv.id))")
        }
        changing = true
        let asked = screens.uptime(), signal = screens.signal()
        guard screens.set(tv.id, wanted) else {
            refusals[tv.key, default: 0] += 1
            let once = refusals[tv.key] == 1
            GameLog.note("TV picture: \(now.mode.name) stays, macOS didn't change it to \(best.name), "
                         + (once ? "once more in a moment" : "not again until it's connected anew"))
            changing = once  // the opening waits for it, and whoever asks meanwhile
            if once {
                Task {
                    await screens.wait(triesAgain)
                    (changing, again) = (false, false)
                    screens.lookAgain()
                }
            }
            return
        }
        refusals[tv.key] = nil
        held = Held(display: tv.id, tv: tv.key, mode: best, before: now, since: asked)
        GameLog.note("TV picture: \(best.name) for console mode, before \(now.mode.name)\(screens.hdr(tv.id))")
        Task {
            await screens.wait(settles)
            changing = false
            guard let held else {
                if again { screens.lookAgain() }
                again = false
                return
            }
            again = false
            guard screens.online(held.display) else { return lost(held) }
            if !isOurs(held) { return answered(seen: false, remember: false, defaults: defaults) }
            // Reading the signal holds a game's picture up for a moment (God of War, 24.12.2026): not once one has begun.
            let after = screens.gameRuns() ? nil : screens.signal(), sure = TVSignal.sure(before: signal, after: after, picture: best)
            GameLog.note("TV picture: \(best.name) stands\(screens.hdr(held.display)), the signal \(sure ? "is the same as before" : "was \(signal?.name ?? "unknown"), is \(after?.name ?? "unknown")")")
            if sure { ScreenSteady.sameSignal(held.display, since: held.since) }
            if !sure, !TVSettings.pictureSeen(best.name, held.tv, in: defaults) { onAsk?(best) }
        }
    }

    /// What the player said, or didn't in time. `remember`: false without a clear no – asked again after the next start, or who
    /// was in the kitchen would never get 4K. After a no the next best comes.
    static func answered(seen: Bool, remember: Bool = true, defaults: UserDefaults = .standard) {
        guard let held else { return }
        if seen { ScreenSteady.seen(held.display) }
        if seen || remember {
            TVSettings.setPicture(held.mode.name, seen: seen, for: held.tv, in: defaults)
        } else {
            resting[held.tv, default: []].insert(held.mode.name)
        }
        guard !seen else { return }
        let tv = (id: held.display, key: held.tv)
        back(remember ? "the player wants it" : "nobody said they see the new one")
        // A game began while the change settled: the next best waits for its end (GameDisplay.followPicture), not under it.
        guard !screens.gameRuns() else { return screens.lookAgain() }
        follow(consoleMode: ConsoleMode.isOn(defaults), tv: tv, defaults: defaults)
    }

    /// A game begins: whether the picture is Nightforge's. One the player chose over it by then stays after the game, too.
    /// With a game before it that nobody has looked after yet ("Restart Game", another way after a start that failed, a start
    /// right after an end) the picture may be what that one left: then it's as it stood for that one.
    static func gameBegins() {
        stoodAtStart = stoodAtStart || held.map(isOurs) ?? false
        restMayEnd = false
        round += 1
    }

    /// The game has ended. One with a full screen of its own can leave the TV on the player's own settings (Dishonored 2 on
    /// 1.1.2027: 4K before it, 1080p from then on, and Nightforge never looked again). macOS puts them back as the game's last
    /// process goes, which can be a moment later: so once now and once after `settles`.
    static func gameEnded() { lookAfter(rest: false) }

    private static func lookAfter(rest: Bool) {
        guard stoodAtStart else { return }
        round += 1
        let mine = round
        Task {
            if !bringBack() {
                await screens.wait(settles)
                guard mine == round else { return }
                _ = bringBack()
            }
            // Under a game that plays nothing is set: its own end looks after it.
            guard mine == round, !screens.gameRuns() else { return }
            (stoodAtStart, restMayEnd) = (false, !rest)  // the rest ends once
        }
    }

    /// The last processes of a game have gone, Nightforge being back since its window went (GameStage.endsInBackground): that's
    /// when macOS puts the player's own settings back.
    static func restEnded() {
        if restMayEnd { stoodAtStart = true }
        restMayEnd = false
        lookAfter(rest: true)
    }

    /// Nightforge's picture again where the TV shows the one from before it. Another one is the player's choice meanwhile.
    private static func bringBack() -> Bool {
        guard let held, !changing, !screens.gameRuns(), screens.online(held.display),
              let now = screens.current(held.display), !now.mode.same(as: held.mode), now.mode.same(as: held.before.mode),
              let wanted = screens.all(held.display).first(where: { $0.mode.same(as: held.mode) })
        else { return false }
        let worked = screens.set(held.display, wanted)
        GameLog.note("TV picture: \(held.mode.name) again, the game had left \(now.mode.name)\(worked ? "" : " – macOS didn't change it")")
        return worked
    }

    /// The TV went with Nightforge's picture on it.
    private static func lost(_ held: Held) {
        self.held = nil
        gone = held
        goneAt = screens.uptime()
        let soon = screens.uptime() - held.since < dropsWithin
        let name = held.tv + " " + held.mode.name
        if soon { drops[name, default: 0] += 1 }
        if givesUp(drops: drops[name] ?? 0) { resting[held.tv, default: []].insert(held.mode.name) }
        GameLog.note("TV picture: the TV went\(soon ? " right after the change to" : " with") \(held.mode.name)"
                     + (givesUp(drops: drops[name] ?? 0) ? ", not again until the next start" : ""))
        onGone?()
    }

    /// A TV or monitor was connected: what macOS refused may work now. Else one bad moment at the start kept a whole evening
    /// on the old picture.
    static func connected() { refusals = [:] }

    /// The screens there are now: a TV that went took its picture along.
    static func screensChanged() {
        if let held, !changing, !screens.online(held.display) { lost(held) }
    }

    /// The old picture – unless the player has chosen another meanwhile. A TV that's away just now keeps it for `follow`.
    static func back(_ why: String) {
        guard let held else { return }
        self.held = nil
        guard screens.online(held.display) else {
            gone = held
            return
        }
        guard isOurs(held) else { return }
        let worked = screens.set(held.display, held.before)
        if !worked { screens.restore() }
        GameLog.note("TV picture: \(held.before.mode.name) again (\(why))\(worked ? "" : ", through the player's display settings")")
    }

    /// As at the next start: what rests until then is tried again (tests).
    static func newStart() {
        held = nil
        gone = nil
        goneAt = -.infinity
        (resting, drops, refusals) = ([:], [:], [:])
        (changing, again, looked, stoodAtStart, restMayEnd) = (false, false, false, false, false)
    }

    private static func isOurs(_ held: Held) -> Bool { screens.current(held.display)?.mode.same(as: held.mode) ?? false }
}

extension TVPicture.Screens {
    /// The Mac's screens. A test program's answers are empty: the screen isn't a test's (TestGuard).
    static let mac = Self(
        current: { TestGuard.testProgram ? nil : CGDisplayCopyDisplayMode($0).map(setting) },
        all: { TestGuard.testProgram ? [] : modes($0) },
        set: { !TestGuard.testProgram && change($0, to: $1) },
        online: { !TestGuard.testProgram && CGDisplayIsOnline($0) != 0 },
        restore: { if !TestGuard.testProgram { CGRestorePermanentDisplayConfiguration() } },
        signal: { TestGuard.testProgram ? nil : TVSignal.now() },
        gameRuns: { GameDisplay.gameRuns },
        hdr: hdrNote,
        uptime: { ProcessInfo.processInfo.systemUptime },
        wait: { try? await Task.sleep(for: .seconds($0)) },
        lookAgain: { GameDisplay.followPicture() },
        dark: { !TestGuard.testProgram && (GameDisplay.screenLocked || allAsleep($0)) })

    /// Display sleep: macOS has no screen that's on then (the Wine session of 25.12.2026 began with none), or this one isn't.
    @MainActor private static func allAsleep(_ display: CGDirectDisplayID?) -> Bool {
        if let display, CGDisplayIsAsleep(display) != 0 { return true }
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(16, &ids, &count) == .success else { return false }
        return ids.prefix(Int(count)).allSatisfy { CGDisplayIsAsleep($0) != 0 }
    }

    /// For the log: whether macOS runs the screen in HDR, which makes an ordinary page look paler on many TVs.
    @MainActor private static func hdrNote(_ display: CGDirectDisplayID) -> String {
        guard let screen = NSScreen.screens.first(where: { GameDisplay.id($0) == display }) else { return "" }
        return screen.maximumPotentialExtendedDynamicRangeColorComponentValue > 1 ? ", HDR on in macOS" : ", HDR off in macOS"
    }

    @MainActor private static func change(_ display: CGDirectDisplayID, to setting: TVPicture.Setting) -> Bool {
        guard let mode = setting.handle else { return false }
        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success, let config else { return false }
        guard CGConfigureDisplayWithDisplayMode(config, display, mode, nil) == .success else {
            CGCancelDisplayConfiguration(config)
            return false
        }
        return CGCompleteDisplayConfiguration(config, .forAppOnly) == .success
    }

    /// Every mode of the screen, the sharp ones too: without the option macOS leaves out what looks like a size it already has.
    @MainActor private static func modes(_ display: CGDirectDisplayID) -> [TVPicture.Setting] {
        let options = [kCGDisplayShowDuplicateLowResolutionModes as String: true] as CFDictionary
        return (CGDisplayCopyAllDisplayModes(display, options) as? [CGDisplayMode] ?? []).map(setting)
    }

    @MainActor private static func setting(_ mode: CGDisplayMode) -> TVPicture.Setting {
        TVPicture.Setting(mode: TVPicture.Mode(width: mode.width, height: mode.height, pixelWidth: mode.pixelWidth,
                                               pixelHeight: mode.pixelHeight, hz: mode.refreshRate, usable: mode.isUsableForDesktopGUI()),
                          handle: mode)
    }
}
