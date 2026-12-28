import Foundation

/// The rows of the "Discover" tab: what the stores have on offer, each game with what Nightforge knows of it on this Mac.
/// This is the data alone; `DiscoverTab` holds what's selected, DiscoverViews.swift draws it. Buying always happens in the store.
/// Which store answers what was looked at on 28.12.2026 (docs/recherche/entdecken.md, "Live geprüft"); a row only has the
/// stores that answered then.
enum DiscoverRow: String, CaseIterable, Codable {
    case deals, popular, new
    /// Games that otherwise cost something, free for a few days and the player's for good. Neither free-to-play nor a free weekend.
    case freeToKeep
}

/// What a game costs in one store.
struct DiscoverPrice: Codable, Hashable {
    /// Hundredths of the currency's unit, as the stores count them.
    let cents: Int
    /// ISO code; nil where the store's answer doesn't settle it. Only prices of the same currency can be compared.
    let currency: String?
    /// As the store writes it for the region ("38,99 €"): what to show. Steam's answer names no currency, only this text.
    let text: String?
    /// Before the discount. Nil without one.
    let before: Int?
    let beforeText: String?
    /// In percent, 0 without one.
    let discount: Int

    /// A discount only counts with the price it's taken from: a percentage alone, or a "before" that isn't higher, is none.
    init(cents: Int, currency: String?, text: String? = nil, before: Int? = nil, beforeText: String? = nil, discount: Int? = nil) {
        self.cents = max(0, cents)
        self.currency = currency
        self.text = text
        guard let before, before > self.cents, let discount, (1...100).contains(discount) else {
            (self.before, self.beforeText, self.discount) = (nil, nil, 0)
            return
        }
        (self.before, self.beforeText, self.discount) = (before, beforeText, discount)
    }

    var isFree: Bool { cents == 0 }
}

/// What a store says about a game's Mac version. Being listed proves little: The Witcher 2 still is, a 32-bit program no
/// current macOS opens.
struct DiscoverMac: Codable, Hashable {
    /// Nil where the store doesn't say (Epic's list of free games).
    var listed: Bool?
    /// It needs a Mac with Apple silicon.
    var needsAppleSilicon = false
    /// The oldest macOS it's made for, [14, 7].
    var oldestMacOS: [Int]?

    /// The first macOS without 32-bit programs: what needs it, or a later one, is 64-bit.
    static let without32Bit = [10, 15]

    /// By the store's word its Mac version opens on this macOS: 64-bit, and made for this one or an older one.
    func runs(on macOS: OperatingSystemVersion) -> Bool {
        guard listed == true else { return false }
        if let oldest = oldestMacOS, [macOS.majorVersion, macOS.minorVersion].lexicographicallyPrecedes(oldest) { return false }
        return needsAppleSilicon || oldestMacOS.map { !$0.lexicographicallyPrecedes(Self.without32Bit) } ?? false
    }

    /// The macOS in a store's requirements: "macOS 14.7.1 or newer", "Catalina 10.15", "macOS Monterey (version 12)". The
    /// first one named, which is the oldest; "64-bit" isn't one.
    static func macOS(in text: String) -> [Int]? {
        guard let match = version?.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let major = Range(match.range(at: 1), in: text).flatMap({ Int(text[$0]) }), (10...99).contains(major) else { return nil }
        return [major, Range(match.range(at: 2), in: text).flatMap { Int(text[$0]) } ?? 0]
    }

    private static let version = try? NSRegularExpression(pattern: #"(?<![0-9.])([0-9]{1,2})(?![0-9])(?:\.([0-9]{1,2}))?(?!\s*-?\s*bit)"#, options: .caseInsensitive)
}

/// One game in one store, as a row shows it.
struct DiscoverEntry: Codable, Hashable {
    let gameID: GameID
    let title: String
    /// Its page in the store, for the player's browser.
    let page: URL
    var cover: URL?
    var wide: URL?
    /// Nil: not out yet, not sold in this region, or a sale that has ended since.
    var price: DiscoverPrice?
    /// When the discount ends. GOG doesn't say.
    var saleEnds: Date?
    /// In `freeToKeep`: until when it can be taken for free.
    var freeUntil: Date?
    var mac = DiscoverMac()
    /// It has a Windows version, which Nightforge could run.
    var windows = true
    var vrOnly = false
    /// Nil where the store doesn't say.
    var controller: ControllerSupport?
    var modes: Set<PlayMode> = []
    /// When it came to this store.
    var released: Date?
    /// Who made and who sells it, to tell the same game in two stores from two games of one name.
    var makers: [String] = []
    /// Epic's catalog namespace, which the profile list files Epic's games under.
    var epicNamespace: String?
    /// Steam's tags by ID, most voted first, as in its catalog on this Mac (`StoreFacts.tags`); other stores have their own.
    var tags: [Int] = []

    /// A store that lists ways to play, but no single player, has nothing to play without going online.
    var onlineOnly: Bool { !modes.isEmpty && !modes.contains(.single) }

