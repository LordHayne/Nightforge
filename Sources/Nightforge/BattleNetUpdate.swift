import Foundation

/// A Battle.net game with an update waiting: the player presses Play, Nightforge opens the game's page in the
/// client, watches product.db until the Agent says the update is through, and starts the game itself.
/// The update stays the client's (its terms, its download); Nightforge only waits for it.
///
/// Assumptions only a live check settles (docs/LIVETEST-0.3.8.md): that the Agent shows `operation` update
/// or repair while it works and nothing after; that `playable` and `updateComplete` both stand once it's
/// through; how often it writes the file. A wrong guess here costs a wait that B calls off, never a start
/// that isn't wanted: the start itself goes the way it always did (BattleNetStart).
enum BattleNetUpdate {
    enum Look: Equatable {
        /// product.db unreadable, or the product isn't in it (an update that removed it, a file being written).
        case unknown
        /// Nothing under way, and not complete: the player hasn't pressed Update yet.
        case waiting
        /// The Agent is updating or repairing it: how far, when it says.
        case running(Double?)
        /// Playable and complete, nothing under way.
        case done
    }

    /// Only an update or a repair holds the start back: a background download (WoW's `backfill`) leaves the game playable.
    nonisolated static func look(_ installs: [ProductDB.Install]?, code: String) -> Look {
        guard let install = installs?.first(where: { $0.code == code }) else { return .unknown }
        if install.operation == .update || install.operation == .repair {
            return .running(install.progress.flatMap { $0 > 0 && $0.isFinite ? min($0, 1) : nil })
        }
        return install.playable && install.updateComplete ? .done : .waiting
    }

    enum Outcome: Equatable {
        case updated, gone, clientEnded, gaveUp
    }

    /// Look this often, for this long at most (an update of a big game can take hours), and give up on a
    /// client that has been gone this many looks.
    nonisolated static let every = 2.0
    nonisolated static let longest = 4 * 3600
    nonisolated static let clientGoneLooks = 15
    /// The product that wasn't in the file this many looks running: it's gone.
    nonisolated static let missingLooks = 10

    /// Waits until the game is through its update. `running` hears how far the Agent is, as it changes.
    /// `read` and `clientAlive` are the file and the client's process; `pause` is a second's wait, off when cancelled.
    static func wait(code: String,
                     read: @Sendable () -> [ProductDB.Install]? = { BattleNetLibrary.read(BattleNetLibrary.Client.mac.database) },
                     clientAlive: @Sendable () -> Bool = { !BattleNetClient.running.isEmpty },
                     pause: @Sendable (Double) async -> Void = { try? await Task.sleep(for: .seconds($0)) },
                     running: @Sendable (Double?) -> Void = { _ in }) async -> Outcome {
        var missing = 0
        var clientGone = 0
        var lastFraction: Double??
        for _ in 0..<Int(Double(longest) / every) {
            if Task.isCancelled { return .gaveUp }
            switch look(read(), code: code) {
            case .done: return .updated
            case .unknown:
                missing += 1
                if missing >= missingLooks { return .gone }
            case .waiting:
                missing = 0
            case .running(let fraction):
                missing = 0
                if lastFraction != .some(fraction) { running(fraction) }
                lastFraction = .some(fraction)
            }
            clientGone = clientAlive() ? 0 : clientGone + 1
            if clientGone >= clientGoneLooks { return .clientEnded }
            await pause(every)
        }
        return .gaveUp
    }
}
