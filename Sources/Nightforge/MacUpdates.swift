import Foundation

/// What the updater sees of Steam for Mac, as the app finds it.
struct MacUpdateFacts: Equatable {
    /// It can be started for this without a word to the player: games of its own, their files there, room for an update, and
    /// its sign-in remembered, for the account Nightforge's Steam has.
    var ready = false
    var running = false
    /// Something needs one of the two Steams: a game, a download, a move – or the Windows Steam is at something itself.
    var busy = false
    var nobodyThere = false
    var signedIn = false
    /// Its sign-in window waits: the remembered sign-in has run out.
    var asksForSignIn = false
    /// Its own update comes down or goes in.
    var updatingItself = false
    /// What its games' manifests say about updates.
    var updates = SteamAutoUpdate.Standing.nothing
    /// When it last wrote into its content log: about once a minute while it loads.
    var lastSign: Date?
    /// The games whose update waits or loads, for the log.
    var names: [String] = []
}

/// One round in which Steam for Mac is started out of sight, with nobody at the Mac, to look for its games' updates and load
/// them. Nightforge keeps it quit (SteamSwitch), so without this nothing ever looked: on 13.12.2026 it found Valheim's update
/// 5 s after its start, put it off by four hours, was quit three minutes later with the game – and the update waited for nine
/// days. Its manifests stay as they are: an update whose date has passed it loads the very second it starts (the Windows
/// Steam's content_log, 17.12. 18:24:23, three games), so it only has to be started once the date is over.
struct MacUpdateRound {
    /// With nothing waiting, it gets to look this often.
    static let every: TimeInterval = 24 * 3600
    /// An update still waiting after a round has its next one this much later.
    static let retryEvery: TimeInterval = 6 * 3600
    /// A round that was cut off is made up for after this long.
    static let cutRetry: TimeInterval = 3600
    /// How long it may take to sign in, not counting an update of its own (5 s on 13.12.).
    static let signInFor: TimeInterval = 3 * 60
    /// Signed in, it gets this long to begin loading; what's new it knows within seconds.
    static let lookFor: TimeInterval = 3 * 60
    /// Between two games it stands still this long at most; with the player back, that's all it gets.
    static let gap: TimeInterval = 60
    /// Loading, and not a line in its log for this long: it's stuck.
    static let stall: TimeInterval = 20 * 60
    static let longest: TimeInterval = 6 * 3600

    enum End: String {
        /// Looked, and loaded what there was.
        case through
        case waiting, stuck, tooLong, signIn
        /// Cut off: the player came back before it loaded anything, something needs a Steam, it was quit or signed out, or
        /// the planner's gate closed.
        case playerBack, busy, gone, gate

        var cut: Bool { [.playerBack, .busy, .gone, .gate].contains(self) }

        /// For the log.
        var words: String {
            switch self {
            case .through: return "nothing is left to load"
            case .waiting: return "an update still waits, the next try is in six hours"
            case .stuck: return "it loads and gets nowhere, the next try is in six hours"
            case .tooLong: return "six hours are enough for one round"
            case .signIn: return "it doesn't sign in by itself, the next try is tomorrow"
            case .playerBack: return "the player is back and nothing loads yet"
            case .busy: return "a game, a download or a move needs a Steam"
            case .gone: return "it was quit or signed out"
            case .gate: return "now is no time for updates"
            }
        }
    }

    /// The last round, kept across Nightforge's starts: each would begin with a look otherwise.
    struct Last: Equatable {
        var at: Date
        var end: End
    }

    enum Step: Equatable { case none, begin, hold, over(End) }

    private(set) var began: Date?
    private var updatedItself: Date?
    private var signedIn: Date?
    /// When it was last seen loading.
    private var loaded: Date?
    var holding: Bool { began != nil }

    /// Whether the last round is long enough ago; `waiting`: an update is due.
    static func mayBegin(after last: Last?, waiting: Bool, now: Date) -> Bool {
        guard let last else { return true }
        let age = now.timeIntervalSince(last.at)
        guard age >= 0 else { return true }  // the clock was set back
        if last.end.cut { return age >= cutRetry }
        return age >= (waiting && last.end != .signIn ? retryEvery : every)
    }

    /// A Windows game downloads, or waits to: it needs the other Steam. The player who has just asked for it doesn't wait for
    /// an update nobody asked for. With nobody there it's one that has long stood still – one that loads closes the
    /// planner's gate – and that would keep Steam for Mac from its turn for good.
    static func makesRoom(windowsDownload: Bool, nobodyThere: Bool) -> Bool { windowsDownload && !nobodyThere }

    mutating func look(_ facts: MacUpdateFacts, last: Last?, now: Date) -> Step {
        guard let began else {
            guard facts.ready, facts.nobodyThere, !facts.running, !facts.busy,
                  Self.mayBegin(after: last, waiting: facts.updates != .nothing, now: now) else { return .none }
            self.began = now
            return .begin
        }
        guard let end = end(facts, began: began, now: now) else { return .hold }
        clear()
        return .over(end)
    }

    private mutating func end(_ facts: MacUpdateFacts, began: Date, now: Date) -> End? {
        func since(_ date: Date) -> TimeInterval { now.timeIntervalSince(date) }
        if facts.busy { return .busy }
        if facts.asksForSignIn { return .signIn }
        if since(began) >= Self.longest { return .tooLong }
        if facts.updatingItself { updatedItself = now }
        guard let signedIn = signedIn ?? (facts.running && facts.signedIn ? now : nil) else {
            // Coming up. Its own update ends it once and starts it again.
            if !facts.running, !facts.updatingItself, since(began) >= Self.gap { return .gone }
            return since(updatedItself ?? began) < Self.signInFor ? nil : .signIn
        }
        self.signedIn = signedIn
        guard facts.running, facts.signedIn else { return .gone }
        if facts.updates == .loading {
            loaded = now
            return since(max(facts.lastSign ?? signedIn, signedIn)) < Self.stall ? nil : .stuck
        }
        let quiet = since(loaded ?? signedIn)
        if quiet < (facts.nobodyThere ? Self.lookFor : Self.gap) { return nil }
        if facts.updates == .waiting { return facts.nobodyThere ? .waiting : .playerBack }
        return facts.nobodyThere || loaded != nil ? .through : .playerBack
    }

    /// The gate closed, or it couldn't begin. True if one was under way.
    mutating func release() -> Bool {
        defer { clear() }
        return holding
    }

    private mutating func clear() { (began, updatedItself, signedIn, loaded) = (nil, nil, nil, nil) }
}

extension MacUpdateRound.Last {
    static let key = "macUpdatesLast"

    init?(defaults: UserDefaults) {
        guard let kept = defaults.dictionary(forKey: Self.key), let at = kept["at"] as? Date,
              let end = (kept["end"] as? String).flatMap(MacUpdateRound.End.init) else { return nil }
        self.init(at: at, end: end)
    }

    func keep(in defaults: UserDefaults) { defaults.set(["at": at, "end": end.rawValue], forKey: Self.key) }
}
