import Foundation

/// Epic's free game of the week, for the card on Home. Behind the hidden switch `epicFreeGames` (on;
/// `defaults write … epicFreeGames -bool false` turns it off).
///
/// Epic serves the weekly offers as a plain file from its CDN (`freeGamesPromotions`, the feed Rare, Home
/// Assistant and epicstore_api read; docs/recherche/entdecken.md 3.1): a GET, no sign-in, no body. The only
/// things that go out are the country and the language, which Epic's feed needs for the right offers (a wrong
/// country is an error there). Nightforge claims nothing: the card opens the game's page in the browser.
/// Reading is a pure function of the answer and the time, so every odd answer (other shape, placeholders,
/// bundles, add-ons, ended offers) comes out as "no offer".
///
/// What counts as a game: `offerType` BASE_GAME, BUNDLE, EDITION, and OTHERS when Epic files it under `games`
/// (the holiday offers are OTHERS, code-redemption editions). Everything else (ADD_ON, DLC, DEMO, SUBSCRIPTION,
/// in-game items ...) stays out. What counts as free: a running window with `discountPercentage` 0 (Epic's number is
/// the part still to pay, 0 means free) and `discountPrice` 0. `originalPrice` is 0 on code-redemption offers, so a
/// price of 0 is only accepted for Epic's own `freegames` category; ordinary free-to-play games with a price of 0 never count.
enum EpicFreeGames {
    static let switchKey = "epicFreeGames"
    static var isOn: Bool { UserDefaults.standard.object(forKey: switchKey) as? Bool ?? true }

    static let host = "store-site-backend-static.ak.epicgames.com"
    static let timeout: TimeInterval = 8
    /// At most one request per this long; the weekly change is on Thursdays, so a few hours are plenty.
    static let refreshEvery: TimeInterval = 6 * 3600
    /// "Next week" is only shown when it starts within this.
    static let upcomingWithin: TimeInterval = 8 * 24 * 3600

    struct Offer: Equatable {
        let id: String
        let title: String
        /// Nil on a placeholder with no store page yet (Epic's "Mystery Game"): never a button, never shown by its dummy title.
        let page: URL?
        let image: URL?
        let start: Date
        let end: Date
        /// What the card says for "Next:": the title, or a calm "a surprise game" for a placeholder.
        var label: String { page == nil ? L10n.t("a surprise game") : title }
    }

    struct Deals: Equatable {
        var now: [Offer] = []
        var next: [Offer] = []
        var isEmpty: Bool { now.isEmpty }
    }

    // MARK: - Reading the answer

    /// The offers free right now and the ones starting soon; nil when the answer isn't the feed's shape.
    /// Error 1004 in `errors` is Epic's usual noise and doesn't matter: what counts is whether `elements` is there.
    static func deals(_ json: Any?, now: Date = Date(), german: Bool = AppLanguage.current.resolved == .german) -> Deals? {
        guard let search = (((json as? [String: Any])?["data"] as? [String: Any])?["Catalog"] as? [String: Any])?["searchStore"] as? [String: Any],
              let list = search["elements"] as? [Any] else { return nil }
        // One element that isn't an object (a null, a string) is skipped, it doesn't void the whole answer.
        let elements = list.compactMap { $0 as? [String: Any] }
        var deals = Deals()
        var seen = Set<String>()
        for element in elements {
            guard let id = element["id"] as? String, seen.insert(id).inserted,
                  let type = element["offerType"] as? String, isGame(type, categories: element["categories"]),
                  let title = element["title"] as? String, !title.isEmpty,
                  let total = (element["price"] as? [String: Any])?["totalPrice"] as? [String: Any]
            else { continue }
            let original = whole(total["originalPrice"]) ?? 0
            guard original > 0 || categories(element["categories"]).contains("freegames") else { continue }
            let page = EpicSearch.page(element, german: german)
            // `promotions` is null on placeholders and missing on some elements: no offer then, not a broken answer.
            let promotions = element["promotions"] as? [String: Any]
            let image = image(element)
            if whole(total["discountPrice"]) == 0, page != nil,
               let window = freeWindow(promotions?["promotionalOffers"], now: now, running: true) {
                deals.now.append(Offer(id: id, title: title, page: page, image: image, start: window.start, end: window.end))
            } else if let window = freeWindow(promotions?["upcomingPromotionalOffers"], now: now, running: false),
                      window.start.timeIntervalSince(now) <= upcomingWithin {
                deals.next.append(Offer(id: id, title: title, page: page, image: image, start: window.start, end: window.end))
            }
        }
        deals.now.sort { ($0.end, $0.title) < ($1.end, $1.title) }
        deals.next.sort { ($0.start, $0.title) < ($1.start, $1.title) }
        return deals
    }

    private static func categories(_ any: Any?) -> Set<String> {
        Set((any as? [Any] ?? []).compactMap { ($0 as? [String: Any])?["path"] as? String })
    }

