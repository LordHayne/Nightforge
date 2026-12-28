import Foundation

/// Where the stores are asked for, and in which language: all that is ever said about the player.
struct DiscoverRegion: Hashable {
    var country: String
    var currency: String
    var german: Bool

    init(country: String, currency: String, german: Bool) {
        // Epic answers an unknown country with an error, so anything but two letters is the US.
        self.country = country.count == 2 && country.allSatisfy { $0.isASCII && $0.isLetter } ? country.uppercased() : "US"
        self.currency = currency
        self.german = german
    }

    /// The Mac's region, the app's language.
    static var current: DiscoverRegion {
        .init(country: Locale.current.region?.identifier ?? "US", currency: Locale.current.currency?.identifier ?? "USD",
              german: AppLanguage.current.resolved == .german)
    }

    var steamLanguage: String { german ? "german" : "english" }
    var locale: String { german ? "de-DE" : "en-US" }
}

/// One store's part of a row: where it comes from and how long it stays good.
struct DiscoverSource: Sendable {
    let row: DiscoverRow
    let provider: Provider
    /// Asked again after this long.
    let lifetime: TimeInterval
    let load: @Sendable (DiscoverClient, DiscoverRegion) async throws -> [DiscoverEntry]

    /// Epic is only here for its free games: everything else of its store sits behind a browser check (28.12.2026), which
    /// Nightforge doesn't get around. GOG's page of giveaways no longer says what is given away.
    static let all: [DiscoverSource] = [
        .init(row: .deals, provider: .steam, lifetime: 2 * 3600) { try await DiscoverSteam.listed(.deals, $0, $1) },
        .init(row: .deals, provider: .gog, lifetime: 2 * 3600) { try await DiscoverGOG.load(.deals, $0, $1) },
        // Steam works its top sellers out once a week.
        .init(row: .popular, provider: .steam, lifetime: 6 * 3600) { try await DiscoverSteam.topSellers($0, $1) },
        .init(row: .popular, provider: .gog, lifetime: 6 * 3600) { try await DiscoverGOG.load(.popular, $0, $1) },
        .init(row: .new, provider: .steam, lifetime: 3 * 3600) { try await DiscoverSteam.listed(.new, $0, $1) },
        .init(row: .new, provider: .gog, lifetime: 3 * 3600) { try await DiscoverGOG.load(.new, $0, $1) },
        .init(row: .freeToKeep, provider: .steam, lifetime: 3 * 3600) { try await DiscoverSteam.listed(.freeToKeep, $0, $1) },
        .epic(.shared),
    ]

    /// Epic's free games, from the answer the card on Home shows too (`EpicFreeFeed`), which keeps it for hours. So this list is
    /// read from it again after minutes, without a request.
    static func epic(_ feed: EpicFreeFeed) -> DiscoverSource {
        .init(row: .freeToKeep, provider: .epic, lifetime: 600) { client, region in
            guard EpicFreeGames.isOn else { return [] }  // the hidden switch: Epic isn't asked at all
            let answer = try await feed.answer(now: client.now) {
                let json = try await client.json(EpicFreeGames.request(region: region.country, german: region.german))
                return try JSONSerialization.data(withJSONObject: json)
            }
            return try DiscoverEpic.free(answer.json, region: region, now: client.now())
        }
    }
}

extension DiscoverRow {
    /// The store's own page for this row, for the player's browser: next to the row, and in place of a store that has no part in
    /// it (`DiscoverSource.all`) or doesn't answer. Epic's is its front page, as nothing behind it could be looked at; GOG's filter
    /// wasn't opened either.
    func browserPage(_ provider: Provider, german: Bool = AppLanguage.current.resolved == .german) -> URL? {
        let steam = "https://store.steampowered.com/search/?category1=998&", gog = "https://www.gog.com/\(german ? "de" : "en")/games"
        let epic = "https://store.epicgames.com/\(german ? "de" : "en-US")/"
        switch (provider, self) {
        case (.steam, .deals): return URL(string: steam + "specials=1")
        case (.steam, .popular): return URL(string: steam + "filter=topsellers")
        case (.steam, .new): return URL(string: steam + "filter=popularnew&sort_by=Released_DESC")
        case (.steam, .freeToKeep): return URL(string: steam + "maxprice=free&specials=1")
        case (.gog, .deals): return URL(string: gog + "?discounted=true")
        case (.gog, _): return URL(string: gog)
        case (.epic, .freeToKeep): return URL(string: epic + "free-games")
        case (.epic, _): return URL(string: epic)
        case (.battlenet, _): return nil
        }
    }
}

