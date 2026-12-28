import AppKit
import SwiftUI

/// Nightforge's page around a game, on the screen it plays on, as with a console.
///
/// - As a curtain (`raise`), over everything but the overlay, in every Space: from the moment
///   the game is handed to its store until it shows its window in front ("Starting …"), and again
///   the moment it ends ("Back to Nightforge …") until Nightforge is in front. Spaces changing
///   underneath, Steam for Mac's window coming up and the desktop stay out of sight.
/// - Behind the game (`show`, `lower`): in every desktop Space, right over Nightforge's window
///   while another app has the front – a game whose window goes before its process ends shows the
///   page then, not Nightforge's (Mafia II on 2.11.) – and below every normal window once
///   Nightforge is in front. It never covers the game; around a game in a window it's the page
///   instead of the desktop.
///
/// It never takes a click, a key or the pad. A loading screen of its own, like the README's banner:
/// the N in brushed metal with its blue light seam (BrandArt, drawn once per size and scale), the
/// game's name under NIGHTFORGE and what's happening, on the night. While it's a curtain a light
/// runs along the seam – a small picture moved, nothing that redraws the screen or costs the game
/// frames; with "Reduce motion" the seam only breathes.
@MainActor
enum GameBackdrop {
    final class State: ObservableObject {
        @Published var game = ""
        @Published var stage = Stage.behind
        /// The step a start is at ("Starting Steam …"), from the first moment on.
        @Published var step: String?
        /// Why it takes a while, once a start takes its time ("Steam runs invisibly in the background …").
        @Published var detail: String?
        /// A tip for new players under it, on their first starts (LaunchTip).
        @Published var tip: LaunchTip?
        /// The way out of a curtain with no game under it yet (CurtainEscape), in the tip's place.
        @Published var wayOut: LaunchTip?
        /// How far an update is, 0 to 1 (the thin bar under the step); nil without one.
        @Published var progress: Double?
        /// Steam's window stands on the curtain: the mark gives way, a bar at the bottom says what to do.
        @Published var steamAsks = false
        /// "Try 2 of 3" once the start goes another way (CurtainCount); nil on the first.
        @Published var tries: String?
        /// When the player pressed Play: the line's time runs from there (CurtainCount.line). nil: no clock on this curtain.
        @Published var playSince: Date?
        /// What it asks, said at the top, with a seam round its window (`seam`) and the way to answer (SteamQuestion).
        @Published var question: QuestionLook?
        /// Steam's window on the curtain, in the curtain's coordinates, once it's there.
        @Published var seam: CGRect?
        /// The pad's buttons for what the player has to do now (CurtainButton), in the tip's place: the rule of 15.11.2026.
        @Published var buttons: [CurtainButton] = []
        /// Some of the page is on the screen (its window's occlusion state): behind a game in full screen it isn't, and
        /// nothing on it moves then.
        @Published var seen = false
        /// Where on the page the screen is, from the page's top left: the page reaches beyond it (`GameBackdrop.spread`),
        /// and what's on it is laid out in here. nil: all of it.
        @Published var part: CGRect?
        /// In console mode: the game's picture as Nightforge's page shows it, in the plain night's place.
        @Published var scene: Scene?
    }

    /// The picture behind console mode's page, and the game it belongs to.
    struct Scene: Equatable {
        let game: String
        let picture: CGImage
        static func == (a: Scene, b: Scene) -> Bool { a.game == b.game && a.picture === b.picture }
    }

    /// What stands behind Nightforge's page in console mode (ConsoleBackdrop); nil at the desk. The curtain takes it over:
    /// as it comes the picture stays where it is, and only the words and the covers go.
    static var pageScene: Scene?

    /// The picture for a curtain of `game`: the page's if it shows this game, else for a start the plain night, and for the
    /// way back the one the start had.
    nonisolated static func scene(for game: String, start: Bool, page: Scene?, kept: Scene?) -> Scene? {
        if let page, page.game == game { return page }
        return start ? nil : kept.flatMap { $0.game == game ? $0 : nil }
    }

    /// How long the curtain fades. Over the same picture it's a change of the words, which may take its time.
    nonisolated static func fadeTime(scene: Bool) -> TimeInterval { scene ? 0.45 : 0.25 }

    /// What the curtain says about Steam's question: its kind at the top, the way to answer in the bar.
    struct QuestionLook: Equatable {
        var kind: SteamQuestion.Kind
        var answering: SteamLicence.Answering
        /// R2 or RT, for a pad without a touchpad.
        var click: String
    }

    enum Stage: Equatable {
        case starting, behind, returning

        var raised: Bool { self != .behind }
    }

    private static let state = State()
    private static var window: NSWindow?
    private static var hiding: Task<Void, Never>?
    private static var observer: NSObjectProtocol?
    private static var spaceObserver: NSObjectProtocol?
    private static var frontObserver: NSObjectProtocol?
    private static var gameOn: @MainActor () -> Bool = { false }
    /// Whether the game being played still shows its window (LibraryModel sets it): with the page
    /// over Nightforge's window, Nightforge coming to the front decides by it where the page goes.
    static var gameShowsWindow: @MainActor () -> Bool = { true }
    /// Another app came to the front with the page behind the game (LibraryModel looks whether its picture went).
    static var frontMoved: @MainActor (pid_t) -> Void = { _ in }
    private static var settling: Task<Void, Never>?
    /// The player quit the game: the curtain stays up, whatever its processes do, until Nightforge
    /// is in front (`hide(once:)`).
    private static var held = false
    private static var raisedAt = Date.distantPast
    /// How long a start shows only its step before saying why.
    static let detailAfter: TimeInterval = 3

    /// Nightforge has the front only to give it back to a game whose window it fetches
    /// (LibraryModel.handFocus): the page stays where it is, or Nightforge's window would flash.
    static var handingOver = false

    private static var spaceChanged = Date.distantPast
    /// The Space shown changed a moment ago: a swipe of the player's, or a game's full screen.
    static var spaceJustChanged: Bool { Date().timeIntervalSince(spaceChanged) < 1.5 }

    /// The page's window while it lies behind the game, for GameStage's look.
    static var pageNumber: Int? { window?.isVisible == true && !state.stage.raised ? window?.windowNumber : nil }

    static var isRaised: Bool { window?.isVisible == true && state.stage.raised }
    private static var upSince = Date.distantFuture
    /// How long the curtain has stood as it is now.
    static var upFor: TimeInterval { Date().timeIntervalSince(upSince) }
    /// Up for the game's end: Nightforge's way back has it now.
    static var isReturning: Bool { isRaised && state.stage == .returning }

    /// Behind `game`, on the screen it plays on – unless the curtain is up, which stays.
    /// `gameOn`: whether it still runs – when Nightforge comes to the front without it (a game
    /// whose end went unseen), the page goes.
    static func show(_ game: String, on screen: NSScreen?, gameOn: @escaping @MainActor () -> Bool) {
        if isRaised, state.game == game { return }
        put(game, on: screen, stage: .behind, gameOn: gameOn)
    }

