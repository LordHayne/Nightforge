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
        wrong()
        request()
        refresh()
        switchKey()
        print(failures == 0 ? "✓ EpicFreeGames" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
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
        check(first?.page.absoluteString == "https://store.epicgames.com/en-US/p/free-one", "page: \(String(describing: first?.page))")
        check(first?.end == EpicFreeGames.date("2026-12-18T16:00:00.000Z"), "end date")
        check(first?.image?.lastPathComponent == "tall.jpg", "tall cover first")
        let german = EpicFreeGames.deals(json, now: now, german: true)
        check(german?.now.first?.page.absoluteString == "https://store.epicgames.com/de/p/free-one", "German page")
        check(!(EpicFreeGames.deals(json, now: now)?.isEmpty ?? true), "default language works")
        // After the window the offer is gone.
        let later = EpicFreeGames.date("2026-12-18T16:00:00.000Z")!
        check(EpicFreeGames.deals(json, now: later, german: false)?.now.isEmpty == true, "ended offer is not shown")
        // A cover from a foreign host or without https isn't taken.
        let foreign = feed([offer("X", id: "x1", slug: "x", now: [thisWeek], image: "http://evil.example/a.jpg")])
        check(EpicFreeGames.deals(foreign, now: now, german: false)?.now.first?.image?.lastPathComponent == "wide.jpg", "foreign image refused, the next one is taken")
        let bundle = feed([offer("Pack", id: "p1", type: "BUNDLE", slug: "pack", now: [thisWeek])])
        check(EpicFreeGames.deals(bundle, now: now, german: false)?.now.first?.page.path.contains("/bundles/") == true, "bundle path")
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
    }

    static func switchKey() {
        check(EpicFreeGames.isOn, "on by default")
        UserDefaults.standard.set(false, forKey: EpicFreeGames.switchKey)
        check(!EpicFreeGames.isOn, "switch turns it off")
        UserDefaults.standard.removeObject(forKey: EpicFreeGames.switchKey)
    }
}
