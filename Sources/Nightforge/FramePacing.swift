import Foundation

/// The frame limit a game holds on this Mac. Automatic starts every game at an even share of
/// the display's refresh rate (60 on 120 Hz). A game that can't keep that up stutters, while a
/// lower even share it does hold (40 on 120 Hz: every frame lasts three refreshes) looks smooth.
/// DXMT (engine/patches/dxmt-0.80-frame-log.patch), Nightforge's Vulkan layer and, on D3DMetal, the library
/// that holds the limit there (wrapper/d3dmetal-pace.m) write the frame rate to wine.log; at the game's next
/// start Nightforge reads its last session and moves the automatic limit down when it didn't hold. After a
/// few sessions that held, it tries the next higher limit again – less often each time that fails.
/// On D3DMetal a game with an anti-cheat or a cheat protection of its own gets neither limit nor line
/// (D3DMetalPace), so nothing is learned for it. There a limit that moved comes with the start's permit, as it does
/// with dxmt.conf on DXMT: no Steam restart for it.
/// Each energy mode keeps a limit of its own (`key`): a start in Low Power Mode or High Power never
/// wipes what normal play learned, nor the other way round.
enum FramePacing {
    /// What the measurements depend on; a change starts over.
    struct Context: Codable, Equatable {
        var refreshRate: Int
        var upscaling: Bool
        /// The layer the game draws through: DXMT and D3DMetal hold very different rates.
        var graphics: GraphicsLayer?
        /// Low Power Mode (true, else nil so contexts saved before it still match): a game holds
        /// much less then, and must not teach the limit for normal play. Kept in a place of its own (`key`).
        var lowPower: Bool?
        /// Energy mode High Power (true, else nil, like `lowPower`): a game holds more then, and a limit
        /// learned there doesn't fit normal play – nor the other way round. Kept in a place of its own (`key`).
        var highPower: Bool?
    }

    struct State: Codable, Equatable {
        var context: Context
        /// The learned limit; nil = the automatic default.
        var limit: Int?
        /// Sessions in a row that held `limit`.
        var heldSessions = 0
        /// How many of those before trying the next higher limit.
        var waitBeforeTrying = 3
        /// `limit` is a try of a higher limit.
        var trying = false
        /// The session started last: where its part of the log begins, and its limit (nil when the
        /// player chose one, which says nothing about what the game holds).
        var mark: UInt64?
        var ranWith: Int?
        /// The log `mark` counts in (GameLog.fileNumber); nil in states saved before 25.12.2026.
        var log: UInt64?
        /// The Mac got very hot (thermal state serious or critical) while that session ran: what a
        /// throttled game held says nothing about the game, so the session isn't learned from. nil
        /// in states saved before this.
        var ranHot: Bool?
        /// The rule `limit` was learned by; nil in states saved before 24.12.2026 (`renewed`).
        var rule: Int? = currentRule
        static let currentRule = 2
    }

    /// Whether the Mac is hot enough that it holds games back.
    static func isHot(_ state: ProcessInfo.ThermalState) -> Bool { state == .serious || state == .critical }

    /// The context of a start now.
    private static func context(options: GameOptions, profile: GameProfile?, refreshRate: Int) -> Context {
        Context(refreshRate: refreshRate, upscaling: options.effectiveUpscaling(profile: profile),
                graphics: options.graphics, lowPower: Hardware.current.lowPower ? true : nil,
                highPower: Hardware.current.highPower ? true : nil)
    }

    /// The automatic frame limit for a start, and whether it's Nightforge's to learn (nothing
    /// chosen by the player or a profile).
    static func automaticLimit(game: GameID, options: GameOptions, profile: GameProfile?,
                               refreshRate: Int) -> (limit: Int, learning: Bool) {
        let standard = options.effectiveFrameLimit(displayRefreshRate: refreshRate, profile: profile)
        guard options.frameLimit == nil, profile?.frameLimit == nil, standard > 0 else {
            return (standard, false)
        }
        let context = context(options: options, profile: profile, refreshRate: refreshRate)
        guard let state = load(game, context), state.context == context, let learned = state.limit else { return (standard, true) }
        return (min(learned, standard), true)
    }

