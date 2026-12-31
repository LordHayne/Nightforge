import Foundation

/// Epic's and GOG's games kept up to date while Nightforge is open (docs/recherche/updates.md, sections 3, 4 and 8):
/// when to look, what comes first, and when to wait. Only rules, no store and no clock of its own.
struct UpdatePlanner {
    /// The Mac and the player right now.
    struct Conditions: Equatable {
        var onBattery = false
        /// A charger that can't keep up (ChargerCheck).
        var weakCharger = false
        var lowPower = false
        /// A network that isn't a hotspot or in Low Data Mode, and there is one.
        var network = true
        /// A game runs, starts or is on its way back.
        var gameOrStart = false
        /// Something the player asked for downloads now.
        var userDownload = false
        /// The player changes what's installed where, or may be about to: options, Settings, a move, an uninstall.
        var playerBusy = false
        /// The game whose page is open. Its store is left alone: a store that loads counts as busy, and the page's
        /// Move would be missing.
        var open: GameID?
    }

    enum Pause: Equatable { case battery, charger, lowPower, network, game, justPlayed, download, busy }

    /// A game with an update waiting.
    struct Candidate: Equatable {
        var id: GameID
        var name: String
        var lastPlayed: Date?
        /// Free room where it's installed; nil when the Mac doesn't say.
        var free: Int64?
    }

    /// The stores are asked for new versions this often.
    static let checkEvery: TimeInterval = 6 * 3600
    /// After a game, before anything loads again: the player may start the next one.
    static let restAfterGame: TimeInterval = 120
    /// Less room than this and nothing loads unasked; legendary and gogdl check the update itself.
    static let minimumFree: Int64 = 10_000_000_000

    private var checked: Date?
    private var played: Date?
    private var notBefore: [GameID: Date] = [:]

    /// Every look: when a game was last on.
    mutating func observe(_ conditions: Conditions, now: Date) {
        if conditions.gameOrStart { played = now }
    }

    /// Why nothing loads now; nil: it may. A game first: it's what the player notices.
    func pause(_ conditions: Conditions, now: Date) -> Pause? {
        if conditions.gameOrStart { return .game }
        if conditions.userDownload { return .download }
        if conditions.playerBusy { return .busy }
        if conditions.onBattery { return .battery }
        if conditions.weakCharger { return .charger }
        if conditions.lowPower { return .lowPower }
        if !conditions.network { return .network }
        if let played, now.timeIntervalSince(played) < Self.restAfterGame { return .justPlayed }
        return nil
    }

    func wantsCheck(now: Date) -> Bool {
        checked.map { now.timeIntervalSince($0) >= Self.checkEvery } ?? true
    }

    mutating func noteCheck(now: Date) { checked = now }

    /// The next to update: played last comes first (what's likely played next), never played last, then by name.
    func next(_ candidates: [Candidate], open: GameID?, now: Date) -> Candidate? {
        candidates.filter { game in
            game.id.provider != open?.provider && (notBefore[game.id] ?? .distantPast) <= now && (game.free ?? .max) >= Self.minimumFree
        }.min { a, b in
            let first = a.lastPlayed ?? .distantPast, second = b.lastPlayed ?? .distantPast
            return first != second ? first > second : a.name.localizedStandardCompare(b.name) == .orderedAscending
        }
    }

    /// How an update ended, and so when this game may have its turn again. One that was called off isn't
    /// recorded: it carries on at the next chance.
    mutating func record(_ outcome: StoreUpdate, of id: GameID, now: Date) {
        let wait: TimeInterval
        switch outcome {
        case .updated, .addOnFailed, .failed: wait = Self.checkEvery  // done, or not to be tried over and over
        case .skipped(.busy), .skipped(.saves): wait = 5 * 60
        case .skipped(.offline), .skipped(.noRoom): wait = 30 * 60
        }
        notBefore[id] = now.addingTimeInterval(wait)
    }
}

/// What the updater needs from the app: the real one drives legendary and gogdl (BackgroundUpdatesModel), the test's
/// only writes down what was asked.
@MainActor
protocol UpdateWork: AnyObject {
    /// The switch in Settings.
    var updatesEnabled: Bool { get }
    var updateConditions: UpdatePlanner.Conditions { get }
    /// Asks the stores for new versions; the candidates follow.
    func checkForUpdates() async
    var updateCandidates: [UpdatePlanner.Candidate] { get }
    /// Updates one game. Cancelled, it stops its tool; what's loaded stays for next time.
    func runUpdate(_ id: GameID, progress: @escaping @MainActor (Double?) -> Void) async -> StoreUpdate
    /// Waits until a called-off update's tool is really gone, so a start right after finds it free.
    func updateStopped(_ id: GameID) async
    /// The game's files changed.
    func updateFinished(_ id: GameID)
    /// The Mac stays awake while `name` loads; nil: it may sleep.
    func keepAwake(updating name: String?)
    /// The Windows Steam of Nightforge's own, which loads its games' updates itself; nil: none to see to.
    func steamUpdateFacts() async -> SteamUpdateFacts?
    /// Brings a sleeping Steam up for an update round; false when something keeps it down.
    func wakeSteamForUpdates() async -> Bool
    /// Nobody has touched the Mac for a while: only then does Steam for Mac get its turn.
    var nobodyAtTheMac: Bool { get }
    /// Steam for Mac and its games; nil: none to see to.
    func macUpdateFacts() async -> MacUpdateFacts?
    /// Its last round.
    var lastMacUpdates: MacUpdateRound.Last? { get set }
    /// The Windows Steam goes, Steam for Mac starts out of sight; false when something is in the way.
    func beginMacUpdates() async -> Bool
    /// And back: Steam for Mac quits, unless something needs it by now, and the Windows Steam is as it was.
    func endMacUpdates()
}

