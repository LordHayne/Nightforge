import Foundation

/// The open updates of every store, as the ring in the top bar counts them and its list names them.
struct UpdatesList: Equatable {
    struct Row: Equatable, Identifiable {
        let id: GameID
        let name: String
        /// What it comes to, in bytes; 0 while its store hasn't said (Epic and GOG never do).
        var size: Int64 = 0
        /// Whole percent while it loads, so nothing redraws for less; nil until its store says.
        var percent: Int?
        /// The player's own, and calling it off here really stops it.
        var canCancel = false
    }

    var loading: [Row] = []
    /// By name: in what order the stores take them nobody knows, so the list doesn't look like one.
    var waiting: [Row] = []
    /// Up to date since the list last was empty, the newest first.
    var done: [Row] = []

    /// The ring's number.
    var open: Int { loading.count + waiting.count }
    /// How full the ring is: of what loads now, as the downloads' ring.
    var fraction: Double {
        loading.isEmpty ? 0 : loading.reduce(0) { $0 + Double($1.percent ?? 0) } / Double(loading.count) / 100
    }
    /// Steam has more than one of them, and it loads one after the other.
    var steamQueues: Bool { (loading + waiting).filter { $0.id.provider == .steam }.count > 1 }

    func loading(_ id: GameID) -> Row? { loading.first { $0.id == id } }
}

enum UpdatesRules {
    /// An installed game of the library.
    struct Known {
        let id: GameID
        let name: String
        /// What's left of its update, 0 when unknown; nil: it's up to date.
        var update: Int64?
        /// What it comes to in all, which its percent is a share of; nil where the store says only what's left.
        var whole: Int64?
        /// Its page has nothing to press for the update (anti-cheat, VR only), or it's hidden: it counts only while it loads.
        var quiet = false
    }

    /// The list now. `loads`: the updates that load without the player having asked, with their percent (the background's,
    /// and what Steam does by itself). `before`: the list so far, which knows what has become up to date since.
    static func list(_ games: [Known], player: [PlayerUpdate], loads: [GameID: Int?], before: UpdatesList) -> UpdatesList {
        var list = UpdatesList()
        let open = Dictionary((before.loading + before.waiting).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var upToDate: Set<GameID> = []
        for game in games {
            guard let update = game.update else {
                upToDate.insert(game.id)
                if let row = open[game.id] {
                    list.done.append(.init(id: row.id, name: row.name, size: row.size))
                }
                continue
            }
            // The whole, also when Nightforge opens in the middle of it; where only what's left is known, the most seen so far.
            var row = UpdatesList.Row(id: game.id, name: game.name, size: game.whole ?? max(update, open[game.id]?.size ?? 0))
            if let own = player.first(where: { $0.id == game.id }) {
                // What Steam has begun it finishes by its own rules, whoever calls it off here.
                row.canCancel = game.id.provider != .steam || own.phase.isWaiting
                if case .loading(let percent) = own.phase {
                    row.percent = percent
                    list.loading.append(row)
                } else {
                    list.waiting.append(row)
                }
            } else if let percent = loads[game.id] {
                row.percent = percent
                list.loading.append(row)
            } else if !game.quiet {
                list.waiting.append(row)
            }
        }
        // Nothing open: no ring, no list, and what came in is old news by the next update.
        guard list.open > 0 else { return UpdatesList() }
        list.loading = byName(list.loading)
        list.waiting = byName(list.waiting)
        list.done = byName(list.done) + before.done.filter { row in upToDate.contains(row.id) && !list.done.contains { $0.id == row.id } }
        return list
    }

    private static func byName(_ rows: [UpdatesList.Row]) -> [UpdatesList.Row] {
        rows.sorted {
            let order = $0.name.localizedStandardCompare($1.name)
            return order == .orderedSame ? $0.id.key < $1.id.key : order == .orderedAscending
        }
    }

    /// Seconds between two looks at the manifests of Steam's open updates. None is read while Steam has none open.
    static func pause(loading: Bool, gameOn: Bool, nobodyThere: Bool) -> Int {
        gameOn || nobodyThere ? 30 : loading ? 3 : 10
    }
}

/// Which open updates Steam loads now, by the manifests: those it began by itself or Nightforge's background round has it
/// load. A manifest says "started" also for one Steam has put off halfway, so without a byte more it counts as waiting again.
struct SteamLoads {
    static let stall: TimeInterval = 5 * 60

    private struct Seen {
        var bytes: Int64
        var moved: Date
        var progress = UpdateProgress()
    }
    private var seen: [GameID: Seen] = [:]

    /// `running`: whether the Steam a game belongs to runs; one that has ended leaves its marks in the manifest.
    mutating func look(_ states: [GameID: UpdateState], running: (GameID) -> Bool, now: Date) -> [GameID: Int?] {
        var loads: [GameID: Int?] = [:]
        var still: [GameID: Seen] = [:]
        for (id, state) in states where state.isRunning && state.flags & 512 == 0 && running(id) {
            let bytes = max(state.downloaded.clampedBytes, state.staged.clampedBytes)
            var one = seen[id] ?? Seen(bytes: bytes, moved: now)
            if bytes != one.bytes { (one.bytes, one.moved) = (bytes, now) }
            one.progress.add(state, at: now)
            still[id] = one
            if now.timeIntervalSince(one.moved) < Self.stall { loads[id] = .some(PlayerUpdateRules.percent(one.progress.fraction)) }
        }
        seen = still
        return loads
    }
}

/// The list for the views. Its own object, not the library model's: a percent more redraws the ring, the open list and the
/// card that loads, nothing else.
@MainActor
final class UpdatesBoard: ObservableObject {
    @Published private(set) var list = UpdatesList()
    /// What Steam loads by itself, from the last look.
    var steam: [GameID: Int?] = [:]
    var steamLoads = SteamLoads()
    /// Steam was seen through with these and the library asked to look again: once each.
    var through: Set<GameID> = []

    func show(_ new: UpdatesList) {
        if new != list { list = new }
    }
}