    /// The even rate a game starts at and the lower one it's held to here, where Nightforge learned it (nil: it holds the
    /// even rate, or the limit is the player's or a profile's). For the line under "Frame limit" (decided 25.12.2026: a game
    /// at 40 to 55 frames on a 60 Hz screen stays at an even 30, and its options say why).
    static func heldBelow(game: GameID, options: GameOptions, profile: GameProfile?, refreshRate: Int) -> (even: Int, held: Int)? {
        let now = automaticLimit(game: game, options: options, profile: profile, refreshRate: refreshRate)
        let even = options.effectiveFrameLimit(displayRefreshRate: refreshRate, profile: profile)
        return now.learning && now.limit < even ? (even, now.limit) : nil
    }

    /// Remembers a start, so its session can be read at the next one. In the place of its energy mode (`key`): what the
    /// other modes learned stays as it is.
    static func recordStart(game: GameID, options: GameOptions, profile: GameProfile?, refreshRate: Int,
                            logMark: UInt64, logFile: UInt64? = nil, limit: Int, learning: Bool) {
        settle(game)
        let context = context(options: options, profile: profile, refreshRate: refreshRate)
        var state = load(game, context).flatMap { $0.context == context ? $0 : nil } ?? State(context: context)
        state.mark = logMark
        state.log = logFile
        state.ranWith = learning ? limit : nil
        state.ranHot = isHot(ProcessInfo.processInfo.thermalState) ? true : nil  // the look at the start
        save(game, state)
        // A session not read yet in another mode is over (a second start in the same Play): this start's lines follow its part
        // of the log, and read from its mark they'd count as its own. As a start in the same mode writes over its mark.
        endSessions(game, except: key(game, context))
    }

    /// The Mac got hot while the game ran (ProcessInfo.thermalStateDidChangeNotification): its running
    /// session isn't learned from. Not for a game that isn't running – its last session is over.
    static func noteHot(game: GameID) {
        settle(game)
        guard var session = lastSession(game), session.state.ranHot != true else { return }
        session.state.ranHot = true
        store(session.key, session.state)
    }

    /// Reads the game's last session from the log and learns from it (once per session). It lies where its start put it
    /// (`recordStart`: the place of the energy mode then, which may not be the mode now), the place with a mark. `log`: the
    /// log's text from a mark on (GameLog.session; a test hands in its own).
    static func learn(game: GameID, installDir: URL, log: ((UInt64) -> String)? = nil) {
        settle(game)
        guard let session = lastSession(game), let mark = session.state.mark else { return }
        var state = session.state
        if state.ranHot == true {
            GameLog.note("Frame pacing: the last session ran hot, not learned from")
        } else {
            // Up to where the Mac itself held back: 30 FPS on battery is no limit the game needs at the socket.
            let played = SlowPlay.beforeHeld(log?(mark) ?? GameLog.session(since: mark, file: state.log))
            let rates = rates(in: played, programs: Set(Engine.executables(in: installDir)))
            state = next(state, rates: rates,
                         standard: GameOptions.standardFrameLimit(state.context.refreshRate, lowPower: state.context.lowPower == true))
        }
        state.mark = nil
        state.log = nil
        state.ranHot = nil
        store(session.key, state)
        endSessions(game, except: session.key)
    }

    /// The decision after a session with these frame rates (one per minute of steady play).
    static func next(_ state: State, rates: [Double], standard: Int) -> State {
        var state = state
        if state.ranHot == true { return state }  // a hot session teaches nothing (also when called directly)
        // A few minutes of play at least: menus and loading alone say little.
        guard rates.count >= 3, let ranWith = state.ranWith, ranWith > 0 else { return state }
        let sorted = rates.sorted()
        let limits = candidates(refreshRate: state.context.refreshRate, upTo: standard)
        // What the game kept up three quarters of the time. Where the next lower step is only half (60 → 30 on a 60 Hz TV),
        // half the time is enough: a stretch with heavier settings tried out must not halve a game that mostly holds the
        // limit (God of War Ragnarök, 23.12.2026: 60 for ten minutes, 40 for four, and 30 at the next start).
        let halves = (limits.first { $0 < ranWith } ?? 0) * 2 <= ranWith
        let low = sorted[halves ? sorted.count / 2 : sorted.count / 4]
        if low < Double(ranWith) * 0.95 {
            if state.trying { state.waitBeforeTrying *= 2 }  // the higher limit failed again
            let lower = limits.first { Double($0) <= low * 0.97 } ?? limits.last ?? ranWith
            state.limit = min(lower, ranWith) == standard ? nil : min(lower, ranWith)
            state.heldSessions = 0
            state.trying = false
            return state
        }
        if state.trying { state.waitBeforeTrying = 3 }
        state.trying = false
        state.heldSessions += 1
        if let limit = state.limit, state.heldSessions >= state.waitBeforeTrying,
           let higher = limits.last(where: { $0 > limit }) {
            state.limit = higher == standard ? nil : higher
            state.trying = true
            state.heldSessions = 0
        }
        return state
    }