    /// The curtain over the screen while `game` starts; `tip` for a curtain that comes up for it.
    /// `clock`: the curtain of a Play, whose line counts the time since it (CurtainCount); not one that comes up again
    /// for a hint after the game's start.
    static func raise(_ game: String, on screen: NSScreen?, tip: LaunchTip? = nil, clock: Bool = false,
                      gameOn: @escaping @MainActor () -> Bool) {
        put(game, on: screen, stage: .starting, tip: tip, clock: clock, gameOn: gameOn)
    }

    /// The count of this try, as CurtainCount.tryText has it; nil on the first.
    static func setTries(_ tries: String?) {
        guard state.stage == .starting, state.tries != tries else { return }
        state.tries = tries
    }

    /// What's happening: the step at once, the why once the curtain has been up a few seconds, so
    /// a quick start stays calm and a long one doesn't look stuck.
    static func setStatus(_ step: String?, detail: String?, progress: Double? = nil, buttons: [CurtainButton] = []) {
        guard state.stage == .starting else { return }
        if state.step != step { state.step = step }
        if state.progress != progress { state.progress = progress }
        if state.buttons != buttons { state.buttons = buttons }
        let shown = Date().timeIntervalSince(raisedAt) >= detailAfter ? detail : nil
        if state.detail != shown { state.detail = shown }
    }

    static func setSteamAsks(_ asks: Bool, question: QuestionLook? = nil) {
        if state.steamAsks != asks { state.steamAsks = asks }
        if state.question != question { state.question = question }
        // The pointer Nightforge put into Steam's window holds no click once the question has gone.
        if !asks { PointerDriver.placedAt = nil }
        if state.seam != nil { state.seam = nil }
    }

    /// Steam's window under the question's frame (screen coordinates, y down); nil while it isn't there.
    static func frameSteamWindow(_ frame: CGRect?) {
        guard window != nil, state.question != nil else { return }
        let curtain = place.map { CGRect(origin: $0.screen.origin, size: state.part?.size ?? $0.screen.size) }
        let seam = frame.flatMap { frame in curtain.flatMap { SteamLicence.seam(window: frame, curtain: $0) } }
        if state.seam != seam { state.seam = seam }
    }

    /// What the question on the curtain turned out to be, or how it's answered now (a pad picked up meanwhile):
    /// a question first seen as another step can be the licence: Steam logged another step first. Only while one stands.
    static func sayQuestion(_ look: QuestionLook) {
        guard state.steamAsks, state.question != look else { return }
        state.question = look
    }

    static func setWayOut(_ tip: LaunchTip?) {
        if state.wayOut != tip { state.wayOut = tip }
    }

    /// The curtain's level: just under the overlay – or, `overShield`, above a captured display's shield
    /// and the game over it (L…628, the game L…629 or L…630). Under it, each change of the display mode
    /// turned the curtain black and back (Overwatch's start and end, 8.11.). Not for good: up there it
    /// would cover ⌘-Tab and macOS's own alerts.
    nonisolated static func curtainLevel(overShield: Bool) -> Int {
        overShield ? Int(CGShieldingWindowLevel()) + 3 : NSWindow.Level.screenSaver.rawValue - 1
    }

    /// The curtain's level while it's up, for the overlay to go above it.
    static var raisedLevel: Int? { isRaised ? window?.level.rawValue : nil }

    /// The curtain lies under a question: not moved over anything until that's over.
    private static var underQuestion = false

    /// A Windows game runs: Wine may take the display at any moment, and a curtain that only follows the
    /// shield goes black for as long as it takes to see it. So over it beforehand, from the game's first
    /// process to its end. A Mac game that takes the display is noticed at the next look.
    static var mayCapture = false

    static func expectCapture() {
        mayCapture = true
        keepOverShield()
    }

    /// A game took the display or let it go: the curtain stays over it, the same window, not redrawn.
    static func keepOverShield() {
        guard let window, isRaised, !underQuestion else { return }
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        let level = curtainLevel(overShield: mayCapture || GameProcesses.screenCaptured(windows, me: getpid()))
        guard window.level.rawValue != level else { return }
        window.level = NSWindow.Level(rawValue: level)
        toFront(window)
        // Over it also before any shield stands, once a Windows game runs (`mayCapture`): said, with whose shield there is.
        GameLog.note("The curtain goes \(level > NSWindow.Level.screenSaver.rawValue ? "over" : "back under") a captured display's shield"
                     + " (" + (mayCapture ? "a Windows game runs; " : "")
                     + GameProcesses.captureNote(owners: GameProcesses.shieldOwners(windows, me: getpid()), modes: GameProcesses.displayModes()) + ")")
    }

    /// The screens changed while the page is up (a game setting its display mode, 1920×1200 on a
    /// 1512×982 Mac; the mode restored as it ends): the page keeps to the screen, or it covers only
    /// a corner of it, as the overlay did on 4.11. before it followed.
    static func followScreen() {
        guard let window, window.isVisible, let screen = GameDisplay.gameScreen ?? NSScreen.main else { return }
        cover(window, on: screen)
        if menuBarCover?.isVisible == true { coverMenuBar(true) }
    }

    /// The page over all of `screen`, whatever its size does. Kingdom Come (23.12.2026) goes to 960×600 and back within
    /// 63 ms, and the user saw the desktop flash: a page made small with the screen covers a corner of it as the game
    /// switches back; one that stays large AppKit moves with the screen's lower edge, and it stood 382 points too high for
    /// 70 ms (measured, two starts of four). Following is always late, so the page reaches far beyond the screen
    /// (`spread`): moved by any difference between two modes it still covers. It's put back where it was at once, and what's
    /// on it moves only once the screen stays another size.
    private static func cover(_ window: NSWindow, on screen: NSScreen) {
        guard let display = GameDisplay.id(screen) else {
            (place, partLater, state.part) = (nil, nil, nil)
            return window.setFrame(screen.frame, display: true)
        }
        let bounds = CGDisplayBounds(display)
        if window.isVisible, let place, place.display == display, place.screen.origin == bounds.origin, place.page.contains(bounds) {
            hold(window, at: place.page)
            return show(bounds, on: place.page, display: display)
        }
        if window.isVisible { GameLog.note("The page follows the screen: \(Int(bounds.width))×\(Int(bounds.height))") }
        lay(window, over: bounds, display: display)
    }

    /// Where the page was put, in Core Graphics' coordinates (y down), and the display it was put over, as large as it was.
    private static var place: (display: CGDirectDisplayID, screen: CGRect, page: CGRect)?

    private static func lay(_ window: NSWindow, over bounds: CGRect, display: CGDirectDisplayID) {
        let page = spread(over: bounds, others: otherDisplays(than: display))
        partLater = nil
        place = (display, bounds, page)
        state.part = part(of: page, over: bounds)
        window.setFrame(appKitFrame(bounds: page, mainHeight: CGDisplayBounds(CGMainDisplayID()).height), display: true)
        hold(window, at: page)
    }

