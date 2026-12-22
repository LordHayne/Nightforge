import Foundation

/// The small window some games show while they load, before they draw a thing: Kingdom Come: Deliverance puts up a picture of
/// 812×416 for ten seconds and more, then plays over the whole screen (22.12.2026). The curtain took it for the game's
/// picture and went, and the player saw the picture, the desktop behind it and a black screen. Now it stays up until the
/// game's own window is there.
///
/// A window that waits for the player looks just the same from outside – a launcher's Play, a licence, a choice – and must
/// never be hidden for long. So the curtain only stays while all of this holds, and in doubt it goes as it did before:
/// - The window is small, less than half the screen's area.
/// - The game had loaded no Direct3D when it came up, though its files say it draws with one. In the 98 starts kept until
///   22.12.2026 with Wine's log of libraries, every window that was the game's picture had one loaded, Gunman Contracts'
///   960×632 too; Kingdom Come's start picture had none.
/// - The game works: a window waiting for a click uses next to no processor, a game that loads does.
/// - The player hasn't clicked, and nothing asks (the curtain lies under a question as ever).
/// - It hasn't stood for `patience`.
struct StartWindow {
    /// What a look sees.
    struct Look {
        var now: Date
        /// The biggest window on the Space shown ("812×416", GameProcesses.windowSize), nil without a picture there.
        var size: String?
        var screen: CGSize?
        /// The processor time of the game's processes so far; nil when it can't be told.
        var cpu: TimeInterval?
        var playerActed: Bool
    }

    /// Why the curtain no longer waits for a start window to go.
    enum End: Equatable {
        /// The game's own window came.
        case grew
        /// The game does nothing: it waits for the player.
        case idle
        case player
        /// It stood for as long as the curtain waits.
        case patience
    }

    static let patience: TimeInterval = 20
    /// For a game whose start window stood longer than `patience` and then went after all, from its next start on.
    static let slowPatience: TimeInterval = 40
    /// Without work for this long, a game waits for the player. What counts as work is PictureWatch's share of a core.
    static let idleSpan: TimeInterval = 3
    static let smallShare = 0.5

    /// How long this start waits; 0 where the game's small window is all there is (`stays`).
    let patience: TimeInterval
    private(set) var began: Date?
    private(set) var end: End?
    /// Decided at the first picture: nothing to wait for, or no longer.
    private var over = false
    private var worked: (at: Date, cpu: TimeInterval)?

    init(patience: TimeInterval = StartWindow.patience) { self.patience = patience }

    /// The curtain stays up over the window now shown.
    var waits: Bool { began != nil && !over }
    /// The first picture is small and decides: whether the game has Direct3D by then is worth a read of the log.
    func undecided(_ size: String?, screen: CGSize?) -> Bool {
        began == nil && !over && patience > 0 && size.map { Self.isSmall($0, screen: screen) } == true
    }

    /// Whether the curtain waits, after this look. `drawsNothingYet`: read at the first picture when it's small (`undecided`).
    mutating func look(_ look: Look, drawsNothingYet: Bool) -> Bool {
        guard !over else { return false }
        // The start window goes a moment before the game's comes: no picture then, and the wait goes on.
        guard let size = look.size else { return waits }
        guard Self.isSmall(size, screen: look.screen) else { return finish(began == nil ? nil : .grew) }
        guard let began else {
            guard patience > 0, drawsNothingYet else { return finish(nil) }
            self.began = look.now
            worked = look.cpu.map { (look.now, $0) }
            return true
        }
        if look.playerActed { return finish(.player) }
        if look.now.timeIntervalSince(began) >= patience { return finish(.patience) }
        if let cpu = look.cpu {
            let since = worked ?? (look.now, cpu), span = look.now.timeIntervalSince(since.at)
            if worked == nil || cpu - since.cpu >= PictureWatch.busyShare * max(span, 1) { worked = (look.now, cpu) }
            else if span >= Self.idleSpan { return finish(.idle) }
        }
        return true
    }

    private mutating func finish(_ why: End?) -> Bool {
        over = true
        end = why
        return false
    }

    static func isSmall(_ size: String, screen: CGSize?) -> Bool {
        let sides = size.split(separator: "×").compactMap { Double($0) }
        guard let screen, sides.count == 2, screen.width > 0, screen.height > 0 else { return false }
        return sides[0] * sides[1] < smallShare * screen.width * screen.height
    }

    /// Whether a game's small window can be a start window at all: a Windows game whose files name a Direct3D, and that
    /// isn't known for a window of its own the player answers (Unity's, a launcher's: LaunchHealth.showsOwnWindow).
    static func canBe(windows: Bool, analysis: GameAnalysis?) -> Bool {
        guard windows, let analysis, !LaunchHealth.showsOwnWindow(analysis) else { return false }
        return !analysis.apis.isDisjoint(with: [.legacy, .d3d9, .d3d10, .d3d11, .d3d12])
    }

    /// Whether the log since the start says that the game runs and has no Direct3D loaded yet. False when it doesn't say
    /// (no line of the game's libraries): the curtain goes by the window alone then, as before.
    static func drawsNothingYet(_ reading: CloserLook.Reading) -> Bool {
        reading.channelsOn && !reading.lastLibraries.isEmpty
            && !reading.graphics.contains { $0.hasPrefix("d3d") || $0 == "ddraw.dll" }
    }

    // MARK: - Learned

    /// What the last start with a full wait showed, by game: `slowPatience` when the window went after all, 0 when it stayed.
    private static func key(_ game: GameID) -> String { "startWindow.\(game.key)" }

    static func patience(for game: GameID, _ defaults: UserDefaults = .standard) -> TimeInterval {
        (defaults.object(forKey: key(game)) as? Double).map { min(max($0, 0), slowPatience) } ?? patience
    }

    static func learn(_ game: GameID, grewLater: Bool, _ defaults: UserDefaults = .standard) {
        defaults.set(grewLater ? slowPatience : 0, forKey: key(game))
    }

    static func forget(_ game: GameID, _ defaults: UserDefaults = .standard) { defaults.removeObject(forKey: key(game)) }

    /// For wine.log.
    static func line(_ end: End, game: String, size: String?, seconds: TimeInterval) -> String {
        let after = "after \(Int(seconds.rounded())) s"
        switch end {
        case .grew: return "\(game)'s start window made way for the game's own (\(size ?? "none")) \(after)"
        case .idle: return "\(game) does nothing behind its small window: it waits for the player, \(after)"
        case .player: return "the player clicked at \(game)'s small window, \(after)"
        case .patience: return "\(game)'s small window still stands \(after): the curtain waits no longer"
        }
    }
}
