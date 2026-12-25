import Foundation

/// Whether a game was too slow for its frame limit when it was last played. The profile may name what helps then
/// (GameProfile.IniSetting with `whenSlow`), and the next start sets it (StartingValues). FramePacing lowers the limit for a
/// game that hardly ever holds it; this is for one that mostly does and falls far behind in its great scenes: God of War
/// Ragnarök held 60 for forty minutes and fell to 28 to 50 for twenty (25.12.2026). Its limit was the player's own, so
/// FramePacing had nothing to learn; here it counts whoever chose the limit.
enum SlowPlay {
    /// The session started last, not read yet.
    struct Session: Codable, Equatable {
        /// Where its part of the log begins.
        var mark: UInt64
        var limit: Int
        /// The Mac was hot or in Low Power Mode: its slowness says nothing about the game.
        var held: Bool
    }

    /// Slow is a minute under this share of the limit, and this many of them are more than one loading or one cutscene.
    static let share = 0.85
    static let minutes = 3

    /// `rates`: one per minute of steady play (FramePacing.rates).
    static func isSlow(rates: [Double], limit: Int) -> Bool {
        limit > 0 && rates.filter { $0 > 0 && $0 < Double(limit) * share }.count >= minutes
    }

    private static func sessionKey(_ game: GameID) -> String { "slowPlay.session.\(game.key)" }
    private static func slowKey(_ game: GameID) -> String { "slowPlay.slow.\(game.key)" }

    /// Remembers a start; the session is read at the next one.
    static func recordStart(game: GameID, logMark: UInt64, limit: Int, held: Bool, defaults: UserDefaults = .standard) {
        save(Session(mark: logMark, limit: limit, held: held), game, defaults)
    }

    /// The Mac got hot while the game ran.
    static func noteHeld(game: GameID, defaults: UserDefaults = .standard) {
        guard var session = session(game, defaults), !session.held else { return }
        session.held = true
        save(session, game, defaults)
    }

    /// Reads the last session, once: slow or not is what the last one that says anything was (`wasSlow`). One that kept up takes
    /// an older slow one back, or a remedy that comes with a later list would answer an evening long gone.
    static func learn(game: GameID, installDir: URL, defaults: UserDefaults = .standard, log: (UInt64) -> String = { GameLog.text(since: $0) }) {
        guard let session = session(game, defaults) else { return }
        defaults.removeObject(forKey: sessionKey(game))
        guard !session.held, session.limit > 0 else { return }
        let rates = FramePacing.rates(in: log(session.mark), programs: Set(Engine.executables(in: installDir)))
        guard !rates.isEmpty else { return }
        guard isSlow(rates: rates, limit: session.limit) else { return defaults.removeObject(forKey: slowKey(game)) }
        defaults.set(true, forKey: slowKey(game))
        let slow = rates.filter { $0 < Double(session.limit) * share }
        GameLog.note("Slow play: \(slow.count) of \(rates.count) minutes under \(session.limit) FPS last time, the slowest at \(Int(slow.min() ?? 0))")
    }

    static func wasSlow(_ game: GameID, defaults: UserDefaults = .standard) -> Bool { defaults.bool(forKey: slowKey(game)) }

    private static func session(_ game: GameID, _ defaults: UserDefaults) -> Session? {
        defaults.data(forKey: sessionKey(game)).flatMap { try? JSONDecoder().decode(Session.self, from: $0) }
    }

    private static func save(_ session: Session, _ game: GameID, _ defaults: UserDefaults) {
        if let data = try? JSONEncoder().encode(session) { defaults.set(data, forKey: sessionKey(game)) }
    }
}