    /// How far the page reaches beyond the screen: more than two modes of one differ (960×600 on a 4K TV by 2880×1560).
    nonisolated static let beyond: CGFloat = 3000

    /// The page over a display at `bounds`: beyond it on every side where no other display is – never onto another one. Below
    /// first, as AppKit moves it up (`cover`), then above; the sides get what's left.
    nonisolated static func spread(over bounds: CGRect, others: [CGRect]) -> CGRect {
        var page = bounds
        for (x, y) in [(0, beyond), (0, -beyond), (-beyond, 0), (beyond, 0)] {
            let further = page.union(page.offsetBy(dx: x, dy: y))
            if !others.contains(where: { $0.intersects(further) }) { page = further }
        }
        return page
    }

    /// The screen's place on the page, from the page's top left.
    nonisolated static func part(of page: CGRect, over bounds: CGRect) -> CGRect { bounds.offsetBy(dx: -page.minX, dy: -page.minY) }

    /// Back to where it was put, if it isn't there, with a look every 50 ms for a second. By the difference to where the window
    /// server has it: AppKit turns a frame at the main display's height, and learns of a new one a moment after the display has
    /// it. Never two moves in a row without a pause between them: told twice of one change, the page was put back twice by the
    /// place it had before, AppKit took its own move back as well, and what's on it stood 764 points too low until the curtain
    /// went, 2.5 s later (Kingdom Come, 23.12.2026). Nothing shows meanwhile (`spread`).
    private static func hold(_ window: NSWindow, at page: CGRect) {
        puttingBack = Task {
            for _ in 0..<20 {
                try? await Task.sleep(for: .milliseconds(50))
                guard !Task.isCancelled, window.isVisible, let now = standing(window) else { return }
                guard let back = back(window.frame.origin, standing: now.origin, page: page.origin) else { continue }
                window.setFrameOrigin(back)
                GameLog.note("The page was moved with the screen, by \(Int(now.minX - page.minX)),\(Int(now.minY - page.minY)): put back")
            }
        }
    }

    private static var puttingBack: Task<Void, Never>? { didSet { oldValue?.cancel() } }

    /// Where a window at `origin` (AppKit's, y up) has to go for the window server to have it at `page`, when it has it at
    /// `standing` (both y down). nil: it's there.
    nonisolated static func back(_ origin: CGPoint, standing: CGPoint, page: CGPoint) -> CGPoint? {
        standing == page ? nil : CGPoint(x: origin.x + page.x - standing.x, y: origin.y + standing.y - page.y)
    }

    /// Where the page really stands, by the window server.
    private static func standing(_ window: NSWindow) -> CGRect? {
        let info = CGWindowListCopyWindowInfo([.optionIncludingWindow], CGWindowID(window.windowNumber)) as? [[String: Any]]
        return (info?.first?[kCGWindowBounds as String] as? NSDictionary).flatMap { CGRect(dictionaryRepresentation: $0) }
    }