    private static func isGame(_ type: String, categories any: Any?) -> Bool {
        ["BASE_GAME", "BUNDLE", "EDITION"].contains(type) || (type == "OTHERS" && categories(any).contains("games"))
    }

    /// The window of a 100 % discount (`discountPercentage` 0 means nothing left to pay): the one that is on
    /// now (`running`), or the first one that starts later.
    private static func freeWindow(_ groups: Any?, now: Date, running: Bool) -> (start: Date, end: Date)? {
        func objects(_ any: Any?) -> [[String: Any]] { (any as? [Any] ?? []).compactMap { $0 as? [String: Any] } }
        let windows = objects(groups).flatMap { objects($0["promotionalOffers"]) }
        return windows.compactMap { window -> (start: Date, end: Date)? in
            guard whole((window["discountSetting"] as? [String: Any])?["discountPercentage"]) == 0,
                  let start = (window["startDate"] as? String).flatMap(date), let end = (window["endDate"] as? String).flatMap(date),
                  start < end, running ? (start <= now && now < end) : start > now
            else { return nil }
            return (start, end)
        }.min { $0.start < $1.start }
    }

    /// A JSON number as a whole number: 0, 0.0 and "0" alike (Epic's feeds differ in how they write a price), nil for anything else.
    static func whole(_ any: Any?) -> Int? {
        if let number = any as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() { return Int(exactly: number.doubleValue.rounded()) }
        if let text = any as? String, let value = Double(text) { return Int(exactly: value.rounded()) }
        return nil
    }

    /// The tall cover when Epic has one, else the wide picture; https on Epic's own hosts only.
    private static func image(_ element: [String: Any]) -> URL? {
        let images = (element["keyImages"] as? [Any] ?? []).compactMap { $0 as? [String: Any] }
        return ["OfferImageTall", "DieselStoreFrontTall", "OfferImageWide", "DieselStoreFrontWide", "Thumbnail"].lazy
            .compactMap { type in images.first { $0["type"] as? String == type }?["url"] as? String }
            .compactMap { URL(string: $0) }
            .first { $0.scheme == "https" && ($0.host ?? "").hasSuffix(".epicgames.com") }
    }