// MARK: - Steam

/// Steam in two steps: a list names the games, then one request (`GetItems`) brings what is known of all of them. The week's
/// top sellers come with it already. No sign-in and no key.
enum DiscoverSteam {
    static let asked = GameInfoStore.batchSize

    static func listed(_ row: DiscoverRow, _ client: DiscoverClient, _ region: DiscoverRegion) async throws -> [DiscoverEntry] {
        guard let list = listRequest(row, region), let found = StoreSearch.gameHits(try await client.json(list)) else { throw DiscoverClient.Failure.notUnderstood }
        var seen = Set<Int>()
        let ids = Array(found.map(\.appID).filter { seen.insert($0).inserted }.prefix(asked))
        guard !ids.isEmpty else { return [] }
        guard let items = items(try await client.json(detailsRequest(ids, region))) else { throw DiscoverClient.Failure.notUnderstood }
        // In the list's order: that is the store's, the details come in any.
        let entries = Dictionary(entries(items, region: region, gift: row == .freeToKeep).map { ($0.gameID, $0) }, uniquingKeysWith: { first, _ in first })
        return ids.compactMap { entries[.steam($0)] }
    }

    static func topSellers(_ client: DiscoverClient, _ region: DiscoverRegion) async throws -> [DiscoverEntry] {
        guard let items = rankedItems(try await client.json(topSellersRequest(region))) else { throw DiscoverClient.Failure.notUnderstood }
        return entries(items, region: region)
    }

    // MARK: Requests

    /// The store's own search with filters; its answer has names and app IDs only.
    static func listRequest(_ row: DiscoverRow, _ region: DiscoverRegion) -> URLRequest? {
        let filter: [(String, String)]
        switch row {
        case .deals: filter = [("specials", "1")]
        // Without the order, "popular new" is led by Counter-Strike 2 and Dota 2.
        case .new: filter = [("filter", "popularnew"), ("sort_by", "Released_DESC")]
        case .freeToKeep: filter = [("maxprice", "free"), ("specials", "1")]
        case .popular: return nil
        }
        return request("https://store.steampowered.com/search/results/", [("json", "1"), ("category1", "998")] + filter + [
            ("cc", region.country), ("l", region.steamLanguage), ("start", "0"), ("count", String(asked)),
        ])
    }

    static func detailsRequest(_ ids: [Int], _ region: DiscoverRegion) -> URLRequest {
        service("IStoreBrowseService/GetItems", ["ids": ids.map { ["appid": $0] }, "context": context(region),
                                                 "data_request": wanted.merging(["include_all_purchase_options": true]) { $1 }])
    }

    static func topSellersRequest(_ region: DiscoverRegion) -> URLRequest {
        service("IStoreTopSellersService/GetWeeklyTopSellers", ["country_code": region.country, "context": context(region), "data_request": wanted,
                                                                "page_start": 0, "page_count": asked])
    }

    /// The Mac version's requirements are among the "extra details", the makers in the "basic info". The tags as the library asks
    /// for them (`GameInfoStore`).
    private static let wanted: [String: Any] = ["include_assets": true, "include_release": true, "include_platforms": true, "include_basic_info": true,
                                                "include_extra_details": true, "include_tag_count": 20]

    private static func context(_ region: DiscoverRegion) -> [String: String] {
        ["language": region.steamLanguage, "country_code": region.country]
    }

    private static func service(_ method: String, _ input: [String: Any]) -> URLRequest {
        let json = (try? JSONSerialization.data(withJSONObject: input, options: .sortedKeys)) ?? Data()
        return request("https://api.steampowered.com/\(method)/v1/", [("input_json", String(decoding: json, as: UTF8.self))])
    }

    static func request(_ address: String, _ query: [(String, String)]) -> URLRequest {
        var components = URLComponents(string: address)!
        components.queryItems = query.map { URLQueryItem(name: $0.0, value: $0.1) }
        return URLRequest(url: StoreHits.withPlusEscaped(components).url!)
    }

    // MARK: Reading the answers

    /// `GetItems`' answer; nil when it's none.
    static func items(_ json: Any?) -> [[String: Any]]? {
        guard let response = (json as? [String: Any])?["response"] as? [String: Any] else { return nil }
        return (response["store_items"] as? [Any])?.compactMap { $0 as? [String: Any] }
    }