    /// The other displays' places; one that mirrors `display` shows the same and is none.
    private static func otherDisplays(than display: CGDirectDisplayID) -> [CGRect] {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16), count: UInt32 = 0
        guard CGGetActiveDisplayList(16, &ids, &count) == .success else { return [] }
        let own = CGDisplayBounds(display)
        return ids.prefix(Int(count)).filter { $0 != display }.map(CGDisplayBounds).filter { $0 != own }
    }

    private static var partLater: Task<Void, Never>? { didSet { oldValue?.cancel() } }
    /// The size `partLater` waits with; a change of the screen is told twice (`listenToDisplays`, NSScreen's notification).
    private static var partComing: CGSize?
    /// How long a smaller screen has to last before the page's content moves: a game that only tries a mode moves nothing.
    nonisolated static let partAfter: TimeInterval = 1

    /// The screen is `bounds` now, on a page that stays: what's on it is laid out anew, once that lasts if less shows.
    private static func show(_ bounds: CGRect, on page: CGRect, display: CGDirectDisplayID) {
        let part = part(of: page, over: bounds), size = "\(Int(bounds.width))×\(Int(bounds.height))"
        guard partLater == nil || partComing != part.size else { return }
        partLater = nil
        guard let laidOut = state.part?.size, laidOut != part.size else { return }
        guard waits(for: part.size, laidOut: laidOut) else {
            GameLog.note("The page is laid out for the screen: \(size)")
            state.part = part
            return
        }
        GameLog.note("The page stays over the smaller screen: \(size)")
        partComing = part.size
        partLater = Task {
            try? await Task.sleep(for: .seconds(partAfter))
            guard !Task.isCancelled, let window else { return }
            GameLog.note("The page is laid out for the smaller screen: \(size)")
            // Put anew: a display beside it has come closer.
            lay(window, over: bounds, display: display)
        }
    }

    /// Less shows than the page is laid out for: that waits. More at once.
    nonisolated static func waits(for shown: CGSize, laidOut: CGSize) -> Bool {
        shown.width < laidOut.width || shown.height < laidOut.height
    }

    /// A display's place in AppKit's coordinates from its bounds in Core Graphics' (y down, the main
    /// display's height the turning point).
    nonisolated static func appKitFrame(bounds: CGRect, mainHeight: CGFloat) -> CGRect {
        CGRect(x: bounds.minX, y: mainHeight - bounds.maxY, width: bounds.width, height: bounds.height)
    }

    /// Told of a new display mode right as it's set, before NSScreen's notification.
    private static func listenToDisplays() {
        CGDisplayRegisterReconfigurationCallback({ _, flags, _ in
            guard !flags.contains(.beginConfigurationFlag) else { return }
            DispatchQueue.main.async { MainActor.assumeIsolated { GameBackdrop.followScreen() } }
        }, nil)
    }

    /// The page was found over the game's picture (GameProcesses.pageCovers): behind every window.
    /// A Mac game's window lies at the level of the page, and not always above it.
    static func stepAside() {
        guard let window, window.isVisible, !state.stage.raised else { return }
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        window.orderFrontRegardless()
    }

    /// The page's level right under a game that covers the screen in front (`level`: the game's), when
    /// it's above every normal window. There the page hides what the player shouldn't see as the game's
    /// window closes: Steam's windows, the browser, the desktop. Nil for a game at the normal level, which
    /// the page mustn't get in front of.
    nonisolated static func pageLevel(underGameAt level: Int?) -> Int? {
        let highestUnder = NSWindow.Level.statusBar.rawValue
        guard let level, level > highestUnder else { return nil }
        return highestUnder
    }

    /// The stage watch at each look, while the game has the front with its picture.
    static func keepUnderGame(at level: Int?) {
        guard let window, window.isVisible, !state.stage.raised, let wanted = pageLevel(underGameAt: level),
              window.level.rawValue != wanted
        else { return }
        window.level = NSWindow.Level(rawValue: wanted)
        window.orderFrontRegardless()
    }

    /// The game is in front: the curtain fades and stays behind it.
    static func lower() {
        guard let window, window.isVisible, state.stage.raised else { return }
        hiding?.cancel()
        coverMenuBar(false)
        hiding = Task {
            guard await fade(window, to: 0, over: 0.3) else { return }
            state.stage = .behind
            arrange(window)
            settle(window, at: 1)
        }
    }

    /// A window of the game's asks something (GameProcesses.question), or one of macOS's
    /// (`macOSQuestions`, the backmost: they all show): the curtain stays, right under it – the game
    /// or macOS has the front – and over everything else, so the question shows on the curtain as on a console. A click beside it lands on the curtain, not on Nightforge's page,
    /// which would come to the front over the question. Back over everything with `raise`; the
    /// game's window coming over it in front lowers it as ever.
    static func makeWay(under question: Int) {
        guard let window, isRaised else { return }
        underQuestion = true
        window.level = .normal
        window.ignoresMouseEvents = false
        window.order(.below, relativeTo: question)
        coverMenuBar(FullScreen.isOn)
    }

    /// Down there the curtain lies below the menu bar too, and with the game's window in front macOS shows that program's:
    /// "Nightforge Game", Edit and Window over the TV, with the clock and the battery (God of War Ragnarök's error window,
    /// 23.12.2026). A strip of the same night lies over it as long – where Nightforge itself fills the screen, in console
    /// mode above all; in a window the Mac's menu bar stays as the player has it. Clicks on it land nowhere.
    private static var menuBarCover: NSWindow?

    private static func coverMenuBar(_ cover: Bool) {
        guard cover, let screen = GameDisplay.gameScreen ?? NSScreen.main else {
            menuBarCover?.orderOut(nil)
            return
        }
        let frame = menuBarStrip(of: screen.frame, visible: screen.visibleFrame, notch: screen.safeAreaInsets.top)
        let strip = menuBarCover ?? CurtainPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        if menuBarCover == nil {
            strip.hidesOnDeactivate = false
            strip.isReleasedWhenClosed = false
            strip.hasShadow = false
            strip.isOpaque = true
            strip.backgroundColor = NSColor(Theme.night)
            strip.isExcludedFromWindowsMenu = true
            strip.animationBehavior = .none
            strip.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
            strip.collectionBehavior = [.canJoinAllSpaces, .canJoinAllApplications, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            menuBarCover = strip
        }
        if strip.frame != frame || strip.contentView is NSHostingView<MenuBarStrip> == false {
            strip.setFrame(frame, display: false)
            let host = NSHostingView(rootView: MenuBarStrip(state: state, screen: screen.frame.size, height: frame.height))
            host.sizingOptions = []
            strip.contentView = host
        }
        if !strip.isVisible { strip.orderFrontRegardless() }
    }

    /// The strip at the screen's upper edge the menu bar has, a little more rather than less: the bar may just be hidden,
    /// and then the visible area doesn't tell its height.
    nonisolated static func menuBarStrip(of screen: CGRect, visible: CGRect, notch: CGFloat) -> CGRect {
        let height = max(screen.maxY - visible.maxY, notch, 32)
        return CGRect(x: screen.minX, y: screen.maxY - height, width: screen.width, height: height)
    }

    /// The game's processes are gone, or the player quit it (`held`): the curtain at once,
    /// "Back to Nightforge …".
    static func returning(held: Bool = false) {
        guard !state.game.isEmpty else { return }
        if held {
            self.held = true
            // Never stuck: should the way back not come (a game that never counted as running).
            Task {
                try? await Task.sleep(for: .seconds(20))
                if self.held, isReturning { hide(after: .zero) }
            }
        }
        put(state.game, on: GameDisplay.gameScreen, stage: .returning, gameOn: gameOn)
    }

    /// They came back (a launcher handed over to the game): the game runs on – not after Quit Game,
    /// where a process lingering a moment mustn't drop the curtain halfway.
    static func playing() {
        guard state.stage == .returning, !held else { return }
        state.stage = .behind
        if let window { arrange(window) }
    }

    /// Gone, once Nightforge is in front – `ready` says so (its window on the Space shown) – and a
    /// moment later, so the switch of Spaces has settled.
    /// `then`: what may only show once the curtain is gone ("Welcome back").
    static func hide(once ready: @escaping @MainActor () -> Bool, then: (@MainActor () -> Void)? = nil) {
        hide(after: .milliseconds(350), waitingFor: ready, then: then)
    }

    static func hide(after delay: Duration = .milliseconds(900), waitingFor ready: (@MainActor () -> Bool)? = nil,
                     then: (@MainActor () -> Void)? = nil) {
        guard let window, window.isVisible else {
            then?()
            return
        }
        hiding?.cancel()
        hiding = Task {
            if let ready {
                // While Spaces change underneath, the curtain is put in front again and again: the
                // one shown next has it from its first frame on.
                for look in 0..<60 where !ready() {
                    if isRaised { window.orderFrontRegardless() }
                    if asksFrontAgain(look: look), !NSApp.isActive { NSApp.comeToFront() }
                    try? await Task.sleep(for: .milliseconds(50))
                }  // up to 3 s
                if isRaised { window.orderFrontRegardless() }
            }
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            // Steam Helper took the front back in that moment (Valheim's end, 16:09 on 8.11.): the curtain
            // would go over Steam's window.
            if let ready, !ready() {
                NSApp.comeToFront()
                for _ in 0..<20 where !ready() { try? await Task.sleep(for: .milliseconds(50)) }
                guard !Task.isCancelled else { return }
            }
            held = false
            coverMenuBar(false)
            guard await fade(window, to: 0, over: fadeTime(scene: state.scene != nil)) else { return }
            window.orderOut(nil)
            state.seen = false  // nothing moves on a page that's gone, whether or not macOS says so
            if let observer { NotificationCenter.default.removeObserver(observer) }
            observer = nil
            then?()
        }
    }

    /// Fades `window` to `alpha` over `seconds`, and goes on after that time whether or not the animation ran: AppKit
    /// drives it by the screen's display link, and with the display asleep or the Mac locked it never ends. Awaited, the
    /// curtain then never went: on 23.11.2026 after the curtain preview (11:35–12:08) it stood, unseen at alpha 0, as an
    /// orphan, and the way back started over every 19 s. The end value is set by hand afterwards. False when the task was
    /// called off meanwhile (another raise or hide has the window now): then nothing is set.
    static func fade(_ window: NSWindow, to alpha: CGFloat, over seconds: TimeInterval) async -> Bool {
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = seconds
            window.animator().alphaValue = alpha
        }, completionHandler: nil)
        try? await Task.sleep(for: .seconds(seconds + 0.05))
        guard !Task.isCancelled else { return false }
        settle(window, at: alpha)
        return true
    }

    /// Sets `window`'s alpha so that a fade still running gives way: through the animator, in a group of no duration. Set
    /// straight, the value stood, and a fade to 0 that hadn't ended yet went on and took the curtain down again – a curtain
    /// raised within 0.3 s of a hide then stood in front, unseen (W2 of the cross-read, 23.11.2026).
    static func settle(_ window: NSWindow, at alpha: CGFloat) {
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0
            window.animator().alphaValue = alpha
        }, completionHandler: nil)
        window.alphaValue = alpha
    }

    /// On the way back Nightforge asks for the front once, and macOS may give it to Steam Helper as a
    /// game ends: asked again after half a second and after one and a half, not at every look.
    nonisolated static func asksFrontAgain(look: Int) -> Bool { look == 10 || look == 30 }

    private static func put(_ game: String, on screen: NSScreen?, stage: Stage, tip: LaunchTip? = nil, clock: Bool = false,
                            gameOn: @escaping @MainActor () -> Bool) {
        guard let screen = screen ?? NSScreen.main else { return }
        hiding?.cancel()
        let scene = scene(for: game, start: stage == .starting && (state.stage != .starting || !isRaised), page: pageScene, kept: state.scene)
        if state.scene != scene { state.scene = scene }
        state.game = game
        if stage == .starting, state.stage != .starting || !isRaised {
            raisedAt = Date()
            held = false  // Restart Game held it for the end: this is the next start, and the picture may drop it again
            state.step = nil
            state.detail = nil
            state.tip = tip
            state.wayOut = nil
            state.progress = nil
            state.tries = nil
            state.playSince = clock ? Date() : nil
            state.buttons = []
            state.steamAsks = false
            state.question = nil
            state.seam = nil
        }
        if stage.raised, stage != state.stage || !isRaised { upSince = Date() }
        state.stage = stage
        self.gameOn = gameOn
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification,
                                                          object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { GameBackdrop.nightforgeInFront() }
        }
        if self.window == nil { listenToDisplays() }
        let window = self.window ?? make(screen.frame)
        self.window = window
        // A curtain is ordered into the Space shown; after a switch of Spaces (Nightforge's full
        // screen, the game's) it's put in front there at once.
        if spaceObserver == nil {
            spaceObserver = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification,
                                                                              object: nil, queue: .main) { _ in
                MainActor.assumeIsolated {
                    GameBackdrop.spaceChanged = Date()
                    guard GameBackdrop.isRaised else { return }
                    GameBackdrop.holdInFront(for: afterSpaceChange)
                    GameLog.note("Space changed under the curtain")
                }
            }
        }
        // Who comes forward under it, in wine.log: what's seen of a flicker has a name then.
        if frontObserver == nil {
            frontObserver = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification,
                                                                              object: nil, queue: .main) { note in
                let running = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                // With its process: Steam's Wine and the game's are both "Nightforge Game".
                let app = "\(running?.localizedName ?? "?") (\(running.map { String($0.processIdentifier) } ?? "-"))"
                let other = running?.processIdentifier != ProcessInfo.processInfo.processIdentifier
                MainActor.assumeIsolated {
                    // Behind the game, another app in front (the game again): over Nightforge's window.
                    if other, !GameBackdrop.isRaised {
                        // After the curtain too, in wine.log: who takes the front from a game.
                        if GameBackdrop.window?.isVisible == true, GameBackdrop.gameOn() { GameLog.note("In front over the page: \(app)") }
                        GameBackdrop.otherAppInFront()
                        if let front = running?.processIdentifier { GameBackdrop.frontMoved(front) }
                        return
                    }
                    guard GameBackdrop.isRaised else { return }
                    GameLog.note("In front under the curtain: \(app)")
                    if other { GameBackdrop.holdInFront(for: afterActivation) }
                    // On the way back each app coming forward brought the pointer back. The start
                    // hides it once the game has had the front a moment (LibraryModel.watchCurtain).
                    if GameBackdrop.isReturning { InputRouter.hidePointerSoon() }
                }
            }
        }
        let appearing = !window.isVisible
        cover(window, on: screen)
        settle(window, at: appearing ? 0 : 1)
        arrange(window)
        // Faded in where it wasn't up; from behind the game it's there at once, as it covers its end.
        if appearing {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = fadeTime(scene: scene != nil)
                window.animator().alphaValue = 1
            }
        }
    }

    /// How long the curtain is put in front again and again after another app comes forward under it, and
    /// after the Space changes. Valheim's own full-screen Space (8.11.) came about a second after its
    /// activation, with the desktop showing until the curtain was ordered into it (`Space changed …`).
    nonisolated static let afterActivation: TimeInterval = 4
    nonisolated static let afterSpaceChange: TimeInterval = 1
    private static var holding: Task<Void, Never>?

    /// Never over a question it lies under (`makeWay`), where the player has to see the question.
    nonisolated static func holdsInFront(raised: Bool, underQuestion: Bool) -> Bool { raised && !underQuestion }

    private static func holdInFront(for seconds: TimeInterval) {
        holding?.cancel()
        let until = Date().addingTimeInterval(seconds)
        holding = Task {
            while !Task.isCancelled, Date() < until, holdsInFront(raised: isRaised, underQuestion: underQuestion), let window {
                toFront(window)
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
    }

    /// With the curtain at the top level the overlay shares it: the panel is ordered back above it.
    private static func toFront(_ window: NSWindow) {
        window.orderFrontRegardless()
        if GameOverlay.isOpen { GameOverlay.window?.orderFrontRegardless() }
    }

    /// Nightforge came to the front with the page behind a game. The game gone: the page goes. The
    /// player came over (⌘-Tab, Go to Nightforge): it goes behind Nightforge's window. Without the
    /// game's window macOS handed Nightforge the front as the game ended: the page stays over
    /// Nightforge's window until the end's curtain comes (watchForGameEnd), three seconds at most.
    private static func nightforgeInFront() {
        guard let window, window.isVisible, !isRaised, !handingOver else { return }
        guard gameOn() else { return hide() }
        settling?.cancel()
        guard !gameShowsWindow() else { return arrange(window, nightforgeFront: true) }
        settling = Task {
            for _ in 0..<30 where !isRaised && gameOn() {
                try? await Task.sleep(for: .milliseconds(100))
            }
            guard !Task.isCancelled, window.isVisible, !isRaised else { return }
            if gameOn() { arrange(window) } else { hide() }
        }
    }

    /// Another app came to the front – the game, given the front again: the page over Nightforge's
    /// window again.
    private static func otherAppInFront() {
        guard let window, window.isVisible, !isRaised else { return }
        settling?.cancel()
        arrange(window, nightforgeFront: false)
    }

    /// The curtain above the other windows and over full-screen Spaces too – other apps' as well
    /// (the game's, Steam's), so it stays where it is while macOS slides from one Space to the
    /// next: without, it slid out with the Space it was in and Nightforge's page slid in (the
    /// monitor test on 1.11.). Behind, right over Nightforge's window while another app has the
    /// front – the game's window going before its process ended showed Nightforge's page for a
    /// moment before the curtain (Mafia II, 2.11.) – and above the desktop's icons only once
    /// Nightforge is in front.
    private static func arrange(_ window: NSWindow, nightforgeFront: Bool? = nil) {
        window.ignoresMouseEvents = true  // taken under a question (makeWay)
        underQuestion = false
        coverMenuBar(false)
        if state.stage.raised {
            window.level = NSWindow.Level(rawValue: curtainLevel(overShield: mayCapture || GameProcesses.screenCaptured()))  // the overlay above it
            window.collectionBehavior = [.canJoinAllSpaces, .canJoinAllApplications, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        } else {
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
            // Only in the Space of Nightforge's window: in a Space of the game's own (a Mac version in
            // macOS's full screen) there's no window to lie over, only the game (Valheim, 7.11.).
            if !(nightforgeFront ?? NSApp.isFrontmost), let main = NSApp.windows.first(where: { $0.title == "Nightforge" }), main.isVisible,
               main.isOnActiveSpace {
                window.level = .normal
                window.order(.above, relativeTo: main.windowNumber)
                return
            }
            window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        }
        toFront(window)
    }

    /// The brand's pictures (BrandArt), drawn once per size and scale: sharp on a 4K TV as on the
    /// MacBook, and nothing to draw again after that.
    private static var pictures: [String: CGImage] = [:]

    static func picture(_ name: String, size: CGSize, scale: CGFloat, draw: (CGContext) -> Void) -> CGImage? {
        let key = "\(name) \(Int(size.width))×\(Int(size.height)) @\(scale)"
        if let picture = pictures[key] { return picture }
        let picture = BrandArt.image(size: size, scale: scale, draw: draw)
        pictures[key] = picture
        return picture
    }

    private static func make(_ frame: CGRect) -> NSWindow {
        // A panel that never activates Nightforge: only such a window may join other apps' full-screen Spaces.
        let window = CurtainPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.ignoresMouseEvents = true
        window.hasShadow = false
        window.isOpaque = true
        window.backgroundColor = NSColor(Theme.night)
        window.isExcludedFromWindowsMenu = true
        window.animationBehavior = .none
        let host = NSHostingView(rootView: BackdropView(state: state).modifier(AccessibilityFromSettings()))
        host.sizingOptions = []  // the screen's size, not the content's
        window.contentView = host
        // The light moves only where it's seen: behind a game that covers the page it would cost the game for nothing.
        occlusionObserver = NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification,
                                                                   object: window, queue: .main) { _ in
            MainActor.assumeIsolated {
                let seen = window.isVisible && window.occlusionState.contains(.visible)
                guard state.seen != seen else { return }
                state.seen = seen
                // In sight for the length of a game, its light would run all along (Nightforge took 18 % of a core, 24.12.2026).
                if state.stage == .behind { GameLog.note("The page behind the game is \(seen ? "in sight" : "covered")") }
            }
        }
        return window
    }

    private static var occlusionObserver: NSObjectProtocol?
}

/// Never key or main: keys and the pad stay with the game, or with Nightforge's window.
private final class CurtainPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    /// Larger than any screen, and meant to be (GameBackdrop.spread).
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

struct BackdropView: View {
    @ObservedObject var state: GameBackdrop.State

    var body: some View {
        ZStack {
            CurtainGround(scene: state.scene)
            // One fade each way, between two pages that stand still.
            if state.stage == .starting && state.steamAsks {
                SteamQuestionFrame(game: state.game, wayOut: state.wayOut, question: state.question, seam: state.seam)
                    .transition(.opacity)
            } else {
                page.transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.4), value: state.steamAsks)
        .clipped()
        .frame(width: state.part?.width, height: state.part?.height)
        .offset(x: state.part?.minX ?? 0, y: state.part?.minY ?? 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.night)
        .ignoresSafeArea()
    }

    private var page: some View {
            VStack(spacing: 0) {
                // Up, or the page seen behind a game whose picture went: the light runs either way, a page that
                // stands still looks as if it hangs (the user, 22.11.2026).
                BrandMark(moving: state.stage.raised || state.seen)
                // The banner's wordmark, and under it the game in the blue of its tagline.
                Spaced(text: "NIGHTFORGE", kern: 15)
                    .fontWidth(.expanded)
                    .font(size: 50, weight: .light)
                    .foregroundStyle(Color(nsColor: BrandArt.wordmark))
                    .padding(.top, 40)
                Spaced(text: state.game.uppercased(with: L10n.locale), kern: 8)
                    .fontWidth(.expanded)
                    .font(size: 22)
                    .foregroundStyle(Color(nsColor: BrandArt.tagline))
                    .lineLimit(2)
                    .padding(.top, 18)
                // Under the name a short light glides to and fro, quicker and fainter than the seam's.
                GlideLine(moving: (state.stage.raised || state.seen) && state.progress == nil)
                    .padding(.top, 26)
                // What the player has to do, or an update's figures; nothing while Nightforge only works.
                ZStack {
                    Text(status).id(status).transition(.opacity)
                }
                .font(size: 18, weight: .medium)
                .foregroundStyle(Theme.muted)
                .animation(.easeInOut(duration: 0.4), value: status)
                .padding(.top, 14)
                // In the gap above the second line, which is there anyway: an update's bar – nothing moves when it comes.
                UpdateBar(fraction: state.stage == .starting ? state.progress : nil)
                    .frame(height: 34)
                // Its own fade only, nothing else on the page moves with it.
                Text(state.stage == .starting ? state.detail ?? " " : " ")
                    .font(size: 14)
                    .foregroundStyle(Theme.muted.opacity(0.75))
                    .lineLimit(2)
                    .frame(maxWidth: 560)
                    .opacity(state.stage == .starting && state.detail != nil ? 1 : 0)
                    .animation(.easeInOut(duration: 0.5), value: state.detail)
                CurtainRunLine(tries: state.stage == .starting ? state.tries : nil, since: state.stage == .starting ? state.playSince : nil)
                if state.stage == .starting, !state.buttons.isEmpty {
                    // What to press now, each button with its word: where the player has to do something.
                    HStack(spacing: 22) {
                        ForEach(Array(state.buttons.enumerated()), id: \.offset) { _, button in
                            HStack(spacing: 8) {
                                PadGlyph(button.symbol, size: 17)
                                Text(button.label)
                            }
                        }
                    }
                    .font(size: 15)
                    .foregroundStyle(Color(nsColor: BrandArt.tagline).opacity(0.85))
                    .padding(.top, 26)
                } else if state.stage == .starting, let tip = state.wayOut ?? state.tip {
                    // A tip for new players, quiet, in the banner's blue.
                    HStack(spacing: 12) {
                        HStack(spacing: 6) {
                            ForEach(Array(tip.symbols.enumerated()), id: \.offset) { index, symbol in
                                if index > 0 { Text(verbatim: "+") }
                                PadGlyph(symbol, size: 17)
                            }
                        }
                        Text(tip.text)
                    }
                    .font(size: 15)
                    .foregroundStyle(Color(nsColor: BrandArt.tagline).opacity(0.85))
                    .padding(.top, 26)
                }
            }
            .multilineTextAlignment(.center)
            .padding(Theme.gutter)
    }

    /// No words while Nightforge only works – "at a console nobody wants to know what happens technically" (the user,
    /// 22.11.2026): the start's line only where there is one (LibraryModel.curtainStatus), none behind the game or on
    /// the way back. A space keeps the page's place, so nothing moves when a line comes.
    private var status: String {
        switch state.stage {
        case .starting: return state.step ?? " "
        case .behind, .returning: return " "
        }
    }
}

/// The count of the try and the time since Play, in one quiet line that stands in a place that is there anyway: it ticks
/// once a second, nothing else on the page moves with it (CurtainCount). The clock starts to show after 20 s.
private struct CurtainRunLine: View {
    let tries: String?
    let since: Date?

    var body: some View {
        if let since {
            TimelineView(.periodic(from: since.addingTimeInterval(1), by: 1)) { context in
                Text(CurtainCount.line(tries: tries, elapsed: context.date.timeIntervalSince(since)) ?? " ")
                    .monospacedDigit()
                    .font(size: 14)
                    .foregroundStyle(Theme.muted.opacity(0.75))
                    .frame(height: 22)
            }
        } else {
            Text(tries ?? " ").font(size: 14).foregroundStyle(Theme.mutedColor.opacity(0.75)).frame(height: 22)
        }
    }
}

/// How far an update is: a thin line in the seam's blue, in a gap that's there with or without it.
private struct UpdateBar: View {
    let fraction: Double?
    static let width: CGFloat = 420
    static let height: CGFloat = 4

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(.white.opacity(0.12))
            Capsule().fill(Color(nsColor: BrandArt.seamBlue))
                .frame(width: Self.width * (fraction ?? 0))
        }
        .frame(width: Self.width, height: Self.height)
        .opacity(fraction == nil ? 0 : 1)
        .animation(.linear(duration: 0.4), value: fraction)
        .frame(height: 14)
    }
}