    /// The entry as it stands at `now`, since a list is kept for hours: nil when it no longer belongs in `row` (a sale or a
    /// gift that is over, a game that isn't out yet). The price of a sale that has ended is unknown, not the old one.
    func standing(in row: DiscoverRow, at now: Date) -> DiscoverEntry? {
        var entry = self
        if let end = saleEnds, end <= now { (entry.price, entry.saleEnds) = (nil, nil) }
        switch row {
        case .deals: return (entry.price?.discount ?? 0) > 0 ? entry : nil
        case .popular: return entry
        case .new: return released.map { $0 <= now } == true ? entry : nil
        case .freeToKeep: return freeUntil.map { $0 > now } == true ? entry : nil
        }
    }

    /// The entry as the library's search has its hits, so both go the same way from here (`StoreHits.game`).
    var hit: StoreHit {
        var hit = StoreHit(gameID: gameID, name: title, page: gameID.provider == .steam ? nil : page)
        hit.price = price?.text
        hit.macNative = mac.listed
        hit.controller = controller
        hit.art = StoreArt(cover: cover, hero: wide, logo: nil, wideCover: wide)
        return hit
    }
}

/// Kept by its key, as everything Nightforge files per game.
extension GameID: Codable {
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        guard let id = GameID(key: try container.decode(String.self)) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "not a game's key")
        }
        self = id
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(key)
    }
}

// MARK: - What Nightforge says of a game

/// How a game does on this Mac: the library's own rating (`Compatibility`), and whether it goes by the Mac version.
struct DiscoverVerdict: Equatable {
    var compatibility: Compatibility
    /// Rated by its Mac version, which by the store's word opens on this macOS. To be shown as "Mac version": how well it runs
    /// is nothing anyone tested.
    var macVersion = false
    /// For a game nobody has tested here: what others ran it with on a Mac, by a list of theirs (Highball's). A hint for its page
    /// and nothing more: it stays untested, for `runs` and everywhere else.
    var reported: SourceHint?
    /// Its anti-cheat needs Windows itself, and GeForce Now has the game.
    var cloudOnly = false

    /// "Runs on my Mac": the Mac version, or a Windows version with a profile, fixes or a start behind it. Not tested isn't "runs".
    var runs: Bool { compatibility.level == .great || compatibility.level == .tweaks }

    /// Best first.
    var rank: Int {
        if macVersion, runs { return 0 }
        switch compatibility.level {
        case .great: return 1
        case .tweaks: return 2
        case .untested: return 3
        case .notYet: return 4
        case .no: return 5
        }
    }
}

/// What the lists at hand say about games: read once for a row, then every entry is rated from it.
struct DiscoverFacts {
    /// By Steam app ID, and GOG's by product ID.
    var profiles: [Int: GameProfile] = [:]
    var gogProfiles: [String: GameProfile] = [:]
    /// Anti-cheat by Steam app ID, and Epic's by catalog namespace.
    var blocks: [Int: AntiCheatBlock] = [:]
    var epicBlocks: [String: AntiCheatBlock] = [:]
    var preferWindows: Set<Int> = []
    var reports = AGWIndex()
    /// Highball's list, by Steam app ID.
    var hints: [Int: SourceHint] = [:]
    var macOS = ProcessInfo.processInfo.operatingSystemVersion

    /// From the lists on this Mac. `entries`: GOG's games are looked up one by one.
    static func current(for entries: [DiscoverEntry]) async -> DiscoverFacts {
        let store = ProfileStore.shared
        var facts = DiscoverFacts()
        facts.profiles = await store.knownProfiles()
        facts.blocks = await store.antiCheatBlocks()
        facts.epicBlocks = await store.epicAntiCheatBlocks()
        facts.preferWindows = await store.preferWindows()
        facts.hints = await store.knownReports()
        for entry in entries where entry.gameID.provider == .gog {
            facts.gogProfiles[entry.gameID.id] = await store.profile(for: entry.gameID)
        }
        facts.reports = await AGWStore.shared.current()
        return facts
    }

