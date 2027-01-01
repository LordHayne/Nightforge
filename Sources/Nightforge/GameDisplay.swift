import AppKit
import ColorSync
import CoreGraphics

/// The screen games are played on: the one Nightforge's window is on. When a TV or another
/// external screen is connected, the window moves there by itself – full screen on a TV, in a
/// window on a monitor the first time, and after that as the player last had it there
/// (TVSettings, per screen) – and from
/// a game's start until the window leaves it that screen is the main one – Wine and Mac games open
/// their full screen on the main display, and the menu bar would otherwise keep it on a MacBook's
/// own screen.
/// Moving the window back to the Mac's screen is the way to play there; Nightforge remembers it.
/// Mirrored screens are one screen: nothing moves, and games open in the mirror set's mode.
@MainActor
enum GameDisplay {
    struct Candidate: Equatable {
        let id: CGDirectDisplayID
        let name: String
        let builtIn: Bool
        let pixels: Int
        /// Shows another screen's picture (mirroring): no place of its own to move to.
        var mirrors = false
        /// The diagonal the screen says it has; nil when it says nothing.
        var inches: CGFloat? = nil
    }

    /// The external screen to play on: a TV before a monitor, then the biggest. None without one.
    nonisolated static func pick(_ displays: [Candidate]) -> CGDirectDisplayID? {
        displays.filter { !$0.builtIn && !$0.mirrors }
            .max { ($0.isTV ? 1 : 0, $0.pixels) < ($1.isTV ? 1 : 0, $1.pixels) }?.id
    }

    /// The display to make main for a game on `display`, nil when that one is main already. Mirrored
    /// screens are one screen: `primary` (CGDisplayPrimaryDisplay) gives a mirror set's master, which
    /// is the one that is main – so a game on a mirrored TV needs no change at all.
    nonisolated static func newMain(for display: CGDirectDisplayID, main: CGDirectDisplayID,
                                    primary: (CGDirectDisplayID) -> CGDirectDisplayID) -> CGDirectDisplayID? {
        let wanted = primary(display)
        return wanted == primary(main) ? nil : wanted
    }

    /// The screen a game will open on.
    static var screen: NSScreen? { window?.screen ?? NSScreen.main }

    /// Where a game opens, for the line under Play ("Plays on: LG TV"): the screen's name once
    /// there's more than one to open on – a mirrored one is the same place. Kept as screens come and
    /// go and the window moves, nothing measured while the page shows.
    final class Destination: ObservableObject {
        @Published fileprivate(set) var name: String?
    }
    static let destination = Destination()

    nonisolated static func destination(_ screens: [Candidate], on display: CGDirectDisplayID?) -> String? {
        guard screens.filter({ !$0.mirrors }).count > 1, let display else { return nil }
        return screens.first { $0.id == display }?.name
    }

    private static func showDestination() {
        let name = destination(candidates(), on: screen.flatMap(id))
        if destination.name != name { destination.name = name }
    }

    private static var window: NSWindow? { NSApp.windows.first { $0.title == "Nightforge" } }

    private enum Keys {
        /// The main display before a game made another one main, while that lasts.
        static let restoreMain = "gameDisplayRestoreMain"
        /// An external screen the player moved Nightforge's window away from.
        static let declined = "gameDisplayDeclined"
    }

    private static var known: Set<CGDirectDisplayID> = []
    /// The external screens seen last, for the sound: a TV that's new, not the Mac's own screen as
    /// the lid opens or a TV back after a moment (GameAudio.plugged).
    private static var externals: Set<String> = []
    private static var externalsGone: [String: Date] = [:]
    private static var lastScreen: CGDirectDisplayID?
    private static var placing = false
    /// The screens are being rearranged (makeMain): the window's moves meanwhile say nothing.
    private static var rearranging = false
    /// A TV that wasn't there before, or is there at the start: the screen's key (TVSettings), set by the model (ConsoleTV).
    static var onTV: (@MainActor (String) -> Void)?
    /// The window has moved to a TV connected just now, not to one back after a moment.
    static var onArrived: (@MainActor () -> Void)?
    private static var knownTVs: Set<CGDirectDisplayID> = []

    /// Tells `onTV` about each TV not seen yet; `first` at the start, where every one counts as new.
    private static func lookForTVs() {
        let tvs = candidates().filter { $0.isTV && !$0.builtIn }
        for tv in tvs where !knownTVs.contains(tv.id) {
            if let key = screenKey(tv.id, name: tv.name) { onTV?(key) }
        }
        knownTVs = Set(tvs.map(\.id))
    }

    /// Nightforge put the window in full screen for a TV (so it leaves it when the TV goes).
    private static var madeFullScreen = false

    // MARK: - The launcher