/// Steam's question on the curtain: its window stands where Steam puts it, so the mark gives way, the
/// game's name goes to the top, and a bar at the bottom says how to answer and how to leave.
private struct SteamQuestionFrame: View {
    let game: String
    let wayOut: LaunchTip?
    /// What Steam asks, said at the top, with `seam` round its window once that's there; nil: not known yet.
    var question: GameBackdrop.QuestionLook?
    var seam: CGRect?
    @ObservedObject private var tv = TVLayout.shared

    var body: some View {
        ZStack {
            if let seam {
                // Drawn once where the window stands, on the curtain under it; the window itself is left as it is.
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(Color(nsColor: BrandArt.seamBlue), lineWidth: 2)
                    .shadow(color: Color(nsColor: BrandArt.seamBlue).opacity(0.6), radius: 18)
                    .frame(width: seam.width + 24, height: seam.height + 24)
                    .position(x: seam.midX, y: seam.midY)
                    .transition(.opacity)
            }
            VStack(spacing: 0) {
                Spaced(text: game.uppercased(with: L10n.locale) + " · " + SteamQuestion.title(question?.kind ?? .other).uppercased(with: L10n.locale), kern: 6)
                    .fontWidth(.expanded)
                    .font(size: 18)
                    .foregroundStyle(Color(nsColor: BrandArt.tagline))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.top, max(48, Theme.margins.top))
                    .padding(.horizontal, Theme.margins.side)
                if let note = SteamQuestion.note(question?.kind ?? .other) {
                    Text(note)
                        .font(size: 15)
                        .foregroundStyle(Theme.muted)
                        .padding(.top, 12)
                }
                Spacer()
                HStack(spacing: 48) {
                    answers
                    // Without a controller there's no B to name, and Esc goes to Steam's window.
                    if let wayOut, !wayOut.symbols.isEmpty {
                        HStack(spacing: 10) {
                            ForEach(Array(wayOut.symbols.enumerated()), id: \.offset) { _, symbol in PadGlyph(symbol, size: 20) }
                            Text(question?.kind == .licence ? L10n.t("Cancel") : wayOut.text)
                        }
                    }
                }
                .font(size: 17)
                .foregroundStyle(Color(nsColor: BrandArt.tagline))
                .frame(maxWidth: .infinity)
                .frame(height: 96)
                .padding(.bottom, tv.isOn ? Theme.margins.bottom : 0)  // what a TV may cut off stays empty
                .background(Color(red: 6 / 255, green: 8 / 255, blue: 11 / 255).opacity(0.72))
                .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.08)).frame(height: 1) }
            }
        }
        .animation(.easeInOut(duration: 0.4), value: seam == nil)
    }

    @ViewBuilder private var answers: some View {
        switch question?.answering ?? .mouse {
        case .mouse:
            Text(L10n.t("Answer with the mouse or trackpad"))
        case .allowOnce:
            // Only this sentence changes, no button of its own: the mouse answers this question as before.
            Text(L10n.t("To use the controller, allow it once: Settings › Controller"))
        case .afterRestart:
            // Allowed already: macOS counts it from Nightforge's next start, the mouse answers until then.
            Text(L10n.t("The controller answers here from Nightforge's next start, until then the mouse or trackpad"))
        case .touchpad:
            HStack(spacing: 10) {
                TouchpadMark()
                Text(L10n.t("Touchpad moves the pointer"))
            }
            Text(L10n.t("Press to click"))
            Text(L10n.t("Two fingers scroll"))
        case .stick:
            HStack(spacing: 10) {
                PadGlyph("r.joystick.fill", size: 20)
                Text(L10n.t("Right stick moves the pointer"))
            }
            Text(L10n.t("%@ clicks", question?.click ?? "R2"))
        }
    }
}