    /// The library's rating for a game that isn't the player's yet. `twin`: the same game on Steam, whose profile and
    /// anti-cheat it shares. Which version would run is the library's rule too (`VersionChoice`): a Mac version nothing
    /// shows to be 64-bit isn't taken, so the Windows version is what's rated.
    func verdict(_ entry: DiscoverEntry, twin: Int? = nil) -> DiscoverVerdict {
        let appID = entry.gameID.steamAppID ?? twin
        var game = StoreHits.game(entry.hit, info: nil, blocks: [:])
        game.isVROnly = entry.vrOnly
        game.onlineOnly = entry.onlineOnly
        if entry.gameID.provider != .steam { game.steamTwin = twin }

        let macRuns = entry.mac.runs(on: macOS)
        let (platform, _) = VersionChoice.decide(
            .init(macNative: entry.mac.listed == true, mac64: macRuns, windows: entry.windows), choice: .automatic,
            preferWindows: appID.map(preferWindows.contains) ?? false, macFailed: appID.map(MacHealth.failed) ?? false)
        let untested = DiscoverVerdict(compatibility: .init(level: .untested))
        if platform == .mac {
            guard macRuns else { return untested }  // only sold for the Mac, and nothing says it still opens
            game.platform = .mac
            return .init(compatibility: Compatibility.of(game, profile: nil, analysis: nil), macVersion: true)
        }
        if let block = appID.flatMap({ blocks[$0] }) ?? entry.epicNamespace.flatMap({ epicBlocks[$0] }), !block.onlineOnly || entry.onlineOnly {
            // Blocked on Windows, with a Mac version that may or may not open: neither "runs" nor "doesn't".
            guard entry.mac.listed != true else { return untested }
            game.antiCheatBlock = block
        }
        let profile = appID.flatMap { profiles[$0] } ?? (entry.gameID.provider == .gog ? gogProfiles[entry.gameID.id] : nil)
        var verdict = DiscoverVerdict(compatibility: Compatibility.of(game, profile: profile, analysis: nil, reported: reports.entry(for: game)))
        if verdict.compatibility.level == .untested { verdict.reported = appID.flatMap { hints[$0] } }
        verdict.cloudOnly = verdict.compatibility.level == .no && game.antiCheatBlock?.geforceNow != nil
        return verdict
    }
}

// MARK: - One card per game

/// A game in a row, with every store of that row that has it.
struct DiscoverCard: Identifiable, Equatable {
    struct Offer: Equatable {
        let entry: DiscoverEntry
        let verdict: DiscoverVerdict
    }

    /// In the stores' order, never empty.
    let offers: [Offer]

    var id: GameID { offers[0].entry.gameID }
    /// The one the card stands for: where it runs best, then the stores' order.
    var lead: Offer { offers.enumerated().min { ($0.element.verdict.rank, $0.offset) < ($1.element.verdict.rank, $1.offset) }!.element }
    var verdict: DiscoverVerdict { lead.verdict }

    /// The stores' lists as one: they take turns, each in its own order, and a game two of them have is one card. `rate` gets
    /// each entry with its Steam app ID, if Steam is among the card's stores.
    static func cards(_ found: [Provider: [DiscoverEntry]], rate: (DiscoverEntry, Int?) -> DiscoverVerdict) -> [DiscoverCard] {
        merged(found).map { entries in
            let twin = entries.lazy.compactMap(\.gameID.steamAppID).first
            return DiscoverCard(offers: entries.map { Offer(entry: $0, verdict: rate($0, twin)) })
        }
    }

    /// Two stores' entries are one game when that is certain: the same title to the last word (an edition is a product of its
    /// own, with a price of its own), and a maker in common where both stores name them. A title one store has twice merges with
    /// nothing. As in the library (`DuplicateGames`), a card too many is better than two games on one.
    static func merged(_ found: [Provider: [DiscoverEntry]]) -> [[DiscoverEntry]] {
        let stores = Provider.allCases
        var seen = Set<GameID>()
        let ranked = stores.enumerated().flatMap { store, provider in
            (found[provider] ?? []).filter { seen.insert($0.gameID).inserted }.enumerated().map { (entry: $1, order: ($0, store)) }
        }.sorted { $0.order < $1.order }.map(\.entry)

        func key(_ name: String) -> String { DuplicateGames.titleWords(name).joined(separator: " ") }
        var timesInStore: [String: Int] = [:]
        for entry in ranked { timesInStore[entry.gameID.provider.rawValue + "/" + key(entry.title), default: 0] += 1 }
        let twice = Set(timesInStore.filter { $0.value > 1 }.keys.map { String($0.drop { $0 != "/" }.dropFirst()) })

        var groups: [[DiscoverEntry]] = []
        var byTitle: [String: [Int]] = [:]
        for entry in ranked {
            let title = key(entry.title)
            let same = title.isEmpty || twice.contains(title) ? nil : byTitle[title]?.first { group in
                groups[group].allSatisfy { other in
                    let (own, others) = (Set(entry.makers.map(key)), Set(other.makers.map(key)))
                    return own.isEmpty || others.isEmpty || !own.isDisjoint(with: others)
                }
            }
            if let same {
                groups[same].append(entry)
            } else {
                groups.append([entry])
                byTitle[title, default: []].append(groups.count - 1)
            }
        }
        return groups.map { group in
            group.sorted { stores.firstIndex(of: $0.gameID.provider)! < stores.firstIndex(of: $1.gameID.provider)! }
        }
    }
}

enum DiscoverSort: String, CaseIterable {
    /// As the stores have them.
    case store
    /// What runs on this Mac first (`DiscoverVerdict.rank`), else as the stores have them.
    case runsBest

    func sorted(_ cards: [DiscoverCard]) -> [DiscoverCard] {
        guard self == .runsBest else { return cards }
        return cards.enumerated().sorted { ($0.element.verdict.rank, $0.offset) < ($1.element.verdict.rank, $1.offset) }.map(\.element)
    }
}
