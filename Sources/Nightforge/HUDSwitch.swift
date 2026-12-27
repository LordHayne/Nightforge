import Foundation
import SwiftUI
import notify

/// The performance HUD ("Leistungsanzeige") while a game runs: whether the game's way can show or hide it at once,
/// and the ask to Nightforge's library in the game that does it (wrapper/game-window.m). Switched in the controller
/// menu (`OverlayHUDTile`) and in Settings; kept where it was kept before, so the rule of the options stays.
///
/// What decides it (13.12.2026, the test program of 8.11., and 24.12.2026):
/// - Metal loads Apple's HUD only when a game makes its device, from MTL_HUD_ENABLED, the app's MetalHudEnabled or its
///   MetalForceHudEnabled default (the three sit together in Metal, read there once). Nothing loads it later.
/// - A layer's `developerHUDProperties` (`mode` default or disabled) shows or hides a HUD that was loaded – from inside
///   the game's process, on the layer that draws. Nightforge's library is there with the start's permit (PlayPermit), on
///   every way that draws with Metal: D3DMetal, DXMT, DXVK through MoltenVK.
/// - A game started without the HUD gets a line of Nightforge's own at once, the frames per second, and Apple's display
///   from its next start. Loading Apple's hidden, in advance, would cost every game about half a millisecond a frame.
/// - WineD3D draws with OpenGL, where neither shows anything.
/// - Mac versions read MetalForceHudEnabled at their start (MacGameHUD).
/// - A game with an anti-cheat or a cheat protection of its own (NextStart.handsOff) is never asked while it runs.
enum HUDSwitch {
    /// How the switch reaches the game that runs.
    enum Reach: Equatable {
        /// Shown or hidden at once.
        case live
        /// Nightforge's own line at once, Apple's display from the next start: the game started without it.
        case line
        /// From the game's next start.
        case nextStart
        /// From the next start, and the card says why: a game with an anti-cheat is never asked while it runs.
        case handsOff
        /// Shows nothing here: no switch.
        case none
    }

    /// What a Windows game in Nightforge's Wine had at its start.
    struct Start: Equatable {
        /// Apple's HUD came up with it (MTL_HUD_ENABLED).
        var shown: Bool
        /// Nightforge's library listens in it (PlayPermit), so it can be asked while it runs.
        var listens: Bool
    }

    /// At a Windows game's start: any way that draws with Metal, never one with an anti-cheat.
    nonisolated static func start(shown: Bool, graphics: GraphicsLayer?, handsOff: Bool) -> Start {
        Start(shown: shown, listens: graphics != nil && graphics != .wined3d && !handsOff)
    }

    /// `builtIn`: a game in Nightforge's Wine (graphics then known); `reachesMac`: a Mac version Nightforge starts
    /// itself (MacGameHUD.reaches); `start`: what the game had at its start, nil where Nightforge didn't note it.
    nonisolated static func reach(platform: Platform?, builtIn: Bool, reachesMac: Bool, graphics: GraphicsLayer?,
                                  handsOff: Bool, start: Start?) -> Reach {
        switch platform {
        case nil: return .none
        case .mac?: return reachesMac ? .nextStart : .none
        case .windows?:
            if builtIn, graphics == .wined3d { return .none }
            if handsOff { return .handsOff }
            guard let start, start.listens else { return .nextStart }
            return start.shown ? .live : .line
        }
    }

    /// The card: shown at once, or the sentence under it. `shown`: the switch as it's kept now; the line off again is
    /// simply off. `paused`: the game is stopped under the menu, so nothing changes in its picture before it runs on. The
    /// card says that (God of War, 24.12.2026: switched off, still there behind the menu, and the player quit the game).
    nonisolated static func availability(_ reach: Reach, shown: Bool = true, paused: Bool = false) -> OverlayAvailability {
        switch reach {
        case .line where paused && shown: return .onceItRuns(L10n.t("FPS once you continue, the rest from the next start."))
        case .live where paused, .line where paused:
            return .onceItRuns(shown ? L10n.t("Shows up once you continue playing.") : L10n.t("Goes away once you continue playing."))
        case .live: return .ready
        case .line: return shown ? .nextStart(L10n.t("FPS now, everything else from the next start.")) : .ready
        case .nextStart: return .nextStart(L10n.t("Applies from the next start."))
        case .handsOff: return .nextStart(L10n.t("In games with anti-cheat, from the next start."))
        case .none: return .hidden
        }
    }