/// The pad's touchpad, as small as the button marks beside it.
private struct TouchpadMark: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 5)
            .strokeBorder(lineWidth: 1.8)
            .frame(width: 30, height: 20)
            .overlay(Circle().frame(width: 5, height: 5))
    }
}

/// Widely spaced capitals, as on the banner – still centred: the space after the last letter is
/// made up for on the left.
private struct Spaced: View {
    let text: String
    let kern: CGFloat

    var body: some View {
        Text(verbatim: text).kerning(kern).padding(.leading, kern)
    }
}

/// The banner's night with its blue haze, drawn at a quarter of the screen's size – there's nothing
/// finer in it – and stretched.
private struct BrandNight: View {
    var body: some View {
        GeometryReader { geometry in
            let size = CGSize(width: (geometry.size.width / 4).rounded(), height: (geometry.size.height / 4).rounded())
            if let night = GameBackdrop.picture("night", size: size, scale: 1, draw: {
                BrandArt.nightBackground($0, in: CGRect(origin: .zero, size: size))
            }) {
                Image(decorative: night, scale: 1).resizable().interpolation(.high)
            }
        }
    }
}

/// What the curtain stands on: the night, or in console mode the game's picture as the page had it, with more night where the
/// N and the name stand. One still picture and one still gradient: nothing on it moves or is worked out again.
private struct CurtainGround: View {
    let scene: GameBackdrop.Scene?

