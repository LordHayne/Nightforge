// Checks the Epic store search without asking Epic: the answer's reading (an answer made here, in the shape Rare's
// and epicstore_api's code describe), the store link, what happens when the answer is wrong, the sign-in token's
// validity, the request's form, the switch, and the GeForce Now id found by title. No network.
import Foundation

@main
struct EpicSearchTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func main() async {
        TestDefaults.useWorkFolder()
        reading()
        links()
        fallback()
        token()
        request()
        await switchOff()
        owned()
        geforceNow()
        print(failures == 0 ? "✓ EpicSearch" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }

    static func element(_ title: String, id: String = "abc123", type: String = "BASE_GAME", slug: String? = "borderlands-3",
                        price: [String: Any]? = ["discountPrice": 5999, "fmtPrice": ["discountPrice": "59,99 €"]]) -> [String: Any] {
        var element: [String: Any] = [
            "title": title, "id": id, "namespace": "catnip", "offerType": type,
            "keyImages": [["type": "OfferImageWide", "url": "https://cdn1.epicgames.com/wide.jpg"],
                          ["type": "Thumbnail", "url": "https://cdn1.epicgames.com/thumb.jpg"],
                          ["type": "OfferImageTall", "url": "https://cdn1.epicgames.com/tall.jpg"]],
            "price": ["totalPrice": price as Any],
        ]
        if let slug { element["offerMappings"] = [["pageSlug": slug]] }
        return element
    }

    static func answer(_ elements: [[String: Any]], errors: Bool = false) -> [String: Any] {
        var json: [String: Any] = ["data": ["Catalog": ["searchStore": ["elements": elements, "paging": ["count": elements.count, "total": 9]]]]]
        if errors { json["errors"] = [["message": "CatalogOffer/offerMappings: Failed", "extensions": ["code": 1004]]] }
        return json
    }

    static func reading() {
        let json = answer([element("Borderlands 3"), element("Borderlands 3 Super Deluxe", id: "def456", type: "EDITION"),
                           element("Season Pass", id: "dlc1", type: "DLC"), element("Unrelated Thing", id: "zzz")], errors: true)
        let hits = EpicSearch.hits(json, term: "borderlands", german: true)
        check(hits?.map(\.name) == ["Borderlands 3", "Borderlands 3 Super Deluxe"], "games and editions in, DLC and unrelated out: \(String(describing: hits?.map(\.name)))")
        let first = hits?.first
        check(first?.gameID == .epic("abc123"), "the offer ID is the game's ID here")
        check(first?.price == "59,99 €", "price as Epic formats it")
        check(first?.art?.cover?.lastPathComponent == "tall.jpg" && first?.art?.hero?.lastPathComponent == "wide.jpg", "tall image is the cover, wide the hero")
        check(first?.page?.absoluteString == "https://store.epicgames.com/de/p/borderlands-3", "the page: \(String(describing: first?.page))")
        check(EpicSearch.hits(answer([element("Fall Guys", price: ["discountPrice": 0, "originalPrice": 0])]), term: "fall", german: false)?.first?.price == L10n.t("Free"), "free")
        check(EpicSearch.hits(answer([element("Fall Guys", price: nil)]), term: "fall", german: false)?.first?.price == nil, "no price, no text")
        var thumb = element("Cover Test")
        thumb["keyImages"] = [["type": "Thumbnail", "url": "https://cdn1.epicgames.com/thumb.jpg"], ["type": "OfferImageTall", "url": "http://insecure/x.jpg"]]
        check(EpicSearch.hits(answer([thumb]), term: "cover", german: false)?.first?.art?.cover?.lastPathComponent == "thumb.jpg", "a cover over http isn't taken; the next kind is")
        check(EpicSearch.hits(answer([element("Evil", id: "../x")]), term: "evil", german: false)?.isEmpty == true, "an ID that isn't plain stays out")
    }

