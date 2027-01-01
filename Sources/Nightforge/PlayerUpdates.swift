import Foundation

/// An update the player asked for with "Update" on the game's button: it only loads. No curtain, no start, unless they
/// want it afterwards (a second press, or Play from the Dock, a notification or the game's own program).
struct PlayerUpdate: Equatable, Identifiable {
    /// What an update waits for before it loads.
    enum Wait: Equatable {
        /// Steam comes up for it, or has it and hasn't begun.
        case steam
        /// Its store loads something else first.
        case others
        /// A game moves to another drive, with Steam stopped for it.
        case move
        /// A game runs or starts; a Steam restart would end it.
        case game
        /// Steam for Mac has the account.
        case macSteam
    }

    enum Phase: Equatable {
        case waiting(Wait)
        /// Whole percent, so nothing redraws for less; nil while the store hasn't said.
        case loading(Int?)

        var isWaiting: Bool {
            if case .waiting = self { return true }
            return false
        }
    }

    let id: GameID
    let name: String
    var phase: Phase
    /// The game starts once the update is through.
    var startsAfter: Bool
    /// The last press that counted.
    var pressed: Date
}

/// How an update the player asked for ended.
enum PlayerUpdateEnd: Equatable {
    case updated
    /// The game is up to date, one of its add-ons isn't (its name, the reason).
    case addOnFailed(String, String)
    /// The store is out of reach, nothing was fetched.
    case offline
    /// No room to copy the saves first, nothing was fetched.
    case noRoomForSaves
    /// The game's saves were still on their way, nothing was fetched.
    case savesBusy
    /// It stopped halfway, or there's no room (the store's reason): the next press carries on.
    case stopped(String)
    case steam(SteamUpdateWish.Failure)

    init(_ outcome: StoreUpdate) {
        switch outcome {
        case .updated: self = .updated
        case .skipped(.noRoom): self = .noRoomForSaves
        case .skipped(.saves): self = .savesBusy
        case .skipped: self = .offline
        case .failed(let reason): self = .stopped(reason)
        case .addOnFailed(let name, let reason): self = .addOnFailed(name, reason)
        }
    }

    var isThrough: Bool {
        switch self {
        case .updated, .addOnFailed: return true
        case .offline, .noRoomForSaves, .savesBusy, .stopped, .steam: return false
        }
    }

    /// Another press on "Update" would only fail again, so the button offers the start itself, as it did before there was
    /// "Update" alone: Epic's and GOG's games start as they are, Steam loads the update right before the start.
    var leavesItToTheStart: Bool {
        switch self {
        case .offline, .noRoomForSaves, .savesBusy: return true
        case .steam(let why): return why != .noRoom
        case .updated, .addOnFailed, .stopped: return false
        }
    }
}

enum PlayerUpdateRules {
    /// Whether Nightforge can load a game's update without starting it: Epic's and GOG's through their tools, Steam's in
    /// Nightforge's own bottle. Not Steam for Mac's nor a bottle's of the player's (their manifests aren't ours to
    /// write), and Battle.net's client has its own button.
    static func loadsAlone(provider: Provider, platform: Platform, builtIn: Bool, signedIn: Bool) -> Bool {
        switch provider {
        case .steam: return platform == .windows && builtIn
        case .epic, .gog: return signedIn
        case .battlenet: return false
        }
    }

    enum Press: Equatable {
        /// The start as ever.
        case play
        case begin(startsAfter: Bool)
        /// It loads already: whether the game starts afterwards.
        case startAfter(Bool)
        case nothing
    }

    /// A second press this soon is the second half of a double click, not "start it afterwards".
    static let doubleClick: TimeInterval = 0.6

    /// What a press on the big button does for an installed game. `canLoad`: an update waits, and it can load alone.
    /// `wantsPlay`: the press says "Play" (Dock, notification, quick menu, the game's own program), not "Update".
    static func press(_ update: PlayerUpdate?, canLoad: Bool, gaveUp: Bool, wantsPlay: Bool, now: Date) -> Press {
        if let update {
            if wantsPlay { return update.startsAfter ? .nothing : .startAfter(true) }
            return now.timeIntervalSince(update.pressed) < doubleClick ? .nothing : .startAfter(!update.startsAfter)
        }
        return canLoad && !gaveUp ? .begin(startsAfter: wantsPlay) : .play
    }