    var body: some View {
        if let scene {
            GeometryReader { geometry in
                Image(decorative: scene.picture, scale: 1)
                    .resizable()
                    .scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .clipped()
                    .overlay {
                        EllipticalGradient(stops: [.init(color: Theme.night.opacity(0.86), location: 0), .init(color: Theme.night.opacity(0.7), location: 0.4),
                                                   .init(color: Theme.night.opacity(0.34), location: 1)],
                                           center: UnitPoint(x: 0.5, y: 0.5), startRadiusFraction: 0, endRadiusFraction: 0.62)
                    }
            }
        } else {
            BrandNight()
        }
    }
}

/// The page's upper edge, as it lies under the menu bar (GameBackdrop.coverMenuBar): the same night at the same place.
private struct MenuBarStrip: View {
    @ObservedObject var state: GameBackdrop.State
    let screen: CGSize
    let height: CGFloat

    var body: some View {
        CurtainGround(scene: state.scene)
            .frame(width: screen.width, height: screen.height)
            .frame(width: screen.width, height: height, alignment: .top)
            .clipped()
    }
}

/// The N in brushed metal, its seam a picture of its own on top. The layout counts the N alone;
/// its shadow and the seam's glow reach beyond.
///
/// While it moves (the board "Ladebildschirm wie eine Konsole", variant A, the user's choice of 22.11.2026): a light
/// runs along the seam – BrandArt.seam, from (49, 170) to (332, 440) in the design's units, in the seam's own
/// picture as its mask, so it never leaves it – one run each `seamRun` seconds with no pause, and the seam breathes
/// between 60 and 100 % each `breath` seconds. The seam is the brighter and slower of the two layers, the line under
/// the name (GlideLine) the fainter and quicker; their times share no divisor, so they never fall into step.
/// With "Reduce motion" the seam only breathes.
struct BrandMark: View {
    let moving: Bool
    @Environment(\.displayScale) private var scale
    @Environment(\.reduceMotion) private var reduceMotion
    @State private var along: CGFloat = -0.15
    @State private var bright = false
    private static let height: CGFloat = 230
    static let seamRun: Double = 3.7
    static let breath: Double = 5.3