    /// Puts the window on the screen to play on now and whenever one is connected.
    static func follow() {
        watchScreens()
        restoreLeftover()
        lastMain = CGMainDisplayID()
        known = Set(candidates().map(\.id))
        externals = Set(candidates().filter { !$0.builtIn }.map { String($0.id) })
        Task {
            // The window shows up a moment after the app finished launching.
            for _ in 0..<50 where window == nil { try? await Task.sleep(for: .milliseconds(100)) }
            lastScreen = window?.screen.flatMap(id)
            FullScreen.adopt()
            // Console mode starts by itself on a TV: then a TV the window once left is no longer left alone.
            if ConsoleMode.isOn(), ConsoleMode.tvAuto() { UserDefaults.standard.removeObject(forKey: Keys.declined) }
            await place()
            followPicture()
            followSound()
            showDestination()
            lookForTVs()
        }
        NotificationCenter.default.addObserver(forName: ScreenWatch.changed, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                noteMain()
                showDestination()
                let all = candidates()
                // The Mac's own screen while Nightforge has it off: not gone, and not plugged in when it comes back.
                let now = Set(all.map(\.id)).union(MacScreen.held.map { [$0] } ?? [])
                let connected = !now.subtracting(known).isEmpty
                known = now
                let screens = Set(all.filter { !$0.builtIn }.map { String($0.id) })
                let plugged = GameAudio.plugged(screens, before: externals, gone: &externalsGone, at: Date())
                externals = screens
                // For the live test: the curtain coming and going after a TV was plugged in again.
                if GameBackdrop.isRaised {
                    GameLog.note("Screens changed under the curtain\(connected ? ", one connected" : "")\(plugged ? ", a new TV" : "")")
                }
                TVPicture.screensChanged()
                GameBackdrop.followScreen()
                GameBackdrop.keepOverShield()
                followSound(plugged ? .plugged : nil)  // also when a TV goes, or mirroring starts or ends
                Task { await leaveFullScreenOffTV() }
                lookForTVs()
                screensWoke()  // one that came back after the screens woke
                guard connected else { return }
                UserDefaults.standard.removeObject(forKey: Keys.declined)  // plugged in again: try it
                TVPicture.connected()
                Task {
                    await place()
                    followPicture()
                    followSound(plugged ? .plugged : nil)
                    if plugged, !running, tv != nil { onArrived?() }
                }
            }
        }
        // Also a moment later: should the screens not count as on yet, nothing else would say it again.
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                screensWoke()
                Task {
                    try? await Task.sleep(for: .seconds(TVPicture.triesAgain))
                    screensWoke()
                }
            }
        }
        // The lock screen lay over them. macOS's own word on the lock can come a moment after this one.
        DistributedNotificationCenter.default().addObserver(forName: Notification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main) { _ in
            Task { @MainActor in
                for _ in 0..<20 where screenLocked { try? await Task.sleep(for: .milliseconds(100)) }
                screensWoke()
            }
        }
        NotificationCenter.default.addObserver(forName: NSWindow.didChangeScreenNotification,
                                               object: nil, queue: .main) { note in
            MainActor.assumeIsolated { windowMoved(note.object as? NSWindow) }
        }
    }

    /// The green button, ⌃⌘F or Esc (FullScreen): so it is there next time on that screen – the
    /// Mac's own too, where macOS used to bring its full screen back by itself.
    static func fullScreenChosen(_ on: Bool, _ window: NSWindow) {
        guard let display = window.screen.flatMap(id), let key = screenKey(display, name: window.screen?.localizedName)
        else { return }
        TVSettings.setFullScreen(on, for: key)
    }

    /// The player moved the window: away from the picked screen means "not there", onto it "yes".
    /// A screen that went away taking the window along says nothing.
    private static func windowMoved(_ moved: NSWindow?) {
        guard let moved, moved === window, let now = moved.screen.flatMap(id) else { return }
        noteMain()
        defer {
            lastScreen = now
            showDestination()
            // Not while Nightforge itself moves it (full screen, rearranging): only where it lands.
            if !placing, !rearranging { followSound() }
        }
        // Away from the screen a game made main: the main display goes back now (leaveGame).
        if !running, !placing, !rearranging, !onMain { restoreLeftover() }
        guard !placing, !rearranging, let before = lastScreen, before != now,
              NSScreen.screens.contains(where: { id($0) == before }),
              let picked = pick(candidates())
        else { return }
        let uptime = ProcessInfo.processInfo.systemUptime
        guard movedByPlayer(fullScreen: FullScreen.isOn, sinceMainChanged: mainChanged.map { uptime - $0 }) else {
            // Shifted off the TV in console mode: back there, once in a while at most. The main display stays as it is.
            guard before == picked, ConsoleMode.isOn(), uptime - broughtBack > 5 else { return }
            broughtBack = uptime
            GameLog.note("The window was shifted off the TV as the screens changed: back there")
            Task { await place(takesMain: false) }
            return
        }
        if before == picked {
            UserDefaults.standard.set(Int(picked), forKey: Keys.declined)
        } else if now == picked {
            UserDefaults.standard.removeObject(forKey: Keys.declined)
        }
    }

    /// Whether the window's way to another screen was the player's own. Not in Nightforge's full screen, which can't be
    /// dragged, and not right after another display became the main one: that shifts every screen's place, and macOS leaves
    /// the window where it was, now on another screen. Taken for the player's choice, it kept Nightforge off the new TV,
    /// also after a restart (24.12.2026).
    nonisolated static func movedByPlayer(fullScreen: Bool, sinceMainChanged: TimeInterval?) -> Bool {
        !fullScreen && (sinceMainChanged ?? .infinity) > 3
    }

    /// When another display became the main one without Nightforge's doing (System Settings, macOS), in uptime.
    private static var mainChanged: TimeInterval?
    private static var lastMain = CGMainDisplayID()
    private static var broughtBack: TimeInterval = -.infinity

    private static func noteMain() {
        let main = CGMainDisplayID()
        guard main != lastMain else { return }
        lastMain = main
        if !rearranging { mainChanged = ProcessInfo.processInfo.systemUptime }
    }

    /// What `place` does with the window: move it to the picked screen, and go full screen where
    /// that's wanted (`wantsFullScreen`, by default on a TV) – also when it's there already, as on a
    /// mirrored TV (one screen, nothing to move). Nothing on a screen the player moved it away from
    /// (`declined`).
    struct Placement: Equatable {
        var move: Bool
        var fullScreen: Bool
    }

    nonisolated static func placement(picked: Candidate?, windowOn: CGDirectDisplayID?, declined: CGDirectDisplayID?,
                                      fullScreen: Bool, wantsFullScreen: Bool? = nil) -> Placement? {
        guard let picked, declined != picked.id else { return nil }
        let move = windowOn != picked.id
        let full = (wantsFullScreen ?? picked.isTV) && (move || !fullScreen)
        return move || full ? Placement(move: move, fullScreen: full) : nil
    }

    /// Full screen that Nightforge chose ends when the window is on a screen that doesn't want it
    /// any more (TV unplugged, mirroring off). Full screen the player chose stays.
    nonisolated static func leavesFullScreen(madeFullScreen: Bool, fullScreen: Bool, windowOn: Candidate?,
                                             wantsFullScreen: Bool? = nil) -> Bool {
        madeFullScreen && fullScreen && windowOn.map { wantsFullScreen ?? $0.isTV } != true
    }

    /// Whether the window goes full screen on `screen`: as the player last had it there, else on a TV.
    private static func wantsFullScreen(_ screen: Candidate?) -> Bool? {
        guard let screen, !screen.builtIn, let key = screenKey(screen.id, name: screen.name) else { return nil }
        return TVSettings.fullScreen(key)
    }

    /// Full screen on or off (FullScreen: at once, no Space of its own, nothing to wait for).
    private static func setFullScreen(_ on: Bool, _ window: NSWindow) {
        FullScreen.set(on, window)
    }

    /// `takesMain`: the TV becomes the main display on the way into full screen.
    private static func place(takesMain: Bool = true) async {
        defer {
            // Console mode: full screen on whichever screen the window ends up on, at the start and after a move.
            if let window, !running, ConsoleMode.wantsFullScreen(consoleMode: ConsoleMode.isOn(), fullScreen: FullScreen.isOn) {
                setFullScreen(true, window)
            }
        }
        let screens = candidates()
        // The Mac's screen alone: as the player left it there.
        if pick(screens) == nil, let window, !running, !FullScreen.isOn, let display = window.screen.flatMap(id),
           CGDisplayIsBuiltin(display) != 0, let key = screenKey(display, name: window.screen?.localizedName),
           TVSettings.fullScreen(key) == true {
            setFullScreen(true, window)
        }
        let declined = (UserDefaults.standard.object(forKey: Keys.declined) as? Int).map { CGDirectDisplayID(truncatingIfNeeded: $0) }
        guard let window, !running,
              let picked = pick(screens).flatMap({ display in screens.first { $0.id == display } }),
              let plan = placement(picked: picked, windowOn: window.screen.flatMap(id), declined: declined,
                                   fullScreen: FullScreen.isOn, wantsFullScreen: wantsFullScreen(picked)),
              let target = NSScreen.screens.first(where: { id($0) == picked.id })
        else { return }
        placing = true
        defer { placing = false }
        if plan.move {
            setFullScreen(false, window)
            let area = target.visibleFrame
            var frame = window.frame
            frame.size.width = min(frame.width, area.width)
            frame.size.height = min(frame.height, area.height)
            frame.origin = CGPoint(x: area.midX - frame.width / 2, y: area.midY - frame.height / 2)
            window.setFrame(frame, display: true)
            lastScreen = picked.id
            try? await Task.sleep(for: .milliseconds(300))  // let the move land first
        }
        if plan.fullScreen, !FullScreen.isOn {
            // The TV becomes the main display first, where games open: changed later, under the
            // full-screen window, the screens shift and macOS takes the window to the Mac's screen.
            if takesMain, becomeMain(picked.id) { try? await Task.sleep(for: .milliseconds(500)) }
            // The TV can go while this waits: full screen would come up on the Mac's own screen then and stay there, for
            // `leaveFullScreenOffTV` had looked before there was any. Its going brings the next look.
            guard ScreenWatch.online.contains(picked.id) else { return }
            setFullScreen(true, window)
            madeFullScreen = true
        }
        window.makeKeyAndOrderFront(nil)
    }

    private static func leaveFullScreenOffTV() async {
        let on = candidates().first { $0.id == window?.screen.flatMap(id) }
        guard let window, !running,
              ConsoleMode.leavesFullScreenOffTV(consoleMode: ConsoleMode.isOn(),
                                                wouldLeave: leavesFullScreen(madeFullScreen: madeFullScreen, fullScreen: FullScreen.isOn,
                                                                             windowOn: on, wantsFullScreen: wantsFullScreen(on)))
        else { return }
        madeFullScreen = false
        placing = true
        defer { placing = false }
        setFullScreen(false, window)
    }

    // MARK: - While a game runs

    private static var running = false
    /// A game has the screens, from its start until Nightforge is back: nothing about them is changed or measured then.
    static var gameRuns: Bool { running }
    /// A TV that came, or console mode switched, while a game ran: looked after once it has ended (`leaveGame`).
    private static var picture = WaitsForGame()
    /// What of console mode's start waits for somebody to see the screens.
    static var unseen = WaitsForScreens()
    /// The screens are on again: the model plays the opening that waited (ConsoleTV).
    static var onSeen: (@MainActor () -> Void)?

    /// The lock screen is up: whatever Nightforge shows lies behind it.
    nonisolated static var screenLocked: Bool {
        (CGSessionCopyCurrentDictionary() as? [String: Any])?["CGSSessionScreenIsLocked"] as? Bool == true
    }

    /// macOS says the screens woke, changed or were unlocked: what waited for them, once.
    static func screensWoke() {
        guard unseen.waits else { return }
        let due = unseen.woke(dark: TVPicture.screens.dark(nil), consoleMode: ConsoleMode.isOn())
        Task {
            // As at the start: the window's place, then the TV's picture, then the opening, which waits for it.
            if due.picture {
                await place()
                followPicture()
                lookForTVs()
            }
            if due.opening { onSeen?() }
        }
    }

    /// Before a game starts: the game screen becomes the main display (on a TV it is already).
    static func enterGame() {
        running = true
        unseen.gameBegan()
        TVPicture.gameBegins()
        followSound(.gameStarts)  // before the game: Wine takes the output when it starts
        guard let game = screen.flatMap(id) else { return }
        becomeMain(game)
        MacScreen.gameStarts()  // … and in console mode the only one, for as long as the game plays
    }

    /// The screen games open on: the main display (a mirror set's master), which `enterGame` made
    /// the one Nightforge's window is on. Nightforge's pages around a game go there.
    static var gameScreen: NSScreen? {
        let main = CGDisplayPrimaryDisplay(CGMainDisplayID())
        return NSScreen.screens.first { id($0) == main } ?? screen
    }

    /// Makes `display` the main one, remembering the one before for later. True when it's main now.
    @discardableResult
    private static func becomeMain(_ display: CGDirectDisplayID) -> Bool {
        let main = CGMainDisplayID()
        guard let wanted = newMain(for: display, main: main, primary: CGDisplayPrimaryDisplay) else { return true }
        guard makeMain(wanted) else { return false }
        if UserDefaults.standard.object(forKey: Keys.restoreMain) == nil {
            UserDefaults.standard.set(Int(main), forKey: Keys.restoreMain)
        }
        return true
    }

    /// After the game. Its screen stays the main one for as long as Nightforge's window is there:
    /// switching back reconfigures the screens – on a TV the picture can go dark for a moment –
    /// right as Nightforge comes back, and the next game would switch again. The main display goes
    /// back when the window leaves that screen (windowMoved) or Nightforge quits.
    static func leaveGame() {
        running = false
        MacScreen.back("the game has ended")
        GameAudio.gameEnded()
        if !onMain { restoreLeftover() }
        TVPicture.gameEnded()
        // A TV came while the game ran, or console mode changed: its place and its picture now.
        guard picture.gameEnded() else { return }
        Task {
            await place()
            followPicture()
            followSound()
        }
    }

    /// Nightforge is in front again after a game: its window comes forward first – on a TV over
    /// the whole screen, in the same Space as the game was (FullScreen) – then the rest.
    static func backFromGame() {
        window?.makeKeyAndOrderFront(nil)
        leaveGame()
        for delay in ConsoleMode.fullScreenLooks { verifyFullScreen("the game", after: delay) }
    }

    /// Console mode's look at the window's full screen a moment from now (FullScreen.verify).
    static func verifyFullScreen(_ reason: String, after delay: TimeInterval) {
        Task {
            try? await Task.sleep(for: .seconds(delay))
            FullScreen.verify(reason, consoleMode: ConsoleMode.isOn(), gameOn: running)
        }
    }

    /// Nightforge's window is on the main display (or in its mirror set).
    private static var onMain: Bool {
        guard let display = window?.screen.flatMap(id) else { return true }
        return newMain(for: display, main: CGMainDisplayID(), primary: CGDisplayPrimaryDisplay) == nil
    }

    /// When Nightforge quits with no game running.
    static func quitting() {
        MacScreen.back("Nightforge quits")
        TVPicture.back("Nightforge quits")
        if !running { restoreLeftover() }
        // In a window, so that's the size macOS keeps for the next start; a TV's full screen comes back by itself.
        if let window { FullScreen.set(false, window) }
    }

    /// Also at start, after Nightforge quit while a game ran.
    private static func restoreLeftover() {
        guard let stored = UserDefaults.standard.object(forKey: Keys.restoreMain) as? Int else { return }
        UserDefaults.standard.removeObject(forKey: Keys.restoreMain)
        let main = CGDirectDisplayID(stored)
        if CGDisplayIsActive(main) != 0,
           let wanted = newMain(for: main, main: CGMainDisplayID(), primary: CGDisplayPrimaryDisplay) {
            _ = makeMain(wanted)
        }
    }

    /// The main display is the one at the origin: shift every screen so `display` lands there.
    /// For this login session only, so a restart puts things back anyway. Windows keep their place
    /// in the shared coordinates, so Nightforge's would land on another screen: it's put back on
    /// its own (`keepWindow`).
    private static func makeMain(_ display: CGDirectDisplayID) -> Bool {
        let kept = window.flatMap { window in
            window.screen.flatMap { screen in id(screen).map { ($0, window.frame.origin - screen.frame.origin) } }
        }
        rearranging = true
        GameLog.note("Main display: \(NSScreen.screens.first { id($0) == display }?.localizedName ?? String(display))")
        guard reconfigureMain(display) else {
            rearranging = false
            return false
        }
        Task {
            try? await Task.sleep(for: .milliseconds(300))  // AppKit's screens follow a moment later
            if let kept { await keepWindow(on: kept.0, at: kept.1) }
            rearranging = false
        }
        return true
    }

    /// Puts Nightforge's window back on `display`, at `offset` from its corner – in full screen,
    /// over that screen's whole area.
    private static func keepWindow(on display: CGDirectDisplayID, at offset: CGPoint) async {
        guard let window, let screen = NSScreen.screens.first(where: { id($0) == display }),
              window.screen.flatMap(id) != display || !FullScreen.isOn
        else { return }
        guard FullScreen.isOn else {
            window.setFrameOrigin(screen.frame.origin + offset)
            return
        }
        FullScreen.fit(window, to: screen)
    }

    private static func reconfigureMain(_ display: CGDirectDisplayID) -> Bool {
        let shift = CGDisplayBounds(display).origin
        let displays = activeDisplays()
        guard !displays.isEmpty else { return false }
        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success, let config else { return false }
        // A mirrored screen follows the one it mirrors.
        for other in displays where CGDisplayMirrorsDisplay(other) == kCGNullDirectDisplay {
            let origin = CGDisplayBounds(other).origin
            CGConfigureDisplayOrigin(config, other, Int32(origin.x - shift.x), Int32(origin.y - shift.y))
        }
        guard CGCompleteDisplayConfiguration(config, .forSession) == .success else {
            CGCancelDisplayConfiguration(config)
            return false
        }
        return true
    }

    // MARK: - Screens

    static func id(_ screen: NSScreen) -> CGDirectDisplayID? {
        screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
    }

    private static func candidates() -> [Candidate] {
        NSScreen.screens.compactMap { screen in
            guard let display = id(screen) else { return nil }
            return Candidate(id: display, name: screen.localizedName, builtIn: CGDisplayIsBuiltin(display) != 0,
                             pixels: CGDisplayPixelsWide(display) * CGDisplayPixelsHigh(display),
                             mirrors: CGDisplayMirrorsDisplay(display) != kCGNullDirectDisplay,
                             inches: inches(CGDisplayScreenSize(display)))
        }
    }

    /// Whether an NSScreen is a TV (Candidate.isTV).
    static func isTV(_ screen: NSScreen) -> Bool {
        guard let display = id(screen) else { return false }
        return Candidate(id: display, name: screen.localizedName, builtIn: CGDisplayIsBuiltin(display) != 0, pixels: 0,
                         inches: inches(CGDisplayScreenSize(display))).isTV
    }

    /// The Mac's own screen.
    static func isBuiltIn(_ screen: NSScreen) -> Bool { id(screen).map { CGDisplayIsBuiltin($0) != 0 } ?? false }

    /// A screen's size in millimetres (from its EDID, all zero when it gives none) as a diagonal.
    nonisolated static func inches(_ millimetres: CGSize) -> CGFloat? {
        guard millimetres.width > 0, millimetres.height > 0 else { return nil }
        return hypot(millimetres.width, millimetres.height) / 25.4
    }

    /// Every display that shows a picture, mirrors included (they aren't NSScreens of their own).
    private static func activeDisplays() -> [CGDirectDisplayID] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &displays, &count) == .success else { return [] }
        return Array(displays.prefix(Int(count)))
    }

    // MARK: - Wine's view of the screens

    /// A screen as Wine takes it when its session starts: the displays that mirror nothing (a
    /// mirror set is one), which is main, their size in points and pixels. winecx's mac driver
    /// lists the online displays and skips those mirroring another (macdrv_get_adapters), so a fresh
    /// session sees a mirrored TV alone. But it keeps what it saw for the session: on 31.10. one
    /// begun before the TV was mirrored still had the MacBook as a primary screen of its own (two
    /// sources, both flagged primary), so Overcooked 2 opened at 1512×982 with Retina scale in the
    /// corner of the 1920×1080 TV, and Mafia II chose 3024×1964.
    struct WineScreen: Equatable {
        var id: CGDirectDisplayID
        var main: Bool
        var points: CGSize
        var pixels: CGSize
    }

    nonisolated static func wineSignature(_ screens: [WineScreen]) -> String {
        screens.sorted { $0.id < $1.id }.map { screen in
            "\(screen.id)\(screen.main ? "*" : ""):\(Int(screen.points.width))x\(Int(screen.points.height))"
                + "@\(Int(screen.pixels.width))x\(Int(screen.pixels.height))"
        }.joined(separator: ",")
    }

    /// The screens a Wine session (its wineserver) began with.
    struct WineSession: Codable, Equatable {
        var server: Int32
        var screens: String
    }

    /// Whether the session `server` saw other screens than `now`. A session seen for the first
    /// time is taken to have begun with what's there now – it's looked at every few seconds
    /// (`observeWineSession`), so before the screens change – unless it began before Nightforge
    /// did (`beganBefore`): what it saw then is unknown, and it counts as stale until replaced.
    /// `began`: the screens noted as Nightforge started it (`wineSessionBegins`), which count before what's there now. With
    /// nobody at the Mac the look comes 30 s later: on 24.12.2026 Steam woke at 21:30:53, the TV came at 21:31:07, and the look
    /// at 21:31:23 took the TV for the screen the session began with. No fresh one came, and games opened at 1024×768.
    nonisolated static func wineSessionCheck(stored: WineSession?, server: pid_t?, beganBefore: Bool = false, began: String? = nil,
                                             now: String) -> (stale: Bool, store: WineSession?) {
        guard let server else { return (false, nil) }  // no session: the next one starts fresh
        guard let stored, stored.server == server else {
            let seen = WineSession(server: server, screens: beganBefore ? unknownScreens : began ?? now)
            return (seen.screens != now, seen)
        }
        return (stored.screens != now, stored)
    }

    nonisolated static let unknownScreens = "unknown"

    private nonisolated static let wineSessionKey = "wineSessionScreens"

    /// The screens as the newest Wine session was started, until its wineserver is seen for the first time.
    private nonisolated static let sessionBegan = LockedValue<String?>(nil)

    /// Right before a program begins a Wine session in Nightforge's prefix (WineSessionStart.note): the screens it will see,
    /// before one can come or go. Returns them for the log.
    @discardableResult
    nonisolated static func wineSessionBegins() -> String {
        let screens = wineSignature(currentWineScreens())
        sessionBegan.withLock { $0 = screens }
        return screens
    }

    /// With the running-games check (LibraryModel), so a session is known before the screens change. Every few seconds, in a
    /// game too: no display is asked then, unless macOS has reported a change of them since the last time.
    nonisolated static func observeWineSession() { _ = wineSessionStale(screens: watchedScreens()) }

    /// The screens as last read (`watchedScreens`); nil until `follow` hears of their changes.
    private nonisolated static let lastScreens = LockedValue<KeptUntilChange<[WineScreen]>?>(nil)

    /// The screens without asking a display: as last read, read again once macOS has reported a change.
    private nonisolated static func watchedScreens() -> [WineScreen] {
        let known = lastScreens.withLock { $0 }
        if let screens = known?.value { return screens }
        let screens = macScreens()
        if let known { lastScreens.withLock { $0?.keep(screens, since: known.changes) } }
        return screens
    }

    private static func watchScreens() {
        guard lastScreens.withLock({ $0 }) == nil else { return }
        CGDisplayRegisterReconfigurationCallback({ _, _, _ in GameDisplay.lastScreens.withLock { $0?.changed() } }, nil)
        lastScreens.withLock { $0 = KeptUntilChange() }
    }

    /// True when the running Wine session began with other screens: a fresh one opens games right.
    nonisolated static func wineSessionStale(screens: [WineScreen]? = nil) -> Bool {
        let defaults = UserDefaults.standard
        let stored = defaults.data(forKey: wineSessionKey).flatMap { try? JSONDecoder().decode(WineSession.self, from: $0) }
        let server = wineserver()
        let (stale, store) = wineSessionCheck(stored: stored, server: server, beganBefore: server.map(beganBeforeNightforge) ?? false,
                                              began: sessionBegan.withLock { $0 }, now: wineSignature(currentWineScreens(screens)))
        if store != stored {
            // Its wineserver is known now: the note was for this session only.
            if store != nil { sessionBegan.withLock { $0 = nil } }
            if let store, let data = try? JSONEncoder().encode(store) { defaults.set(data, forKey: wineSessionKey) }
            else { defaults.removeObject(forKey: wineSessionKey) }
        }
        return stale
    }

    /// What Wine sees of them: every screen, or in console mode the main one alone (OneScreen).
    nonisolated static func wineSees(_ screens: [WineScreen], oneScreen: Bool) -> [WineScreen] {
        let main = screens.filter(\.main)
        return oneScreen && !main.isEmpty ? main : screens
    }

    /// Before a Wine process starts and with each look at the session: the note the library reads goes with console mode
    /// and the screens there are. A session that saw another list counts as stale, and the next game gets a fresh one.
    nonisolated static func keepOneScreen() { _ = currentWineScreens() }

    private nonisolated static func currentWineScreens(_ known: [WineScreen]? = nil) -> [WineScreen] {
        let screens = known ?? macScreens()
        // The Mac's own counts while it's off for the game: it comes back while the session goes on.
        let one = OneScreen.wanted(consoleMode: ConsoleMode.isOn(), screens: screens.count + (MacScreen.held == nil ? 0 : 1),
                                   allowed: OneScreen.allowed())
        OneScreen.keep(one)
        return wineSees(screens, oneScreen: one)
    }

    private nonisolated static func macScreens() -> [WineScreen] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &displays, &count) == .success else { return [] }
        return displays.prefix(Int(count)).filter { CGDisplayMirrorsDisplay($0) == kCGNullDirectDisplay }.compactMap { display in
            guard let mode = CGDisplayCopyDisplayMode(display) else { return nil }
            return WineScreen(id: display, main: CGDisplayIsMain(display) != 0,
                              points: CGSize(width: mode.width, height: mode.height),
                              pixels: CGSize(width: mode.pixelWidth, height: mode.pixelHeight))
        }
    }

    /// The process started before this Nightforge did.
    private nonisolated static func beganBeforeNightforge(_ pid: pid_t) -> Bool {
        func started(_ pid: pid_t) -> Double? {
            var info = proc_bsdinfo()
            let size = Int32(MemoryLayout<proc_bsdinfo>.size)
            guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else { return nil }
            return Double(info.pbi_start_tvsec) + Double(info.pbi_start_tvusec) / 1_000_000
        }
        guard let session = started(pid), let us = started(getpid()) else { return false }
        return session < us
    }

    /// The wineserver of Nightforge's engine, found without running ps.
    private nonisolated static func wineserver() -> pid_t? {
        let root = Engine.supportDir.resolvingSymlinksInPath().path + "/"
        var pids = [pid_t](repeating: 0, count: 4096)
        let bytes = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        guard bytes > 0 else { return nil }
        var path = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
        for pid in pids.prefix(Int(bytes)) where pid > 0 {
            guard proc_pidpath(pid, &path, UInt32(path.count)) > 0 else { continue }
            let executable = String(cString: path)
            if executable.hasSuffix("/bin/wineserver"), executable.hasPrefix(root) { return pid }
        }
        return nil
    }

    // MARK: - Sound

    /// The TV that shows Nightforge, for its sound (GameAudio): the window's screen when it's a TV,
    /// or a screen mirrored with an external one – mirroring puts the picture on the big screen.
    /// `mirroredWith`: the other displays of its mirror set, true for the Mac's own. A mirror has no
    /// name of its own here (""). Nil when no TV shows Nightforge.
    nonisolated static func soundScreen(_ screen: Candidate?, mirroredWith: [Bool]) -> String? {
        guard let screen else { return nil }
        if screen.isTV { return screen.name }
        guard !mirroredWith.isEmpty, !screen.builtIn || mirroredWith.contains(false) else { return nil }
        return screen.builtIn ? "" : screen.name
    }

    /// Console mode went on or off: the TV's picture follows, then the sound (GameAudio.Moment.consoleOn, .consoleOff).
    static func consoleModeChanged(_ on: Bool) {
        followPicture()
        followSound(on ? .consoleOn : .consoleOff)
    }

    // MARK: - Picture

    /// The TV's best picture in console mode, the player's own after it (TVPicture). Not while a game runs: after it (`leaveGame`).
    static func followPicture() {
        guard picture.asked(gameRuns: running) else { return }
        TVPicture.follow(consoleMode: ConsoleMode.isOn(), tv: tv)
    }

    /// The TV that shows Nightforge with a picture of its own – not a mirrored one, whose mode is the mirror's.
    private static var tv: (id: CGDirectDisplayID, key: String)? {
        guard let display = window?.screen.flatMap(id), CGDisplayIsInMirrorSet(display) == 0,
              let screen = candidates().first(where: { $0.id == display }), screen.isTV, !screen.builtIn,
              let key = screenKey(display, name: screen.name) else { return nil }
        return (display, key)
    }

    /// `moment`: why (GameAudio.Moment); by default the window leaving a TV, or just a look.
    private static func followSound(_ moment: GameAudio.Moment? = nil) {
        guard let display = window?.screen.flatMap(id) else { return }
        let set = CGDisplayPrimaryDisplay(display)
        let others = activeDisplays().filter { $0 != display && CGDisplayPrimaryDisplay($0) == set }
        let tv = soundScreen(candidates().first { $0.id == display }, mirroredWith: others.map { CGDisplayIsBuiltin($0) != 0 })
        // The TV itself: the window's screen, or the external one mirroring the Mac's.
        let tvDisplay = tv == nil ? nil : ([display] + others).first { CGDisplayIsBuiltin($0) == 0 }
        GameAudio.follow(moment ?? (tv == nil ? .left : .look), tv: tv,
                         tvKey: tvDisplay.flatMap { screenKey($0, name: tv) })
    }

    /// A screen's own ID, the same after unplugging and a restart (ColorSync's UUID from its EDID),
    /// else its name: what TVSettings keeps things by.
    static func screenKey(_ display: CGDirectDisplayID, name: String?) -> String? {
        if let uuid = CGDisplayCreateUUIDFromDisplayID(display)?.takeRetainedValue(),
           let text = CFUUIDCreateString(nil, uuid) as String? {
            return text
        }
        return name.flatMap { $0.isEmpty ? nil : $0 }
    }
}