    /// Whether the game starts now that its update has ended: only when it's wanted and the update is through, never
    /// into another game or its start.
    static func startsNow(_ end: PlayerUpdateEnd, startsAfter: Bool, gameUnderWay: Bool) -> Bool {
        startsAfter && end.isThrough && !gameUnderWay
    }

    /// What's missing for an update of `pending` bytes on a volume with `free`: nil when it may fit. Only what certainly
    /// doesn't fit; Steam, legendary and gogdl check the rest themselves, as they know what they unpack.
    static func shortfall(pending: Int64, free: Int64) -> Int64? {
        pending > free ? pending - free : nil
    }

    /// The room Steam found missing: what it unpacks beside the game, often more than it downloads. 0 when nothing says.
    static func needs(_ update: UpdateState?, pending: Int64?) -> Int64 {
        max(update.map { max($0.toDownload - $0.downloaded, $0.toStage - $0.staged).clampedBytes } ?? 0, pending ?? 0)
    }

    static func percent(_ fraction: Double?) -> Int? { fraction.map { Int(min(max($0, 0), 1) * 100) } }
}

/// The way of one Steam update the player asked for (21.12.): Steam has no request that only loads (steam://update and
/// validate open windows or check every file, docs/recherche/updates.md), but at its start it loads at once what is set to
/// "2" with no date still to come. So the game's manifest is written while Steam isn't running (SteamUpdateWishes), and
/// Steam starts again for it – when no game and no other download needs it, else the update waits.
struct SteamUpdateWish {
    /// What the update goes by, read fresh each time.
    struct Facts: Equatable {
        /// The game's manifest; nil when it can't be read.
        var update: UpdateState?
        /// Steam's "not enough disk space" (UpdateResult 12).
        var noRoom = false
        /// nil: no process list.
        var steamRunning: Bool?
        var signedIn = false
        /// Steam's sign-in window waits for the player.
        var asksSignIn = false
        /// Steam updates itself.
        var clientUpdating = false
        /// A game runs or starts.
        var gameBusy = false
        /// The last game's save is on its way to the cloud.
        var savesPending = false
        var macBusy = false
        /// A game moves to another drive; Steam is stopped for it.
        var moving = false
        /// What Steam has loaded of other games it's loading now, in bytes; nil when there are none.
        var others: Int64?
        /// When its manifest was last written for it, just before a Steam start.
        var askedAt: Date?
    }

    enum Failure: Equatable { case noRoom, signIn, notBegun, stalled }

    enum Step: Equatable {
        case wait(PlayerUpdate.Wait)
        /// Nothing is in the way: Steam starts (again) for it now.
        case begin
        case loading
        case done
        case failed(Failure)
    }

    /// How long Steam, up and idle, gets to begin. It began within seconds on 21.12.
    static let patience: TimeInterval = 5 * 60
    /// Loading by its manifest, yet not a byte more. A manifest keeps "started" for an update Steam has put off halfway, so
    /// one that was found loading has less time than one Steam just started for.
    static let foundStall: TimeInterval = 5 * 60
    static let stall: TimeInterval = 15 * 60
    /// The same for other games'.
    static let othersStall: TimeInterval = 10 * 60
    /// Between two games Steam takes a moment, and the next one may be this one.
    static let gap: TimeInterval = 60
    /// A Steam that's up but not signed in is still coming up, for this long.
    static let signingIn: TimeInterval = 120
    /// Steam starts that didn't come about, before it's given up.
    static let tries = 3

    private var bytes: Int64 = 0
    private var moved: Date?
    private var othersBytes: Int64?
    private var othersMoved: Date?
    private var othersSeen: Date?
    private var idleSince: Date?
    private var signingInSince: Date?
    private var tried = 0