    var body: some View {
        let unit = Self.height / BrandArt.glyphSize.height
        let reach = BrandArt.reach * unit
        let size = CGSize(width: BrandArt.glyphSize.width * unit + 2 * reach, height: Self.height + 2 * reach)
        let origin = CGPoint(x: reach, y: reach)
        // Shadow and light in proportion to the N, as on the banner (0.78 × the design there).
        let glow = unit / 0.78 * scale
        let metal = GameBackdrop.picture("mark", size: size, scale: scale) {
            BrandArt.drawMark($0, origin: origin, scale: unit, seam: false, glow: glow)
        }
        let seam = GameBackdrop.picture("seam", size: size, scale: scale) {
            BrandArt.drawSeam($0, origin: origin, scale: unit, glow: glow)
        }
        let runs = moving && !reduceMotion
        ZStack {
            if let metal { Image(decorative: metal, scale: scale) }
            if let seam {
                // Two views, not one opacity: at rest it would be 1, where the breath was going anyway, and a repeating animation
                // whose goal doesn't change goes on – the whole game long, at 8 % of a core (God of War, 24.12.2026).
                if moving {
                    Image(decorative: seam, scale: scale).opacity(bright ? 1 : 0.6)
                } else {
                    Image(decorative: seam, scale: scale)
                }
                if runs {
                    // The seam's ends in the picture: BrandArt.seam, scaled and placed as drawSeam draws it.
                    let from = CGPoint(x: origin.x + BrandArt.seam.0.x * unit, y: origin.y + BrandArt.seam.0.y * unit)
                    let to = CGPoint(x: origin.x + BrandArt.seam.1.x * unit, y: origin.y + BrandArt.seam.1.y * unit)
                    Circle()
                        .fill(RadialGradient(colors: [.white, Color(red: 0.85, green: 0.93, blue: 1), Color(nsColor: BrandArt.seamBlue).opacity(0.6), .clear],
                                             center: .center, startRadius: 0, endRadius: 62))
                        .frame(width: 124, height: 124)
                        .offset(x: from.x + (to.x - from.x) * along - size.width / 2,
                                y: from.y + (to.y - from.y) * along - size.height / 2)
                        .frame(width: size.width, height: size.height)
                        .mask { Image(decorative: seam, scale: scale) }
                        .blendMode(.plusLighter)
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .padding(-reach)
        .task(id: [moving, reduceMotion]) {
            await Self.still { along = -0.15; bright = false }
            guard moving else { return }
            try? await Task.sleep(for: .milliseconds(300))  // once the page has its size
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: Self.breath).repeatForever(autoreverses: true)) { bright = true }
            // Off one end and in at the other: a light that never stops, the step between runs hidden past the seam's ends.
            if !reduceMotion { withAnimation(.linear(duration: Self.seamRun).repeatForever(autoreverses: false)) { along = 1.15 } }
        }
    }

    /// A change with no animation. It doesn't end a repeating one for sure: what glows only while it moves isn't there at rest.
    @MainActor static func still(_ change: () -> Void) async {
        var quiet = Transaction()
        quiet.disablesAnimations = true
        withTransaction(quiet, change)
    }
}

/// Under the game's name: a short light (80 pt) that glides to and fro on a faint line (300 pt), fainter and quicker
/// than the seam's light (variant A). Nothing with "Reduce motion", nor while an update's bar has the place below.
struct GlideLine: View {
    let moving: Bool
    @Environment(\.reduceMotion) private var reduceMotion
    @State private var right = false
    static let width: CGFloat = 300
    static let light: CGFloat = 80
    /// One way; to and fro takes twice as long.
    static let glide: Double = 2.3

    var body: some View {
        let runs = moving && !reduceMotion
        ZStack {
            // Gone at rest, not only clear: a light that can't be seen glided on behind the game (RestingLightTest).
            if runs {
                ZStack {
                    Capsule().fill(.white.opacity(0.06))
                    Capsule()
                        .fill(LinearGradient(colors: [.clear, Color(nsColor: BrandArt.seamBlue), Color(red: 0.81, green: 0.89, blue: 1),
                                                      Color(nsColor: BrandArt.seamBlue), .clear], startPoint: .leading, endPoint: .trailing))
                        .frame(width: Self.light)
                        .offset(x: (right ? 1 : -1) * (Self.width - Self.light) / 2)
                        .opacity(0.7)
                }
                .transition(.opacity)
            }
        }
        .frame(width: Self.width, height: 2)
        .clipped()
        .animation(.easeInOut(duration: 0.5), value: runs)
        .task(id: runs) {
            await BrandMark.still { right = false }
            guard runs else { return }
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: Self.glide).repeatForever(autoreverses: true)) { right = true }
        }
    }
}
