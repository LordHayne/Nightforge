import AppKit
import Combine
import Foundation

/// What the "Discover" tab stands on: today's games, which one is chosen there and on each shelf, and the game whose page is
/// open. The stores' lists are `DiscoverModel`'s; where the window is, is the library model's `route`.
@MainActor
final class DiscoverTab: ObservableObject {
    /// What a page of the tab has to show.
    enum Face: Equatable {
        /// Games (on "Today" also the places still waiting for theirs).
        case games
        case loading
        /// The stores answered, and there's nothing.
        case empty
        /// There are games, and the filter shows none of them.
        case filtered
        /// No store answered: their own pages, in the browser.
        case unreachable
        /// Nothing kept, and nothing is asked while a game runs.
        case gameRunning
    }

    let data: DiscoverModel
    /// Called when the tab is left with every list there.
    var listsSettled: (([DiscoverCard]) -> Void)?
    /// Opens a store's page in the browser. A test puts its own here.
    var openPage: (URL) -> Void = { NSWorkspace.shared.open($0) }
    @Published private(set) var today: [DiscoverToday.Pick] = []
    /// Places of "Today" whose stores haven't answered yet.
    @Published private(set) var waiting: [DiscoverToday.Slot] = []
    /// The chosen panel and, per shelf, the chosen cover: by what they show, so a list that changes keeps them.
    @Published private var slot: DiscoverToday.Slot?
    @Published private var chosen: [DiscoverRow: GameID] = [:]
    /// The page's game as it was when it opened: it stays on the page when its list moves on meanwhile.
    private var opened: DiscoverCard?
    /// Covers in a row of a shelf, reported by it so ↑ and ↓ can go a row.
    var columns = ConsoleSurface.columns
    /// The games that are the player's already: a store's entry → the player's own. Looked up once per card (`lookedUp`), until the
    /// library changes or the tab opens again.
    private var ownedBy: [GameID: GameID] = [:]
    private var lookedUp = Set<GameID>()
    /// What `elsewhere` found, until the lists are others.
    private var foundElsewhere: [GameID: [DiscoverCard.Offer]] = [:]

    private let findOwned: (DiscoverCard) -> GameID?
    private let findPlayed: () -> [DiscoverToday.Played]
    private let now: () -> Date
    private let file: URL
    private var kept: DiscoverToday.Kept?
    private var played: [DiscoverToday.Played]?
    /// The rows the stores have answered for (or failed) since the tab was made. One that is only asked again stays among them.
    private var answered = Set<DiscoverRow>()
    private var filterChange: AnyCancellable?

    /// `owned`: the player's own entry of a game. `played`: the player's games, the most played first.
    init(data: DiscoverModel, folder: URL = DiscoverCache.standard.folder, owned: @escaping (DiscoverCard) -> GameID?,
         played: @escaping () -> [DiscoverToday.Played], now: @escaping () -> Date = { Date() }) {
        (self.data, findOwned, findPlayed, self.now) = (data, owned, played, now)
        file = folder.appendingPathComponent("today.json")
        kept = (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(DiscoverToday.Kept.self, from: $0) }
        waiting = DiscoverToday.Slot.allCases
        data.changed = { [weak self] in self?.refresh() }
        filterChange = data.$onlyRunning.dropFirst().sink { [weak self] _ in self?.objectWillChange.send() }
    }

    /// The tab is on the screen (again): the lists are looked at, and asked for where it's time. `again`: the player's "Try Again".
    func open(again: Bool = false) {
        played = findPlayed()
        libraryChanged()
        data.open(again: again)
    }

    func close() {
        data.close()
        // Every list was looked at: pictures of games in none of them any more can go.
        let cards = DiscoverRow.allCases.flatMap { data.rows[$0]?.cards ?? [] }
        if answered.count == DiscoverRow.allCases.count, !cards.isEmpty { listsSettled?(cards) }
    }

    /// The library has other games now: one that was just bought leaves "Today".
    func libraryChanged() {
        (ownedBy, lookedUp) = ([:], [])
        refresh()
    }

    /// After the stores' lists, the library or the clock have moved on.
    func refresh() {
        foundElsewhere = [:]
        for row in DiscoverRow.allCases {
            let content = data.rows[row] ?? .init()
            switch content.state {
            case .idle, .loading: answered.remove(row)
            case .loaded, .empty, .unreachable, .gameRunning: if !content.asking { answered.insert(row) }
            }
        }
        let rows = Dictionary(uniqueKeysWithValues: DiscoverRow.allCases.map { ($0, data.standing($0)) })
        for card in rows.values.joined() where !card.offers.allSatisfy({ lookedUp.contains($0.entry.gameID) }) {
            let ids = card.offers.map(\.entry.gameID)
            lookedUp.formUnion(ids)
            if let own = findOwned(card) { ids.forEach { ownedBy[$0] = own } }
        }
        let day = DiscoverToday.day(now())
        let picks = DiscoverToday.picks(rows, ready: answered, played: played ?? [], kept: kept, day: day) { owned($0) != nil }
        let keep = DiscoverToday.keep(picks, after: kept, day: day)
        if keep != kept, !picks.isEmpty {
            kept = keep
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            if let data = try? JSONEncoder().encode(keep) { try? data.write(to: file, options: .atomic) }
        }
        objectWillChange.send()
        if picks != today { today = picks }
        waiting = DiscoverToday.waiting(picks, ready: answered)
    }

    /// The player's own entry of the game, whichever store it's from.
    func owned(_ card: DiscoverCard) -> GameID? { card.offers.lazy.compactMap { self.ownedBy[$0.entry.gameID] }.first }

    // MARK: - Today

