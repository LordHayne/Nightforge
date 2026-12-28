// Checks Epic's free game of the week without asking Epic: the answer's reading (an answer made here in the shape of
// docs/recherche/entdecken.md 3.1), what counts as free now or soon, wrong answers, the request, the refresh rule and the
// switch. No network.
import Foundation

@main
struct EpicFreeGamesTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static let now = EpicFreeGames.date("2026-12-14T10:00:00.000Z")!

    static func offer(_ title: String, id: String, type: String = "BASE_GAME", slug: String? = "some-game", original: Int = 1999, discount: Int = 0,
                      now nowOffers: [(String, String, Int)] = [], soon: [(String, String, Int)] = [], image: String = "https://cdn1.epicgames.com/offer/tall.jpg") -> [String: Any] {
        func windows(_ list: [(String, String, Int)]) -> [[String: Any]] {
            list.isEmpty ? [] : [["promotionalOffers": list.map { ["startDate": $0.0, "endDate": $0.1, "discountSetting": ["discountType": "PERCENTAGE", "discountPercentage": $0.2]] }]]
        }
        var element: [String: Any] = [
            "title": title, "id": id, "namespace": "ns", "offerType": type,
            "keyImages": [["type": "OfferImageWide", "url": "https://cdn1.epicgames.com/offer/wide.jpg"], ["type": "OfferImageTall", "url": image]],
            "price": ["totalPrice": ["discountPrice": discount, "originalPrice": original, "currencyCode": "EUR"]],
            "promotions": ["promotionalOffers": windows(nowOffers), "upcomingPromotionalOffers": windows(soon)],
        ]
        if let slug { element["productSlug"] = slug }
        return element
    }

    static func feed(_ elements: [[String: Any]]) -> [String: Any] {
        ["data": ["Catalog": ["searchStore": ["elements": elements]]], "errors": [["message": "noise", "serviceResponse": "{\"errorCode\":\"1004\"}"]]]
    }

    static let thisWeek = ("2026-12-11T16:00:00.000Z", "2026-12-18T16:00:00.000Z", 0)
    static let nextWeek = ("2026-12-18T16:00:00.000Z", "2026-12-25T16:00:00.000Z", 0)

    static func main() async {
        TestDefaults.useWorkFolder()
        reading()
        realAnswer()
        wrong()
        lenient()
        logging()
        request()
        refresh()
        switchKey()
        upcoming()
        print(failures == 0 ? "✓ EpicFreeGames" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }

    /// The second card: which offer, the heading by calendar week, the date, the room, the line in the first card.
    static func upcoming() {
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let sunday = EpicFreeGames.date("2026-12-20T10:00:00.000Z")!  // Sunday: next week starts tomorrow
        func heading(_ start: String, _ at: Date = sunday) -> EpicFreeGames.UpcomingHeading { EpicFreeGames.upcomingHeading(start: EpicFreeGames.date(start)!, now: at, calendar: cal) }
        check(heading("2026-12-24T16:00:00.000Z") == .nextWeek, "Thursday of the following week: next week")
        check(heading("2026-12-22T05:00:00.000Z") == .nextWeek && heading("2026-12-27T12:00:00.000Z") == .nextWeek, "Tuesday to Sunday of the following week from a Sunday")
        check(heading("2026-12-21T05:00:00.000Z") == .soon, "on a Sunday, tomorrow's offer is soon, not next week")
        // Over New Year's: the ISO week of 28.12.2026 to 3.1.2027 is the current one on 30.12.
        let wednesday = EpicFreeGames.date("2026-12-30T10:00:00.000Z")!
        check(heading("2027-01-01T16:00:00.000Z", wednesday) == .soon && heading("2027-01-04T05:00:00.000Z", wednesday) == .nextWeek,
              "across the year's end: 1 January is this week, 4 January next week")
        let newYearsSunday = EpicFreeGames.date("2027-01-03T10:00:00.000Z")!
        check(heading("2027-01-04T05:00:00.000Z", newYearsSunday) == .soon && heading("2027-01-05T05:00:00.000Z", newYearsSunday) == .nextWeek,
              "Sunday 3 January: Monday is soon, Tuesday next week")
        check(heading("2026-12-28T12:00:00.000Z") == .soon && heading("2026-12-20T20:00:00.000Z") == .soon, "later or still this week: soon")
        // Over the holidays the change is daily: a start tomorrow, on a Monday, is next week; on Thursday, tomorrow is this week.
        let thursday = EpicFreeGames.date("2026-12-17T10:00:00.000Z")!
        check(heading("2026-12-18T16:00:00.000Z", thursday) == .soon, "tomorrow in the same week is only soon, with its date")
        check(heading("2026-12-24T16:00:00.000Z", thursday) == .nextWeek && heading("2026-12-21T00:30:00.000Z", thursday) == .nextWeek, "from Thursday: the coming Monday to Sunday are next week")
        check(heading("2026-12-22T16:00:00.000Z", thursday) == .nextWeek, "Tuesday after: next week")

        // The offer: the earliest, real only.
        let early = "2026-12-18T16:00:00.000Z", late = "2026-12-20T16:00:00.000Z"
        let json = feed([
            offer("Free Now", id: "n1", slug: "free-now", now: [thisWeek]),
            offer("Later One", id: "n3", slug: "later", discount: 1999, soon: [(late, "2026-12-31T16:00:00.000Z", 0)]),
            offer("Earlier One", id: "n2", slug: "earlier", discount: 1999, soon: [(early, "2026-12-26T16:00:00.000Z", 0)]),
        ])
        let deals = EpicFreeGames.deals(json, now: now, german: false)!
        check(deals.next.map(\.title) == ["Earlier One", "Later One"], "next ones by start: \(deals.next.map(\.title))")
        check(EpicFreeGames.upcomingCard(deals)?.title == "Earlier One", "several next: only the earliest gets a card")
        check(EpicFreeGames.upcomingCard(deals)?.page?.absoluteString == "https://store.epicgames.com/en-US/p/earlier", "its button goes to its page")
        check(EpicFreeGames.nextLine(deals, secondCardShown: false)?.title == "Earlier One", "no second card: the line stays")
        check(EpicFreeGames.nextLine(deals, secondCardShown: true) == nil, "second card shown: the line is gone")
        // A placeholder (no page) never gets a card, the line says "a surprise game".
        let mystery = feed([offer("Free Now", id: "n1", slug: "free-now", now: [thisWeek]),
                            offer("Mystery Game", id: "m1", slug: nil, discount: 1999, soon: [(early, "2026-12-31T16:00:00.000Z", 0)])])
        let surprise = EpicFreeGames.deals(mystery, now: now, german: false)!
        check(EpicFreeGames.upcomingCard(surprise) == nil, "a placeholder gets no card")
        check(EpicFreeGames.nextLine(surprise, secondCardShown: false)?.label == L10n.t("a surprise game"), "its line stays: \(String(describing: EpicFreeGames.nextLine(surprise, secondCardShown: false)?.label))")
        check(EpicFreeGames.upcomingCard(.init()) == nil, "nothing next: no card")
        // A placeholder first, a real one later: the earliest rules, so no card.
        let both = feed([offer("Free Now", id: "n1", slug: "free-now", now: [thisWeek]),
                         offer("Mystery Game", id: "m1", slug: nil, discount: 1999, soon: [(early, "2026-12-31T16:00:00.000Z", 0)]),
                         offer("Real Later", id: "r1", slug: "real", discount: 1999, soon: [(late, "2026-12-31T16:00:00.000Z", 0)])])
        check(EpicFreeGames.upcomingCard(EpicFreeGames.deals(both, now: now, german: false)!) == nil, "the earliest is a placeholder: the line, no card")
        // The real answer of 14.12.: the next one is a placeholder.
        if let data = try? Data(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("freeGamesPromotions-2026-12-14.json")),
           let real = (try? JSONSerialization.jsonObject(with: data)).flatMap({ EpicFreeGames.deals($0, now: now, german: true) }) {
            check(EpicFreeGames.upcomingCard(real) == nil && EpicFreeGames.nextLine(real, secondCardShown: false)?.label == L10n.t("a surprise game"), "real answer: the surprise stays a line")
        } else { check(false, "fixture not read") }

        // The date in the app's language.
        check(EpicFreeCard.day(EpicFreeGames.date("2026-12-24T16:00:00.000Z")!, german: true).hasPrefix("Donnerstag, 24. Dezember"), "German date: \(EpicFreeCard.day(EpicFreeGames.date("2026-12-24T16:00:00.000Z")!, german: true))")
        check(EpicFreeCard.day(EpicFreeGames.date("2026-12-24T16:00:00.000Z")!, german: false).contains("Thursday") , "English date")

        // The room: a threshold as a function of window and text size.
        func room(_ w: CGFloat, _ h: CGFloat, _ scale: CGFloat) -> Bool { EpicFreeLayout.showsSecond(window: CGSize(width: w, height: h), textScale: scale, gutter: 56) }
        check(room(1920, 1080, 1), "1920 × 1080: both")
        check(room(1920, 1080, TextLevels.larger) && room(1920, 1080, TextLevels.tv), "1080 with larger text and a TV's 1.35: both")
        check(!room(1920, 1080, TextLevels.tvLarger), "1080 at 1.6: one card")
        check(!room(1440, 900, 1), "1440 × 900: the title under the covers reaches the card's place, one card")
        check(room(1440, 1080, 1), "taller window: both")
        check(!room(1440, 700, 1) && !room(1920, 719, 1), "below the first card's own minimum: none")
        check(room(2560, 1440, TextLevels.tvLarger), "a big screen at 1.6: both")
        // The first card: by its room, not by a fixed height (23.12.: missing in every window, there in full screen).
        func first(_ w: CGFloat, _ h: CGFloat, _ scale: CGFloat = 1) -> Bool { EpicFreeLayout.showsFirst(window: CGSize(width: w, height: h), textScale: scale, gutter: 56) }
        check(first(1512, 707) && first(1512, 830), "a 14-inch MacBook, in a window and in full screen: the free game shows in both")
        check(first(1440, 748) && first(1920, 928, TextLevels.tv) && first(1920, 928, TextLevels.tvLarger), "a 13-inch MacBook in full screen, a TV with large text")
        check(!first(1512, 560) && !first(1100, 640), "a small window has no room: no card")
        check(EpicFreeLayout.firstWidth(window: CGSize(width: 1920, height: 928), gutter: 56) == EpicFreeLayout.width
              && EpicFreeLayout.firstWidth(window: CGSize(width: 1512, height: 707), gutter: 56) < EpicFreeLayout.width, "narrower only beside the arrow")
        check(EpicFreeLayout.stackHeight(textScale: 1.6) > EpicFreeLayout.stackHeight(textScale: 1), "taller with larger text")
        check(EpicFreeLayout.padIDs(second: true) == ["home.epicFree", "home.epicFree.next"] && EpicFreeLayout.padIDs(second: false) == ["home.epicFree"], "the pad's ids, first card first")
        check(EpicFreeModel.coverKey(.init(id: "ab-12_x", title: "t", page: nil, image: nil, start: now, end: now)) == "epicfree.ab12x_cover", "cover key")
    }

    static func reading() {
        let json = feed([
            offer("Free One", id: "a1", slug: "free-one", now: [thisWeek], soon: [nextWeek]).merging(["price": ["totalPrice": ["discountPrice": 0, "originalPrice": 1999]]]) { $1 },
            offer("Next One", id: "b2", slug: "next-one", discount: 1999, soon: [nextWeek]),
            offer("Sale", id: "c3", slug: "sale", discount: 999, now: [("2026-12-10T16:00:00.000Z", "2026-12-20T16:00:00.000Z", 50)]),
            offer("Always Free", id: "d4", slug: "always", original: 0, discount: 0, now: [thisWeek]),
            offer("Add-on", id: "e5", type: "DLC", slug: "dlc", now: [thisWeek]),
            offer("Mystery Game", id: "f6", slug: nil, now: [thisWeek]),
            offer("Old", id: "g7", slug: "old", now: [("2026-12-01T16:00:00.000Z", "2026-12-08T16:00:00.000Z", 0)]),
            offer("Far Off", id: "h8", slug: "far", discount: 1999, soon: [("2027-02-01T16:00:00.000Z", "2027-02-08T16:00:00.000Z", 0)]),
        ])
        guard let deals = EpicFreeGames.deals(json, now: now, german: false) else { return check(false, "feed not read") }
        check(deals.now.map(\.title) == ["Free One"], "only the real free game counts as now: \(deals.now.map(\.title))")
        check(deals.next.map(\.title) == ["Next One"], "soon: \(deals.next.map(\.title))")
        let first = deals.now.first
        check(first?.page?.absoluteString == "https://store.epicgames.com/en-US/p/free-one", "page: \(String(describing: first?.page))")
        check(first?.end == EpicFreeGames.date("2026-12-18T16:00:00.000Z"), "end date")
        check(first?.image?.lastPathComponent == "tall.jpg", "tall cover first")
        let german = EpicFreeGames.deals(json, now: now, german: true)
        check(german?.now.first?.page?.absoluteString == "https://store.epicgames.com/de/p/free-one", "German page")
        check(!(EpicFreeGames.deals(json, now: now)?.isEmpty ?? true), "default language works")
        // After the window the offer is gone.
        let later = EpicFreeGames.date("2026-12-18T16:00:00.000Z")!
        check(EpicFreeGames.deals(json, now: later, german: false)?.now.isEmpty == true, "ended offer is not shown")
        // A cover from a foreign host or without https isn't taken.
        let foreign = feed([offer("X", id: "x1", slug: "x", now: [thisWeek], image: "http://evil.example/a.jpg")])
        check(EpicFreeGames.deals(foreign, now: now, german: false)?.now.first?.image?.lastPathComponent == "wide.jpg", "foreign image refused, the next one is taken")
        let bundle = feed([offer("Pack", id: "p1", type: "BUNDLE", slug: "pack", now: [thisWeek])])
        check(EpicFreeGames.deals(bundle, now: now, german: false)?.now.first?.page?.path.contains("/bundles/") == true, "bundle path")
    }

    /// Epic's answer of 14.12.2026 (trimmed): both holiday offers are OTHERS with a list price of 0 and a 0 % window.
    static func realAnswer() {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("freeGamesPromotions-2026-12-14.json")
        guard let data = try? Data(contentsOf: file), let json = try? JSONSerialization.jsonObject(with: data) else { return check(false, "fixture not read") }
        let day = EpicFreeGames.date("2026-12-14T10:00:00.000Z")!
        guard let deals = EpicFreeGames.deals(json, now: day, german: true) else { return check(false, "real answer not read") }
        check(deals.now.map(\.title) == ["Skull and Bones Deluxe Edition"], "real: free now: \(deals.now.map(\.title))")
        check(deals.next.count == 1, "real: one next: \(deals.next.map(\.title))")
        let free = deals.now.first
        check(free?.end == EpicFreeGames.date("2026-12-17T16:00:00.000Z"), "real: free until 17.12. 16:00 UTC")
        check(free?.page?.absoluteString == "https://store.epicgames.com/de/p/skull-and-bones--deluxe-edition", "real: store page: \(String(describing: free?.page))")
        check(free?.image?.lastPathComponent.hasPrefix("EGST_StorePortrait") == true, "real: tall cover")
        let surprise = deals.next.first
        check(surprise?.page == nil && surprise?.label == L10n.t("a surprise game"), "real: the placeholder is a surprise game, no link: \(String(describing: surprise?.label))")
        check(surprise?.start == EpicFreeGames.date("2026-12-17T16:00:00.000Z"), "real: starts 17.12.")
        // The same answer a minute before the second window: still one next; after the first ends: the placeholder is free but has no page, so no card.
        check(EpicFreeGames.deals(json, now: EpicFreeGames.date("2026-12-17T16:00:00.000Z")!, german: true)?.now.isEmpty == true, "real: after the first window nothing is offered as a game")
        // Not a game, even as OTHERS: a DLC, and OTHERS outside `games`; a price of 0 outside `freegames`.
        var element = (((json as! [String: Any])["data"] as! [String: Any])["Catalog"] as! [String: Any])["searchStore"] as! [String: Any]
        var list = element["elements"] as! [[String: Any]]
        var other = list[1]
        other["id"] = "x"
        other["categories"] = [["path": "addons"]]
        var free0 = list[1]
        free0["id"] = "y"
        free0["categories"] = [["path": "games"]]
        var dlc = list[1]
        dlc["id"] = "z"
        dlc["offerType"] = "DLC"
        list = [other, free0, dlc]
        element["elements"] = list
        let odd: [String: Any] = ["data": ["Catalog": ["searchStore": element]]]
        check(EpicFreeGames.deals(odd, now: day, german: true)?.isEmpty == true, "OTHERS outside games, price 0 outside freegames, DLC: no offer")
    }

    static func wrong() {
        for (name, json) in [("nil", nil), ("string", "x"), ("empty", [:]), ("other", ["data": ["Catalog": 3]]),
                             ("no elements", ["data": ["Catalog": ["searchStore": [:]]]]), ("array", [1, 2])] as [(String, Any?)] {
            check(EpicFreeGames.deals(json, now: now) == nil, "\(name) gives no deals")
        }
        let odd = feed([["id": 5, "title": ["x"]], ["promotions": "no"], offer("Slug ..", id: "z", slug: "a/../b", now: [thisWeek])])
        check(EpicFreeGames.deals(odd, now: now, german: false)?.isEmpty == true, "odd elements are skipped")
        let badDates = feed([offer("D", id: "d", slug: "d", now: [("nope", "2026-12-18T16:00:00.000Z", 0)])])
        check(EpicFreeGames.deals(badDates, now: now, german: false)?.isEmpty == true, "bad date skipped")
    }

    /// The real feed's small deviations (entdecken.md 3.1): the answer is still read, nothing is thrown away.
    static func lenient() {
        var mystery = offer("Mystery Game", id: "m1", slug: nil, now: [thisWeek])
        mystery["promotions"] = NSNull()
        var noPromotions = offer("Plain", id: "m2", slug: "plain", discount: 1999)
        noPromotions.removeValue(forKey: "promotions")
        var noImages = offer("No Pictures", id: "m3", slug: "no-pictures", now: [thisWeek])
        noImages.removeValue(forKey: "keyImages")
        var noPage = offer("No Slug", id: "m4", slug: nil, now: [thisWeek])
        noPage["offerMappings"] = NSNull()
        var nullWindows = offer("Null Windows", id: "m5", slug: "nw")
        nullWindows["promotions"] = ["promotionalOffers": NSNull(), "upcomingPromotionalOffers": NSNull()]
        var decimals = offer("Decimals", id: "m6", slug: "decimals", now: [thisWeek])
        decimals["price"] = ["totalPrice": ["discountPrice": 0.0, "originalPrice": "1999"]]
        let json = feed([mystery, noPromotions, noImages, noPage, nullWindows, decimals,
                         offer("Free One", id: "a1", slug: "free-one", now: [thisWeek])])
        let deals = EpicFreeGames.deals(json, now: now, german: false)
        check(deals != nil, "placeholders and gaps don't void the answer")
        check(deals?.now.map(\.title).sorted() == ["Decimals", "Free One", "No Pictures"], "what is free is kept: \(String(describing: deals?.now.map(\.title)))")
        check(deals?.now.first { $0.title == "No Pictures" }?.image == nil, "no picture: an offer without a cover")
        // An element that isn't an object, a missing `errors` and a feed of only noise.
        var mixed = feed([offer("Free One", id: "a1", slug: "free-one", now: [thisWeek])])
        var data = mixed["data"] as! [String: Any]
        var catalog = data["Catalog"] as! [String: Any]
        var store = catalog["searchStore"] as! [String: Any]
        store["elements"] = [NSNull(), "x", 7] + (store["elements"] as! [Any])
        catalog["searchStore"] = store
        data["Catalog"] = catalog
        mixed["data"] = data
        mixed.removeValue(forKey: "errors")
        check(EpicFreeGames.deals(mixed, now: now, german: false)?.now.map(\.title) == ["Free One"], "a stray non-object element is skipped")
        check(EpicFreeGames.deals(feed([]), now: now)?.isEmpty == true, "an empty list is an answer: no offer, kept")
        // Decoded as the app does it, with JSON null in the text.
        let text = #"{"data":{"Catalog":{"searchStore":{"elements":[{"id":"q","title":"Q","offerType":"BASE_GAME","productSlug":"q","promotions":null,"price":{"totalPrice":{"discountPrice":0,"originalPrice":999}}}]}}},"errors":null}"#
        let parsed = try? JSONSerialization.jsonObject(with: Data(text.utf8))
        check(EpicFreeGames.deals(parsed, now: now, german: false)?.isEmpty == true, "promotions: null in real JSON: read, no offer")
    }

    static func logging() {
        let hour = 3600.0
        func skip(on: Bool = true, running: Bool = false, fetching: Bool = false, ago: Double? = nil) -> EpicFreeGames.Skip? {
            EpicFreeGames.skip(on: on, gameRunning: running, fetching: fetching, lastFetch: ago.map { now.addingTimeInterval(-$0) }, shown: nil, now: now)
        }
        check(skip(ago: nil) == nil && skip(ago: 7 * hour) == nil, "never asked or long ago: asks")
        check(skip(ago: 2 * hour) == .tooSoon, "2 h ago: too soon")
        check(skip(running: true) == .gameRunning && skip(on: false) == .switchedOff && skip(fetching: true) == .alreadyAsking, "the other reasons")
        check(skip(on: false, running: true) == .switchedOff, "the switch is named first")
        check(EpicFreeGames.logLine(.skipped(.gameRunning)) == "Epic free games: skipped, a game is running", "line: game running")
        check(EpicFreeGames.logLine(.skipped(.tooSoon)) == "Epic free games: skipped, asked less than 6 h ago", "line: too soon")
        check(EpicFreeGames.logLine(.asked(country: "DE", now: 1, next: 2)) == "Epic free games: asked (country DE), 1 free now, 2 next", "line: asked")
        check(EpicFreeGames.logLine(.status(503)) == "Epic free games: no answer, status 503", "line: status")
        check(EpicFreeGames.logLine(.failed("offline")) == "Epic free games: no answer, offline", "line: failed")
        check(EpicFreeGames.logLine(.notUnderstood).hasPrefix("Epic free games: answer not understood"), "line: not understood")
        check(EpicFreeGames.failureKind(URLError(.notConnectedToInternet)) == "offline" && EpicFreeGames.failureKind(URLError(.timedOut)) == "timed out"
              && EpicFreeGames.failureKind(NSError(domain: "x", code: 1)) == "failed", "kinds of failure, in words")
        check(EpicFreeGames.country(EpicFreeGames.request(region: "de", german: true)) == "DE", "the country from the request")
    }

    static func request() {
        let r = EpicFreeGames.request(region: "de", german: true)
        let url = r.url!.absoluteString
        check(url == "https://store-site-backend-static.ak.epicgames.com/freeGamesPromotions?locale=de-DE&country=DE&allowCountries=DE", "url: \(url)")
        check(r.httpMethod == "GET" && r.httpBody == nil, "plain GET")
        check(r.allHTTPHeaderFields?["Authorization"] == nil && r.httpShouldHandleCookies == false, "no sign-in, no cookies")
        check(r.timeoutInterval <= 10, "short timeout")
        check(EpicFreeGames.request(region: "x&y", german: false).url?.absoluteString.contains("country=US") == true, "odd region falls back")
    }

    static func refresh() {
        let hour = 3600.0
        check(EpicFreeGames.shouldFetch(lastFetch: nil, shown: nil, now: now), "first time asks")
        check(!EpicFreeGames.shouldFetch(lastFetch: now.addingTimeInterval(-2 * hour), shown: nil, now: now), "2 h ago: no")
        check(EpicFreeGames.shouldFetch(lastFetch: now.addingTimeInterval(-7 * hour), shown: nil, now: now), "7 h ago: yes")
        check(EpicFreeGames.shouldFetch(lastFetch: now.addingTimeInterval(1000), shown: nil, now: now), "clock back: asks")
        let ended = EpicFreeGames.Deals(now: [.init(id: "a", title: "A", page: URL(string: "https://store.epicgames.com/p/a")!, image: nil,
                                                    start: now.addingTimeInterval(-9 * 24 * hour), end: now.addingTimeInterval(-60))])
        check(EpicFreeGames.shouldFetch(lastFetch: now.addingTimeInterval(-2 * hour), shown: ended, now: now), "shown offer ended: asks")
        check(!EpicFreeGames.shouldFetch(lastFetch: now.addingTimeInterval(-600), shown: ended, now: now), "but not twice within the hour")
        // A restart at the change: nothing free is shown, and the answer on disk is not yet 6 h old.
        let empty = EpicFreeGames.Deals()
        check(EpicFreeGames.shouldFetch(lastFetch: now.addingTimeInterval(-2 * hour), shown: empty, now: now), "nothing free shown: asks after an hour")
        check(!EpicFreeGames.shouldFetch(lastFetch: now.addingTimeInterval(-600), shown: empty, now: now), "…but not twice within the hour")
        func offer(_ id: String, start: TimeInterval, end: TimeInterval) -> EpicFreeGames.Offer {
            .init(id: id, title: id, page: URL(string: "https://store.epicgames.com/p/\(id)")!, image: nil,
                  start: now.addingTimeInterval(start), end: now.addingTimeInterval(end))
        }
        let running = EpicFreeGames.Deals(now: [offer("a", start: -hour, end: 5 * hour)], next: [offer("b", start: -60, end: 7 * 24 * hour)])
        check(EpicFreeGames.shouldFetch(lastFetch: now.addingTimeInterval(-2 * hour), shown: running, now: now), "a shown next offer has begun: asks")
        let waiting = EpicFreeGames.Deals(now: [offer("a", start: -hour, end: 5 * hour)], next: [offer("b", start: hour, end: 7 * 24 * hour)])
        check(!EpicFreeGames.shouldFetch(lastFetch: now.addingTimeInterval(-2 * hour), shown: waiting, now: now), "everything still holds: no")

        // The clock at the time of drawing (`current`): no ask, no timer.
        let both = EpicFreeGames.Deals(now: [offer("a", start: -7 * 24 * hour, end: -60), offer("c", start: -hour, end: 3 * hour)],
                                       next: [offer("b", start: -30, end: 7 * 24 * hour), offer("d", start: 2 * hour, end: 8 * 24 * hour)])
        let shown = EpicFreeGames.current(both, now: now)
        check(shown.now.map(\.id) == ["c", "b"], "an ended offer is gone, one that started moves up (by its end): \(shown.now.map(\.id))")
        check(shown.next.map(\.id) == ["d"], "only what still lies ahead stays 'next': \(shown.next.map(\.id))")
        let over = EpicFreeGames.current(EpicFreeGames.Deals(now: [offer("a", start: -hour, end: -1)], next: [offer("b", start: -10, end: -5)]), now: now)
        check(over.now.isEmpty && over.next.isEmpty, "all over: nothing, no stale card")
        let placeholder = EpicFreeGames.Offer(id: "m", title: "Mystery", page: nil, image: nil, start: now.addingTimeInterval(-60), end: now.addingTimeInterval(hour))
        check(EpicFreeGames.current(.init(now: [], next: [placeholder]), now: now).now.isEmpty, "a started placeholder (no page) is no free game")
        check(EpicFreeGames.current(running, now: now.addingTimeInterval(-3 * hour)).now.map(\.id) == ["a"], "before: as read")
    }

    static func switchKey() {
        check(EpicFreeGames.isOn, "on by default")
        UserDefaults.standard.set(false, forKey: EpicFreeGames.switchKey)
        check(!EpicFreeGames.isOn, "switch turns it off")
        UserDefaults.standard.removeObject(forKey: EpicFreeGames.switchKey)
    }
}
