import Foundation

/// "Today": up to five games a day that run on this Mac and aren't the player's yet, one for each slot. The rules pick, from
/// the rows of `DiscoverModel`; nobody chooses by hand. What was picked stays for the day as long as it still holds (a sale that
/// ends, a game that's bought or no longer among the store's leaves), so the tab doesn't look different at every visit.
enum DiscoverToday {
    enum Slot: String, CaseIterable, Codable {
        /// The highest discount among the popular games.
        case deal
        /// Epic's free game, else one that costs nothing.
        case free
        /// The stores' topmost in each.
        case new, popular
        /// Like a game played a lot.
        case forYou

        /// What it's picked from. The slot waits for the stores' answers to these.
        var rows: [DiscoverRow] {
            switch self {
            case .deal, .popular: return [.popular]
            case .free: return [.freeToKeep, .popular, .new]
            case .new: return [.new]
            case .forYou: return [.popular, .deals, .new]
            }
        }
    }

    struct Pick: Identifiable, Equatable {
        let slot: Slot
        let card: DiscoverCard
        /// The player's game it's like (`forYou`).
        var like: String?

        var id: Slot { slot }
    }

    /// A game of the player's, the most played first, with Steam's tags for it (`StoreFacts.tags`).
    struct Played: Equatable {
        let title: String
        let tags: [Int]
    }

    /// The day's games by slot, kept on the Mac: which ones, nothing about why.
    struct Kept: Codable, Equatable {
        var day: String
        var games: [String: GameID] = [:]
    }

    /// `rows`: the cards as they stand now, without a filter. `ready`: the rows whose stores have answered (or failed) – a slot
    /// whose rows aren't gets nothing yet, unless its game of today is there already. `owned`: the player has it.
    static func picks(_ rows: [DiscoverRow: [DiscoverCard]], ready: Set<DiscoverRow>, played: [Played], kept: Kept?, day: String,
                      owned: (DiscoverCard) -> Bool) -> [Pick] {
        var found: [Slot: Pick] = [:]
        // By the title too: two rows may have the same game from different stores, where nothing has put them on one card.
        var used = Set<GameID>(), titles = Set<[String]>()
        func take(_ pick: Pick) {
            found[pick.slot] = pick
            used.formUnion(pick.card.offers.map(\.entry.gameID))
            let title = DuplicateGames.titleWords(pick.card.lead.entry.title)
            if !title.isEmpty { titles.insert(title) }
        }
        func best(_ slot: Slot, _ id: GameID? = nil) -> Pick? {
            candidates(slot, rows, played: played).first { pick in
                let ids = pick.card.offers.map(\.entry.gameID)
                return id.map(ids.contains) ?? true && used.isDisjoint(with: ids) && !owned(pick.card)
                    && !titles.contains(DuplicateGames.titleWords(pick.card.lead.entry.title))
            }
        }
        // What was picked earlier today first, in all slots: a slot filled only now doesn't take another's game.
        if let kept, kept.day == day {
            for slot in Slot.allCases {
                if let id = kept.games[slot.rawValue], let still = best(slot, id) { take(still) }
            }
        }
        for slot in Slot.allCases where found[slot] == nil && slot.rows.allSatisfy(ready.contains) {
            if let pick = best(slot) { take(pick) }
        }
        return Slot.allCases.compactMap { found[$0] }
    }

    /// The slots that may still get a game once their stores have answered.
    static func waiting(_ picks: [Pick], ready: Set<DiscoverRow>) -> [Slot] {
        Slot.allCases.filter { slot in !picks.contains { $0.slot == slot } && !slot.rows.allSatisfy(ready.contains) }
    }

    /// What `picks` leaves for the rest of the day: a slot without a game now keeps the one it had, which may only be missing
    /// because its store didn't answer this time.
    static func keep(_ picks: [Pick], after kept: Kept?, day: String) -> Kept {
        var next = kept?.day == day ? kept! : Kept(day: day)
        for pick in picks { next.games[pick.slot.rawValue] = pick.card.id }
        return next
    }

    /// The day as the player's calendar has it: "2026-12-28".
    static func day(_ now: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: now)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    // MARK: - The rules

    /// All that would do for `slot`, best first. Only what runs here – but for Epic's gifts: they cost nothing to try, so one
    /// nobody has tested may stand there too, and says so.
    private static func candidates(_ slot: Slot, _ rows: [DiscoverRow: [DiscoverCard]], played: [Played]) -> [Pick] {
        func running(_ row: DiscoverRow) -> [DiscoverCard] { (rows[row] ?? []).filter(\.verdict.runs) }
        func picks(_ cards: [DiscoverCard]) -> [Pick] { cards.map { Pick(slot: slot, card: $0) } }
        switch slot {
        case .deal:
            let discounts = running(.popular).map { (card: $0, discount: $0.discount) }.filter { $0.discount > 0 }
            return picks(discounts.enumerated().sorted { ($1.element.discount, $0.offset) < ($0.element.discount, $1.offset) }.map(\.element.card))
        case .free:
            let gifts = (rows[.freeToKeep] ?? []).filter { $0.verdict.runs || $0.verdict.compatibility.level == .untested }
            return picks(gifts + (running(.popular) + running(.new)).filter { $0.lead.entry.price?.isFree == true })
        case .new: return picks(running(.new))
        case .popular: return picks(running(.popular))
        case .forYou:
            // The most played game that anything is like leads; what is most like it comes first.
            let cards = running(.popular) + running(.deals) + running(.new)
            return played.flatMap { game in
                cards.enumerated().map { (card: $1, place: $0, likeness: likeness(game.tags, $1.tags)) }.filter { $0.likeness >= alikeFrom }
                    .sorted { ($1.likeness, $0.place) < ($0.likeness, $1.place) }
                    .map { Pick(slot: slot, card: $0.card, like: game.title) }
            }
        }
    }

    /// Two games are alike from here on: a kind of game in common that says something (3), and one more.
    static let alikeFrom = 4
    private static let looked = 6

    /// How alike two games are by the kinds Steam's players file them under, the most voted ones: a broad one ("Action") in
    /// common counts one, a narrow one ("Survival") three. What isn't a kind of game ("Multiplayer", "Indie") doesn't count.
    static func likeness(_ a: [Int], _ b: [Int]) -> Int {
        func kinds(_ tags: [Int]) -> Set<Int> { Set(tags.filter { StoreFacts.tagName($0) != nil }.prefix(looked)) }
        return kinds(a).intersection(kinds(b)).reduce(0) { $0 + (broad.contains($1) ? 1 : 3) }
    }

    /// Action, Adventure, RPG, Strategy, Simulation, Casual, Open World, Action-Adventure, Shooter.
    private static let broad: Set<Int> = [19, 21, 122, 9, 599, 597, 1695, 4106, 1774]
}

extension DiscoverCard {
    /// Steam's tags for it, where Steam is among its stores.
    var tags: [Int] { offers.lazy.map(\.entry.tags).first { !$0.isEmpty } ?? [] }
    /// The discount of the price it's shown with.
    var discount: Int { lead.entry.price?.discount ?? 0 }
}