extension GameDisplay.Candidate {
    /// TVs name themselves so over HDMI ("LG TV SSCR2", "SAMSUNG", "SONY TV  *00"), and so does an
    /// AV receiver in front of one ("DENON-AVR"). Others (Philips, Grundig, Loewe, a Yamaha receiver)
    /// by their size: 40 inches and up. A large monitor counts too; its full screen is remembered per screen.
    var isTV: Bool {
        if !builtIn, (inches ?? 0) >= 40 { return true }
        let words = name.uppercased().split { !$0.isLetter && !$0.isNumber }
        let brands: Set<Substring> = ["TV", "SAMSUNG", "SONY", "VIZIO", "HISENSE", "TCL", "PANASONIC", "BRAVIA",
                                      "AVR", "DENON", "MARANTZ", "ONKYO"]
        return words.contains { brands.contains($0) }
    }
}

private extension CGPoint {
    static func + (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x + b.x, y: a.y + b.y) }
    static func - (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x - b.x, y: a.y - b.y) }
}

/// Something a game's screen must be spared, asked for while one runs: it waits for the game's end.
struct WaitsForGame {
    private var waits = false

    /// Asked for: true when it may go on now.
    mutating func asked(gameRuns: Bool) -> Bool {
        waits = gameRuns
        return !gameRuns
    }

