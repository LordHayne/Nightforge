import Foundation
import SwiftUI
import notify

/// The performance HUD ("Leistungsanzeige") while a game runs: whether the game's way can show or hide it at once,
/// and the ask to our DXMT that does it (engine/patches/dxmt-0.80-hud-toggle.patch). Switched in the controller
/// menu (`OverlayHUDTile`) and in Settings; kept where it was kept before, so the rule of the options stays.
///
/// What decides it (13.12.2026, and the test program of 8.11.):
/// - Metal loads Apple's HUD only when a game makes its device, from MTL_HUD_ENABLED, the app's MetalHudEnabled or its
///   MetalForceHudEnabled default (the three sit together in Metal, read there once). Nothing loads it later.
/// - A layer's `developerHUDProperties` (`mode` default or disabled) shows or hides a HUD that was loaded – from inside
///   the game's process, on the layer that draws. Nightforge can reach it only where that code is ours: DXMT's
///   winemetal.so. A game started without the HUD gets it from its next start.
/// - D3DMetal is Apple's and closed; DXVK draws through MoltenVK on a layer winecx's Mac driver makes, and DXVK's own
///   HUD reads dxvk.conf once: both from the next start. WineD3D draws with OpenGL, where the HUD shows nothing.
/// - Mac versions read MetalForceHudEnabled at their start (MacGameHUD).
/// - A game with an anti-cheat or a cheat protection of its own (NextStart.handsOff) is never asked while it runs.
enum HUDSwitch {
    /// How the switch reaches the game that runs.
    enum Reach: Equatable {
        /// Shown or hidden at once.
        case live
        /// From the game's next start.
        case nextStart
        /// From the next start, and the card says why: a game with an anti-cheat is never asked while it runs.
        case handsOff
        /// Shows nothing here: no switch.
        case none
    }

    /// What a Windows game in Nightforge's Wine had at its start.
    struct Start: Equatable {
        /// The HUD came up with it (MTL_HUD_ENABLED with `variable`).
        var shown: Bool
        /// Its DXMT listens, so it can be asked while it runs.
        var live: Bool
    }

    /// At a Windows game's start: only a game that started with the HUD, on DXMT with the patch, without an anti-cheat.
    nonisolated static func start(shown: Bool, graphics: GraphicsLayer?, handsOff: Bool, dxmtListens: Bool) -> Start {
        Start(shown: shown, live: shown && graphics == .dxmt && !handsOff && dxmtListens)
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
            return start?.live == true && graphics == .dxmt ? .live : .nextStart
        }
    }

    /// The card: shown at once, or the sentence under it.
    nonisolated static func availability(_ reach: Reach) -> OverlayAvailability {
        switch reach {
        case .live: return .ready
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

    /// The variable that has our DXMT listen (nightforge_hud.h).
    nonisolated static let variable = "DXMT_HUD_TOGGLE"

    /// What a start with the HUD gets: Apple's HUD, and our DXMT listening. Nothing without it – the HUD can't be shown
    /// later then, and a game whose player doesn't want it carries nothing of it.
    nonisolated static func environment(shown: Bool) -> [String: String] {
        shown ? ["MTL_HUD_ENABLED": "1", variable: "1"] : [:]
    }

    // MARK: - The ask

    nonisolated static let defaultName = "io.github.lordhayne.nightforge.hud"
    /// Another name for the tests: nothing of theirs may reach a game that runs.
    @MainActor static var name = defaultName
    @MainActor private static var token: Int32 = -1
    @MainActor private static var tokenName = ""

    /// The notification's state for a wish: 1 shows, 2 hides (nightforge_hud_wanted).
    nonisolated static func state(shown: Bool) -> UInt64 { shown ? 1 : 2 }

    /// Asks every DXMT that listens to show or hide the HUD; it does so with its next frame (a game stopped under the
    /// overlay, once it runs on). A test program never asks on the real name. True when the ask went out.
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

    // MARK: - Does the engine's DXMT listen?

    /// Where an engine keeps DXMT's Unix half (Engine.installGraphics puts it there).
    nonisolated static func winemetal(wine: URL) -> URL {
        wine.deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("lib/wine/\(WineFolders.unix)/winemetal.so")
    }

    nonisolated static func dxmtListens(wine: URL) -> Bool { listens(winemetal: winemetal(wine: wine)) }

    /// Whether a winemetal.so has the patch: the notification's name, as C keeps it, is in the file. A graphics package
    /// built before it hasn't, and the card then says "from the next start". Read once per file, size and date.
    nonisolated static func listens(winemetal file: URL) -> Bool {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: file.path),
              let size = attributes[.size] as? Int, let date = attributes[.modificationDate] as? Date
        else { return false }
        let key = "\(file.path)|\(size)|\(date.timeIntervalSince1970)"
        if let known = looked.withLock({ $0[key] }) { return known }
        let found = (try? Data(contentsOf: file, options: .alwaysMapped))
            .map { $0.range(of: Data(defaultName.utf8) + [0]) != nil } ?? false
        looked.withLock { $0[key] = found }
        return found
    }

    private static let looked = LockedValue<[String: Bool]>([:])
}

/// The HUD as the controller menu shows it.
struct OverlayHUD: Equatable {
    /// The switch as it's kept now.
    var shown: Bool
    var reach: HUDSwitch.Reach
}

/// The performance HUD: A turns it on or off, left off, right on. At once where the game's way listens, otherwise
/// from the next start, which the card then says.
struct OverlayHUDTile: OverlayTile {
    let id = "hud"
    let zone = OverlayZone.control
    var title: String { L10n.t("Performance HUD") }

    func availability(in context: OverlayContext) -> OverlayAvailability {
        context.hud.map { HUDSwitch.availability($0.reach) } ?? .hidden
    }

    func focus(in context: OverlayContext) -> OverlayFocus? {
        OverlayFocus(id: "overlay.hud", activate: { MainActor.assumeIsolated { GameOverlay.setHUD(nil) } },
                     adjust: { dx in MainActor.assumeIsolated { if dx != 0 { GameOverlay.setHUD(dx > 0) } } })
    }

    @MainActor func view(in context: OverlayContext, metrics m: OverlayMetrics) -> AnyView {
        guard let hud = context.hud else { return AnyView(EmptyView()) }
        return AnyView(HStack(spacing: m(12)) {
            Text(title)
                .font(size: m.text(24))
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
                .minimumScaleFactor(OverlaySegments.give)
            Spacer(minLength: 0)
            OverlaySwitch(isOn: hud.shown, metrics: m)
        }
        .accessibilityValue(hud.shown ? L10n.t("On") : L10n.t("Off")))
    }
}