    /// The controller menu's card, nil where it shows nothing. `kept`: the switch as Settings or the options have it.
    nonisolated static func card(platform: Platform?, builtIn: Bool, reachesMac: Bool, graphics: GraphicsLayer?,
                                 handsOff: Bool, start: Start?, kept: Bool) -> OverlayHUD? {
        let reach = reach(platform: platform, builtIn: builtIn, reachesMac: reachesMac, graphics: graphics, handsOff: handsOff, start: start)
        return reach == .none ? nil : OverlayHUD(shown: kept, reach: reach)
    }

    /// Where the switch is kept, as before: Nightforge's own games and the Mac versions it starts share the one in
    /// Settings (Prefs.performanceHUD), a game in one of the player's CrossOver bottles has its own option.
    nonisolated static func keptInSettings(platform: Platform, builtIn: Bool) -> Bool { platform == .mac || builtIn }

    nonisolated static func kept(platform: Platform, builtIn: Bool, options: GameOptions) -> Bool {
        keptInSettings(platform: platform, builtIn: builtIn) ? Prefs.performanceHUD : options.metalHUD
    }

    /// Keeps the player's choice where `kept` reads it.
    static func keep(_ shown: Bool, for game: Game, defaults: UserDefaults = .standard) {
        if keptInSettings(platform: game.platform, builtIn: game.bottle.isBuiltIn) {
            defaults.set(shown, forKey: Prefs.Keys.performanceHUD)
        } else {
            var options = GameOptionsStore.load(game.gameID)
            options.metalHUD = shown
            GameOptionsStore.save(options, for: game.gameID)
        }
    }

    // MARK: - The game's environment

    /// The variable that has a DXMT with engine/patches/dxmt-0.80-hud-toggle.patch listen too (nightforge_hud.h). No
    /// graphics package has it; where one does, it does the same as Nightforge's library, on the same layer.
    nonisolated static let variable = "DXMT_HUD_TOGGLE"

    /// What a start with the HUD gets. Nothing without it: a game whose player doesn't want it carries nothing of it.
    nonisolated static func environment(shown: Bool) -> [String: String] {
        shown ? ["MTL_HUD_ENABLED": "1", variable: "1"] : [:]
    }

    // MARK: - The ask

    nonisolated static let defaultName = "io.github.lordhayne.nightforge.hud"
    /// Another name for the tests: nothing of theirs may reach a game that runs.
    @MainActor static var name = defaultName
    @MainActor private static var token: Int32 = -1
    @MainActor private static var tokenName = ""

    /// The notification's state for a wish: 1 shows, 2 hides (game-window.m, begin).
    nonisolated static func state(shown: Bool) -> UInt64 { shown ? 1 : 2 }

    /// Asks the game that listens to show or hide it, at once (one stopped under the overlay, once it runs on). A test
    /// program never asks on the real name. True when the ask went out.
    @MainActor @discardableResult
    static func ask(shown: Bool) -> Bool {
        guard !(TestGuard.testProgram && name == defaultName) else { return false }
        if token < 0 || tokenName != name {
            var fresh: Int32 = -1
            guard notify_register_check(name, &fresh) == NOTIFY_STATUS_OK else { return false }
            if token >= 0 { notify_cancel(token) }
            token = fresh
            tokenName = name
        }
        guard notify_set_state(token, state(shown: shown)) == NOTIFY_STATUS_OK else { return false }
        return notify_post(name) == NOTIFY_STATUS_OK
    }
}

/// The HUD as the controller menu shows it.
struct OverlayHUD: Equatable {
    /// The switch as it's kept now.
    var shown: Bool
    var reach: HUDSwitch.Reach
}

/// The performance HUD: A turns it on or off, left off, right on. At once where the game listens, otherwise from the
/// next start, which the row then says.
struct OverlayHUDTile: OverlayTile {
    let id = "hud"
    let zone = OverlayZone.control
    var title: String { L10n.t("Performance HUD") }

    func availability(in context: OverlayContext) -> OverlayAvailability {
        context.hud.map { HUDSwitch.availability($0.reach, shown: $0.shown, paused: context.stillness == .paused) } ?? .hidden
    }

    func focus(in context: OverlayContext) -> OverlayFocus? {
        OverlayFocus(id: "overlay.hud", activate: { MainActor.assumeIsolated { GameOverlay.setHUD(nil) } },
                     adjust: { dx in MainActor.assumeIsolated { if dx != 0 { GameOverlay.setHUD(dx > 0) } } })
    }

    @MainActor func view(in context: OverlayContext, metrics m: OverlayMetrics) -> AnyView {
        guard let hud = context.hud else { return AnyView(EmptyView()) }
        return AnyView(OverlayLine(title: title, metrics: m) {
            OverlaySwitch(isOn: hud.shown, metrics: m)
        }
        .accessibilityValue(hud.shown ? L10n.t("On") : L10n.t("Off")))
    }
}
