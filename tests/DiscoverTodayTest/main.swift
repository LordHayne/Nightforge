// What "Discover" picks for the day (DiscoverToday), what it says of a game (DiscoverWords, DiscoverSign), where its pictures
// may come from (DiscoverArt), how its panels share the width, and where the pad and the arrow keys go on its pages
// (PadRules.discover). All of it rules without a window, on made-up games. tests/DiscoverTodayTest/run.sh
import Foundation

@main
struct DiscoverTodayTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: @autoclosure () -> String) {
        if !condition {
            failures += 1
            print("✗ " + message())
        }
    }

    static func main() {
        TestDefaults.useWorkFolder()
        slots()
        onlyWhatRuns()
        ownGames()
        noGameTwice()
        gift()
        allDay()
        waiting()
        alike()
        words()
        pictures()
        widths()
        steps()
        print(failures == 0 ? "✓ DiscoverToday" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }

    // MARK: - Made-up games

    static let all = Set(DiscoverRow.allCases)
    static let survival = 1662, openWorld = 1695, racing = 699, action = 19, multiplayer = 3859

    static func card(_ title: String, store: Provider = .steam, id: String? = nil, _ level: Compatibility.Level = .great, mac: Bool = false, cents: Int = 1000,
                     discount: Int = 0, tags: [Int] = [], reported: Bool = false, change: (inout DiscoverEntry) -> Void = { _ in }) -> DiscoverCard {
        let id = GameID(provider: store, id: id ?? String(title.unicodeScalars.reduce(7) { ($0 * 31 + Int($1.value)) % 900_000 } + 1000))
        var entry = DiscoverEntry(gameID: id, title: title, page: URL(string: "https://store.steampowered.com/app/1")!)
        entry.price = DiscoverPrice(cents: cents, currency: "EUR", text: "\(cents / 100),00€", before: discount > 0 ? cents * 4 : nil,
                                    beforeText: discount > 0 ? "\(cents / 25),00€" : nil, discount: discount)
        entry.tags = tags
        change(&entry)
        var verdict = DiscoverVerdict(compatibility: .init(level: level), macVersion: mac)
        if reported { verdict.reported = SourceHint(graphics: .d3dmetal, source: "highball") }
        return DiscoverCard(offers: [.init(entry: entry, verdict: verdict)])
    }

    static func picks(_ rows: [DiscoverRow: [DiscoverCard]], ready: Set<DiscoverRow> = all, played: [DiscoverToday.Played] = [], kept: DiscoverToday.Kept? = nil,
                      day: String = "2026-12-28", owned: Set<String> = []) -> [String] {
        said(DiscoverToday.picks(rows, ready: ready, played: played, kept: kept, day: day) { owned.contains($0.title) })
    }

    static func said(_ picks: [DiscoverToday.Pick]) -> [String] { picks.map { "\($0.slot.rawValue): \($0.card.title)" } }

    // MARK: - The day's games

    static func slots() {
        let rows: [DiscoverRow: [DiscoverCard]] = [
            .popular: [card("First"), card("Half", discount: 50), card("Most", discount: 75), card("Also most", discount: 75), card("Woods", tags: [survival, openWorld])],
            .new: [card("Fresh"), card("Second")],
            .freeToKeep: [card("Gift", store: .epic, cents: 0)],
            .deals: [card("Unknown bargain", discount: 90)],
        ]
        let played = [DiscoverToday.Played(title: "Island", tags: [survival, openWorld])]
        check(picks(rows, played: played) == ["deal: Most", "free: Gift", "new: Fresh", "popular: First", "forYou: Woods"],
              "one per slot, in this order; the deal is the highest discount among the popular ones: \(picks(rows, played: played))")
        check(picks(rows) == ["deal: Most", "free: Gift", "new: Fresh", "popular: First"], "nothing played: no \"For you\"")
        check(picks([:]).isEmpty, "no games, no panels")
        check(picks([.popular: [card("First")]]) == ["popular: First"], "a slot without a game isn't there")
    }

    static func onlyWhatRuns() {
        for level in [Compatibility.Level.untested, .no, .notYet] {
            let rows: [DiscoverRow: [DiscoverCard]] = [.popular: [card("Not here", level, discount: 90, tags: [survival, openWorld]), card("Here", discount: 10)],
                                                       .new: [card("Not here either", level)], .deals: [card("Nor this", level, discount: 80, tags: [survival, openWorld])]]
            let found = picks(rows, played: [.init(title: "Island", tags: [survival, openWorld])])
            check(found == ["deal: Here"], "\(level) isn't in Today: \(found)")
        }
        check(picks([.popular: [card("Fixed", .tweaks)]]) == ["popular: Fixed"], "with tweaks runs")
        check(picks([.popular: [card("Told", .untested, reported: true)]]).isEmpty, "what others report isn't \"runs\"")
        check(!card("Told", .untested, reported: true).verdict.runs && card("Told", .untested, reported: true).verdict.rank == 3, "… for the filter and the order neither")
    }

    static func ownGames() {
        let rows: [DiscoverRow: [DiscoverCard]] = [.popular: [card("Mine", discount: 80), card("Theirs", discount: 20)], .freeToKeep: [card("My gift", store: .epic, .untested, cents: 0)]]
        check(picks(rows, owned: ["Mine", "My gift"]) == ["deal: Theirs"], "the player's own games aren't in Today: \(picks(rows, owned: ["Mine", "My gift"]))")
        let kept = DiscoverToday.Kept(day: "2026-12-28", games: ["deal": rows[.popular]![0].id])
        check(picks(rows, kept: kept, owned: ["Mine", "My gift"]) == ["deal: Theirs"], "bought since this morning: gone")
    }

    static func noGameTwice() {
        let only = card("Only", discount: 60)
        let rows: [DiscoverRow: [DiscoverCard]] = [.popular: [only], .new: [only], .deals: [only]]
        check(picks(rows) == ["deal: Only"], "one game, one panel: \(picks(rows))")
        // Two stores have it, each in another row: it's still the same game.
        let steam = card("Both", id: "77", discount: 60), gog = card("Both", store: .gog, id: "g77")
        let together = DiscoverCard(offers: steam.offers + gog.offers)
        check(picks([.popular: [together], .new: [gog]]) == ["deal: Both"], "nor by its other store")
        check(picks([.popular: [steam], .new: [gog, card("Other")]]) == ["deal: Both", "new: Other"],
              "nor when each store has it in another row: \(picks([.popular: [steam], .new: [gog, card("Other")]]))")
    }

    static func gift() {
        let gift = card("Gift", store: .epic, .untested, cents: 0)
        check(picks([.freeToKeep: [gift]]) == ["free: Gift"], "Epic's gift may be untested")
        check(DiscoverSign(gift.verdict).word == L10n.t("Not tested yet"), "… and says so")
        for level in [Compatibility.Level.no, .notYet] {
            check(picks([.freeToKeep: [card("Gift", store: .epic, level, cents: 0)]]).isEmpty, "a gift that is \(level) isn't one for this Mac")
        }
        check(picks([.freeToKeep: [], .popular: [card("Paid"), card("Costs nothing", cents: 0)]]) == ["free: Costs nothing", "popular: Paid"], "without a gift, a game that costs nothing")
        check(picks([.popular: [card("Costs nothing", .untested, cents: 0)]]).isEmpty, "… but not an untested one: only the gift is worth the try")
    }

    static func allDay() {
        var rows: [DiscoverRow: [DiscoverCard]] = [.popular: [card("Morning", discount: 50), card("Topmost")], .new: [card("Fresh")]]
        let first = DiscoverToday.picks(rows, ready: all, played: [], kept: nil, day: "2026-12-28") { _ in false }
        let kept = DiscoverToday.keep(first, after: nil, day: "2026-12-28")
        rows[.popular] = [card("Better", discount: 90), card("New top"), card("Topmost"), card("Morning", discount: 50)]
        check(picks(rows, kept: kept) == ["deal: Morning", "new: Fresh", "popular: Topmost"], "the same games all day: \(picks(rows, kept: kept))")
        check(picks(rows, kept: kept, day: "2026-12-29") == ["deal: Better", "new: Fresh", "popular: New top"], "others tomorrow")
        rows[.popular] = [card("Better", discount: 90), card("New top"), card("Topmost"), card("Morning")]
        check(picks(rows, kept: kept) == ["deal: Better", "new: Fresh", "popular: Topmost"], "its sale is over: another deal, the rest stays")
        rows[.popular] = [card("Better", discount: 90), card("New top"), card("Morning", .no, discount: 50)]
        check(picks(rows, kept: kept) == ["deal: Better", "new: Fresh", "popular: New top"], "no longer rated as running, or gone from the lists: replaced")
        // A slot that comes later doesn't take another slot's game of this morning.
        let late = DiscoverToday.Kept(day: "2026-12-28", games: ["popular": card("Topmost", discount: 90).id])
        check(picks([.popular: [card("Topmost", discount: 90), card("Other", discount: 5)]], kept: late) == ["deal: Other", "popular: Topmost"], "kept ones first")
        // A store that's away for an hour doesn't change the day.
        let without = DiscoverToday.keep(DiscoverToday.picks([.new: [card("Fresh")]], ready: all, played: [], kept: kept, day: "2026-12-28") { _ in false }, after: kept, day: "2026-12-28")
        check(without.games["deal"] == kept.games["deal"] && without.games.count == 3, "a slot that's empty for now keeps its game")
        check(DiscoverToday.keep([], after: kept, day: "2026-12-29").games.isEmpty, "a new day starts empty")
        let stored = try? JSONDecoder().decode(DiscoverToday.Kept.self, from: JSONEncoder().encode(kept))
        check(stored == kept, "kept on the Mac as it is")
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Vienna")!
        check(DiscoverToday.day(EpicFreeGames.date("2026-12-28T23:30:00Z")!, calendar: calendar) == "2026-12-29", "the player's day, not Greenwich's")
    }

    static func waiting() {
        let rows: [DiscoverRow: [DiscoverCard]] = [.popular: [card("Popular"), card("Costs nothing", cents: 0)]]
        check(picks(rows, ready: [.popular]) == ["popular: Popular"], "a slot waits for all of its rows: \(picks(rows, ready: [.popular]))")
        let found = DiscoverToday.picks(rows, ready: [.popular], played: [], kept: nil, day: "2026-12-28") { _ in false }
        check(DiscoverToday.waiting(found, ready: [.popular]) == [.free, .new, .forYou], "these places are held free")
        check(DiscoverToday.waiting(found, ready: all).isEmpty, "all answered: no empty places")
        let kept = DiscoverToday.Kept(day: "2026-12-28", games: ["free": rows[.popular]![1].id])
        check(picks(rows, ready: [], kept: kept) == ["free: Costs nothing"], "this morning's game is there at once")
    }

    static func alike() {
        func like(_ a: [Int], _ b: [Int]) -> Int { DiscoverToday.likeness(a, b) }
        check(like([survival, openWorld], [openWorld, survival]) == 4 && like([survival], [survival]) == 3 && like([action], [action]) == 1, "narrow kinds count three, broad ones one")
        check(like([multiplayer], [multiplayer]) == 0, "\"Multiplayer\" isn't a kind of game")
        check(like([19, 21, 122, 9, 599, 597, survival], [survival]) == 0, "only the most voted kinds count")
        let rows: [DiscoverRow: [DiscoverCard]] = [.popular: [card("Loud", tags: [action, openWorld]), card("Cars", tags: [racing, openWorld])], .new: [card("Woods", tags: [survival, openWorld])]]
        func forYou(_ played: [DiscoverToday.Played]) -> DiscoverToday.Pick? {
            DiscoverToday.picks([.popular: rows[.popular]!, .new: [card("Fresh")] + rows[.new]!], ready: all, played: played, kept: nil, day: "2026-12-28") { _ in false }.first { $0.slot == .forYou }
        }
        let island = DiscoverToday.Played(title: "Island", tags: [survival, openWorld]), track = DiscoverToday.Played(title: "Track", tags: [racing, openWorld])
        check(forYou([island, track])?.card.title == "Woods" && forYou([island, track])?.like == "Island", "like the most played one")
        check(forYou([track, island])?.card.title == "Cars", "whichever that is")
        check(forYou([.init(title: "Chess", tags: [9])]) == nil, "nothing alike: no \"For you\"")
        check(forYou([.init(title: "Raft", tags: [survival])]) == nil && forYou([.init(title: "Loud too", tags: [action, openWorld])]) == nil,
              "one kind in common, or two broad ones, are too little")
        check(DiscoverWords.kicker(forYou([island])!) == L10n.t("For you") + " · " + L10n.t("like %@", "Island"), "it says which game it's like")
    }

    // MARK: - What it says

    static func words() {
        let macOS = card("Mac", mac: true), cloud = DiscoverVerdict(compatibility: .init(level: .no), cloudOnly: true)
        check(DiscoverSign(macOS.verdict).word == L10n.t("Mac version") && DiscoverSign(cloud).word == L10n.t("Only on GeForce Now"), "the sign's word")
        for level in Compatibility.Level.allCases {
            check(DiscoverSign(.init(compatibility: .init(level: level))) == .init(.init(compatibility: .init(level: level))) && DiscoverSign(.init(compatibility: .init(level: level))).word == level.label, "\(level): the library's own word")
        }
        check(Set([macOS.verdict, cloud, card("a").verdict, card("a", .no).verdict, card("a", .untested).verdict].map { DiscoverSign($0).symbol }).count == 5, "told apart without color")
        check(DiscoverWords.reason(.init(compatibility: .init(level: .great, testedOn: ["M5"]))) == L10n.t("Tested on %@", "M5"), "why")
        check(DiscoverWords.reason(card("a", .untested).verdict) == nil, "no more known: no sentence")

        let sale = card("Sale", discount: 75) { $0.saleEnds = EpicFreeGames.date("2027-01-04T18:00:00Z") }
        check(DiscoverWords.price(sale.lead.entry) == "10,00\u{a0}€" && DiscoverWords.before(sale.lead.entry) == "40,00\u{a0}€", "the store's price, with a gap before the €")
        check(DiscoverWords.price(card("Kept as it is") { $0.price = .init(cents: 1, currency: "USD", text: "$0.01") }.lead.entry) == "$0.01", "other prices as they are")
        check(DiscoverWords.price(card("None") { $0.price = nil }.lead.entry) == nil && DiscoverWords.price(card("Free", cents: 0).lead.entry) == L10n.t("Free"), "none, and nothing to pay")
        let end = EpicFreeGames.date("2027-01-04T12:00:00Z")!
        check(DiscoverWords.day(end, german: true) == "4. Januar" && DiscoverWords.day(end, german: false) == "January 4", "the day, as Epic's card has it: \(DiscoverWords.day(end, german: true))")
        let deal = DiscoverToday.Pick(slot: .deal, card: sale)
        check(DiscoverWords.kicker(deal).hasSuffix(L10n.t("until %@", DiscoverWords.day(end))) && DiscoverWords.kicker(deal, dated: false) == L10n.t("Deal"),
              "until when stands once: over the panel, on the page beside the price")
        check(DiscoverWords.away([]) == nil && DiscoverWords.away([.steam, .gog])?.contains("Steam, GOG") == true, "who didn't answer")

        // Highball's word: on the page, by its name, and only where nobody has tested it here.
        let told = card("Told", .untested, reported: true)
        check(DiscoverWords.facts(told).contains { $0.label == SourceHint.name(of: "highball") }, "a report is named by its source: \(DiscoverWords.facts(told))")
        check(DiscoverWords.reason(told.verdict) == nil && DiscoverSign(told.verdict).word == L10n.t("Not tested yet"), "… and is no word of Nightforge's")
        check(!DiscoverWords.facts(card("Plain")).contains { $0.label == SourceHint.name(of: "highball") }, "none, none")

        let spoken = DiscoverWords.spoken(sale, kicker: "Deal")
        check(["Deal", "Sale", L10n.t("Runs great"), "Steam", "75"].allSatisfy(spoken.contains), "VoiceOver has all of it: \(spoken)")
        let own = DiscoverWords.spoken(sale, owned: true)
        check(own.contains(L10n.t("In your library")) && !own.contains("€") && !own.contains("75"), "an own game has no price: \(own)")
    }

    static func pictures() {
        func allowed(_ url: String) -> Bool { DiscoverArt.allowed(URL(string: url)!) }
        check(allowed("https://shared.akamai.steamstatic.com/a.jpg") && allowed("https://images.gog-statics.com/a.jpg") && allowed("https://cdn1.epicgames.com/a.jpg"), "the stores' own servers")
        check(!allowed("http://shared.akamai.steamstatic.com/a.jpg"), "encrypted only")
        check(!allowed("https://steamstatic.com.example.org/a.jpg") && !allowed("https://evilsteamstatic.com/a.jpg") && !allowed("https://example.org/a.jpg"), "and no other")
        let both = DiscoverCard(offers: card("A", id: "5") { $0.cover = URL(string: "https://example.org/a.jpg") }.offers
            + card("A", store: .gog, id: "g") { $0.cover = URL(string: "https://images.gog-statics.com/a.jpg") }.offers)
        check(DiscoverArt.source(both, .cover)?.key == "discover.\(GameID(provider: .gog, id: "g").key).cover", "the other store's cover where the first has none")
        check(DiscoverArt.source(both, .wide) == nil, "none at all")

        // Which part of a wide picture a narrow panel shows: ten lines, of which it shows two.
        func focus(_ columns: [Float]) -> CGFloat { DiscoverArt.focus(columns, strip: 0.2) }
        check(focus([0, 0, 0, 0, 0, 0, 0, 3, 4, 0]) == 0.8 && focus([4, 4, 0, 0, 0, 0, 0, 0, 0, 1]) == 0.1, "where most of the attention is")
        check(focus([0, 0, 5, 0, 0, 0, 0, 4, 4, 0]) == 0.8, "… as a whole, not the brightest line")
        check(focus([0, 0, 0, 0, 0, 0, 0, 0, 0, 0]) == 0.5 && focus([1, 1, 1, 1, 1, 1, 1, 1, 1, 1]) == 0.5, "nothing stands out: the middle")
        check(DiscoverArt.focus([1, 2], strip: 5) == 0.5 && DiscoverArt.focus([1], strip: 0) == 0.5, "a picture that is narrower than the panel")
        // 300 × 100 in a panel of 50 × 200: twice as large, 600 wide, of which 50 show.
        func fill(_ focus: CGFloat, _ at: CGFloat = 0.5) -> CGFloat { DiscoverArt.fill(CGSize(width: 300, height: 100), frame: CGSize(width: 50, height: 200), focus: focus, at: at).x }
        check(DiscoverArt.fill(CGSize(width: 300, height: 100), frame: CGSize(width: 50, height: 200), focus: 0.5).size == CGSize(width: 600, height: 200), "it fills the panel")
        check(fill(0.5) == 0 && fill(0.25) == 150 && fill(0.75) == -150, "moved so that the place stands in the middle")
        check(fill(0) == 275 && fill(1) == -275, "never past the picture's edges")
        check(fill(0.5, 1) == 25 && fill(0.5, 0) == -25, "or at another place of the panel")
        check(DiscoverArt.fill(.zero, frame: CGSize(width: 5, height: 5), focus: 0.5).size == CGSize(width: 5, height: 5), "no picture")
    }

    static func widths() {
        for count in 1...5 {
            let (narrow, wide) = DiscoverMeasures.panels(count, across: 1720, narrow: 192, gap: 22)
            check(abs(CGFloat(count - 1) * (narrow + 22) + wide - 1720) < 0.01 && wide >= narrow, "\(count) panels fill the width: \(narrow), \(wide)")
        }
        let tight = DiscoverMeasures.panels(5, across: 600, narrow: 192, gap: 10)
        check(tight.wide >= tight.narrow && tight.narrow > 0, "also a small window: \(tight)")
        check(DiscoverMeasures.covers(across: 1720, console: true, gap: 44) == 7, "seven covers on the television")
        check(DiscoverMeasures.covers(across: 1074, console: false, gap: 28) == 6 && DiscoverMeasures.covers(across: 300, console: false, gap: 28) == 3, "as many as stay large enough: \(DiscoverMeasures.covers(across: 1074, console: false, gap: 28))")
    }

    // MARK: - The pad's steps

    static func steps() {
        typealias Place = PadRules.DiscoverPlace
        let places: [Place] = [.today(games: true), .today(games: false), .page(turns: true), .page(turns: false)]
            + [true, false].flatMap { games in [true, false].map { .shelf(games: games, topRow: $0) } }
        func step(_ place: Place, _ zone: PadZone?, _ dx: Int, _ dy: Int) -> PadRules.DiscoverStep { PadRules.discover(place, zone: zone, dx: dx, dy: dy) }

        // From wherever the pad is, up leads to the header in the end, and down out of it to the foot: no part is out of reach.
        for place in places {
            var zone: PadZone?, seen: [PadZone?] = []
            for _ in 0..<8 where zone != .top {
                switch step(place, zone, 0, -1) {
                case .zone(let next): zone = next
                case .leave: zone = nil
                case .games, .stay: check(place == .shelf(games: true, topRow: false), "\(place): up from \(String(describing: zone)) ends"); zone = .top
                }
            }
            check(zone == .top, "\(place): up gets to the header")
            for _ in 0..<8 {
                seen.append(zone)
                switch step(place, zone, 0, 1) {
                case .zone(let next): zone = next
                case .leave: zone = nil
                case .games, .stay: break
                }
            }
            if case .shelf(let games, _) = place {
                check(seen.contains(.extra) && seen.contains(games ? nil : .game), "\(place): down passes the filter and gets to the \(games ? "covers" : "buttons"): \(seen)")
            } else {
                check(seen.last == .game, "\(place): down gets to the foot: \(seen)")
                check(seen.contains(nil) == place.hasGames, "\(place): through the games, where there are some: \(seen)")
            }
        }
        check(step(.today(games: true), nil, 1, 0) == .games && step(.today(games: false), nil, 1, 0) == .zone(.game), "sideways through the panels; without any, to the buttons")
        check(step(.page(turns: true), .game, 1, 0) == .games && step(.page(turns: false), .game, 1, 0) == .stay, "a page of Today's turns to the next, a shelf's doesn't")
        check(step(.shelf(games: true, topRow: true), nil, 0, -1) == .zone(.extra) && step(.shelf(games: true, topRow: false), nil, 0, -1) == .games, "up from the top row: the names and the filter")
        check(step(.shelf(games: true, topRow: true), nil, -1, 0) == .games, "sideways through the covers")

        // X is the filter's on a shelf, and nowhere else.
        for route in [Route.home, .library, .discover, .launchers, .detail(gameID: "1", from: .library), .storeGame(.steam(1), from: .popular)] {
            check(!PadRules.filtersShelf(route: route, levelsFree: true), "no filter on \(route)")
        }
        check(PadRules.filtersShelf(route: .shelf(.new), levelsFree: true) && !PadRules.filtersShelf(route: .shelf(.new), levelsFree: false), "on a shelf, with nothing in front")
    }
}
