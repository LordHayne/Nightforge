import Foundation

/// Where the main window is: Home (what you play) → Library (every game) → one game's page. Beside the library lies Discover
/// (today's games from the stores) → one of its shelves → the page of a game there.
/// Back (Esc, B) always goes one level up, to where the page was opened from.
enum Route: Equatable {
    case home, library
    /// The four launcher cards, where Settings › Stores leads.
    case launchers
    case detail(gameID: String, from: Level)
    /// What the stores have, picked for today (`DiscoverToday`).
    case discover
    /// All of one row.
    case shelf(DiscoverRow)
    /// A store's game: opened from a shelf, or (nil) from today's.
    case storeGame(GameID, from: DiscoverRow?)

    /// The sections of the top bar, from left to right.
    enum Level: String, Equatable, CaseIterable {
        case home, library, discover

        /// Its name in the top bar, for the pad's highlight.
        var highlight: String { "top.\(rawValue)" }

        /// The section `dx` further, as L1 and R1 go; nil past either end.
        func next(_ dx: Int) -> Level? {
            let place = Self.allCases.firstIndex(of: self)! + dx
            return Self.allCases.indices.contains(place) ? Self.allCases[place] : nil
        }
    }

    /// The section the top bar shows: a game's page belongs to where it was opened from.
    var level: Level {
        switch self {
        case .home, .launchers: return .home
        case .library: return .library
        case .detail(_, let from): return from
        case .discover, .shelf, .storeGame: return .discover
        }
    }

    /// The page of a game of the player's (or a hit of the library's search).
    var isDetail: Bool {
        if case .detail = self { return true }
        return false
    }

    /// The level a step back leads to; nil on Home, where there's nothing behind.
    var parent: Route? {
        switch self {
        case .home: return nil
        case .library, .launchers, .discover, .detail(_, .home): return .home
        case .detail(_, .library): return .library
        case .detail(_, .discover), .shelf, .storeGame(_, nil): return .discover
        case .storeGame(_, let row?): return .shelf(row)
        }
    }
}

/// Where a step back can be retraced: two fingers the other way on the trackpad go forward again,
/// like Safari – but only right after going back. Any other step forgets it.
struct NavigationHistory: Equatable {
    enum Step { case back, forward, other }

    /// The levels gone back from, the latest last.
    private(set) var forward: [Route] = []

    /// The window went from `old` to `new`.
    mutating func moved(from old: Route, to new: Route, by step: Step) {
        switch step {
        case .back:
            forward.append(old)
        case .forward where forward.last == new:
            forward.removeLast()
        case .forward, .other:
            forward.removeAll()
        }
    }

    /// Something changed without leaving the level (back dropped the search): nothing to retrace.
    mutating func forget() { forward.removeAll() }

    /// The level forward leads to from `current`: the one last gone back from, if it lies right
    /// ahead of where the window is now.
    func next(from current: Route) -> Route? {
        guard let next = forward.last, next.parent == current else { return nil }
        return next
    }
}

/// Home's rail, "Continue playing": only what you're likely to play next, so it stays short with
/// hundreds of games. Everything else is one step away in the library (the rail's last tile).
enum HomeRail {
    static let limit = 12
    /// Played within this many days counts as "lately".
    static let recentDays = 90
    /// With fewer games than this to continue (a new library), other installed games fill up.
    static let minimum = 3

    /// Indices into `games`: pinned games first (in the player's order, else by name), then downloads, then installed games
    /// played in the last 90 days, the latest first. Only what's on this Mac – or on a drive that's
    /// unplugged, which plays once it's back (`Game.shelfState`). A game from several
    /// stores goes by what its card shows (`Game.shown`) and is pinned when one of them is.
    /// `fill`: with fewer than `minimum`, other installed games fill up (Home's stage fills with
    /// StarterPicks instead). `off`: games the player took off Home, gone until played again (HomeRemovals).
    /// `sources`, `pinOrder`, `later`: what Settings › Home says. A pinned game whose source is off is
    /// an ordinary game; Play Later comes last and also shows what isn't downloaded yet.
    static func pick(_ games: [Game], pinned: Set<GameID> = [], off: [GameID: Date] = [:], now: Date = Date(),
                     fill: Bool = true, sources: HomeSources = HomeSources(), pinOrder: [GameID] = [], later: Set<GameID> = []) -> [Int] {
        let onMac = games.indices.filter { index in
            guard !HomeRemovals.isOff(games[index], in: off) else { return false }
            switch games[index].shown.shelfState {
            case .installed, .downloading: return true
            case .notInstalled, .inStore: return false
            }
        }
        func downloading(_ game: Game) -> Bool {
            if case .downloading = game.shown.install { return true }
            return false
        }
        let since = now.addingTimeInterval(-Double(recentDays) * 86_400)
        func recent(_ game: Game) -> Bool { game.lastPlayed.map { $0 >= since } ?? false }
        func byName(_ a: Int, _ b: Int) -> Bool { games[a].name.localizedStandardCompare(games[b].name) == .orderedAscending }
        // Latest first; never played after the rest, by name.
        func byRecency(_ a: Int, _ b: Int) -> Bool {
            switch (games[a].lastPlayed, games[b].lastPlayed) {
            case let (x?, y?) where x != y: return x > y
            case (_?, nil): return true
            case (nil, _?): return false
            default: return byName(a, b)
            }
        }

        let pins = sources.isOn(.pinned)
            ? HomePinOrder.sorted(onMac.filter { games[$0].isMarked(in: pinned) }, in: games, order: pinOrder) : []
        let rest = onMac.filter { !pins.contains($0) }
        let downloads = sources.isOn(.downloads) ? rest.filter { downloading(games[$0]) }.sorted(by: byRecency) : []
        let lately = sources.isOn(.recent) ? rest.filter { !downloading(games[$0]) && recent(games[$0]) }.sorted(by: byRecency) : []
        var rail = pins + downloads + lately
        if sources.isOn(.later), !later.isEmpty {
            rail += games.indices.filter { index in
                guard games[index].isMarked(in: later), !rail.contains(index), !HomeRemovals.isOff(games[index], in: off) else { return false }
                if case .inStore = games[index].shown.shelfState { return false }
                return true
            }.sorted(by: byName)
        }
        // Filling up is a suggestion too.
        if fill && sources.isOn(.starters) && rail.count < minimum {
            let others = rest.filter { !rail.contains($0) && (sources.isOn(.downloads) || !downloading(games[$0])) }
            rail += others.sorted(by: byRecency).prefix(minimum - rail.count)
        }
        return Array(rail.prefix(limit))
    }

    /// The line under Home's stage, for the game in front: "Continue playing" isn't what a download or a game never played is.
    static func section(_ game: Game?, startersFrom: Int?, pinned: Bool, later: Bool) -> String {
        if startersFrom == 0 { return L10n.t("To start with") }
        if let game {
            if case .downloading = game.shown.install { return L10n.t("Downloading") }
            if game.lastPlayed == nil, pinned { return L10n.t("Pinned") }
            if game.lastPlayed == nil, later { return L10n.t("Play Later") }
        }
        return startersFrom == nil ? L10n.t("Continue playing") : L10n.t("Continue playing, then to start with")
    }
}