    var todayFace: Face {
        if !today.isEmpty { return .games }
        if !waiting.isEmpty { return .loading }
        let states = DiscoverRow.allCases.compactMap { data.rows[$0]?.state }
        if states.contains(where: { $0 == .loaded || $0 == .empty }) { return .empty }
        return states.contains(.unreachable) ? .unreachable : .gameRunning
    }

    /// The chosen panel: the player's choice while it's there, else the first.
    var pick: DiscoverToday.Pick? { today.first { $0.slot == slot } ?? today.first }

    func choose(_ slot: DiscoverToday.Slot) { self.slot = slot }

    /// One panel to the left or right; false at the ends.
    @discardableResult
    func movePick(_ dx: Int) -> Bool {
        guard let pick, let place = today.firstIndex(of: pick), today.indices.contains(place + dx) else { return false }
        slot = today[place + dx].slot
        return true
    }

    // MARK: - The shelves

    /// From left to right, as "Today" names them.
    static let shelves: [DiscoverRow] = [.deals, .popular, .new, .freeToKeep]

    static func shelf(_ delta: Int, from row: DiscoverRow) -> DiscoverRow? {
        guard let place = shelves.firstIndex(of: row), shelves.indices.contains(place + delta) else { return nil }
        return shelves[place + delta]
    }

    func cards(_ row: DiscoverRow) -> [DiscoverCard] { data.cards(row) }

    func face(_ row: DiscoverRow) -> Face {
        if !cards(row).isEmpty { return .games }
        if data.onlyRunning, !data.standing(row).isEmpty { return .filtered }
        switch data.rows[row]?.state ?? .idle {
        case .idle, .loading: return .loading
        case .loaded, .empty: return .empty
        case .unreachable: return .unreachable
        case .gameRunning: return .gameRunning
        }
    }

    /// The chosen cover's place: the one chosen last, while it's among them, else the first.
    func place(_ row: DiscoverRow, in cards: [DiscoverCard]) -> Int {
        chosen[row].flatMap { id in cards.firstIndex { $0.id == id } } ?? 0
    }

    func choose(_ card: DiscoverCard, on row: DiscoverRow) { chosen[row] = card.id }

    func chosenCard(_ row: DiscoverRow) -> DiscoverCard? {
        let cards = cards(row)
        return cards.indices.contains(place(row, in: cards)) ? cards[place(row, in: cards)] : nil
    }

    /// A step through the covers, as in the library: ← and → run on over the rows' ends, ↑ and ↓ go a row. False when there is
    /// nothing that way.
    @discardableResult
    func moveCover(dx: Int, dy: Int, on row: DiscoverRow) -> Bool {
        let cards = cards(row), layout = GridLayout(sections: [Array(cards.indices)], columns: columns)
        let from = place(row, in: cards)
        guard let next = dy != 0 ? layout.index(from: from, rows: dy) : layout.index(from: from, steps: dx), next != from, cards.indices.contains(next)
        else { return false }
        chosen[row] = cards[next].id
        return true
    }

    func isInTopRow(_ row: DiscoverRow) -> Bool { place(row, in: cards(row)) < columns }

    /// The first or last cover of the shelf.
    func jump(toStart: Bool, on row: DiscoverRow) {
        let cards = cards(row)
        if let card = toStart ? cards.first : cards.last { chosen[row] = card.id }
    }

    /// Stores that gave no new list this time, by their names: for one shelf, or (nil) for all of "Today". That a game is running
    /// is no fault of theirs.
    func away(_ row: DiscoverRow?) -> [Provider] {
        let failures = (row.map { [$0] } ?? DiscoverRow.allCases).compactMap { data.rows[$0]?.failures }
        return [Provider.steam, .gog, .epic].filter { store in failures.contains { $0[store].map { $0 != .gameRunning } ?? false } }
    }

    // MARK: - A game's page

    /// The game a page shows, with every store that has it: two may have it on different shelves, one on sale and the other among
    /// the popular ones. As the lists have it now (the shelf it was opened from first), else as it was when it opened.
    func card(_ id: GameID, from row: DiscoverRow? = nil) -> DiscoverCard? {
        let known = ([row].compactMap { $0 } + DiscoverRow.allCases).flatMap(data.standing)
        func has(_ card: DiscoverCard) -> Bool { card.offers.contains { $0.entry.gameID == id } }
        let picked = row == nil ? today.first { has($0.card) }?.card : nil
        guard let card = picked ?? known.first(where: has) ?? opened.flatMap({ has($0) ? $0 : nil }) else { return nil }
        return DiscoverCard(offers: card.offers + elsewhere(card, known))
    }

    /// Other stores' offers of the same game that stand on other shelves only; what is the same game is `DiscoverCard.merged`'s rule.
    private func elsewhere(_ card: DiscoverCard, _ known: [DiscoverCard]) -> [DiscoverCard.Offer] {
        if let found = foundElsewhere[card.id] { return found }
        let titles = Set(card.offers.map { DuplicateGames.titleWords($0.entry.title) })
        let named = (card.offers + known.flatMap(\.offers)).filter { titles.contains(DuplicateGames.titleWords($0.entry.title)) }
        let same = DiscoverCard.merged(Dictionary(grouping: named.map(\.entry), by: \.gameID.provider)).first { $0.contains { $0.gameID == card.id } } ?? []
        let stores = Set(card.offers.map(\.entry.gameID.provider))
        let found = same.filter { !stores.contains($0.gameID.provider) }.compactMap { entry in named.first { $0.entry.gameID == entry.gameID } }
        foundElsewhere[card.id] = found
        return found
    }

    func opening(_ card: DiscoverCard) { opened = card }
}
