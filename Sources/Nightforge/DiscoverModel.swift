import Foundation

/// What the "Discover" tab is drawn from (`DiscoverTab`, which also holds what's selected). The tab
/// calls `open` when it appears (and again when Nightforge comes forward or a game ends) and `close` when it's left; only in
/// between are the stores asked, and never while a game runs. Every store's part shows as it comes, and one that fails takes
/// nothing from the others.
@MainActor
final class DiscoverModel: ObservableObject {
    enum State: Equatable {
        /// Not opened yet.
        case idle
        /// Nothing to show yet, stores are being asked.
        case loading
        case loaded
        /// Asked, and there is nothing in it right now (no free game this week).
        case empty
        /// No store of this row answered: `DiscoverRow.browserPage` instead.
        case unreachable
        /// Nothing kept, and not asked because a game is running.
        case gameRunning
    }

    struct Row: Equatable {
        var state = State.idle
        /// Stores are still being asked, also while cards are there already.
        var asking = false
        /// All of them, in the stores' order; `cards(_:)` is what to show.
        var cards: [DiscoverCard] = []
        /// Stores that gave no new list this time, and why. Their games from before may still be among the cards.
        var failures: [Provider: DiscoverClient.Failure] = [:]
        /// When the oldest list shown was asked for.
        var asked: Date?
    }

    @Published private(set) var rows: [DiscoverRow: Row] = [:] {
        didSet { changed?() }
    }
    /// Called once the rows are something else (`DiscoverTab`).
    var changed: (() -> Void)?
    /// "Runs on my Mac" (`DiscoverVerdict.runs`).
    @Published var onlyRunning = false
    @Published var sort = DiscoverSort.store

    private let loader: DiscoverLoader
    private let sources: [DiscoverSource]
    private let region: () -> DiscoverRegion
    private let facts: @Sendable ([DiscoverEntry]) async -> DiscoverFacts
    private let now: () -> Date
    private var loading: [DiscoverRow: Task<Void, Never>] = [:]

    /// `gameRunning` is asked before every single request.
    convenience init(gameRunning: @escaping @Sendable () async -> Bool) {
        self.init(loader: DiscoverLoader(client: DiscoverClient(gameRunning: gameRunning)))
    }

    init(loader: DiscoverLoader, sources: [DiscoverSource] = DiscoverSource.all, region: @escaping () -> DiscoverRegion = { .current },
         facts: @escaping @Sendable ([DiscoverEntry]) async -> DiscoverFacts = { await DiscoverFacts.current(for: $0) }, now: @escaping () -> Date = { Date() }) {
        (self.loader, self.sources, self.region, self.facts, self.now) = (loader, sources, region, facts, now)
    }

    /// The row as it stands now, filtered and sorted. A sale that ends while the tab is open goes when it's drawn next.
    func cards(_ row: DiscoverRow) -> [DiscoverCard] {
        let standing = standing(row)
        return sort.sorted(onlyRunning ? standing.filter(\.verdict.runs) : standing)
    }

    /// All of the row that still stands, in the stores' order.
    func standing(_ row: DiscoverRow) -> [DiscoverCard] {
        let now = now()
        return (rows[row]?.cards ?? []).compactMap { card -> DiscoverCard? in
            let offers = card.offers.compactMap { offer in offer.entry.standing(in: row, at: now).map { DiscoverCard.Offer(entry: $0, verdict: offer.verdict) } }
            return offers.isEmpty ? nil : DiscoverCard(offers: offers)
        }
    }

    /// Fills the rows: with the kept lists where they're still good, else from the stores. `again`: asked for by the player, so a
    /// store that couldn't be reached a moment ago is tried at once.
    func open(again: Bool = false) {
        for row in DiscoverRow.allCases where loading[row] == nil && sources.contains(where: { $0.row == row }) {
            // What was there before – cards, or that there's nothing right now – stays until something newer is.
            if rows[row]?.cards.isEmpty ?? true, rows[row]?.state != .empty { rows[row] = Row(state: .loading) }
            rows[row]?.asking = true
            loading[row] = Task { [weak self] in await self?.load(row, again: again) }
        }
    }

    /// The tab was left: nothing more is asked. What's there stays.
    func close() {
        for task in loading.values { task.cancel() }
        loading = [:]
        for (row, content) in rows where content.asking {
            rows[row]?.asking = false
            if content.state == .loading { rows[row]?.state = .idle }
        }
    }

    private func load(_ row: DiscoverRow, again: Bool) async {
        if again { await loader.forgetNoAnswers() }
        let sources = sources.filter { $0.row == row }
        guard !Task.isCancelled else { return }
        let hadCards = !(rows[row]?.cards.isEmpty ?? true)
        let (loader, region) = (loader, region())
        var answers: [Provider: DiscoverLoader.Answer] = [:]
        await withTaskGroup(of: (Provider, DiscoverLoader.Answer?).self) { group in
            for source in sources { group.addTask { (source.provider, try? await loader.answer(source, region)) } }
            for await (provider, answer) in group {
                guard !Task.isCancelled, let answer else { continue }
                answers[provider] = answer
                // Cards from the last time stay until every store has answered: nothing goes and comes back.
                let waiting = answers.count < sources.count
                if waiting, hadCards || answer.entries.isEmpty { continue }
                let found = answers.mapValues(\.entries)
                let facts = await facts(found.values.flatMap { $0 })
                guard !Task.isCancelled else { return }
                rows[row] = Self.row(answers, cards: DiscoverCard.cards(found) { facts.verdict($0, twin: $1) }, waiting: waiting)
                // Together with the last answer, so the next `open` asks again.
                if !waiting { loading[row] = nil }
            }
        }
    }

    static func row(_ answers: [Provider: DiscoverLoader.Answer], cards: [DiscoverCard], waiting: Bool) -> Row {
        let failures = answers.compactMapValues(\.failure)
        let state: State
        if !cards.isEmpty { state = .loaded }
        else if waiting { state = .loading }
        else if failures.count < answers.count { state = .empty }
        else { state = failures.values.allSatisfy { $0 == .gameRunning } ? .gameRunning : .unreachable }
        return Row(state: state, asking: waiting, cards: cards, failures: failures, asked: answers.values.filter { !$0.entries.isEmpty }.compactMap(\.asked).min())
    }
}