    static func links() {
        func page(_ element: [String: Any], german: Bool = false) -> String? { EpicSearch.page(element, german: german)?.absoluteString }
        var viaNamespace = element("A", slug: nil)
        viaNamespace["catalogNs"] = ["mappings": [["pageSlug": "ns-slug", "pageType": "productHome"]]]
        check(page(viaNamespace) == "https://store.epicgames.com/en-US/p/ns-slug", "the namespace's slug when the offer has none")
        var viaProduct = element("A", slug: nil)
        viaProduct["productSlug"] = "old-game/home"
        check(page(viaProduct) == "https://store.epicgames.com/en-US/p/old-game/home", "productSlug last")
        var both = viaNamespace
        both["offerMappings"] = [["pageSlug": "offer-slug"]]
        check(page(both) == "https://store.epicgames.com/en-US/p/offer-slug", "the offer's slug first")
        check(page(element("B", type: "BUNDLE"), german: true) == "https://store.epicgames.com/de/bundles/borderlands-3", "a bundle's path")
        check(page(element("C", slug: nil)) == nil, "no slug, no hit")
        check(page(element("D", slug: "x?y=1")) == nil && page(element("D", slug: "../admin")) == nil && page(element("D", slug: "a b")) == nil, "a slug is a path, nothing else")
        check(EpicSearch.hits(answer([element("C", slug: nil)]), term: "c", german: false)?.isEmpty == true, "a game without a page isn't shown")
    }

    static func fallback() {
        check(EpicSearch.hits(nil, term: "x") == nil, "no answer: nil")
        check(EpicSearch.hits(["errors": [["extensions": ["code": 1004]]]], term: "x") == nil, "errors without data: nil")
        check(EpicSearch.hits(["data": ["Catalog": NSNull()]], term: "x") == nil, "null catalog: nil")
        check(EpicSearch.hits("<html>403</html>", term: "x") == nil, "a page that isn't JSON")
        check(EpicSearch.hits(answer([]), term: "x")?.isEmpty == true, "an empty list is an answer that has no hits")
        check(EpicSearch.hits(answer([element("Borderlands 3")], errors: true), term: "borderlands", german: false)?.count == 1, "1004 next to data is noise")
    }

    static func token() {
        let now = ISO8601DateFormatter().date(from: "2026-12-12T10:00:00Z")!
        func user(_ expires: String?, token: String? = "tok") -> Data {
            var json: [String: Any] = ["displayName": "x"]
            if let expires { json["expires_at"] = expires }
            if let token { json["access_token"] = token }
            return try! JSONSerialization.data(withJSONObject: json)
        }
        check(EpicSearch.token(fromUserJSON: user("2026-12-12T12:00:00.000Z"), now: now) == "tok", "valid with fractions")
        check(EpicSearch.token(fromUserJSON: user("2026-12-12T12:00:00Z"), now: now) == "tok", "valid without fractions")
        check(EpicSearch.token(fromUserJSON: user("2026-12-12T09:00:00.000Z"), now: now) == nil, "run out")
        check(EpicSearch.token(fromUserJSON: user("2026-12-12T10:00:30.000Z"), now: now) == nil, "about to run out: not used")
        check(EpicSearch.token(fromUserJSON: user(nil), now: now) == nil && EpicSearch.token(fromUserJSON: user("soon"), now: now) == nil, "no or unreadable date")
        check(EpicSearch.token(fromUserJSON: user("2026-12-12T12:00:00.000Z", token: nil), now: now) == nil, "no token")
        check(EpicSearch.token(fromUserJSON: Data("nope".utf8), now: now) == nil, "not JSON")
    }