    static func date(_ text: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: text) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: text)
    }

    // MARK: - What is true at this moment

    /// `deals` were sorted into "now" and "next" when the answer was read; this is the same list against the clock
    /// at the time of drawing: an offer that has ended is gone, one that has started moves up to "now" (its end is
    /// known, since only offers with a window get here, and it needs a store page like every free offer), and "next"
    /// keeps only what still lies ahead. A plain function, no timer: it is recomputed when the view draws anyway and
    /// when Nightforge comes forward.
    static func current(_ deals: Deals, now: Date = Date()) -> Deals {
        var result = Deals()
        result.now = deals.now.filter { $0.end > now }
        for offer in deals.next {
            if offer.start > now { result.next.append(offer) }
            else if offer.end > now, offer.page != nil, !result.now.contains(where: { $0.id == offer.id }) { result.now.append(offer) }
        }
        result.now.sort { ($0.end, $0.title) < ($1.end, $1.title) }
        result.next.sort { ($0.start, $0.title) < ($1.start, $1.title) }
        return result
    }

    // MARK: - The second card

    /// The offer that gets a card of its own: the earliest of the next ones, and only a real game. A placeholder
    /// ("a surprise game") has nothing to show, so it stays a line in the first card.
    static func upcomingCard(_ deals: Deals) -> Offer? {
        guard let first = deals.next.first, first.page != nil else { return nil }
        return first
    }

    /// What the first card's "Next:" line names: nothing while the second card shows that offer.
    static func nextLine(_ deals: Deals, secondCardShown: Bool) -> Offer? {
        secondCardShown ? nil : deals.next.first
    }

    enum UpcomingHeading: Equatable { case nextWeek, soon }

    /// "Next week" only when the start lies in the calendar week after today's (Monday to Sunday) and at least two
    /// calendar days away (on a Sunday, tomorrow's offer is "soon", not "next week"); over the holidays Epic changes
    /// the offer every day, then it is "Free soon" with the date.
    static func upcomingHeading(start: Date, now: Date = Date(), calendar: Calendar = Calendar(identifier: .iso8601)) -> UpcomingHeading {
        guard let thisWeek = calendar.dateInterval(of: .weekOfYear, for: now),
              let following = calendar.dateInterval(of: .weekOfYear, for: thisWeek.end.addingTimeInterval(1)) else { return .soon }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: start)).day ?? 0
        return following.contains(start) && days >= 2 ? .nextWeek : .soon
    }

    // MARK: - The request

    /// `GET /freeGamesPromotions?locale=de-DE&country=DE&allowCountries=DE`: country and language, nothing else.
    static func request(region: String = Locale.current.region?.identifier ?? "US",
                        german: Bool = AppLanguage.current.resolved == .german) -> URLRequest {
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = host
        parts.path = "/freeGamesPromotions"
        let country = region.count == 2 && region.allSatisfy(\.isLetter) ? region.uppercased() : "US"
        parts.queryItems = [URLQueryItem(name: "locale", value: german ? "de-DE" : "en-US"),
                            URLQueryItem(name: "country", value: country),
                            URLQueryItem(name: "allowCountries", value: country)]
        var request = URLRequest(url: parts.url!)
        request.timeoutInterval = timeout
        request.cachePolicy = .reloadIgnoringLocalCacheData
        // No cookies, no sign-in: the file is the same for everyone in a country.
        request.httpShouldHandleCookies = false
        return request
    }

    // MARK: - When to ask

    /// Ask again when the last answer is old, or when the offer it showed has ended (then a new one is due).
    static func shouldFetch(lastFetch: Date?, shown: Deals?, now: Date = Date()) -> Bool {
        guard let lastFetch, now.timeIntervalSince(lastFetch) >= 0, now.timeIntervalSince(lastFetch) < refreshEvery else { return true }
        // Within the hours, and not again within the hour: when what is shown has ended since, when nothing is shown
        // (a restart at the change leaves the free list empty), or when a shown "next" offer has begun.
        guard now.timeIntervalSince(lastFetch) > 3600 else { return false }
        return shown?.now.isEmpty == true || (shown?.now.contains { $0.end <= now } ?? false)
            || (shown?.next.contains { $0.start <= now } ?? false)
    }

    // MARK: - What the log says

    /// Why a refresh doesn't ask this time.
    enum Skip: Equatable {
        case switchedOff, gameRunning, alreadyAsking, tooSoon
        var reason: String {
            switch self {
            case .switchedOff: return "switch is off"
            case .gameRunning: return "a game is running"
            case .alreadyAsking: return "a request is under way"
            case .tooSoon: return "asked less than \(Int(refreshEvery / 3600)) h ago"
            }
        }
    }

    /// Whether a refresh asks now, or why it doesn't. The same rules as before, in one place: the switch, no game
    /// running, none under way, and `shouldFetch`.
    static func skip(on: Bool, gameRunning: Bool, fetching: Bool, lastFetch: Date?, shown: Deals?, now: Date = Date()) -> Skip? {
        if !on { return .switchedOff }
        if gameRunning { return .gameRunning }
        if fetching { return .alreadyAsking }
        return shouldFetch(lastFetch: lastFetch, shown: shown, now: now) ? nil : .tooSoon
    }

    /// What came of a request, for one line in the log.
    enum Outcome: Equatable {
        case skipped(Skip)
        case asked(country: String, now: Int, next: Int)
        case status(Int)
        case failed(String)
        case notUnderstood

        /// Of a request that failed, the card's own or the one of "Discover" it waited for (`EpicFreeFeed`).
        init(_ error: Error) {
            switch error as? DiscoverClient.Failure {
            case .noAnswer(let kind): self = .failed(kind)
            case .status(let code): self = .status(code)
            case .turnedAway: self = .status(403)
            case .tooMany: self = .status(429)
            case .notUnderstood: self = .notUnderstood
            case .gameRunning: self = .skipped(.gameRunning)
            case .leftAlone, nil: self = .failed("not asked")
            }
        }
    }

    /// "Epic free games: …". Only the country, the counts and the kind of failure: nothing of the player's.
    static func logLine(_ outcome: Outcome) -> String {
        let text: String
        switch outcome {
        case .skipped(let skip): text = "skipped, \(skip.reason)"
        case .asked(let country, let now, let next): text = "asked (country \(country)), \(now) free now, \(next) next"
        case .status(let code): text = "no answer, status \(code)"
        case .failed(let kind): text = "no answer, \(kind)"
        case .notUnderstood: text = "answer not understood, nothing kept"
        }
        return "Epic free games: " + text
    }

    /// The kind of a failed request, in words and without addresses.
    static func failureKind(_ error: Error) -> String {
        guard let error = error as? URLError else { return "failed" }
        switch error.code {
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed: return "offline"
        case .timedOut: return "timed out"
        case .cannotFindHost, .dnsLookupFailed, .cannotConnectToHost: return "host not reachable"
        case .secureConnectionFailed, .serverCertificateUntrusted, .serverCertificateHasBadDate, .serverCertificateNotYetValid,
             .serverCertificateHasUnknownRoot, .clientCertificateRejected: return "secure connection failed"
        case .cancelled: return "cancelled"
        default: return "network error \(error.code.rawValue)"
        }
    }

    /// The country the request goes out with (what `request(region:)` makes of it).
    static func country(_ request: URLRequest) -> String {
        URLComponents(url: request.url ?? URL(fileURLWithPath: "/"), resolvingAgainstBaseURL: false)?
            .queryItems?.first { $0.name == "country" }?.value ?? "?"
    }
}
