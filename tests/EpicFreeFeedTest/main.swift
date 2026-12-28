// One request for Epic's free games, whoever needs them (EpicFreeFeed): the card on Home (EpicFreeModel) and "Discover"
// (DiscoverSource.epic). Epic is a made-up one here, the offers have no pictures, and the home is a folder of the test's.
// tests/EpicFreeFeedTest/run.sh
import Foundation

/// Epic, as far as this goes: how often it was asked, and what it says.
final class Epic: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    private var body = Data()
    private var held = false

    var asked: Int { lock.withLock { count } }
    /// The next requests wait until this is false again.
    var holds: Bool { get { lock.withLock { held } } set { lock.withLock { held = newValue } } }
    func says(_ data: Data) { lock.withLock { body = data } }

    func answer() async throws -> Data {
        lock.withLock { count += 1 }
        while holds { try await Task.sleep(for: .milliseconds(5)) }
        return lock.withLock { body }
    }

    /// The tab's way to it.
    var client: DiscoverClient {
        DiscoverClient(gameRunning: { false }, transport: { request in
            (try await self.answer(), HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }, now: { Date() }, sleep: { _ in })
    }
}

@main
struct EpicFreeFeedTest {
    @MainActor static var failures = 0

    @MainActor static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static let germany = DiscoverRegion(country: "DE", currency: "EUR", german: true)

    /// A list with one game that is free from yesterday to tomorrow.
    static func list(_ title: String) -> Data {
        func day(_ days: Double) -> String { Date().addingTimeInterval(days * 86400).ISO8601Format(.iso8601.year().month().day().time(includingFractionalSeconds: true)) + "Z" }
        let window = ["promotionalOffers": [["startDate": day(-1), "endDate": day(1), "discountSetting": ["discountType": "PERCENTAGE", "discountPercentage": 0]] as [String: Any]]]
        let element: [String: Any] = ["title": title, "id": "id-\(title)", "namespace": "ns", "offerType": "BASE_GAME", "productSlug": "a-game", "keyImages": [],
                                      "price": ["totalPrice": ["discountPrice": 0, "originalPrice": 1999, "currencyCode": "EUR"]],
                                      "promotions": ["promotionalOffers": [window], "upcomingPromotionalOffers": []]]
        return try! JSONSerialization.data(withJSONObject: ["data": ["Catalog": ["searchStore": ["elements": [element]]]]])
    }

    static func file() -> URL { FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)/list.json") }

    @MainActor static func main() async {
        guard let real = getpwuid(getuid()).flatMap({ String(cString: $0.pointee.pw_dir) }), real != FileManager.default.homeDirectoryForCurrentUser.path else {
            print("✗ the run.sh didn't give the test a home of its own")
            exit(1)
        }
        TestDefaults.useWorkFolder()
        await once()
        await atOnce()
        await onlyALastingAnswer()
        await switchedOff()
        print(failures == 0 ? "✓ EpicFreeFeed" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }

    @MainActor static func tab(_ feed: EpicFreeFeed, _ epic: Epic) async -> [String]? {
        (try? await DiscoverSource.epic(feed).load(epic.client, germany))?.map(\.title)
    }

    @MainActor static func once() async {
        let epic = Epic(), kept = file()
        epic.says(list("Gift"))
        let feed = EpicFreeFeed(file: kept)
        let card = EpicFreeModel(feed: feed, ask: { _ in try await epic.answer() })
        await card.refresh(gameRunning: true)
        check(epic.asked == 0 && card.deals.now.isEmpty, "a game is running: not asked")
        await card.refresh(gameRunning: false)
        check(epic.asked == 1 && card.deals.now.map(\.title) == ["Gift"], "the card asks: \(epic.asked), \(card.deals.now.map(\.title))")
        let games = await tab(feed, epic)
        check(games == ["Gift"] && epic.asked == 1, "the tab has the card's answer, and asks nothing: \(games ?? []), \(epic.asked)")

        // The other way round, and after a restart: the answer is on the Mac.
        epic.says(list("Later"))
        let again = EpicFreeFeed(file: kept), second = EpicFreeModel(feed: again, ask: { _ in try await epic.answer() })
        check(await tab(again, epic) == ["Gift"] && epic.asked == 1, "kept over a restart")
        await second.refresh(gameRunning: true)
        check(second.deals.now.map(\.title) == ["Gift"] && epic.asked == 1, "the card shows what the tab has, also while a game runs")
        let fresh = EpicFreeFeed(file: file()), third = EpicFreeModel(feed: fresh, ask: { _ in try await epic.answer() })
        check(await tab(fresh, epic) == ["Later"] && epic.asked == 2, "the tab asks where nothing is kept")
        await third.refresh(gameRunning: false)
        check(third.deals.now.map(\.title) == ["Later"] && epic.asked == 2, "and the card then doesn't")

        // Hours later it's time again.
        try? FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(-EpicFreeGames.refreshEvery - 60)], ofItemAtPath: kept.path)
        // A new URL: the old one still knows the date it read before.
        check(await tab(EpicFreeFeed(file: URL(fileURLWithPath: kept.path)), epic) == ["Later"] && epic.asked == 3, "an old answer is asked for again")
    }

    @MainActor static func atOnce() async {
        let epic = Epic()
        epic.says(list("Gift"))
        epic.holds = true
        let feed = EpicFreeFeed(file: file()), card = EpicFreeModel(feed: feed, ask: { _ in try await epic.answer() })
        async let first: Void = card.refresh(gameRunning: false)
        while epic.asked == 0 { try? await Task.sleep(for: .milliseconds(5)) }
        async let second = tab(feed, epic)
        try? await Task.sleep(for: .milliseconds(60))
        epic.holds = false
        let games = await second
        await first
        check(epic.asked == 1 && games == ["Gift"] && card.deals.now.count == 1, "both at once: one request for the two, got \(epic.asked)")
    }

    @MainActor static func onlyALastingAnswer() async {
        let epic = Epic(), kept = file(), feed = EpicFreeFeed(file: kept)
        epic.says(Data("<html>".utf8))
        let page = await tab(feed, epic)
        check(page == nil && !FileManager.default.fileExists(atPath: kept.path), "a page instead of a list isn't kept")
        epic.says(Data(#"{"data":{}}"#.utf8))
        let other = await tab(feed, epic)
        check(other == nil && !FileManager.default.fileExists(atPath: kept.path), "nor something else")
        epic.says(list("Gift"))
        check(await tab(feed, epic) == ["Gift"], "and doesn't stand in the way of the next one")
    }

    @MainActor static func switchedOff() async {
        let epic = Epic(), feed = EpicFreeFeed(file: file())
        epic.says(list("Gift"))
        UserDefaults.standard.set(false, forKey: EpicFreeGames.switchKey)
        defer { UserDefaults.standard.removeObject(forKey: EpicFreeGames.switchKey) }
        check(await tab(feed, epic) == [] && epic.asked == 0, "the hidden switch is the tab's too")
    }
}
