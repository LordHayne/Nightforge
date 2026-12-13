import Foundation

/// Blizzard's free games on the Mac, as cards before they're installed, and the first download of a game, which
/// product.db lists like an update.
///
/// Why the library knew StarCraft II before the Agent's list called it installed (12.12.): during a first
/// download the Agent already lists the product with its folder and its final size (`totalBytes`; the card said 26.96 GB),
/// `installed` and `playable` on and `updateComplete` off – the very look of an installed game with an update waiting.
/// The card therefore had Play, and a press found "an update waiting" (BattleNetUpdate) while the Agent was still
/// loading; the game, started anyway, fetched what was missing itself, slowly. `firstLoads` tells the two apart:
/// a game that has never been seen complete, with the Agent at work on it, is on its first download.
enum BattleNetFree {
    /// The free ones with a Mac version (Hearthstone, StarCraft II, Heroes of the Storm); the paid ones aren't offered.
    nonisolated static let codes = ["hsb", "s2", "hero"]

    /// The cards of the free games that aren't in the list yet: "Install in Battle.net" on each. `have`: the codes the
    /// client lists already (installed or on their way); those are the real cards. Nothing without the client and the switch.
    nonisolated static func cards(have: Set<String>, switchOn: Bool, clientThere: Bool) -> [Game] {
        guard switchOn, clientThere else { return [] }
        return codes.filter { !have.contains($0) }.compactMap(BattleNetLibrary.placeholder)
    }

    // MARK: First download

    /// A product that's done: installed, playable, complete, and no update or repair at work (WoW's background fill leaves it playable).
    nonisolated static func settled(_ install: ProductDB.Install) -> Bool {
        install.installed && install.playable && install.updateComplete && install.operation != .update && install.operation != .repair
    }

    /// The codes now on their first download, and the codes seen complete so far (`known`, kept between runs).
    /// A known game with an update is an update; an unknown one the Agent works on has never been whole on this Mac.
    nonisolated static func firstLoads(_ installs: [ProductDB.Install], known: Set<String>) -> (loading: Set<String>, known: Set<String>) {
        var known = known
        var loading = Set<String>()
        for install in installs where BattleNetLibrary.titles[install.code] != nil {
            if settled(install) {
                known.insert(install.code)
            } else if !known.contains(install.code), install.operation == .update || install.operation == .repair {
                loading.insert(install.code)
            }
        }
        return (loading, known)
    }

    nonisolated static var knownFile: URL { Engine.supportDir.appendingPathComponent("BattleNet/seen-complete.json") }

    nonisolated static func loadKnown(_ file: URL = knownFile) -> Set<String> {
        (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode([String].self, from: $0) }.map(Set.init) ?? []
    }

    nonisolated static func save(known: Set<String>, to file: URL = knownFile) {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(known.sorted()) { try? data.write(to: file, options: .atomic) }
    }
}

extension Game {
    /// One of Blizzard's free games, not on this Mac: its button opens the game's page in Battle.net (a game on a drive
    /// that's unplugged is installed, not this).
    var installsInBattleNet: Bool { provider == .battlenet && install == .notInstalled && missingDrive == nil }
}