    /// Even shares of the refresh rate down to 30 FPS, highest first, never above `upTo`
    /// (120 Hz, up to 60: 60, 40, 30).
    static func candidates(refreshRate: Int, upTo standard: Int) -> [Int] {
        let rate = GameOptions.wholeRate(refreshRate)
        var limits = (1...8).filter { rate % $0 == 0 }.map { rate / $0 }
            .filter { $0 >= 30 && $0 <= standard }
        if !limits.contains(standard) { limits.insert(standard, at: 0) }
        return limits.sorted(by: >)
    }

    /// Frame rates of full-minute periods from the given programs' lines, without a pause in them: while Nightforge's overlay
    /// holds the game (SIGSTOP) nothing is drawn, and the minute counts on. Two looks at it of five seconds in a short session
    /// took a game that held 60 down to 40. A second without a frame is a pause, or a loading, not play; a minute with less
    /// than fifty seconds of play left says nothing, and one of over two minutes is too coarse to tell (one decimal). The line has
    /// the longest pause only, so one with several says nothing either: four in Palworld's first minutes, 60 between them, made it 40
    /// (31.12.2026).
    static func rates(in text: String, programs: Set<String>) -> [Double] {
        logged(in: text, programs: programs).compactMap { period in
            let pause = period.slowest >= 1000 ? period.slowest / 1000 : 0, played = period.seconds - pause
            guard played >= 50, period.seconds <= 120, period.pauses < 2 else { return nil }
            return pause > 0 ? period.fps * period.seconds / played : period.fps
        }
    }

    /// Every period the given programs logged, without the layer that did (`logged`).
    static func periods(in text: String, programs: Set<String>) -> [(fps: Double, seconds: Double)] {
        logged(in: text, programs: programs).map { ($0.fps, $0.seconds) }
    }

    /// The name D3DMetal's lines carry, "[nightforge-d3dmetal]" (wrapper/d3dmetal-pace-rules.c).
    static let d3dMetal = "d3dmetal"

    /// Every period the given programs logged: "[nightforge-dxmt] Game: 58.2 FPS over 60 s, …"
    /// (DXMT and D3DMetal's name the program without ".exe"); every 10 s from the first frame for two
    /// minutes, then every minute. `layer`: who logged it, "dxmt", "vulkan" or "d3dmetal". `slowest`: its longest frame in
    /// milliseconds, 0 where the line doesn't say. `pauses`: how often the program ran on after one since its line before.
    static func logged(in text: String, programs: Set<String>) -> [(layer: String, fps: Double, seconds: Double, slowest: Double, pauses: Int)] {
        let names = Set(programs.map(baseName))
        var periods: [(layer: String, fps: Double, seconds: Double, slowest: Double, pauses: Int)] = [], pauses: [String: Int] = [:]
        for line in text.split(whereSeparator: \.isNewline) {
            if let program = ranOn(line) { pauses[program, default: 0] += 1; continue }
            guard let open = line.range(of: "[nightforge-"), let tag = line.range(of: "] ", range: open.upperBound..<line.endIndex),
                  let colon = line.range(of: ": ", range: tag.upperBound..<line.endIndex),
                  names.contains(baseName(String(line[tag.upperBound..<colon.lowerBound])))
            else { continue }
            let fields = line[colon.upperBound...].split(separator: " ")
            guard fields.count >= 5, fields[1] == "FPS", fields[2] == "over",
                  let fps = Double(fields[0]), let seconds = Double(fields[3])
            else { continue }
            let slowest = fields.firstIndex(of: "slowest").flatMap { fields.indices.contains($0 + 1) ? Double(fields[$0 + 1]) : nil }
            let paused = pauses.removeValue(forKey: baseName(String(line[tag.upperBound..<colon.lowerBound]))) ?? 0
            periods.append((String(line[open.upperBound..<tag.lowerBound]), fps, seconds, slowest ?? 0, paused))
        }
        return periods
    }