    /// The week's top sellers: the same items, one per rank.
    static func rankedItems(_ json: Any?) -> [[String: Any]]? {
        guard let response = (json as? [String: Any])?["response"] as? [String: Any] else { return nil }
        return (response["ranks"] as? [Any])?.compactMap { ($0 as? [String: Any])?["item"] as? [String: Any] }
    }

    /// The games among `items`: no hardware (the Steam Deck is a top seller too), demos or programs, nothing hidden or unknown
    /// here. `gift`: only what's free to keep right now.
    static func entries(_ items: [[String: Any]], region: DiscoverRegion, gift: Bool = false) -> [DiscoverEntry] {
        // What the library reads from the same items: art, controller, ways to play, release, makers.
        let infos = (try? JSONSerialization.data(withJSONObject: ["response": ["store_items": items]]))
            .map { GameInfo.steam(fromItems: $0, language: region.steamLanguage) } ?? [:]
        return items.compactMap { item in
            guard let appID = item["appid"] as? Int, appID > 0, let info = infos[appID], item["type"] as? Int == 0, item["visible"] as? Bool != false,
                  let name = (item["name"] as? String).map(HTMLText.plain), !name.isEmpty,
                  !forAdultsOnly(item), let page = URL(string: "https://store.steampowered.com/app/\(appID)") else { return nil }
            // The picture behind a game's page in Steam's library: the store's own wide one has the game's name written into it.
            var entry = DiscoverEntry(gameID: .steam(appID), title: name, page: page, cover: info.cover, wide: info.hero)
            (entry.price, entry.saleEnds) = price(item, region: region)
            if gift {
                guard let end = freeToKeep(item) else { return nil }
                entry.freeUntil = end
            }
            let platforms = item["platforms"] as? [String: Any]
            entry.mac = mac(item)
            entry.windows = platforms?["windows"] as? Bool ?? (platforms == nil)
            entry.vrOnly = (platforms?["vr_support"] as? [String: Any])?["vrhmd_only"] as? Bool == true
            entry.controller = info.controller
            entry.modes = info.modes
            entry.released = info.released
            entry.makers = info.developers + info.publishers
            entry.tags = item["tagids"] as? [Int] ?? []
            return entry
        }
    }

    /// Steam's mark for them, `k_EUGCContentDescriptor_AdultOnlySexualContent` (isteamugc.h in Valve's SDK). The others – some
    /// nudity (1), violence (2), nudity at length (4), for grown-ups in general (5) – are on Cyberpunk 2077 and GTA V too.
    static func forAdultsOnly(_ item: [String: Any]) -> Bool {
        (item["content_descriptorids"] as? [Int] ?? []).contains(3)
    }

    /// Its price and when the discount ends. "is_free" alone says little: Train Simulator Classic had it on a free weekend, at
    /// 5.99 € (28.12.2026). So a price that's there counts, and free is what has none and says so.
    static func price(_ item: [String: Any], region: DiscoverRegion) -> (DiscoverPrice?, Date?) {
        guard let option = item["best_purchase_option"] as? [String: Any], let cents = EpicFreeGames.whole(option["final_price_in_cents"]) else {
            return (item["is_free"] as? Bool == true ? DiscoverPrice(cents: 0, currency: region.currency) : nil, nil)
        }
        let text = option["formatted_final_price"] as? String
        // Steam's word that this price mustn't be shown as a discount (the EU's rule on earlier prices).
        let shown = option["hide_discount_pct_for_compliance"] as? Bool != true && option["price_cannot_be_displayed_as_discount"] as? Bool != true
        let price = DiscoverPrice(cents: cents, currency: currency(in: text, region: region), text: text,
                                  before: shown ? EpicFreeGames.whole(option["original_price_in_cents"]) : nil,
                                  beforeText: option["formatted_original_price"] as? String, discount: EpicFreeGames.whole(option["discount_pct"]))
        return (price, price.discount > 0 ? saleEnd(option) : nil)
    }

    private static func saleEnd(_ option: [String: Any]) -> Date? {
        (option["active_discounts"] as? [[String: Any]] ?? []).compactMap { date($0["discount_end_date"]) }.min()
    }

    private static func date(_ seconds: Any?) -> Date? {
        EpicFreeGames.whole(seconds).flatMap { $0 > 0 ? Date(timeIntervalSince1970: TimeInterval($0)) : nil }
    }

