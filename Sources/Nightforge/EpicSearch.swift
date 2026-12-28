import Foundation

/// Searches Epic's store for the library's search, behind the switch `epicStoreSearch` (off).
///
/// Epic's web host (`store.epicgames.com/graphql`) sits behind a browser check, but its launcher
/// host takes what the Epic Games Launcher sends. Nightforge steps in as that launcher – the way
/// legendary does for the library, and Rare for its store tab – and not as a browser: same host,
/// same user agent as legendary's store calls (legendary/api/egs.py, `_store_gql_host` and
/// `_store_user_agent`, master of 12.2026), and the player's own sign-in when legendary holds one
/// that hasn't run out. Only the search term and that token go out, only when the player searches.
/// If Epic turns the request away, doesn't answer or answers with nothing, Epic simply adds no hits
/// and the browser line (`StoreHits.epicSearch`) stays.
actor EpicSearch {
    static let shared = EpicSearch()

    static let switchKey = "epicStoreSearch"
    static var isOn: Bool { UserDefaults.standard.bool(forKey: switchKey) }

    private var results: [String: [StoreHit]] = [:]

    private static let maxHits = 12
    private static let asked = 24
    private static let timeout: TimeInterval = 8

    /// legendary's `_store_user_agent`, as in its master (the launcher version it names is the one
    /// Epic's own launcher sent when legendary was last updated).
    static let userAgent = "EpicGamesLauncher/14.0.8-22004686+++Portal+Release-Live"
    static let endpoint = URL(string: "https://launcher.store.epicgames.com/graphql")!
    static let category = "games/edition/base|bundles/games"

    func search(_ term: String) async -> [StoreHit] {
        guard Self.isOn else { return [] }
        let key = term.lowercased()
        if let cached = results[key] { return cached }
        let token = Self.token(fromFile: Legendary.configDir.appendingPathComponent("user.json"))
        guard let hits = Self.hits(await Self.json(Self.request(term, token: token)), term: term) else { return [] }
        results[key] = hits
        return hits
    }

    // MARK: - Reading the answer

    /// The games and bundles that fit the search, best first; nil when it's no answer. Error 1004
    /// in the answer is Epic's usual noise (epicstore_api drops it):
    /// what counts is whether `elements` is there.
    static func hits(_ json: Any?, term: String, german: Bool = AppLanguage.current.resolved == .german) -> [StoreHit]? {
        guard let search = (((json as? [String: Any])?["data"] as? [String: Any])?["Catalog"] as? [String: Any])?["searchStore"] as? [String: Any],
              let elements = search["elements"] as? [[String: Any]] else { return nil }
        let found = elements.compactMap { hit($0, german: german) }
        let fitting = found.map { ($0, StoreSearch.fit($0.name, term)) }.filter { $0.1 < StoreSearch.unrelated }
        return fitting.enumerated()
            .sorted { ($0.element.1, $0.offset) < ($1.element.1, $1.offset) }
            .prefix(maxHits).map(\.element.0)
    }

    private static func hit(_ element: [String: Any], german: Bool) -> StoreHit? {
        let type = element["offerType"] as? String
        guard type == nil || ["BASE_GAME", "BUNDLE", "EDITION"].contains(type!),
              let id = element["id"] as? String, GameID(key: "epic." + id) != nil,
              let name = element["title"] as? String, !name.isEmpty,
              let page = page(element, german: german)
        else { return nil }
        var hit = StoreHit(gameID: .epic(id), name: name, page: page)
        hit.price = price((element["price"] as? [String: Any])?["totalPrice"] as? [String: Any])
        let images = element["keyImages"] as? [[String: Any]] ?? []
        func image(_ types: [String]) -> URL? {
            types.lazy.compactMap { type in images.first { $0["type"] as? String == type }?["url"] as? String }
                .compactMap { link in URL(string: link).flatMap { $0.scheme == "https" ? $0 : nil } }.first
        }
        hit.art = StoreArt(cover: image(["OfferImageTall", "DieselStoreFrontTall", "Thumbnail"]),
                           hero: image(["OfferImageWide", "DieselStoreFrontWide"]), logo: nil)
        return hit
    }

    /// `https://store.epicgames.com/<locale>/p/<slug>` (`bundles` for a bundle). The slug is the offer's
    /// first page slug, else its catalog namespace's, else `productSlug`; it's only used as a path.
    static func page(_ element: [String: Any], german: Bool) -> URL? {
        func first(_ list: Any?) -> String? {
            (list as? [[String: Any]])?.lazy.compactMap { $0["pageSlug"] as? String }.first { !$0.isEmpty }
        }
        let slug = first(element["offerMappings"])
            ?? first((element["catalogNs"] as? [String: Any])?["mappings"])
            ?? (element["productSlug"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        guard let slug, slug.unicodeScalars.allSatisfy({ ("a"..."z").contains($0) || ("A"..."Z").contains($0) || ("0"..."9").contains($0) || "-_/".unicodeScalars.contains($0) }),
              !slug.contains("..")
        else { return nil }
        let kind = element["offerType"] as? String == "BUNDLE" ? "bundles" : "p"
        return URL(string: "https://store.epicgames.com/\(german ? "de" : "en-US")/\(kind)/\(slug)")
    }

    /// As Epic formats it for the language asked for; "Free" when nothing is to pay.
    private static func price(_ total: [String: Any]?) -> String? {
        guard let total else { return nil }
        if total["discountPrice"] as? Int == 0 { return L10n.t("Free") }
        return (total["fmtPrice"] as? [String: Any])?["discountPrice"] as? String
    }

    // MARK: - The sign-in

    /// legendary's access token from its `user.json`, when it hasn't run out (a minute's margin).
    /// Nightforge doesn't renew it, keep it or log it: an old one goes unused and the search runs unsigned.
    static func token(fromUserJSON data: Data, now: Date = Date()) -> String? {
        guard let user = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let token = user["access_token"] as? String, !token.isEmpty,
              let text = user["expires_at"] as? String, let expires = date(text), expires.timeIntervalSince(now) > 60
        else { return nil }
        return token
    }

    private static func token(fromFile file: URL) -> String? {
        (try? Data(contentsOf: file)).flatMap { token(fromUserJSON: $0) }
    }

    /// legendary writes ISO 8601 with fractions ("2026-12-12T10:00:00.000Z").
    private static func date(_ text: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: text) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: text)
    }

    // MARK: - Requests

    /// searchStore as Rare asks it (rare/components/tabs/store/constants.py): same fields, the term as `keywords`.
    static let query = "query searchStoreQuery($country:String!,$locale:String,$count:Int,$start:Int,$keywords:String,$category:String,$sortBy:String,$sortDir:String){Catalog{searchStore(country:$country,locale:$locale,count:$count,start:$start,keywords:$keywords,category:$category,sortBy:$sortBy,sortDir:$sortDir){elements{title id namespace offerType keyImages{type url} productSlug urlSlug catalogNs{mappings(pageType:\"productHome\"){pageSlug}} offerMappings{pageSlug} price(country:$country){totalPrice{discountPrice originalPrice currencyCode fmtPrice(locale:$locale){originalPrice discountPrice}}}} paging{count total}}}}"

    static func request(_ term: String, token: String?, region: String = Locale.current.region?.identifier ?? "US",
                        german: Bool = AppLanguage.current.resolved == .german) -> URLRequest {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token { request.setValue("bearer " + token, forHTTPHeaderField: "Authorization") }
        let body: [String: Any] = [
            "query": query,
            "variables": ["country": region, "locale": german ? "de-DE" : "en-US", "count": asked, "start": 0,
                          "keywords": term, "category": category, "sortBy": "relevancy", "sortDir": "DESC"] as [String: Any],
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        return request
    }

    private static func json(_ request: URLRequest) async -> Any? {
        guard let (data, response) = try? await URLSession.unkept.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200
        else { return nil }
        return try? JSONSerialization.jsonObject(with: data)
    }
}