    /// The program that runs on after a pause, where a line says so (wrapper/after-pause.c); nil for any other line.
    static func ranOn(_ line: Substring) -> String? {
        guard line.contains("] Runs on after a pause: "), line.last == ")", let open = line.range(of: " threads woken (") else { return nil }
        return baseName(String(line[open.upperBound...].dropLast()))  // brackets of its own, too: "Game (x64).exe"
    }

    private static func baseName(_ program: String) -> String {
        let lower = program.lowercased()
        return lower.hasSuffix(".exe") ? String(lower.dropLast(4)) : lower
    }

    /// Where a game's state for a context is kept: normal play under the game's key, as before the energy modes had places
    /// of their own (so what it learned stays), Low Power Mode and High Power beside it (`framePacing.<game>.lowPower`,
    /// `.highPower`). A state's own context names its place, so it always goes back where it came from. A change of
    /// display, upscaling or layer starts over in the same place, as before.
    static func key(_ game: GameID, _ context: Context) -> String {
        let base = "framePacing.\(game.key)"
        if context.lowPower == true { return base + ".lowPower" }
        if context.highPower == true { return base + ".highPower" }
        return base
    }

    /// Every place a game's states may lie, normal play first.
    private static func keys(_ game: GameID) -> [String] {
        let base = "framePacing.\(game.key)"
        return [base, base + ".highPower", base + ".lowPower"]
    }

    private static func stored(_ key: String) -> State? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(State.self, from: $0) }.map(renewed)
    }

    /// A state of the old rule, for which a few slow minutes were enough to halve a game's limit (60 to 30 on a 60 Hz TV;
    /// God of War Ragnarök, 23.12.2026): such a half is forgotten, and the game starts with the even rate again. What it
    /// can't hold is learned anew, by the rule in `next`. Every other limit stays.
    static func renewed(_ old: State) -> State {
        guard old.rule == nil else { return old }
        var state = old
        state.rule = State.currentRule
        let standard = GameOptions.standardFrameLimit(state.context.refreshRate, lowPower: state.context.lowPower == true)
        guard let limit = state.limit,
              let above = candidates(refreshRate: state.context.refreshRate, upTo: standard).last(where: { $0 > limit }), limit * 2 <= above
        else { return state }
        (state.limit, state.heldSessions, state.waitBeforeTrying, state.trying) = (nil, 0, 3, false)
        return state
    }

    /// The state kept for the energy mode of `context` (`key`), nil when it has none yet. One from before the places,
    /// saved in Low Power Mode or High Power under the game's key, counts for its own mode until `settle` moves it.
    private static func load(_ game: GameID, _ context: Context) -> State? {
        let place = key(game, context), base = keys(game)[0]
        if let state = stored(place), key(game, state.context) == place { return state }
        if place != base, let old = stored(base), key(game, old.context) == place { return old }
        return nil
    }

    /// The session started last and not read yet: the place with a mark. `recordStart` leaves one; should there be more
    /// (an older Nightforge started in between writes only under the game's key), the latest start's.
    private static func lastSession(_ game: GameID) -> (key: String, state: State)? {
        keys(game).compactMap { key in stored(key).flatMap { $0.mark != nil ? (key, $0) : nil } }
            .max { ($0.state.mark ?? 0) < ($1.state.mark ?? 0) }
    }

    /// Ends the sessions not read yet in the places other than `key`, without learning from them.
    private static func endSessions(_ game: GameID, except key: String) {
        for other in keys(game) where other != key {
            guard var state = stored(other), state.mark != nil else { continue }
            state.mark = nil
            state.log = nil
            state.ranHot = nil
            store(other, state)
        }
    }

    /// A state of Low Power Mode or High Power under the game's key (saved before the places, or by an older Nightforge
    /// started in between) moves to its own place, so the key is normal play's again. It's the newer one there: an older
    /// Nightforge writes nowhere else.
    private static func settle(_ game: GameID) {
        let base = keys(game)[0]
        guard let state = stored(base), key(game, state.context) != base else { return }
        save(game, state)
        UserDefaults.standard.removeObject(forKey: base)
    }

    /// Into the place its context names.
    private static func save(_ game: GameID, _ state: State) {
        store(key(game, state.context), state)
    }

    /// Back where it was read.
    private static func store(_ key: String, _ state: State) {
        if let data = try? JSONEncoder().encode(state) { UserDefaults.standard.set(data, forKey: key) }
    }
}
