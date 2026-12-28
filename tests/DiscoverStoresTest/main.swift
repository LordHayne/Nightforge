// Checks what "Discover" makes of the stores' answers: the fixtures are real ones of 28.12.2026 (DE, EUR, German), cut to the
// fields that are read. What no answer showed that day (a Steam game that's free to keep) is made here and says so.
// No network. tests/DiscoverStoresTest/run.sh
import Foundation

@main
struct DiscoverStoresTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func fixture(_ name: String) -> Any {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("fixtures/\(name).json")
        guard let data = try? Data(contentsOf: file), let json = try? JSONSerialization.jsonObject(with: data) else {
            check(false, "fixture \(name) missing")
            return [:]
        }
        return json
    }

    static let germany = DiscoverRegion(country: "DE", currency: "EUR", german: true)
    /// The morning the answers are from.
    static let now = EpicFreeGames.date("2026-12-28T06:00:00Z")!
    static let days: TimeInterval = 24 * 3600
    static let macOS27 = OperatingSystemVersion(majorVersion: 27, minorVersion: 3, patchVersion: 0)

    static func main() async {
        TestDefaults.useWorkFolder()
        steam()
        steamMac()
        steamTags()
        steamPrices()
        steamGifts()
        topSellers()
        gog()
        epic()
        wrongAnswers()
        requests()
        time()
        verdicts()
        merging()
        sorting()
        keeping()
        print(failures == 0 ? "✓ DiscoverStores" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }

    static func steamEntries(gift: Bool = false) -> [Int: DiscoverEntry] {
        let entries = DiscoverSteam.entries(DiscoverSteam.items(fixture("steam-items")) ?? [], region: germany, gift: gift)
        return Dictionary(entries.map { ($0.gameID.steamAppID!, $0) }, uniquingKeysWith: { a, _ in a })
    }

    // MARK: - Steam

    static func steam() {
        let games = steamEntries()
        check(games.count == 18, "18 of the 19 items: the one Steam doesn't know is left out, got \(games.count)")
        guard let ring = games[1245620], let rust = games[252490], let layton = games[3384600], let truck = games[227300] else {
            check(false, "ELDEN RING, Rust, Layton and Euro Truck Simulator 2 are read")
            return
        }
        check(ring.title == "ELDEN RING" && ring.page.absoluteString == "https://store.steampowered.com/app/1245620", "title and page")
        check(ring.price == DiscoverPrice(cents: 3899, currency: "EUR", text: "38,99€", before: 5999, beforeText: "59,99€", discount: 35),
              "Steam writes cents as text: \(String(describing: ring.price))")
        check(ring.saleEnds == Date(timeIntervalSince1970: 1_799_085_600), "when the sale ends")
        check(ring.mac.listed == false && ring.windows, "no Mac version")
        check(ring.controller == .full && truck.controller == .partial && rust.controller == ControllerSupport.none, "controller: full, partial, none")
        let art = "https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/"
        check(ring.cover?.absoluteString == art + "1245620/library_600x900.jpg?t=1790290043", "art: \(String(describing: ring.cover))")
        check(games[1091500]?.cover?.absoluteString == art + "1091500/6399de67cce3cecadce7900e03f6e09ff910a235/library_capsule.jpg?t=1794474878"
              && games[1091500]?.wide?.host == "shared.akamai.steamstatic.com", "… also under its newer names, tall and wide")
        check(games[1091500]?.wide?.absoluteString.contains("/library_hero") == true, "the wide one is the picture without the game's name in it: \(String(describing: games[1091500]?.wide))")
        check(ring.makers.contains("FromSoftware, Inc."), "who made it")
        check(layton.price?.discount == 0 && layton.price?.before == nil && layton.price?.cents == 6499 && layton.saleEnds == nil, "a price without a discount")
        check(ring.released.map { Calendar(identifier: .gregorian).component(.year, from: $0) } == 2022, "when it came out")
        check(games[546560]?.vrOnly == true && !ring.vrOnly, "Half-Life: Alyx needs a headset")
        // The search writes names with HTML's entities, the details don't: the entry's name is clean either way.
        let list = StoreSearch.gameHits(fixture("steam-new")) ?? []
        check(list.contains { $0.appID == 3161310 && $0.name == "Hela: of Mice & Magic" }, "&amp; in the list")
        check(games[3161310]?.title == "Hela: of Mice & Magic", "… and in the details")
        var odd = item(1, name: "Cats &amp; Dogs&#39; Day")
        check(DiscoverSteam.entries([odd], region: germany).first?.title == "Cats & Dogs' Day", "entities in a name")
        odd["name"] = ""
        check(DiscoverSteam.entries([odd], region: germany).isEmpty, "a game without a name")
        for (key, value) in [("type", 1), ("type", 4), ("type", 10), ("visible", false), ("success", 15), ("appid", 0)] as [(String, Any)] {
            var other = item(2, name: "Other")
            other[key] = value
            check(DiscoverSteam.entries([other], region: germany).isEmpty, "\(key) \(value) isn't a game to show")
        }
    }

    static func item(_ id: Int, name: String, option: [String: Any]? = nil, more: [String: Any] = [:]) -> [String: Any] {
        var item: [String: Any] = ["appid": id, "success": 1, "visible": true, "name": name, "type": 0, "platforms": ["windows": true, "vr_support": [:]] as [String: Any],
                                   "release": ["steam_release_date": 1_797_000_000]]
        item["best_purchase_option"] = option
        return item.merging(more) { $1 }
    }

    /// Steam's tags, as asked for with `include_tag_count`. The fixtures are from before that: made up here.
    static func steamTags() {
        let tagged = DiscoverSteam.entries([item(1, name: "Tagged", more: ["tagids": [1662, 1695]]), item(2, name: "Plain")], region: germany)
        check(tagged.map(\.tags) == [[1662, 1695], []], "tags in Steam's order, none where it names none: \(tagged.map(\.tags))")
        let kept = try? JSONDecoder().decode([DiscoverEntry].self, from: JSONEncoder().encode(tagged))
        check(kept == tagged, "and in the kept list")

        // Steam's marks on the content (Valve's isteamugc.h): 3 is "adults only", the others are on Cyberpunk 2077 (1, 2, 5, asked on 28.12.2026).
        func shown(_ marks: [Int]) -> Bool { !DiscoverSteam.entries([item(3, name: "Marked", more: ["content_descriptorids": marks])], region: germany).isEmpty }
        check(shown([1, 2, 5]) && shown([4, 5]) && shown([]), "games for grown-ups are shown")
        check(!shown([3]) && !shown([1, 3, 5]), "games for adults only are not")
    }

    static func steamMac() {
        let games = steamEntries()
        func runs(_ id: Int, _ macOS: OperatingSystemVersion = macOS27) -> Bool? { games[id]?.mac.runs(on: macOS) }
        for (id, name) in [(1091500, "Cyberpunk 2077"), (1086940, "Baldur's Gate 3"), (227300, "Euro Truck Simulator 2, whose page has one text for all"),
                           (252490, "Rust"), (5246700, "Defilade")] {
            check(games[id]?.mac.listed == true && runs(id) == true, "Mac version, 64-bit by its requirements: \(name)")
        }
        // 32-bit ones no current macOS opens, still listed by the store – and Stardew Valley and Path of Exile 2, whose "10.10+"
        // and "10.13" leave it open.
        for (id, name) in [(20920, "The Witcher 2"), (20900, "The Witcher"), (40800, "Super Meat Boy"), (413150, "Stardew Valley"), (2694490, "Path of Exile 2")] {
            check(games[id]?.mac.listed == true && runs(id) == false, "a Mac version is listed, nothing shows that it opens: \(name)")
        }
        check(runs(1091500, .init(majorVersion: 26, minorVersion: 3, patchVersion: 0)) == false
              && runs(1091500, .init(majorVersion: 26, minorVersion: 4, patchVersion: 0)) == true, "Cyberpunk 2077 needs macOS 26.4")
        let texts: [(String, [Int]?)] = [
            ("macOS 14.7.1 or newer", [14, 7]), ("macOS: 26.4 or later", [26, 4]), ("Catalina 10.15", [10, 15]), ("macOS Monterey (version 12)", [12, 0]),
            ("Mac OSX 10.10+", [10, 10]), ("10.7 through 10.9 have been tested.", [10, 7]), ("Latest macOS", nil), ("", nil), ("OS X Lion, 64-bit", nil), ("a 32 bit Mac", nil),
        ]
        for (text, expected) in texts { check(DiscoverMac.macOS(in: text) == expected, "macOS in \"\(text)\": \(String(describing: DiscoverMac.macOS(in: text)))") }
        check(!DiscoverMac(listed: nil, needsAppleSilicon: true).runs(on: macOS27), "a store that doesn't say promises nothing")
        check(DiscoverSteam.mac(["name": "x"]) == DiscoverMac(), "no platforms in the answer: not said")
    }

    static func steamPrices() {
        let games = steamEntries()
        check(games[2694490]?.price?.isFree == true && games[2694490]?.price?.discount == 0, "Path of Exile 2 is free-to-play")
        check(games[24010]?.price?.cents == 599, "Train Simulator Classic says is_free on its free weekend, and costs 5.99 €")
        func price(_ option: [String: Any]?, _ more: [String: Any] = [:]) -> DiscoverPrice? {
            DiscoverSteam.price(item(1, name: "x", option: option, more: more), region: germany).0
        }
        check(price(nil) == nil, "no price at all: not known, not free")
        check(price(["formatted_final_price": "5,99€"]) == nil && price(["final_price_in_cents": "soon"]) == nil, "a price that isn't one")
        check(price(["final_price_in_cents": 599])?.cents == 599, "cents as a number")
        let cut: [String: Any] = ["final_price_in_cents": "500", "original_price_in_cents": "1000", "discount_pct": 50, "formatted_final_price": "5,00€"]
        check(price(cut)?.discount == 50, "half price")
        for flag in ["hide_discount_pct_for_compliance", "price_cannot_be_displayed_as_discount"] {
            check(price(cut.merging([flag: true]) { $1 }).map { $0.discount == 0 && $0.before == nil && $0.cents == 500 } == true, "\(flag): no discount to show")
        }
        check(price(cut.merging(["original_price_in_cents": "400"]) { $1 })?.discount == 0, "a \"before\" below the price is no discount")
        check(price(cut.merging(["discount_pct": 150]) { $1 })?.discount == 0, "nor is 150 %")
        func currency(_ text: String, _ country: String, _ own: String) -> String? {
            DiscoverSteam.currency(in: text, region: .init(country: country, currency: own, german: false))
        }
        check(currency("59,99€", "SE", "SEK") == "EUR", "Sweden pays in euros")
        check(currency("$59.99", "US", "USD") == "USD" && currency("$59.99 USD", "TR", "TRY") == "USD", "dollars by the region, and by their code")
        check(currency("CHF 59.90", "CH", "CHF") == "CHF" && currency("599,00 kr", "NO", "NOK") == "NOK", "francs and crowns")
        check(currency("59.99", "SE", "SEK") == nil, "not settled: nil, not a guess")
    }

    /// Free to keep. The live list had one game, on a free weekend; the positive case is made after Steam's definition.
    static func steamGifts() {
        check(StoreSearch.gameHits(fixture("steam-free"))?.map(\.appID) == [24010], "the search for free games on sale finds Train Simulator Classic")
        check(steamEntries(gift: true).isEmpty, "… which isn't given away, and neither is any other")
        let end = Int(now.timeIntervalSince1970 + 2 * days)
        let gift: [String: Any] = ["final_price_in_cents": "0", "original_price_in_cents": "1999", "discount_pct": 100, "is_free_to_keep": true, "free_to_keep_ends": end]
        func entry(_ option: [String: Any], in list: Bool = false) -> DiscoverEntry? {
            DiscoverSteam.entries([list ? item(1, name: "Gift", more: ["purchase_options": [option]]) : item(1, name: "Gift", option: option)], region: germany, gift: true).first
        }
        check(entry(gift)?.freeUntil == Date(timeIntervalSince1970: TimeInterval(end)), "free to keep, with its end")
        check(entry(gift, in: true) != nil, "… also when only the list of options says so")
        check(entry(gift.merging(["is_free_to_keep": false]) { $1 }) == nil, "0 € without Steam's word for it isn't")
        check(entry(gift.merging(["final_price_in_cents": "99"]) { $1 }) == nil, "nor is one that costs something")
        var endless = gift
        endless["free_to_keep_ends"] = nil
        check(entry(endless) == nil, "without an end nothing is said")
        endless["active_discounts"] = [["discount_end_date": end]]
        check(entry(endless)?.freeUntil != nil, "the end of its discount will do")
    }

    static func topSellers() {
        let items = DiscoverSteam.rankedItems(fixture("steam-topsellers")) ?? []
        let games = DiscoverSteam.entries(items, region: germany)
        check(items.count == 5 && games.map(\.title) == ["Path of Exile 2", "Counter-Strike 2", "Euro Truck Simulator 2", "Cyberpunk 2077"],
              "the week's top sellers in their order, without the Steam Deck: \(games.map(\.title))")
        check(games.last?.price?.cents == 1799 && games.last?.mac.listed == true, "with price and Mac version in the same answer")
    }

    // MARK: - GOG

    static func gog() {
        let deals = DiscoverGOG.entries(fixture("gog-deals"), row: .deals, region: germany) ?? []
        let byTitle = Dictionary(deals.map { ($0.title, $0) }, uniquingKeysWith: { a, _ in a })
        check(byTitle["Prince of Persia Bundle"] == nil && deals.count == 5, "no bundles")
        guard let gate = byTitle["Baldur's Gate 3"], let swat = byTitle["SWAT 4: Gold Edition"] else {
            check(false, "Baldur's Gate 3 and SWAT 4 are read")
            return
        }
        check(gate.gameID == .gog("1456460669") && gate.page.host == "www.gog.com", "ID and page")
        check(gate.price?.cents == 3899 && gate.price?.before == 5999 && gate.price?.discount == 35 && gate.price?.currency == "EUR", "\(String(describing: gate.price))")
        check(gate.price?.text?.hasPrefix("38,99") == true && gate.saleEnds == nil, "GOG's own text for it, and no word on when the sale ends")
        check(gate.mac.listed == true && !gate.mac.runs(on: macOS27) && swat.mac.listed == false, "GOG lists a Mac version, not for which macOS")
        check(gate.controller == .full && swat.controller == nil, "no word on a controller isn't \"none\"")
        check(gate.modes.contains(.single) && gate.makers.contains("Larian Studios"), "ways to play, makers")
        check(gate.cover != nil && gate.wide == nil, "art: the store's own wide picture has the name written into it")

        // Games for adults only aren't shown: GOG's tag for them, with its name or as an object. None of the fixtures has one.
        if let real = (fixture("gog-deals") as? [String: Any])?["products"] as? [[String: Any]] {
            func shown(_ tags: Any) -> Int {
                DiscoverGOG.entries(["products": real.map { $0.merging(["tags": tags]) { $1 } }], row: .deals, region: germany)?.count ?? -1
            }
            check(shown([["name": "NSFW", "slug": "nsfw"]]) == 0 && shown(["NSFW"]) == 0, "games for adults only")
            check(shown([["name": "Sexual Content", "slug": "sexual-content"], ["name": "RPG", "slug": "rpg"]]) == deals.count, "… by that tag alone")
            let galaxy = "https://images.gog-statics.com/f3094325cda8f48dfce92557b3f105e7b6df6d359478ab976fce10e71a55600f.jpg"
            func wide(_ link: String) -> [URL?]? {
                DiscoverGOG.entries(["products": [real[0].merging(["galaxyBackgroundImage": link]) { $1 }]], row: .deals, region: germany)?.map(\.wide)
            }
            check(wide(galaxy) == [URL(string: galaxy)] && wide("http" + galaxy.dropFirst(5)) == [nil], "GOG Galaxy's picture is the wide one")
        } else {
            check(false, "the fixture's products")
        }

        let new = DiscoverGOG.entries(fixture("gog-new"), row: .new, region: germany) ?? []
        check(new.map(\.title) == ["FINAL FANTASY X/X-2 HD Remaster", "WORLD OF FINAL FANTASY® COMPLETE EDITION", "HavenCraft"],
              "no demo, and no \"Game and Soundtrack\" beside the game: \(new.map(\.title))")
        check(new.first?.released == EpicFreeGames.date("2026-12-11T00:00:00Z"), "new since it came to GOG, not since 2016")

        // By date alone, as the research had it: what isn't out yet comes first.
        let byDate = DiscoverGOG.entries(fixture("gog-new-by-date"), row: .new, region: germany) ?? []
        check(byDate.first?.title == "MR. RECORDS" && byDate.first?.price == nil, "a game for March has no price yet")
        check(byDate.first?.standing(in: .new, at: now) == nil && byDate.contains { $0.standing(in: .new, at: now) != nil }, "… and isn't new before it's out")

        func price(_ amount: Any?, base: Any? = nil, discount: Any? = nil) -> DiscoverPrice? {
            DiscoverGOG.price(["finalMoney": ["amount": amount ?? NSNull(), "currency": "EUR"], "baseMoney": ["amount": base ?? NSNull()], "discount": discount ?? NSNull()])
        }
        check(price("0.00")?.isFree == true && price(nil) == nil && price("-3") == nil && price("free") == nil && DiscoverGOG.price(nil) == nil, "free, and prices that aren't there")
        check(price("0.29", base: "1.15", discount: "-75%") == DiscoverPrice(cents: 29, currency: "EUR", before: 115, discount: 75), "29 cents stay 29")
        check(price("5.00", base: "5.00", discount: "-75%")?.discount == 0, "a percentage without a lower price is none")
    }

    // MARK: - Epic

    static func epic() {
        let feed = fixture("epic-free")
        func free(_ now: Date) -> [DiscoverEntry] { (try? DiscoverEpic.free(feed, region: germany, now: now)) ?? [] }
        let games = free(now)
        check(games.map(\.title) == ["Monument Valley 3"], "free today; tomorrow's surprise isn't in it: \(games.map(\.title))")
        check(games.first?.price?.isFree == true && games.first?.freeUntil == EpicFreeGames.date("2026-12-28T16:00:00Z"), "until four in the afternoon")
        check(games.first?.epicNamespace == "d5241c76f178492ea1540fce45616757" && games.first?.mac.listed == nil && games.first?.controller == nil,
              "its namespace; nothing on the Mac or a controller, so nothing is said")
        check(games.first?.page.absoluteString == "https://store.epicgames.com/de/p/monument-valley-3-e8f642", "its page")
        check(free(now.addingTimeInterval(2 * days)).isEmpty, "two days later both are over")
        var odd = feed as? [String: Any] ?? [:]
        odd["data"] = ["Catalog": ["searchStore": ["elements": [(((((feed as? [String: Any])?["data"] as? [String: Any])?["Catalog"] as? [String: Any])?["searchStore"] as? [String: Any])?["elements"] as? [[String: Any]])?.first.map { $0.merging(["id": "../../x"]) { $1 } } ?? [:]]]]]
        check((try? DiscoverEpic.free(odd, region: germany, now: now))?.isEmpty == true, "an ID that would name a file elsewhere")
    }

    // MARK: - Answers that aren't

    static func wrongAnswers() {
        for json in [[:], [], NSNull(), "x", 7, ["response": []], ["response": [:]], ["items": 3], ["products": "x"], ["data": NSNull()]] as [Any] {
            check(DiscoverSteam.items(json) == nil && DiscoverSteam.rankedItems(json) == nil, "Steam: \(json) is no answer")
            check(DiscoverGOG.entries(json, row: .deals, region: germany) == nil, "GOG: \(json) is no answer")
            check((try? DiscoverEpic.free(json, region: germany, now: now)) == nil, "Epic: \(json) is no answer")
        }
        check(DiscoverSteam.items(["response": ["store_items": []]])?.isEmpty == true, "an empty list is an answer")
        check(DiscoverGOG.entries(["products": []], row: .deals, region: germany)?.isEmpty == true, "GOG's too")
        let mixed = DiscoverSteam.items(["response": ["store_items": [NSNull(), "x", item(1, name: "Good"), ["appid": "2"], ["appid": 3, "type": 0]]]]) ?? []
        check(DiscoverSteam.entries(mixed, region: germany).map(\.title) == ["Good"], "one odd item costs only itself")
        let bare = DiscoverSteam.entries([["appid": 5, "type": 0, "name": "Bare"]], region: germany).first
        check(bare != nil && bare?.price == nil && bare?.mac.listed == nil && bare?.controller == nil && bare?.windows == true, "a game with nothing but its name")
    }

    // MARK: - What goes out

    static func requests() {
        var all = DiscoverRow.allCases.flatMap { [DiscoverSteam.listRequest($0, germany), DiscoverGOG.request($0, germany)] }.compactMap { $0 }
        all += [DiscoverSteam.topSellersRequest(germany), DiscoverSteam.detailsRequest([1091500, 1086940], germany), EpicFreeGames.request(region: "DE", german: true)]
        check(all.count == 9, "three lists of Steam's, three of GOG's, top sellers, details, Epic's gifts")
        let hosts: Set = ["store.steampowered.com", "api.steampowered.com", "catalog.gog.com", EpicFreeGames.host]
        // Every parameter there is: anything new here has to be looked at, as only the region and the language may be about the player.
        let known: Set = ["json", "category1", "specials", "filter", "sort_by", "maxprice", "cc", "l", "start", "count", "input_json", "productType", "discounted", "order",
                          "releaseStatuses", "countryCode", "locale", "currencyCode", "limit", "page", "country", "allowCountries"]
        for request in all {
            let url = request.url!
            let names = Set(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.map(\.name) ?? [])
            check(url.scheme == "https" && hosts.contains(url.host ?? "") && request.httpMethod == "GET" && request.httpBody == nil, "a plain GET to a known host: \(url)")
            check(names.isSubset(of: known), "nothing else goes out: \(names.subtracting(known))")
            check(Set((request.allHTTPHeaderFields ?? [:]).keys).isSubset(of: ["User-Agent"]), "no sign-in, no cookie: \(request.allHTTPHeaderFields ?? [:])")
        }
        func query(_ request: URLRequest?) -> [String: String] {
            Dictionary((request?.url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?.queryItems ?? []).map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { a, _ in a })
        }
        let new = query(DiscoverSteam.listRequest(.new, germany))
        check(new["filter"] == "popularnew" && new["sort_by"] == "Released_DESC" && new["cc"] == "DE" && new["l"] == "german" && new["category1"] == "998", "Steam's new games")
        check(DiscoverSteam.listRequest(.popular, germany) == nil && DiscoverGOG.request(.freeToKeep, germany) == nil, "rows a store has no list for")
        let arrivals = query(DiscoverGOG.request(.new, germany))
        check(arrivals["releaseStatuses"] == "in:new-arrival" && arrivals["currencyCode"] == "EUR" && arrivals["locale"] == "de-DE", "GOG's new games")
        let input = query(DiscoverSteam.detailsRequest([1091500, 1086940], germany))["input_json"].flatMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) } as? [String: Any]
        check((input?["ids"] as? [[String: Int]])?.compactMap { $0["appid"] } == [1091500, 1086940] && (input?["context"] as? [String: String])?["country_code"] == "DE", "fifty games, one request")
        let us = DiscoverRegion(country: "001", currency: "USD", german: false)
        check(us.country == "US" && us.steamLanguage == "english" && DiscoverRegion(country: "at", currency: "EUR", german: true).country == "AT", "a region that is no country")
        // Epic only has its free games here, and every row has a page to open instead.
        check(DiscoverSource.all.filter { $0.provider == .epic }.map(\.row) == [.freeToKeep], "nothing asks Epic's store behind the browser check")
        check(DiscoverRow.allCases.allSatisfy { row in [Provider.steam, .epic, .gog].allSatisfy { row.browserPage($0, german: true)?.scheme == "https" } }, "a page for each row and store")
        check(Set(DiscoverSource.all.map { DiscoverCache.name($0, germany) }).count == DiscoverSource.all.count, "each list has a file of its own")
    }

    // MARK: - A list grows old

    static func time() {
        let sale = DiscoverPrice(cents: 500, currency: "EUR", text: "5,00€", before: 1000, discount: 50)
        var entry = made(.steam(1), "Sale", price: sale)
        entry.saleEnds = now.addingTimeInterval(60)
        check(entry.standing(in: .deals, at: now) == entry, "a sale that's on")
        check(entry.standing(in: .deals, at: now.addingTimeInterval(60)) == nil, "over: out of the deals")
        let later = entry.standing(in: .popular, at: now.addingTimeInterval(60))
        check(later != nil && later?.price == nil && later?.saleEnds == nil, "… and among the popular ones without a price: the old one is no longer true")
        check(made(.steam(2), "Full price", price: .init(cents: 500, currency: "EUR")).standing(in: .deals, at: now) == nil, "no deal without a discount")
        entry.released = now.addingTimeInterval(days)
        check(entry.standing(in: .new, at: now) == nil && entry.standing(in: .new, at: now.addingTimeInterval(2 * days)) != nil, "new once it's out")
        entry.released = nil
        check(entry.standing(in: .new, at: now) == nil, "without a date nobody knows")
        check(entry.standing(in: .freeToKeep, at: now) == nil, "a gift without an end isn't one")
        entry.freeUntil = now.addingTimeInterval(1)
        check(entry.standing(in: .freeToKeep, at: now) != nil && entry.standing(in: .freeToKeep, at: now.addingTimeInterval(1)) == nil, "a gift until it ends")
    }

    static func made(_ id: GameID, _ title: String, price: DiscoverPrice? = nil, makers: [String] = [], mac: DiscoverMac = .init(listed: false)) -> DiscoverEntry {
        var entry = DiscoverEntry(gameID: id, title: title, page: URL(string: "https://www.gog.com/de/game/x")!, price: price, mac: mac)
        entry.makers = makers
        return entry
    }

    // MARK: - How it runs here

    static func profile(_ json: String) -> GameProfile { try! JSONDecoder().decode(GameProfile.self, from: Data(json.utf8)) }

    static func verdicts() {
        let games = steamEntries()
        var facts = DiscoverFacts(macOS: macOS27)
        func verdict(_ id: Int) -> DiscoverVerdict { facts.verdict(games[id]!) }
        // Nothing known: not tested, and that isn't "runs".
        check(verdict(1245620) == .init(compatibility: .init(level: .untested)) && !verdict(1245620).runs, "ELDEN RING without a profile is not tested")
        check(verdict(1091500).macVersion && verdict(1091500).runs, "Cyberpunk 2077 has a Mac version for this macOS")
        check(!verdict(20920).macVersion && !verdict(20920).runs && verdict(20920).compatibility.level == .untested, "The Witcher 2's Mac version is 32-bit: nothing is promised")
        check(verdict(546560).compatibility.level == .notYet, "a game for a headset")
        facts.macOS = .init(majorVersion: 26, minorVersion: 0, patchVersion: 0)
        check(!verdict(1091500).macVersion, "on macOS 26.0 it needs a newer one")
        facts.macOS = macOS27

        facts.profiles[1245620] = profile(#"{"source": "mac", "note": "Tested 2026-10-24 on M5"}"#)
        check(verdict(1245620).compatibility.level == .great && verdict(1245620).runs && !verdict(1245620).macVersion, "tested on a Mac")
        facts.profiles[1245620] = profile(#"{"source": "umu", "winetricks": ["vcrun2022"]}"#)
        check(verdict(1245620).compatibility.level == .tweaks && verdict(1245620).runs, "with fixes")
        facts.profiles[1091500] = profile("{}")
        facts.preferWindows = [1091500]
        check(!verdict(1091500).macVersion && verdict(1091500).compatibility.level == .untested, "a profile that keeps to the Windows version")
        facts.preferWindows = []

        facts.blocks[4080220] = AntiCheatBlock(antiCheat: ["EA anticheat"], geforceNow: nil)
        facts.blocks[252490] = AntiCheatBlock(antiCheat: ["Easy Anti-Cheat"], geforceNow: nil)
        facts.blocks[20920] = AntiCheatBlock(antiCheat: ["x"], geforceNow: nil)
        facts.profiles[20920] = profile(#"{"source": "mac", "antiCheat": ["x"]}"#)
        check(verdict(4080220).compatibility.level == .no, "its anti-cheat stops it")
        check(verdict(252490).macVersion, "Rust's stops only the Windows version")
        check(verdict(20920).compatibility.level == .untested, "blocked on Windows, with a Mac version nobody knows to open: neither yes nor no")
        // An anti-cheat that only stops online play: the ways to play decide, as in the library.
        let counterStrike = DiscoverSteam.entries(DiscoverSteam.rankedItems(fixture("steam-topsellers")) ?? [], region: germany).first { $0.gameID == .steam(730) }!
        facts.blocks[730] = AntiCheatBlock(antiCheat: ["VAC"], geforceNow: nil, onlineOnly: true)
        facts.blocks[1245620] = AntiCheatBlock(antiCheat: ["Easy Anti-Cheat"], geforceNow: nil, onlineOnly: true)
        check(counterStrike.onlineOnly && facts.verdict(counterStrike).compatibility.level == .no, "Counter-Strike 2 has nothing to play offline")
        check(games[1245620]?.onlineOnly == false && verdict(1245620).compatibility.level == .tweaks, "ELDEN RING has")

        // GOG's by its own ID or the same game on Steam, Epic's by its namespace.
        let gog = made(.gog("77"), "ELDEN RING")
        check(facts.verdict(gog).compatibility.level == .untested && facts.verdict(gog, twin: 1245620).compatibility.level == .tweaks, "the same game on Steam brings its profile")
        facts.gogProfiles["77"] = profile(#"{"source": "mac"}"#)
        check(facts.verdict(gog).compatibility.level == .great, "GOG's own")
        var epic = made(.epic("abc"), "Fall Guys", mac: .init())
        epic.epicNamespace = "ns"
        facts.epicBlocks["ns"] = AntiCheatBlock(antiCheat: ["Easy Anti-Cheat"], geforceNow: nil)
        check(facts.verdict(epic).compatibility.level == .no, "Epic's anti-cheat list")
        var macOnly = made(.gog("78"), "Old Mac game", mac: .init(listed: true))
        macOnly.windows = false
        check(facts.verdict(macOnly) == .init(compatibility: .init(level: .untested)), "only for the Mac, of unknown age")
    }

    // MARK: - One card per game

    static func merging() {
        func titles(_ found: [Provider: [DiscoverEntry]]) -> [[String]] { DiscoverCard.merged(found).map { $0.map(\.gameID.key) } }
        // The real lists: Baldur's Gate 3 is one card, Cyberpunk's Ultimate Edition on GOG another product than the game on Steam.
        let steam = ([4080220, 227300, 1091500, 1086940] as [Int]).compactMap { steamEntries()[$0] }
        let gog = DiscoverGOG.entries(fixture("gog-deals"), row: .deals, region: germany) ?? []
        let cards = titles([.steam: steam, .gog: gog])
        check(cards.contains(["steam.1086940", "gog.1456460669"]), "Baldur's Gate 3 from both stores: \(cards)")
        check(cards.contains(["steam.1091500"]) && cards.contains(["gog.1274966284"]), "the Ultimate Edition isn't the game at its price")
        check(cards.count == steam.count + gog.count - 1, "nothing else is merged")
        let popular = DiscoverGOG.entries(fixture("gog-popular"), row: .popular, region: germany) ?? []
        check(titles([.steam: steam, .gog: popular]).contains(["steam.1091500", "gog.2093619782"]), "Cyberpunk 2077 itself is")

        let a = made(.steam(1), "Prey", makers: ["Arkane Studios", "Bethesda Softworks"])
        check(titles([.steam: [a], .gog: [made(.gog("1"), "PREY™", makers: ["bethesda softworks"])]]) == [["steam.1", "gog.1"]], "case and marks don't matter, one maker is enough")
        check(titles([.steam: [a], .gog: [made(.gog("1"), "Prey", makers: ["Human Head Studios"])]]).count == 2, "two games of one name, by other makers")
        check(titles([.steam: [a], .epic: [made(.epic("e"), "Prey")]]).count == 1, "Epic names no maker: the title decides")
        check(titles([.steam: [a, made(.steam(2), "Prey")], .gog: [made(.gog("1"), "Prey")]]).count == 3, "a title one store has twice merges with nothing")
        check(titles([.steam: [made(.steam(1), "三国")], .gog: [made(.gog("1"), "™")]]).count == 2 && titles([.steam: [made(.steam(1), "™")], .gog: [made(.gog("1"), "®")]]).count == 2,
              "names without a letter")
        check(titles([.steam: [a, a]]) == [["steam.1"]], "the same game twice in a list")
        check(titles([:]).isEmpty, "nothing")
        // They take turns, and a card's stores stand in the stores' order.
        let order = titles([.gog: [made(.gog("1"), "One"), made(.gog("2"), "Two")], .steam: [made(.steam(3), "Three"), made(.steam(4), "Two")]])
        check(order == [["steam.3"], ["gog.1"], ["steam.4", "gog.2"]], "\(order)")
    }

    static func sorting() {
        func card(_ id: Int, _ level: Compatibility.Level, mac: Bool = false) -> DiscoverCard {
            DiscoverCard(offers: [.init(entry: made(.steam(id), "\(id)"), verdict: .init(compatibility: .init(level: level), macVersion: mac))])
        }
        let cards = [card(1, .no), card(2, .untested), card(3, .great), card(4, .notYet), card(5, .tweaks), card(6, .great, mac: true), card(7, .untested)]
        check(DiscoverSort.store.sorted(cards) == cards, "as the stores have them")
        check(DiscoverSort.runsBest.sorted(cards).map(\.id.id) == ["6", "3", "5", "2", "7", "4", "1"], "what runs first, else the stores' order")
        check(cards.filter(\.verdict.runs).map(\.id.id) == ["3", "5", "6"], "\"runs on my Mac\" leaves out what nobody tested")
        // A game two stores have stands for the one where it runs: here only GOG has the Mac version.
        let both = DiscoverCard.cards([.steam: [made(.steam(1), "Game")], .gog: [made(.gog("1"), "Game")]]) { entry, twin in
            check(twin == 1, "both are rated with the Steam app ID")
            return .init(compatibility: .init(level: entry.gameID.provider == .gog ? .great : .untested), macVersion: entry.gameID.provider == .gog)
        }
        check(both.count == 1 && both.first?.lead.entry.gameID == .gog("1") && both.first?.id == .steam(1), "the card stands for GOG's copy")
    }

    // MARK: - Kept on the Mac

    static func keeping() {
        let folder = TestDefaults.folder.appendingPathComponent("discover")
        let cache = DiscoverCache(folder: folder)
        let kept = DiscoverCache.Kept(asked: now, entries: Array(steamEntries().values) + (DiscoverGOG.entries(fixture("gog-deals"), row: .deals, region: germany) ?? []))
        cache.save(kept, "x")
        check(cache.load("x") == kept, "a list comes back as it was")
        check(cache.load("y") == nil, "one that was never kept")
        var other = kept
        other.format = DiscoverCache.format + 1
        cache.save(other, "x")
        check(cache.load("x") == nil, "another format is asked anew")
        try? Data("{\"format\":1,\"asked\":0,\"entries\":[{\"gameID\":\"steam.../x\"}]}".utf8).write(to: folder.appendingPathComponent("x.json"))
        check(cache.load("x") == nil, "a damaged file")
    }
}