extension UpdateWork {
    func steamUpdateFacts() async -> SteamUpdateFacts? { nil }
    func wakeSteamForUpdates() async -> Bool { false }
    var nobodyAtTheMac: Bool { false }
    func macUpdateFacts() async -> MacUpdateFacts? { nil }
    var lastMacUpdates: MacUpdateRound.Last? { get { nil } set {} }
    func beginMacUpdates() async -> Bool { false }
    func endMacUpdates() {}
}

/// Runs the plan: one update at a time, stepping aside whenever the planner says wait.
@MainActor
final class BackgroundUpdater: ObservableObject {
    @Published private(set) var updating: UpdatePlanner.Candidate?
    /// How far that one is, in whole percent; nil until its store says.
    @Published private(set) var percent: Int?

    weak var work: UpdateWork?
    var now: () -> Date = Date.init
    private var planner = UpdatePlanner()
    private var steamRound = SteamUpdateRound()
    private var macRound = MacUpdateRound()
    /// Steam's round goes on: its sleep rule (SteamOnDemand) waits for it.
    var holdsSteam: Bool { steamRound.holding }
    /// Where the decisions are written down ("Updates: …").
    var log: (String) -> Void = GameLog.note
    private var job: Task<Void, Never>?
    private var stopping: Task<Void, Never>?
    /// The store's own part of `job`, which goes on without the updater once the player's update takes it over.
    private var load: Task<StoreUpdate, Never>?
    private var ear = Ear()

    /// Who hears how far a load is: the updater, then the player's update once it has taken it over.
    private final class Ear {
        var last: Double?
        var hear: (@MainActor (Double?) -> Void)?
    }

    /// One look, every few seconds.
    func look() async {
        guard let work else { return }
        guard work.updatesEnabled else {
            await stepAside()
            releaseSteam(because: "the switch is off")
            releaseMac()
            return
        }
        let conditions = work.updateConditions
        let time = now()
        planner.observe(conditions, now: time)
        if let pause = planner.pause(conditions, now: time) {
            releaseSteam(because: "\(pause)")
            // The player looks at Settings or a game's options: that needs no Steam, and Steam for Mac loads on (a move or
            // an uninstall does need it, which its own facts say).
            if pause != .busy || !macRound.holding { releaseMac() } else { _ = await lookAtMac(time) }
            return await stepAside()
        }
        if let updating {
            if updating.id.provider == conditions.open?.provider { await stepAside() }
            return
        }
        if planner.wantsCheck(now: time) {
            planner.noteCheck(now: time)
            return await work.checkForUpdates()
        }
        guard job == nil else { return }
        // One at a time: Steam's round, once begun, is left to finish before Epic's or GOG's turn. So is Steam for Mac's.
        if macRound.holding, await lookAtMac(time) { return }
        if steamRound.holding, await lookAtSteam(time) { return }
        if let next = planner.next(work.updateCandidates, open: conditions.open, now: time) { return start(next) }
        if await lookAtSteam(time) { return }
        _ = await lookAtMac(time)
    }

    /// Steam for Mac's turn, last of all: with nobody at the Mac it's started out of sight, given the time, and quit again
    /// (MacUpdateRound). True while the round holds.
    private func lookAtMac(_ time: Date) async -> Bool {
        guard let work, macRound.holding || work.nobodyAtTheMac && MacUpdateRound.mayBegin(after: work.lastMacUpdates, waiting: true, now: time)
        else { return false }
        guard let facts = await work.macUpdateFacts() else {
            releaseMac()
            return false
        }
        switch macRound.look(facts, last: work.lastMacUpdates, now: time) {
        case .none:
            return false
        case .begin:
            guard await work.beginMacUpdates() else {
                _ = macRound.release()
                work.lastMacUpdates = .init(at: time, end: .busy)
                log("Updates: Steam for Mac isn't started, something is in the way; the next try is in an hour")
                return false
            }
            log("Updates: Steam for Mac starts out of sight, nobody is at the Mac; "
                + (facts.names.isEmpty ? "it looks for updates" : "waiting: \(facts.names.joined(separator: ", "))"))
            return true
        case .hold:
            work.keepAwake(updating: facts.updates == .loading ? facts.names.first ?? "Steam" : nil)
            return true
        case .over(let end):
            macOver(end)
            return false
        }
    }

