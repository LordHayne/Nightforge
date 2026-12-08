import AppKit
import Foundation

/// Tidying up after Blizzard's client: out of sight again after a game, and gone with Nightforge when it has
/// nothing to do. Both end something Blizzard's client does by itself, so they stay off until the player has
/// seen them work on a Mac (docs/LIVETEST-0.3.8.md): `defaults write <Nightforge's bundle ID> battleNetTidyClient -bool true`.
///
/// What the live check has to settle: whether the client shows a window after the game ends (the hide would
/// be needed), and whether a client that Nightforge ends while product.db shows nothing under way loses anything.
enum BattleNetTidy {
    static let switchKey = "battleNetTidyClient"
    static let startKey = "battleNetClientStartedAt"

    static var isOn: Bool { UserDefaults.standard.bool(forKey: switchKey) }

    /// Nightforge started the client hidden (BattleNetClient.startHidden): when, so that a client the player
    /// started in between is never taken for Nightforge's.
    static func noteStart(at date: Date = Date()) {
        UserDefaults.standard.set(date, forKey: startKey)
    }

    /// The running client is the one Nightforge started: it came up within a couple of minutes of that start.
    nonisolated static func startedByNightforge(clientLaunched: Date?, ourStart: Date?) -> Bool {
        guard let clientLaunched, let ourStart else { return false }
        let gap = clientLaunched.timeIntervalSince(ourStart)
        return gap > -5 && gap < 120
    }

    /// Whether the Agent is doing something to any product (a download, an update, a repair, a background fill): a
    /// file that can't be read counts as busy, since nothing is known.
    nonisolated static func busy(_ installs: [ProductDB.Install]?) -> Bool {
        guard let installs else { return true }
        return installs.contains { $0.operation != nil }
    }

    /// The client goes with Nightforge only when the switch is on, Nightforge started it, nothing is under
    /// way in product.db and none of its games is running.
    nonisolated static func mayQuitClient(on: Bool, startedByNightforge: Bool, installs: [ProductDB.Install]?, gameRunning: Bool) -> Bool {
        on && startedByNightforge && !gameRunning && !busy(installs)
    }

    /// At Nightforge's end. `gameRunning`: one of Battle.net's games is up.
    static func quitClientIfIdle(gameRunning: Bool) {
        guard isOn else { return }
        let clients = BattleNetClient.running
        let ours = startedByNightforge(clientLaunched: clients.compactMap(\.launchDate).min(),
                                       ourStart: UserDefaults.standard.object(forKey: startKey) as? Date)
        let installs = BattleNetLibrary.read(BattleNetLibrary.Client.mac.database)
        guard !clients.isEmpty, mayQuitClient(on: true, startedByNightforge: ours, installs: installs, gameRunning: gameRunning) else {
            if !clients.isEmpty { GameLog.note("Battle.net stays: it isn't Nightforge's start, or something is under way") }
            return
        }
        GameLog.note("Battle.net ends with Nightforge: nothing under way in product.db")
        clients.forEach { $0.terminate() }
        UserDefaults.standard.removeObject(forKey: startKey)
    }
}
