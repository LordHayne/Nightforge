import CoreGraphics
import Foundation

/// Console mode (0.4 "like a console", the user's choice of 22.11.2026: variant A, the glass question): one switch for
/// playing with the controller. Nightforge fills the screen on whatever screen it is on, and the Dock stays out of
/// sight while games are played (DockAutoHide). It's asked for once, as soon as a controller is connected, in place of
/// the old "Full screen for the controller?"; draft docs/ENTWURF-KONSOLENMODUS.md.
///
/// The rules here; the switching itself is LibraryModel.setConsoleMode, the request LibraryView's sheet.
enum ConsoleMode {
    /// On: kept across Nightforge's and the Mac's restarts.
    static let onKey = "console.modeOn"
    /// The request came once, answered either way: Nightforge doesn't ask again by itself.
    static let askedKey = "console.modeAsked"

    static func isOn(_ defaults: UserDefaults = .standard) -> Bool { defaults.bool(forKey: onKey) }
    static func asked(_ defaults: UserDefaults = .standard) -> Bool { defaults.bool(forKey: askedKey) }

    /// Whether the request comes now: never asked before, the mode off, a controller connected, Nightforge in front, the
    /// first start's setup over, no game, nothing open (a sheet, a menu, the keyboard). Any screen counts, a TV too –
    /// the old request came only on the MacBook's own. Someone who chose full screen before is asked once as well.
    static func offers(asked: Bool, on: Bool, padConnected: Bool, inFront: Bool, firstStart: Bool, gameOn: Bool,
                       somethingOpen: Bool) -> Bool {
        !asked && !on && padConnected && inFront && !firstStart && !gameOn && !somethingOpen
    }

    /// The second sheet after "Console Mode" (the user's choice of 23.11.2026, docs/ENTWURF-STEAM-PAD.md section 4, point 1)
    /// came once, answered either way: not asked again by itself. Settings › Controller keeps the line.
    static let accessAskedKey = "console.accessAsked"

    static func accessAsked(_ defaults: UserDefaults = .standard) -> Bool { defaults.bool(forKey: accessAskedKey) }

    /// Whether "Also in Steam's windows?" follows A on "Console Mode": only while the Accessibility permission is missing
    /// (`allowed`: macOS's preflight, or the switch on and counting after a restart – PadPointerAccess.state), the pad's
    /// pointer is on (it's what the permission is for), the sheet never came before, and never in the middle of a game's start
    /// or with a game on.
    static func asksForAccess(allowed: Bool, pointerOn: Bool, askedBefore: Bool, starting: Bool, gameOn: Bool) -> Bool {
        !allowed && pointerOn && !askedBefore && !starting && !gameOn
    }

    /// How long the second sheet waits after the first one: console mode goes into full screen at once, and a sheet opened
    /// during that would come on the window's way there.
    static let accessSheetAfter: TimeInterval = 1.2

    /// Esc at the top of the keyboard, with nothing to go back from: it leaves Nightforge's full screen, but never
    /// console mode – a keyboard on the sofa, a press by mistake. ⌃⌘F, View › Full Screen and the small menu do.
    static func escLeavesFullScreen(consoleMode: Bool) -> Bool { !consoleMode }

    /// A TV unplugged: Nightforge leaves a full screen it made there (GameDisplay.leavesFullScreen) – not in console
    /// mode, where it stays full screen on the Mac's screen.
    static func leavesFullScreenOffTV(consoleMode: Bool, wouldLeave: Bool) -> Bool { !consoleMode && wouldLeave }

    /// At the start, and after the window moved to another screen: full screen, whichever screen it is.
    static func wantsFullScreen(consoleMode: Bool, fullScreen: Bool) -> Bool { consoleMode && !fullScreen }

    /// The full-screen switch of a player at the keyboard (⌃⌘F, View › Full Screen, the green button) in console mode
    /// ends console mode, not only the full screen: it stays one switch, with no full screen of its own beneath.
    static func toggleEndsConsoleMode(consoleMode: Bool) -> Bool { consoleMode }

    /// Whether the full screen is whole: no title bar, the window's frame the screen's, the menu bar and the Dock hidden
    /// (`barHidden`) or the pointer has brought them (`peeking`). FullScreen.isOn only says the window was put there once.
    static func fullScreenIntact(window: CGRect, screen: CGRect, titled: Bool, barHidden: Bool, peeking: Bool) -> Bool {
        !titled && abs(window.minX - screen.minX) <= 1 && abs(window.minY - screen.minY) <= 1
            && abs(window.width - screen.width) <= 1 && abs(window.height - screen.height) <= 1 && (barHidden || peeking)
    }