    /// The game has ended: true when something waited.
    mutating func gameEnded() -> Bool {
        defer { waits = false }
        return waits
    }
}

/// Console mode's start with nobody to see it (Nightforge installed at night with the screens off, 25.12.2026: macOS
/// didn't change the TV's picture, nothing tried again, and the opening ran into the dark). What waits for the screens.
struct WaitsForScreens {
    private var picture = false, opening = false
    var waits: Bool { picture || opening }

    /// Asked for: true when it may go on now.
    mutating func pictureAsked(dark: Bool) -> Bool {
        picture = dark
        return !dark
    }

    mutating func openingAsked(dark: Bool) -> Bool {
        opening = dark
        return !dark
    }

    /// A game has begun: no opening after it. The picture follows it (`WaitsForGame`).
    mutating func gameBegan() { opening = false }

    /// The screens may be on again: what to do now, once. Still dark, it keeps waiting.
    mutating func woke(dark: Bool, consoleMode: Bool) -> (picture: Bool, opening: Bool) {
        guard !dark else { return (false, false) }
        defer { (picture, opening) = (false, false) }
        return (picture && consoleMode, opening && consoleMode)
    }
}

/// A value that's right until a change is reported. `changes` counts those: a value read while one came isn't kept.
struct KeptUntilChange<Value> {
    private(set) var value: Value?
    private(set) var changes = 0

    mutating func changed() {
        value = nil
        changes += 1
    }

    mutating func keep(_ new: Value, since: Int) {
        if since == changes { value = new }
    }
}