    mutating func look(_ facts: Facts, now: Date) -> Step {
        if let update = facts.update {
            if !update.isPending && !update.isRunning { return .done }
            if facts.askedAt != nil, facts.noRoom { return .failed(.noRoom) }
            // The mark alone says little: it stays in the manifest of a Steam that has ended, and beside "paused".
            if facts.steamRunning == true, update.isRunning, update.flags & 512 == 0 {
                let there = max(update.downloaded.clampedBytes, update.staged.clampedBytes)
                if moved == nil || there != bytes { (bytes, moved) = (there, now) }
                if now.timeIntervalSince(moved ?? now) < (facts.askedAt == nil ? Self.foundStall : Self.stall) {
                    (idleSince, tried) = (nil, 0)
                    return .loading
                }
                if facts.askedAt != nil { return .failed(.stalled) }
            } else {
                moved = nil
            }
        }
        if let wait = obstacle(facts, now: now) {
            (idleSince, tried) = (nil, 0)
            return .wait(wait)
        }
        guard facts.askedAt != nil else {
            if facts.steamRunning == true, !facts.signedIn {
                let since = signingInSince ?? now
                signingInSince = since
                if now.timeIntervalSince(since) < Self.signingIn { return .wait(.steam) }
            }
            guard tried < Self.tries else { return .failed(.notBegun) }
            tried += 1
            return .begin
        }
        if facts.asksSignIn { return .failed(.signIn) }
        if facts.clientUpdating {
            idleSince = nil
            return .wait(.steam)
        }
        let since = idleSince ?? now
        idleSince = since
        return now.timeIntervalSince(since) < Self.patience ? .wait(.steam) : .failed(.notBegun)
    }

    /// The Mac slept: Steam did nothing meanwhile either, so its times begin anew.
    mutating func slept() {
        (moved, othersMoved, othersSeen, idleSince, signingInSince) = (nil, nil, nil, nil, nil)
    }

    /// What a Steam start would cut off or sign out now, and what keeps a running Steam from loading.
    private mutating func obstacle(_ facts: Facts, now: Date) -> PlayerUpdate.Wait? {
        if facts.gameBusy { return .game }
        if facts.macBusy { return .macSteam }
        if facts.moving { return .move }
        if facts.steamRunning == nil || facts.savesPending { return .steam }
        if let others = facts.others {
            if others != othersBytes { (othersBytes, othersMoved) = (others, now) }
            if now.timeIntervalSince(othersMoved ?? now) < Self.othersStall {
                othersSeen = now
                return .others
            }
        } else {
            othersBytes = nil
        }
        if let othersSeen, now.timeIntervalSince(othersSeen) < Self.gap { return .others }
        return nil
    }
}

/// What the player's updates need from the app: the real one drives legendary, gogdl and Steam (PlayerUpdatesModel), the
/// test's only writes down what was asked.
@MainActor
protocol PlayerUpdateWork: AnyObject {
    /// Another job of the store's is running that this one has to wait for.
    func storeBusy(_ provider: Provider) -> Bool
    /// Epic's or GOG's: loads it, taking over the background's own load of it. Cancelled, it stops its tool; what's
    /// loaded stays for next time.
    func loadUpdate(_ id: GameID, progress: @escaping @MainActor (Double?) -> Void) async -> StoreUpdate
    /// Waits until a called-off update's tool is really gone.
    func updateStopped(_ id: GameID) async
    /// Steam's: what the update goes by now.
    func steamUpdateFacts(for id: GameID) async -> SteamUpdateWish.Facts
    /// Steam starts (again) with the manifests of every game wanted written before it.
    func startSteamForUpdates() async
    /// The player wants this game's update at Steam's next start, or no longer.
    func wantSteamUpdate(_ id: GameID, _ wanted: Bool)
    /// It's over: the library looks at the game again before its button changes.
    func updateOver(_ id: GameID) async
    /// What the player hears about it, and the start they asked for.
    func updateEnded(_ update: PlayerUpdate, _ end: PlayerUpdateEnd)
    /// The Mac stays awake while the player's update of `name` is on its way; nil: it may sleep.
    func keepAwake(playerUpdate name: String?)
}

