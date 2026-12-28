import Foundation

/// Whether a game was too slow for its frame limit when it was last played. The profile may name what helps then
/// (GameProfile.IniSetting with `whenSlow`), and the next start sets it (StartingValues). FramePacing lowers the limit for a
/// game that hardly ever holds it; this is for one that mostly does and falls far behind in its great scenes: God of War
/// Ragnarök held 60 for forty minutes and fell to 28 to 54 for twenty (25.12.2026, tests/StartingValuesTest/god-of-war-1225.log).
/// Its limit was the player's own, so FramePacing had nothing to learn; here it counts whoever chose the limit.
enum SlowPlay {
    /// The session started last, not read yet.
    struct Session: Codable, Equatable {
        /// Where its part of the log begins, and in which log (GameLog.fileNumber).
        var mark: UInt64
        var log: UInt64?
        var limit: Int
        /// The Mac was hot or in Low Power Mode at the start: the session's slowness says nothing about the game.
        var held: Bool
    }

    /// Slow is a minute under this share of the limit, and this many of them within `span` in a row are more than one
    /// loading or one cutscene. Spread over an evening they are just that: loading, a cutscene, a look at the map.
    static let share = 0.85
    static let minutes = 3
    static let span = 10
    /// A game that holds this keeps up, whatever its limit or the screen: at 75, 100 or 144 Hz a limit of "60" becomes 75, 100 or
    /// 72, and a game held to 60 by its own menu would lose its good looks for nothing. Looks come before more than 60 frames.
    static let enough = 60
    /// Under this many frames a second nobody plays on, and one minute of it in a row is enough: God of War Ragnarök stood at 6 to 7
    /// right after loading, and the player changed the settings after 90 seconds (27.12.2026, god-of-war-1227.log).
    static let crawl = 15.0
    /// Under this many nobody plays at all: a loading, or a game behind another window, that draws a picture now and then.
    static let still = 3.0

    /// A GPU with too much to draw takes about as long for every frame: the longest was 1.1 to 1.3 times the average while God of
    /// War Ragnarök stood at 6 FPS. While shaders are built or a level loads single frames stand still: 4 times
    /// and more in all 69 other lines under 25 FPS that 16 programs left in the logs, 20 and more in 61 (28.12.2026).
    static let even = 3.0

    /// The minute of steady play from which on a session counts as slow, nil for one that kept up. `rates`: one per minute
    /// (FramePacing.rates).
    static func slowFrom(rates: [Double], limit: Int) -> Int? {
        guard limit > 0 else { return nil }
        var slow: [Int] = []
        for (minute, rate) in rates.enumerated() where rate >= still && rate < Double(limit) * share {
            slow = slow.filter { minute - $0 < span } + [minute]
            if slow.count >= minutes { return minute + 1 }
        }
        return nil
    }

    /// The rate of a minute in a row under `crawl`, nil without one. Read from every line, not from whole minutes only: in a
    /// game's first two the log has a line every ten seconds, and there it stood. A second without a frame is a pause or a
    /// loading, as in FramePacing.rates. `onTheGPU`: only what D3DMetal logged,
    /// and only frames of about the same length (`even`), so a minute of building shaders is none.
    static func crawled(in text: String, programs: Set<String>, onTheGPU: Bool = false) -> Double? {
        var frames = 0.0, played = 0.0
        for period in FramePacing.logged(in: text, programs: programs) where !onTheGPU || period.layer == FramePacing.d3dMetal {
            if onTheGPU, period.slowest <= 0 || period.fps * period.slowest > 1000 * even { (frames, played) = (0, 0); continue }
            // Longer than a line ever takes: the Mac slept, or the game stood behind Nightforge's menu.
            guard period.seconds <= 120 else { (frames, played) = (0, 0); continue }
            let seconds = period.seconds - (period.slowest >= 1000 ? period.slowest / 1000 : 0)
            guard seconds > 0 else { continue }
            guard (still..<crawl).contains(period.fps * period.seconds / seconds) else { (frames, played) = (0, 0); continue }
            frames += period.fps * period.seconds
            played += seconds
            if played >= 50 { return frames / played }
        }
        return nil
    }

    /// Written to the log when the Mac gets hot or goes into Low Power Mode while a game runs: from there on it is the Mac
    /// that is slow. The minutes before still count – the scenes that heat it up are the ones this is about.
    static let heldNote = "The Mac holds back from here on (hot, or Low Power Mode): slow play isn't counted any more"

    private static func sessionKey(_ game: GameID) -> String { "slowPlay.session.\(game.key)" }
    private static func slowKey(_ game: GameID) -> String { "slowPlay.slow.\(game.key)" }