    /// Until when a game that costs something is given away; nil when it isn't, or no end is named. Only Steam's own word for it counts
    /// (`is_free_to_keep`): the search for "free and on sale" also finds free weekends. No game had it on 28.12.2026, so this is
    /// after Steam's published definition (StoreItem.PurchaseOption), not after an answer.
    static func freeToKeep(_ item: [String: Any]) -> Date? {
        ([item["best_purchase_option"]].compactMap { $0 as? [String: Any] } + (item["purchase_options"] as? [[String: Any]] ?? [])).lazy
            .filter { $0["is_free_to_keep"] as? Bool == true && EpicFreeGames.whole($0["final_price_in_cents"]) ?? 0 == 0 }
            .compactMap { date($0["free_to_keep_ends"]) ?? saleEnd($0) }.first
    }

    /// Steam's answer has no currency, and it isn't always the country's (Sweden pays in euros): the euro by its sign, else a
    /// code in the text ("$59.99 USD"), else the region's own if the text has its sign.
    static func currency(in text: String?, region: DiscoverRegion) -> String? {
        guard let text else { return nil }
        if text.contains("€") { return "EUR" }
        if let code = text.split(whereSeparator: { !($0.isASCII && $0.isUppercase) }).map(String.init).first(where: Locale.commonISOCurrencyCodes.contains) { return code }
        let sign = Locale(identifier: "en_\(region.country)@currency=\(region.currency)").currencySymbol
        return sign.map(text.contains) == true ? region.currency : nil
    }