    /// Whether console mode looks at the window again and puts it right: it's on, no game is on, Nightforge is in front and
    /// the full screen isn't whole (fullScreenIntact) – after a game, the menu bar stood above the window on a TV
    /// (13.12.2026), though Nightforge counted itself as full screen.
    static func repairsFullScreen(consoleMode: Bool, gameOn: Bool, inFront: Bool, intact: Bool) -> Bool {
        consoleMode && !gameOn && inFront && !intact
    }

    /// When the look comes after a game, in seconds: macOS hands the screen back in steps, the first look is too early on its own.
    static let fullScreenLooks: [TimeInterval] = [0.4, 1.5, 4]

    /// A TV connected (or there at the start), what console mode does about it. `auto`: the player's switch "start by
    /// itself on a TV". `askedThisTV`: this TV was asked about before. `wait`: not now, look again in a moment.
    enum TVConnect: Equatable { case none, wait, ask, start }

    static func onTVConnected(consoleMode: Bool, auto: Bool, askedThisTV: Bool, firstStart: Bool, gameOn: Bool, inFront: Bool,
                              somethingOpen: Bool, requestUp: Bool) -> TVConnect {
        guard !consoleMode else { return .none }
        if auto { return firstStart || gameOn ? .wait : .start }
        guard !askedThisTV else { return .none }
        return inFront && !firstStart && !gameOn && !somethingOpen && !requestUp ? .ask : .wait
    }

    /// How often, and how long, a waiting TV request looks again.
    static let tvLook: TimeInterval = 2
    static let tvLooks = 45

    /// The player's switch: console mode starts by itself when a TV is connected. Off by default.
    static let tvAutoKey = "console.startOnTV"
    static func tvAuto(_ defaults: UserDefaults = .standard) -> Bool { defaults.bool(forKey: tvAutoKey) }

    /// The player's switch: in console mode on a TV the sound goes to the TV's output (HDMI, DisplayPort) from any other
    /// output, headphones too, and back when console mode ends (GameAudio). On by default; unset counts as on.
    static let soundOnTVKey = "console.soundOnTV"
    static func soundOnTV(_ defaults: UserDefaults = .standard) -> Bool { defaults.object(forKey: soundOnTVKey) as? Bool ?? true }

    /// Where the pad's highlight goes at once in console mode, before any press (Heinzel for the user, 23.11.2026).
    enum FocusPlace: Equatable { case none, dialog, panel }

    /// The highlight stands at once where it is the pad's only one: in a dialog or sheet in front (`dialogInFront`),
    /// and in an open panel of the main window (the small menu, the quick menu, a game's options, `panelOpen`). Not on
    /// the library's and Home's levels: there the pad's mark is the selected game, and a ring on a button would take
    /// the pad from the games (B leads "from the buttons back to the games", PadRules). Not where one stands already
    /// (`focused`), nor with a game on, nor outside console mode – there it shows once the pad moved, as before.
    static func focusPlace(consoleMode: Bool, focused: Bool, dialogInFront: Bool, panelOpen: Bool, gameOn: Bool) -> FocusPlace {
        guard consoleMode, !focused, !gameOn else { return .none }
        if dialogInFront { return .dialog }
        return panelOpen ? .panel : .none
    }

    /// How often console mode looks whether a highlight is due: a dialog opening shows it within this.
    static let focusLook: TimeInterval = 0.25

    /// Whether that look runs at all: in console mode, Nightforge in front, no game on. Behind a game, or with another
    /// app in front, there's no beat (docs/AUDIT-0.3.5.md, E1); Nightforge's activation starts it again.
    static func focusWatchRuns(consoleMode: Bool, inFront: Bool, gameOn: Bool) -> Bool { consoleMode && inFront && !gameOn }

    enum FocusLook: Equatable { case look, skip, end }

    /// One beat of that watch: it ends only when the mode is off, a game runs or Nightforge is behind. A beat without a key
    /// window – going into full screen, right when setConsoleMode switches it and starts the watch – only skips that beat;
    /// it used to end the watch, and the highlight came back only with the next activation (audit K1, 23.11.2026).
    static func focusLook(consoleMode: Bool, inFront: Bool, gameOn: Bool, keyWindow: Bool) -> FocusLook {
        guard focusWatchRuns(consoleMode: consoleMode, inFront: inFront, gameOn: gameOn) else { return .end }
        return keyWindow ? .look : .skip
    }
}
