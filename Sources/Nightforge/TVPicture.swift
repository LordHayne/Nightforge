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
        let before: CGDisplayMode
        var since = ProcessInfo.processInfo.systemUptime
    }
    private static var held: Held?
    /// The TV went with Nightforge's picture on it: it may come back with it.
    private static var gone: Held?
    private static var goneAt = -TimeInterval.infinity
    /// Until the next start: the pictures that brought no answer, or didn't hold, for each TV, and how often each took the TV away.
    private static var resting: [String: Set<String>] = [:]
    private static var drops: [String: Int] = [:]
    private static var changing = false
    /// Console mode was off and on again within the moment a change takes: looked at once more after it.
    private static var again = false
    private static var looked = false

    /// The picture stands: the opening may play. Not before the first look at the start (GameDisplay.follow), when the
    /// window is where it will be.
    static var stands: Bool { looked && !busy }
    /// The TV is changing its picture, or went over it and hasn't come back yet.
    static var busy: Bool {
        changing || gone.map { goneAt - $0.since < dropsWithin && ProcessInfo.processInfo.systemUptime - goneAt < ScreenSteady.returns($0.tv) } == true
    }
    /// Asks the player, set by the model (ConsoleTV).
    static var onAsk: (@MainActor (Mode) -> Void)?
    /// The TV went while the player was asked.
    static var onGone: (@MainActor () -> Void)?

    /// Console mode begins or ends, Nightforge starts in it, or a TV is connected during it. Never while a game runs, and
    /// not at every change of the screens: a mode the player picks in System Settings meanwhile stays.
    static func follow(consoleMode: Bool, tv: (id: CGDirectDisplayID, key: String)?, defaults: UserDefaults = .standard) {
        defer { looked = true }
        guard !TestGuard.testProgram else { return }
        guard consoleMode, allowed(defaults) else { return back("console mode is off") }
        guard held == nil else { return }
        guard !changing else {
            again = true
            return
        }
        guard let tv, let now = CGDisplayCopyDisplayMode(tv.id) else { return }
        if let gone, gone.tv == tv.key, mode(now).same(as: gone.mode) {
            // Back with Nightforge's picture: still Nightforge's to take back.
            self.gone = nil
            held = Held(display: tv.id, tv: tv.key, mode: gone.mode, before: gone.before)
            GameLog.note("TV picture: \(gone.mode.name) is back with the TV")
            if !TVSettings.pictureSeen(gone.mode.name, tv.key, in: defaults) { onAsk?(gone.mode) }
            return
        }
        gone = nil
        let modes = all(tv.id)
        let refused = TVSettings.refusedPictures(tv.key, in: defaults).union(resting[tv.key] ?? [])
        guard let best = best(modes.map(mode), now: mode(now), refused: refused),
              let wanted = modes.first(where: { mode($0) == best })
        else {
            return GameLog.note("TV picture: \(mode(now).name)\(mode(now).pixelWidth > mode(now).width ? ", sharp," : "") stays, "
                                + "\(refused.isEmpty ? "macOS offers nothing better" : "not again: \(refused.sorted().joined(separator: ", "))")\(hdr(tv.id))")
        }
        changing = true
        let asked = ProcessInfo.processInfo.systemUptime, signal = TVSignal.now()
        guard set(tv.id, wanted) else {
            changing = false
            return GameLog.note("TV picture: \(mode(now).name) stays, macOS didn't change it to \(best.name)")
        }
        held = Held(display: tv.id, tv: tv.key, mode: best, before: now, since: asked)
        GameLog.note("TV picture: \(best.name) for console mode, before \(mode(now).name)\(hdr(tv.id))")
        Task {
            try? await Task.sleep(for: .seconds(settles))
            changing = false
            guard let held else {
                if again { GameDisplay.followPicture() }
                again = false
                return
            }
            again = false
            guard CGDisplayIsOnline(held.display) != 0 else { return lost(held) }
            if !isOurs(held) { return answered(seen: false, remember: false) }
            // Reading the signal holds a game's picture up for a moment (God of War, 24.12.2026): not once one has begun.
            let after = GameDisplay.gameRuns ? nil : TVSignal.now(), sure = TVSignal.sure(before: signal, after: after, picture: best)
            GameLog.note("TV picture: \(best.name) stands\(hdr(held.display)), the signal \(sure ? "is the same as before" : "was \(signal?.name ?? "unknown"), is \(after?.name ?? "unknown")")")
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
        follow(consoleMode: ConsoleMode.isOn(defaults), tv: tv, defaults: defaults)
    }

    /// The TV went with Nightforge's picture on it.
    private static func lost(_ held: Held) {
        self.held = nil
        gone = held
        goneAt = ProcessInfo.processInfo.systemUptime
        let soon = ProcessInfo.processInfo.systemUptime - held.since < dropsWithin
        let name = held.tv + " " + held.mode.name
        if soon { drops[name, default: 0] += 1 }
        if givesUp(drops: drops[name] ?? 0) { resting[held.tv, default: []].insert(held.mode.name) }
        GameLog.note("TV picture: the TV went\(soon ? " right after the change to" : " with") \(held.mode.name)"
                     + (givesUp(drops: drops[name] ?? 0) ? ", not again until the next start" : ""))
        onGone?()
    }

    /// The screens there are now: a TV that went took its picture along.
    static func screensChanged() {
        if let held, !changing, CGDisplayIsOnline(held.display) == 0 { lost(held) }
    }

    /// The old picture – unless the player has chosen another meanwhile.
    static func back(_ why: String) {
        guard let held else { return }
        self.held = nil
        guard CGDisplayIsOnline(held.display) != 0, isOurs(held) else { return }
        let worked = set(held.display, held.before)
        if !worked { CGRestorePermanentDisplayConfiguration() }
        GameLog.note("TV picture: \(mode(held.before).name) again (\(why))\(worked ? "" : ", through the player's display settings")")
    }

    private static func isOurs(_ held: Held) -> Bool { CGDisplayCopyDisplayMode(held.display).map { mode($0).same(as: held.mode) } ?? false }

    /// For the log: whether macOS runs the screen in HDR, which makes an ordinary page look paler on many TVs.
    private static func hdr(_ display: CGDirectDisplayID) -> String {
        guard let screen = NSScreen.screens.first(where: { GameDisplay.id($0) == display }) else { return "" }
        return screen.maximumPotentialExtendedDynamicRangeColorComponentValue > 1 ? ", HDR on in macOS" : ", HDR off in macOS"
    }

    private static func set(_ display: CGDirectDisplayID, _ mode: CGDisplayMode) -> Bool {
        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success, let config else { return false }
        guard CGConfigureDisplayWithDisplayMode(config, display, mode, nil) == .success else {
            CGCancelDisplayConfiguration(config)
            return false
        }
        return CGCompleteDisplayConfiguration(config, .forAppOnly) == .success
    }

    /// Every mode of the screen, the sharp ones too: without the option macOS leaves out what looks like a size it already has.
    private static func all(_ display: CGDirectDisplayID) -> [CGDisplayMode] {
        let options = [kCGDisplayShowDuplicateLowResolutionModes as String: true] as CFDictionary
        return CGDisplayCopyAllDisplayModes(display, options) as? [CGDisplayMode] ?? []
    }

    private static func mode(_ mode: CGDisplayMode) -> Mode {
        Mode(width: mode.width, height: mode.height, pixelWidth: mode.pixelWidth, pixelHeight: mode.pixelHeight,
             hz: mode.refreshRate, usable: mode.isUsableForDesktopGUI())
    }
}
