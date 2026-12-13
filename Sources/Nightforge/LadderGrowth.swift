import Foundation

/// A way the diagnosis named that the game's ladder lacks, put on the ladder instead of skipped (docs/
/// ENTWURF-SMARTER-START.md 3.4). Far Cry 3, 13.12.2026: the diagnosis said "start on wined3d", the ladder was DXMT,
/// DXVK, D3DMetal, and `NextStart.way` quietly took the next one. Pure decisions here; the start loop saves and says.
enum LadderGrowth {
    struct Grown: Equatable {
        var ladder: [LaunchAttempt]
        var added: LaunchAttempt
        /// The rule that named it.
        var rule: String
    }

    /// The ladder with the layer the failed start's diagnosis points to, when it isn't on it at all. At the end,
    /// without switches, and only where Nightforge can start it (D3DMetal needs the engine part). Never for a game
    /// with an anti-cheat (its way doesn't change by itself), never for a layer that had its start already.
    static func grown(ladder: [LaunchAttempt], index: Int, found: [StartDiagnosis], antiCheat: Bool,
                      d3dMetal: Bool = Engine.d3dMetalReady) -> Grown? {
        guard !antiCheat, ladder.indices.contains(index),
              let pointer = NextStart.pointer(in: found), case .layer(let layer)? = pointer.remedy,
              layer != .automatic, layer != ladder[index].graphics, !ladder.contains(where: { $0.graphics == layer }),
              layer != .d3dmetal || d3dMetal
        else { return nil }
        let added = LaunchAttempt(graphics: layer)
        return Grown(ladder: ladder + [added], added: added, rule: pointer.id)
    }

    /// The line for the log.
    static func line(_ game: String, _ grown: Grown) -> String {
        "\(game): on to \(grown.added.label), added: the diagnosis named it (\(grown.rule))"
    }

    // MARK: - What the game keeps

    private static func key(_ game: GameID) -> String { "launchHealth.added.\(game.key)" }

    /// The ways added to the game's ladder so far, as their ids.
    static func kept(_ game: GameID, defaults: UserDefaults = .standard) -> [String] {
        defaults.stringArray(forKey: key(game)) ?? []
    }

    static func keep(_ added: LaunchAttempt, for game: GameID, defaults: UserDefaults = .standard) {
        let now = kept(game, defaults: defaults)
        if !now.contains(added.id) { defaults.set(now + [added.id], forKey: key(game)) }
    }

    /// The ladder the files give, with the ways kept for the game at its end. A way the ladder has already isn't
    /// added twice.
    static func applied(_ ladder: [LaunchAttempt], game: GameID, defaults: UserDefaults = .standard) -> [LaunchAttempt] {
        var list = ladder
        for id in kept(game, defaults: defaults) {
            let parts = id.split(separator: " ").map(String.init)
            guard let layer = parts.first.flatMap(GraphicsLayer.init(rawValue:)), !list.contains(where: { $0.graphics == layer }) else { continue }
            list.append(LaunchAttempt(graphics: layer, arguments: Array(parts.dropFirst())))
        }
        return list
    }

    static func forget(_ game: GameID, defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: key(game))
    }
}