    /// The Mac version's word: whether there is one, and its requirements as the maker filled them in.
    static func mac(_ item: [String: Any]) -> DiscoverMac {
        guard let platforms = item["platforms"] as? [String: Any] else { return DiscoverMac() }
        var mac = DiscoverMac(listed: platforms["mac"] as? Bool == true)
        let requirements = (item["extra_details"] as? [String: Any])?["system_requirements"] as? [String: Any]
        guard mac.listed == true, let own = (requirements?["platforms"] as? [[String: Any]])?.first(where: { $0["platform"] as? Int == 2 }) else { return mac }
        mac.needsAppleSilicon = own["requires_apple_silicon"] as? Bool == true
        let minimum = own["minimum"] as? [String: Any]
        if let system = minimum?["os_version"] as? String {
            mac.oldestMacOS = DiscoverMac.macOS(in: system)
        } else if let list = minimum?["legacy_bbcode"] as? String {
            // Older pages have one text for all of it: "[*][b]OS:[/b] macOS 11 (Big Sur)", with the label in the language asked for.
            mac.oldestMacOS = list.replacingOccurrences(of: #"\[/?b\]"#, with: "", options: .regularExpression)
                .replacingOccurrences(of: #"\[[^\]]*\]"#, with: "\n", options: .regularExpression)
                .components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
                .first { $0.hasPrefix("OS") || $0.hasPrefix("Betriebssystem") }.flatMap(DiscoverMac.macOS(in:))
        }
        return mac
    }
}

// MARK: - GOG

/// GOG's catalog, the one its store pages use, in one request per row. It says whether there is a Mac version, not for which
/// macOS, and many of GOG's are old: those are listed, not promised.
enum DiscoverGOG {
    static let asked = 48

    static func load(_ row: DiscoverRow, _ client: DiscoverClient, _ region: DiscoverRegion) async throws -> [DiscoverEntry] {
        guard let request = request(row, region), let entries = entries(try await client.json(request), row: row, region: region) else {
            throw DiscoverClient.Failure.notUnderstood
        }
        return entries
    }

    static func request(_ row: DiscoverRow, _ region: DiscoverRegion) -> URLRequest? {
        let filter: [(String, String)]
        switch row {
        case .deals: filter = [("discounted", "eq:true"), ("order", "desc:trending")]
        case .popular: filter = [("order", "desc:bestselling")]
        // Ordered by date alone, the first seventeen aren't out yet (28.12.2026).
        case .new: filter = [("releaseStatuses", "in:new-arrival"), ("order", "desc:trending")]
        case .freeToKeep: return nil
        }
        var request = DiscoverSteam.request("https://catalog.gog.com/v1/catalog", [("productType", "in:game,pack")] + filter + [
            ("countryCode", region.country), ("locale", region.locale), ("currencyCode", region.currency), ("limit", String(asked)), ("page", "1"),
        ])
        request.setValue(GOGSearch.userAgent, forHTTPHeaderField: "User-Agent")
        return request
    }

    /// The games on sale; nil when it's no answer. Which products are games is the search's rule (`GOGSearch.games`); demos,
    /// which GOG files as games, go by their title. Games for adults only are left out for everyone, by GOG's own tag. The wide
    /// picture is the one of GOG Galaxy: the store's (`coverHorizontal`) has the game's name written into it.
    static func entries(_ json: Any?, row: DiscoverRow, region: DiscoverRegion) -> [DiscoverEntry]? {
        GOGSearch.games(json)?.compactMap { hit, product in
            guard let page = hit.page, DuplicateGames.titleWords(hit.name).last != "demo", !forAdultsOnly(product) else { return nil }
            var entry = DiscoverEntry(gameID: hit.gameID, title: hit.name, page: page, cover: hit.art?.cover,
                                      wide: GOGSearch.image(product["galaxyBackgroundImage"] as? String))
            entry.price = price(product["price"] as? [String: Any])
            entry.mac.listed = hit.macNative
            entry.windows = (product["operatingSystems"] as? [String])?.contains("windows") ?? true
            let features = Set((product["features"] as? [[String: Any]] ?? []).compactMap { $0["slug"] as? String })
            // As on a game's own page (`GameInfo.gog`): no word on a controller isn't "none".
            entry.controller = features.contains("controller_support") ? .full : nil
            entry.modes = Set([("single", PlayMode.single), ("coop", .coop), ("multi", .multi)].filter { features.contains($0.0) }.map(\.1))
            // When it came to GOG; many are old games that are new there.
            entry.released = (product["storeReleaseDate"] as? String ?? product["releaseDate"] as? String).flatMap(date)
            entry.makers = ["developers", "publishers"].flatMap { product[$0] as? [String] ?? [] }
            return entry
        }
    }

    /// GOG's tag for them, `nsfw`. Another of its tags, `sexual-content`, isn't taken for it.
    static func forAdultsOnly(_ product: [String: Any]) -> Bool {
        (product["tags"] as? [Any] ?? []).contains { (($0 as? [String: Any])?["slug"] as? String ?? $0 as? String)?.lowercased() == "nsfw" }
    }

    static func price(_ price: [String: Any]?) -> DiscoverPrice? {
        let final = price?["finalMoney"] as? [String: Any], base = price?["baseMoney"] as? [String: Any]
        guard let cents = cents(final?["amount"]) else { return nil }
        return DiscoverPrice(cents: cents, currency: final?["currency"] as? String, text: price?["final"] as? String, before: self.cents(base?["amount"]),
                             beforeText: price?["base"] as? String, discount: (price?["discount"] as? String).flatMap { Int($0.filter(\.isNumber)) })
    }

    /// "11.25" → 1125.
    private static func cents(_ amount: Any?) -> Int? {
        guard let amount = (amount as? String).flatMap({ Decimal(string: $0, locale: Locale(identifier: "en_US_POSIX")) }), amount >= 0, amount < 1_000_000_000 else { return nil }
        return Int((NSDecimalNumber(decimal: amount * 100)).doubleValue.rounded())
    }

    /// "2026.12.23".
    private static func date(_ text: String) -> Date? {
        let parts = text.split(separator: ".").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let components = DateComponents(year: parts[0], month: parts[1], day: parts[2])
        guard components.isValidDate(in: calendar) else { return nil }
        return calendar.date(from: components)
    }
}

// MARK: - Epic

/// Epic's free games, read by the rules of the card on Home (`EpicFreeGames`): the same feed, the same request.
enum DiscoverEpic {
    static func free(_ json: Any?, region: DiscoverRegion, now: Date) throws -> [DiscoverEntry] {
        guard let deals = EpicFreeGames.deals(json, now: now, german: region.german) else { throw DiscoverClient.Failure.notUnderstood }
        let search = (((json as? [String: Any])?["data"] as? [String: Any])?["Catalog"] as? [String: Any])?["searchStore"] as? [String: Any]
        let namespaces = Dictionary((search?["elements"] as? [Any] ?? []).compactMap { element -> (String, String)? in
            guard let element = element as? [String: Any], let id = element["id"] as? String, let namespace = element["namespace"] as? String else { return nil }
            return (id, namespace)
        }, uniquingKeysWith: { first, _ in first })
        return deals.now.compactMap { offer in
            // The ID names files and settings, so it has to be a plain one.
            guard let id = GameID(key: "epic." + offer.id), let page = offer.page else { return nil }
            var entry = DiscoverEntry(gameID: id, title: offer.title, page: page, cover: offer.image)
            entry.price = DiscoverPrice(cents: 0, currency: region.currency)
            entry.freeUntil = offer.end
            entry.epicNamespace = namespaces[offer.id]
            return entry
        }
    }
}