/// The updates the player asked for. One at a time per store, Steam's side by side with Epic's and GOG's.
@MainActor
final class PlayerUpdater: ObservableObject {
    @Published private(set) var updates: [PlayerUpdate] = []
    /// Updates that couldn't load alone, so the game's button leaves them to the start (until that start).
    @Published private(set) var gaveUp: [GameID: PlayerUpdateEnd] = [:]

    weak var work: PlayerUpdateWork?
    var now: () -> Date = Date.init
    var log: (String) -> Void = GameLog.note
    /// Between two looks.
    var pause: Duration = .seconds(2)

    private var jobs: [GameID: Task<Void, Never>] = [:]
    /// Called off, their tools on the way out: not begun again under those.
    private var stopping: Set<GameID> = []
    private var wishes: [GameID: SteamUpdateWish] = [:]
    private var progress: [GameID: UpdateProgress] = [:]
    private var steamWatch: Task<Void, Never>?
    /// When the last look at Steam ended.
    private var lastLook: Date?
    /// Looks further apart than this: the Mac slept in between.
    static let sleepGap: TimeInterval = 60

    /// How often a store that says "busy" with nothing of ours running is asked again.
    static let busyTries = 24

    func update(of id: GameID) -> PlayerUpdate? { updates.first { $0.id == id } }

    /// An update is on its way, or waits for its turn.
    var isActive: Bool { !updates.isEmpty }
    /// Steam is to stay up: it loads one, or is to begin with it.
    var holdsSteam: Bool { updates.contains { $0.id.provider == .steam } }
    /// Tools of Nightforge's that a quit has to stop.
    var runsTools: Bool { !jobs.isEmpty }

    func begin(_ id: GameID, name: String, startsAfter: Bool) {
        guard update(of: id) == nil, !stopping.contains(id) else { return }
        gaveUp[id] = nil
        log("Update of \(name): the player wants it now" + (startsAfter ? ", and the game after it" : ", no start"))
        updates.append(PlayerUpdate(id: id, name: name, phase: id.provider == .steam ? .waiting(.steam) : .loading(nil),
                                    startsAfter: startsAfter, pressed: now()))
        if id.provider == .steam {
            wishes[id] = SteamUpdateWish()
            work?.wantSteamUpdate(id, true)
            watchSteam()
        } else {
            load(id)
        }
        holdAwake()
    }

    func setStartsAfter(_ id: GameID, _ startsAfter: Bool) {
        guard let index = updates.firstIndex(where: { $0.id == id }) else { return }
        updates[index].startsAfter = startsAfter
        updates[index].pressed = now()
        log("Update of \(updates[index].name): " + (startsAfter ? "the game starts after it" : "no start after it"))
    }

    /// The button's start is on its way and has the update (or goes without it): from the next press on, "Update" again.
    /// The answer says whether it was given up.
    func takeGaveUp(_ id: GameID) -> PlayerUpdateEnd? { gaveUp.removeValue(forKey: id) }

    /// Called off: by the player, or because the game starts, goes or moves. Epic's and GOG's tool stops, and what it
    /// loaded stays for next time; what Steam has begun it goes on with by its own rules.
    func callOff(_ id: GameID) async {
        guard let update = update(of: id) else { return }
        log("Update of \(update.name): called off")
        let job = jobs[id]
        job?.cancel()
        remove(id)
        guard let job else { return }
        stopping.insert(id)
        await job.value
        await work?.updateStopped(id)
        jobs[id] = nil
        stopping.remove(id)
    }

    // MARK: - Epic's and GOG's

    private func load(_ id: GameID) {
        jobs[id] = Task { [weak self, pause] in
            var asked = 0
            while !Task.isCancelled {
                guard let self, let work = self.work else { return }
                // One at a time in a store; the first asked for goes first.
                if self.updates.first(where: { $0.id.provider == id.provider })?.id != id || work.storeBusy(id.provider) {
                    self.set(id, .waiting(.others))
                } else {
                    self.set(id, .loading(nil))
                    let outcome = await work.loadUpdate(id) { [weak self] in self?.set(id, .loading(PlayerUpdateRules.percent($0))) }
                    if Task.isCancelled { return }
                    asked += 1
                    guard outcome == .skipped(.busy), asked < Self.busyTries else { return await self.ended(id, PlayerUpdateEnd(outcome)) }
                    self.set(id, .waiting(.others))
                }
                try? await Task.sleep(for: pause)
            }
        }
    }