    /// Remembers a start; the session is read at the next one. `refreshRate`: the screen's, which may show less than `enough`.
    static func recordStart(game: GameID, logMark: UInt64, logFile: UInt64? = nil, limit: Int, refreshRate: Int, held: Bool,
                            defaults: UserDefaults = .standard) {
        let shown = GameOptions.wholeRate(refreshRate)
        let session = Session(mark: logMark, log: logFile, limit: min(limit, enough, shown > 0 ? shown : enough), held: held)
        if let data = try? JSONEncoder().encode(session) { defaults.set(data, forKey: sessionKey(game)) }
    }

    /// Reads the last session, once: slow or not is what the last one that says anything was (`wasSlow`). One that kept up takes
    /// an older slow one back, or a remedy that comes with a later list would answer an evening long gone – but not a short
    /// look at the menu, which every game holds.
    static func learn(game: GameID, installDir: URL, defaults: UserDefaults = .standard, log: ((UInt64) -> String)? = nil) {
        guard let session = defaults.data(forKey: sessionKey(game)).flatMap({ try? JSONDecoder().decode(Session.self, from: $0) }) else { return }
        defaults.removeObject(forKey: sessionKey(game))
        guard !session.held, session.limit > 0 else { return }
        let text = log?(session.mark) ?? GameLog.session(since: session.mark, file: session.log)
        let free = text.range(of: heldNote).map { String(text[..<$0.lowerBound]) } ?? text
        let programs = Set(Engine.executables(in: installDir))
        let rates = FramePacing.rates(in: free, programs: programs)
        if let rate = crawled(in: free, programs: programs, onTheGPU: true) { TessellationLimit.note(game, rate: rate, defaults: defaults) }
        guard let from = slowFrom(rates: rates, limit: session.limit) else {
            if let rate = crawled(in: free, programs: programs) {
                defaults.set(true, forKey: slowKey(game))
                GameLog.note("Slow play: a minute at \(Int(rate)) FPS last time")
            } else if rates.count >= span {
                defaults.removeObject(forKey: slowKey(game))
            }
            return
        }
        defaults.set(true, forKey: slowKey(game))
        let slow = rates.filter { $0 < Double(session.limit) * share }
        GameLog.note("Slow play: \(slow.count) of \(rates.count) minutes far under \(session.limit) FPS last time, "
            + "the slowest at \(Int(slow.min() ?? 0)), clear from minute \(from) on")
    }

    static func wasSlow(_ game: GameID, defaults: UserDefaults = .standard) -> Bool { defaults.bool(forKey: slowKey(game)) }

    /// Lighter settings went in: whether they are enough, the next session says. Only another slow one brings the next step.
    static func answered(_ game: GameID, defaults: UserDefaults = .standard) { defaults.removeObject(forKey: slowKey(game)) }
}

/// Tessellation held to a low factor, for a game that crawled on D3DMetal (wrapper/d3dmetal-tessellation.m): a minute under
/// `SlowPlay.crawl`, the rule every remedy goes by, and here only one the GPU was slow in, not one of building shaders.
/// From its next start there on, without a question or a switch; the surfaces get coarser, and a game that uses no
/// tessellation – most of them – looks and runs as before. Never for a game with an anti-cheat: such a game writes no line
/// this could learn from, and its start gets no permit (PlayPermit).
///
/// It stays: a session that then keeps up says nothing of how it would go without. Another Mac starts over, and so does the
/// player's own start over of the game (LibraryModel.beginAnew).
enum TessellationLimit {
    /// Hidden switch, on unless set to false: the way out should a game's surfaces come out wrong.
    static let key = "d3dmetal.tessellationLimit"

    private static func gameKey(_ game: GameID) -> String { "slowPlay.tessellation.\(game.key)" }

    /// The Mac a game crawled on: a faster one, set up from this one's backup, tries the full picture again.
    private static func name(_ mac: StartingValues.Mac) -> String { "\(mac.chip ?? 0)/\(mac.gpuCores ?? 0)/\(mac.memoryGB)" }

    static func note(_ game: GameID, rate: Double, mac: StartingValues.Mac = .current, defaults: UserDefaults = .standard) {
        guard defaults.string(forKey: gameKey(game)) != name(mac) else { return }
        defaults.set(name(mac), forKey: gameKey(game))
        GameLog.note("Slow play: a minute at \(Int(rate)) FPS on D3DMetal last time, its tessellation is held low from now on")
    }

    static func forget(_ game: GameID, defaults: UserDefaults = .standard) { defaults.removeObject(forKey: gameKey(game)) }

    static func wanted(_ game: GameID, mac: StartingValues.Mac = .current, defaults: UserDefaults = .standard) -> Bool {
        defaults.string(forKey: gameKey(game)) == name(mac) && defaults.object(forKey: key) as? Bool ?? true
    }
}