    static func request() {
        let signed = EpicSearch.request("Skull & Bones", token: "tok", region: "DE", german: true)
        check(signed.url?.absoluteString == "https://launcher.store.epicgames.com/graphql" && signed.httpMethod == "POST", "host and method")
        check(signed.value(forHTTPHeaderField: "User-Agent") == "EpicGamesLauncher/14.0.8-22004686+++Portal+Release-Live", "legendary's store user agent")
        check(signed.value(forHTTPHeaderField: "Authorization") == "bearer tok", "the token goes along")
        check(EpicSearch.request("x", token: nil).value(forHTTPHeaderField: "Authorization") == nil, "no token, no header")
        let body = (try? JSONSerialization.jsonObject(with: signed.httpBody ?? Data())) as? [String: Any]
        let variables = body?["variables"] as? [String: Any]
        check(variables?["keywords"] as? String == "Skull & Bones" && variables?["country"] as? String == "DE" && variables?["locale"] as? String == "de-DE", "term, country, locale")
        check(variables?["category"] as? String == "games/edition/base|bundles/games", "category")
        check((body?["query"] as? String)?.contains("searchStore(") == true, "the query")
        check(String(data: signed.httpBody ?? Data(), encoding: .utf8)?.contains("tok") == false, "the token isn't in the body")
        check(signed.timeoutInterval == 8, "8 seconds")
    }

    static func switchOff() async {
        check(EpicSearch.switchKey == "epicStoreSearch" && !EpicSearch.isOn, "off unless set")
        let hits = await EpicSearch.shared.search("borderlands")
        check(hits.isEmpty, "switched off: no hits, no request")
    }

    /// What the player has at Epic is found through its title (the offer ID isn't legendary's app name).
    static func owned() {
        let hit = EpicSearch.hits(answer([element("Borderlands 3")]), term: "borderlands", german: false)![0]
        var mine = StoreHits.game(StoreHit(gameID: .epic("Catnip"), name: "Borderlands® 3"), info: nil, blocks: [:])
        mine.install = .installed
        check(OwnedGames([mine]).game(of: StoreHits.game(hit, info: nil, blocks: [:])) == .epic("Catnip"), "a hit the player has already is theirs, by title")
        check(OwnedGames([]).game(of: StoreHits.game(hit, info: nil, blocks: [:])) == nil, "not theirs without the game")
        let cards = StoreHits.cards([.epic: [StoreHits.game(hit, info: nil, blocks: [:])], .gog: [StoreHits.game(StoreHit(gameID: .gog("1"), name: "Borderlands 3"), info: nil, blocks: [:])]], term: "borderlands")
        check(cards.count == 1 && cards[0].entries.count == 2, "Epic's and GOG's copy are one card")
    }

    static func geforceNow() {
        let list: [(name: String, geforceNow: String)] = [("Skull and Bones", "gfn-1"), ("Other Game", "gfn-2")]
        check(GeforceNowTitles.id(for: "SKULL AND BONES™", in: list) == "gfn-1", "™ and capitals don't matter")
        check(GeforceNowTitles.id(for: "Skull  and   Bones®", in: list) == "gfn-1", "spaces and ®")
        check(GeforceNowTitles.id(for: "Skull & Bones", in: list) == "gfn-1", "& is and")
        check(GeforceNowTitles.id(for: "Skull and Bones: Premium Edition", in: list) == nil, "another edition is another title")
        check(GeforceNowTitles.id(for: "Skull", in: list) == nil && GeforceNowTitles.id(for: "™", in: list) == nil, "no part-title, no marks only")
        let twice = list + [("skull and bones", "gfn-3")]
        check(GeforceNowTitles.id(for: "Skull and Bones", in: twice) == nil, "two with the same title: no button")
        check(GeforceNowTitles.id(for: "Skull and Bones", in: []) == nil, "no profiles")
        check(GeforceNowTitles.key("Baldur’s Gate") == GeforceNowTitles.key("Baldur's  Gate™"), "apostrophes join")
        let block = AntiCheatBlock.other(.ubisoftConnect, geforceNow: GeforceNowTitles.id(for: "SKULL AND BONES™", in: list))
        check(block.geforceNowURL?.absoluteString.contains("game-id=gfn-1") == true, "the block gets its link")
    }
}