    // MARK: - Steam's

    private func watchSteam() {
        guard steamWatch == nil else { return }
        steamWatch = Task { [weak self, pause] in
            while let self, self.holdsSteam {
                await self.lookAtSteam()
                try? await Task.sleep(for: pause)
            }
            self?.steamWatch = nil
            self?.lastLook = nil
        }
    }

    /// One look at each of them. More than one that's ready takes the same Steam start.
    func lookAtSteam() async {
        guard let work else { return }
        if let lastLook, now().timeIntervalSince(lastLook) > Self.sleepGap {
            for id in wishes.keys { wishes[id]?.slept() }
        }
        defer { lastLook = now() }
        var ready: [String] = []
        for update in updates where update.id.provider == .steam {
            let id = update.id
            let facts = await work.steamUpdateFacts(for: id)
            guard let before = self.update(of: id), var wish = wishes[id] else { continue }  // called off meanwhile
            let step = wish.look(facts, now: now())
            wishes[id] = wish
            switch step {
            case .wait(let what):
                if case .waiting(let last) = before.phase, last != what { log("Update of \(before.name) waits: \(Self.reason(what))") }
                set(id, .waiting(what))
            case .begin:
                set(id, .waiting(.steam))
                ready.append(before.name)
            case .loading:
                if let state = facts.update { progress[id, default: UpdateProgress()].add(state, at: now()) }
                if case .waiting = before.phase {
                    log("Update of \(before.name): Steam loads it"
                        + (facts.askedAt.map { ", \(Int(now().timeIntervalSince($0))) s after the start for it" } ?? " already, no restart"))
                }
                set(id, .loading(PlayerUpdateRules.percent(progress[id]?.fraction)))
            case .done:
                await ended(id, .updated)
            case .failed(let why):
                await ended(id, .steam(why))
            }
        }
        guard !ready.isEmpty else { return }
        log("Updates: Steam starts for \(ready.joined(separator: ", "))")
        await work.startSteamForUpdates()
    }

    private static func reason(_ wait: PlayerUpdate.Wait) -> String {
        switch wait {
        case .steam: return "Steam comes up, or hasn't begun with it"
        case .others: return "something else loads first"
        case .move: return "a game moves to another drive"
        case .game: return "a game runs or starts"
        case .macSteam: return "Steam for Mac has the account"
        }
    }

    // MARK: - Both

    private func set(_ id: GameID, _ phase: PlayerUpdate.Phase) {
        guard let index = updates.firstIndex(where: { $0.id == id }), updates[index].phase != phase else { return }
        updates[index].phase = phase
        holdAwake()
    }

    private func ended(_ id: GameID, _ end: PlayerUpdateEnd) async {
        await work?.updateOver(id)
        // Read after that look: a press during it counts, and so does having been called off.
        guard let update = update(of: id) else { return }
        log("Update of \(update.name): \(end)")
        jobs[id] = nil
        remove(id)
        if end.leavesItToTheStart { gaveUp[id] = end }
        work?.updateEnded(update, end)
    }

    private func remove(_ id: GameID) {
        updates.removeAll { $0.id == id }
        progress[id] = nil
        if wishes.removeValue(forKey: id) != nil { work?.wantSteamUpdate(id, false) }
        holdAwake()
    }

    /// Not for one that only waits for a game: that game holds the Mac awake itself, and nothing loads.
    private func holdAwake() {
        work?.keepAwake(playerUpdate: updates.first { update in
            switch update.phase {
            case .loading, .waiting(.steam), .waiting(.others), .waiting(.move): return true
            case .waiting(.game), .waiting(.macSteam): return false
            }
        }?.name)
    }
}