    private func macOver(_ end: MacUpdateRound.End) {
        guard let work else { return }
        work.lastMacUpdates = .init(at: now(), end: end)
        log("Updates: Steam for Mac's round is over: \(end.words)")
        if job == nil { work.keepAwake(updating: nil) }
        work.endMacUpdates()
    }

    /// The gate closed, or the switch went off: Steam for Mac's round ends.
    private func releaseMac() {
        if macRound.release() { macOver(.gate) }
    }

    /// Steam's turn: it loads by itself once it's up and its games are set to update at once (`SteamAutoUpdate`, written
    /// before Nightforge starts it); here it's woken, held awake, and let go. True while the round holds.
    /// The Mac is held awake only while Steam loads, never for an update that waits. KeepAwake doesn't see to that: to it an
    /// installed game has no download (`KeepAwake.downloads`), and were it to hold for one, the planner would step aside for it.
    private func lookAtSteam(_ time: Date) async -> Bool {
        guard let work, steamRound.needsFacts(now: time) else { return false }
        guard let facts = await work.steamUpdateFacts() else {
            releaseSteam(because: "no Steam of Nightforge's")
            return false
        }
        switch steamRound.look(now: time, asleep: facts.asleep, macOpen: facts.macOpen, standing: facts.updates) {
        case .none:
            return false
        case .wake:
            guard await work.wakeSteamForUpdates() else {
                steamRound.failed(now: time)
                log("Updates: Steam stays asleep, something keeps it down; the next look is in an hour")
                return false
            }
            log("Updates: Steam wakes to look for game updates and load them")
            return true
        case .begin:
            log("Updates: Steam is up and stays up to look for game updates and load them")
            work.keepAwake(updating: facts.updates == .loading ? "Steam" : nil)
            return true
        case .hold:
            work.keepAwake(updating: facts.updates == .loading ? "Steam" : nil)
            return true
        case .over(let waiting):
            log("Updates: Steam's look is over, \(waiting ? "an update is still waiting, the next look is in an hour" : "nothing waits"); it sleeps by its usual rule")
            work.keepAwake(updating: nil)
            return false
        }
    }

    /// The gate closed, or the switch went off: Steam's round ends. Nothing is cut off – a game's start pauses Steam's
    /// own loading, and on battery Steam goes by its usual rule – and Steam isn't asked to quit.
    private func releaseSteam(because reason: String) {
        guard steamRound.release(now: now()) else { return }
        log("Updates: Steam's round ends (\(reason)); Steam goes by its usual rule")
        if job == nil { work?.keepAwake(updating: nil) }
    }

    private func start(_ game: UpdatePlanner.Candidate) {
        updating = game
        work?.keepAwake(updating: game.name)
        let ear = Ear()
        self.ear = ear
        ear.hear = { [weak self] fraction in
            let percent = PlayerUpdateRules.percent(fraction)
            if self?.percent != percent { self?.percent = percent }
        }
        let load = Task { [weak self] () -> StoreUpdate in
            guard !Task.isCancelled, let work = self?.work else { return .skipped(.offline) }
            return await work.runUpdate(game.id) { fraction in
                ear.last = fraction
                ear.hear?(fraction)
            }
        }
        self.load = load
        job = Task { [weak self] in
            let outcome = await load.value
            guard !Task.isCancelled else { return }  // called off: `stepAside` clears up; or taken over
            self?.ended(game, outcome)
        }
    }

    /// The player pressed "Update" on the very game that loads here: the load goes on as theirs, `progress` hears it, and the
    /// updater is out of it. Nil when it isn't that one, or it's just being called off.
    func handOver(_ id: GameID, progress: @escaping @MainActor (Double?) -> Void) -> Task<StoreUpdate, Never>? {
        guard stopping == nil, updating?.id == id, let load else { return nil }
        job?.cancel()
        clear()
        ear.hear = progress
        progress(ear.last)
        return load
    }

    private func ended(_ game: UpdatePlanner.Candidate, _ outcome: StoreUpdate) {
        planner.record(outcome, of: game.id, now: now())
        clear()
        if case .skipped = outcome { return }
        work?.updateFinished(game.id)  // also after a failure: it may be half way, the library looks again
    }

    private func clear() {
        job = nil
        load = nil
        ear.hear = nil  // unless the player's update has it now (`handOver` sets it after this)
        updating = nil
        percent = nil
        work?.keepAwake(updating: nil)
    }

    /// Calls off the update under way and waits until it's really over: before a start, an uninstall, a move.
    func stepAside() async {
        if let stopping { return await stopping.value }
        guard let job, let game = updating else { return }
        let stop = Task {
            load?.cancel()
            job.cancel()
            await job.value
            await work?.updateStopped(game.id)
            clear()
            stopping = nil
        }
        stopping = stop
        await stop.value
    }

    /// The one under way, for a quit that can't wait for `stepAside`.
    var isUpdating: Bool { job != nil }
}
