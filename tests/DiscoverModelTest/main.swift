// Checks how "Discover" asks the stores: one request after the other per host, leaving a host alone that turns it down, lists
// kept for their time, nothing while a game runs or after the tab was left, and a store that fails taking nothing from the
// others. The stores here are made up, and so is the clock. tests/DiscoverModelTest/run.sh
import Foundation

/// A clock that only moves when told to, and the requests that were made by it.
final class World: @unchecked Sendable {
    private let lock = NSLock()
    private var clock = EpicFreeGames.date("2026-12-28T06:00:00Z")!
    private var log: [(host: String, at: Date)] = []
    private var answers: [String: (status: Int, body: String, headers: [String: String])] = [:]
    private var running = false
    private var waited: [TimeInterval] = []
    /// Waiting takes no time, so requests that come together are seen side by side.
    var frozen = false
    /// Called while a request waits for its turn.
    var onWait: (@Sendable () async -> Void)?
    /// Called with each request, before its answer.
    var onRequest: (@Sendable (String) async -> Void)?

    var now: Date { lock.withLock { clock } }
    var requests: [(host: String, at: Date)] { lock.withLock { log } }
    var waits: [TimeInterval] { lock.withLock { waited } }
    var gameRunning: Bool { get { lock.withLock { running } } set { lock.withLock { running = newValue } } }
    func pass(_ time: TimeInterval) { lock.withLock { clock += time } }
    func answer(_ host: String, _ status: Int = 200, _ body: String = "[]", _ headers: [String: String] = [:]) { lock.withLock { answers[host] = (status, body, headers) } }

    func client() -> DiscoverClient {
        DiscoverClient(gameRunning: { self.gameRunning }, transport: { request in
            let host = request.url!.host!
            self.lock.withLock { self.log.append((host, self.clock)) }
            await self.onRequest?(host)
            guard let answer = self.lock.withLock({ self.answers[host] }) else { throw URLError(.notConnectedToInternet) }
            return (Data(answer.body.utf8), HTTPURLResponse(url: request.url!, statusCode: answer.status, httpVersion: nil, headerFields: answer.headers)!)
        }, now: { self.now }, sleep: { time in
            self.lock.withLock { self.waited.append(time) }
            await self.onWait?()
            if !self.frozen { self.pass(time) }
        })
    }
}

@main
struct DiscoverModelTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static let germany = DiscoverRegion(country: "DE", currency: "EUR", german: true)

    static func main() async {
        TestDefaults.useWorkFolder()
        await spacing()
        await turnedDown()
        await gameRunning()
        await lifetimes()
        await steamInTwoSteps()
        await model()
        await leaving()
        print(failures == 0 ? "✓ DiscoverModel" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }

    static func ask(_ client: DiscoverClient, _ host: String) async -> DiscoverClient.Failure? {
        do {
            _ = try await client.json(URLRequest(url: URL(string: "https://\(host)/x")!))
            return nil
        } catch { return error as? DiscoverClient.Failure }
    }

    static func spacing() async {
        let world = World()
        world.answer("a.example")
        world.answer("b.example")
        world.frozen = true
        let client = world.client()
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<4 { group.addTask { _ = await ask(client, "a.example") } }
        }
        let turns = [1.0, 2, 3].map { $0 * DiscoverClient.spacing }
        check(world.requests.count == 4 && zip(world.waits.sorted(), turns).allSatisfy { abs($0 - $1) < 0.001 } && world.waits.count == 3, "four at once to one host line up: \(world.waits)")
        _ = await ask(client, "b.example")
        check(world.waits.count == 3, "another host doesn't wait for it")
        let plain = await { () async -> DiscoverClient.Failure? in
            do { _ = try await client.json(URLRequest(url: URL(string: "http://a.example/x")!)); return nil } catch { return error as? DiscoverClient.Failure }
        }()
        check(plain == .notUnderstood && world.requests.count == 5, "nothing goes out unencrypted")
    }

    static func turnedDown() async {
        let world = World()
        let client = world.client()
        world.answer("a.example", 429)
        world.answer("b.example")
        check(await ask(client, "a.example") == .tooMany, "429")
        check(await ask(client, "a.example") == .leftAlone && world.requests.count == 1, "then the host is left alone, without a request")
        check(await ask(client, "b.example") == nil, "the other one isn't")
        world.pass(DiscoverClient.firstPause + 1)
        check(await ask(client, "a.example") == .tooMany, "a minute later it's asked again")
        world.pass(DiscoverClient.firstPause + 1)
        check(await ask(client, "a.example") == .leftAlone, "and left alone for longer")
        world.pass(DiscoverClient.firstPause + 1)
        world.answer("a.example")
        check(await ask(client, "a.example") == nil, "until it answers")
        world.answer("a.example", 429)
        _ = await ask(client, "a.example")
        world.pass(DiscoverClient.firstPause + 1)
        check(await ask(client, "a.example") == .tooMany, "an answer starts the count over")

        // The store's own time to come back at goes first, as seconds or as a date.
        world.answer("c.example", 429, "", ["Retry-After": "600"])
        _ = await ask(client, "c.example")
        world.pass(599)
        check(await ask(client, "c.example") == .leftAlone, "Retry-After: 600")
        world.pass(2)
        check(await ask(client, "c.example") == .tooMany, "… and no longer")
        let now = EpicFreeGames.date("2026-12-28T06:00:00Z")!
        check(DiscoverClient.retryAfter("Mon, 28 Dec 2026 06:02:00 GMT", now: now) == 120 && DiscoverClient.retryAfter("Mon, 28 Dec 2026 05:00:00 GMT", now: now) == 0, "a date")
        check(DiscoverClient.retryAfter("soon", now: now) == nil && DiscoverClient.retryAfter("-5", now: now) == nil && DiscoverClient.retryAfter(nil, now: now) == nil, "none")
        check(DiscoverClient.retryAfter("999999999", now: now) == DiscoverClient.longestRetryAfter, "a day at most")

        // A browser check (Epic, 28.12.2026: 403 and a page): not tried again for an hour, in any way.
        world.answer("d.example", 403, "<html>")
        check(await ask(client, "d.example") == .turnedAway, "403")
        world.pass(DiscoverClient.pauseWhenTurnedAway - 1)
        let count = world.requests.count
        check(await ask(client, "d.example") == .leftAlone && world.requests.count == count, "left alone for an hour")
        world.answer("e.example", 200, "<html>")
        check(await ask(client, "e.example") == .notUnderstood, "a page instead of an answer")
        world.answer("e.example", 500)
        check(await ask(client, "e.example") == .status(500), "500")
        world.answer("e.example", 503)
        check(await ask(client, "e.example") == .status(503), "503")
        world.answer("e.example", 503, "", ["Retry-After": "60"])
        check(await ask(client, "e.example") == .tooMany, "503 with a time to come back at")
        check(await ask(client, "e.example") == .leftAlone, "… which is waited for")
        check(await ask(client, "nowhere.example") == .noAnswer("offline"), "offline")
    }

    static func gameRunning() async {
        let world = World()
        world.answer("a.example")
        world.gameRunning = true
        let client = world.client()
        check(await ask(client, "a.example") == .gameRunning && world.requests.isEmpty, "nothing is asked while a game runs")
        world.gameRunning = false
        check(await ask(client, "a.example") == nil && world.requests.count == 1, "over")
        // One that starts while a request waits for its turn.
        world.onWait = { world.gameRunning = true }
        check(await ask(client, "a.example") == .gameRunning && world.waits.count == 1 && world.requests.count == 1, "the one in line isn't sent any more")
        // The same for a host that meanwhile turns the request before it down.
        world.gameRunning = false
        world.onWait = nil
        world.pass(60)
        world.answer("a.example", 429)
        let gate = Gate()
        world.onRequest = { _ in await gate.wait() }
        let first = Task { await ask(client, "a.example") }
        for _ in 0..<500 where world.requests.count < 2 { try? await Task.sleep(for: .milliseconds(4)) }
        world.onWait = {
            await gate.open()
            _ = await first.value
        }
        check(await ask(client, "a.example") == .leftAlone && world.requests.count == 2, "nor is one behind a request that was turned down")
        check(await first.value == .tooMany, "… which was")
    }

    // MARK: - Lists

    static func entry(_ id: GameID, _ title: String, sale: Date? = nil) -> DiscoverEntry {
        DiscoverEntry(gameID: id, title: title, page: URL(string: "https://www.gog.com/de/game/x")!,
                      price: .init(cents: 500, currency: "EUR", before: 1000, discount: 50), saleEnds: sale, mac: .init(listed: false))
    }

    /// A store whose list is what its host answers: "[1, 2]" for games 1 and 2.
    static func source(_ provider: Provider, _ host: String, row: DiscoverRow = .deals, lifetime: TimeInterval = 7200, sale: Date? = nil) -> DiscoverSource {
        .init(row: row, provider: provider, lifetime: lifetime) { client, _ in
            guard let ids = try await client.json(URLRequest(url: URL(string: "https://\(host)/x")!)) as? [Int] else { throw DiscoverClient.Failure.notUnderstood }
            return ids.map { entry(GameID(provider: provider, id: String($0)), "Game \($0)", sale: sale) }
        }
    }

    static func cache() -> DiscoverCache { .init(folder: TestDefaults.folder.appendingPathComponent(UUID().uuidString)) }

    static func lifetimes() async {
        let world = World(), cache = cache()
        world.answer("a.example", 200, "[1, 2]")
        let lines = Lines()
        let deals = source(.steam, "a.example")
        var loader = DiscoverLoader(client: world.client(), cache: cache, note: { lines.add($0) })
        func answer(_ source: DiscoverSource) async -> DiscoverLoader.Answer { (try? await loader.answer(source, germany)) ?? .init() }
        let asked = world.now
        check(await answer(deals).entries.count == 2, "asked")
        world.pass(3600)
        check(await answer(deals).entries.count == 2 && world.requests.count == 1, "kept while it's good")
        loader = DiscoverLoader(client: world.client(), cache: cache, note: { lines.add($0) })
        check(await answer(deals).asked == asked && world.requests.count == 1, "also after a restart")
        check(await (try? loader.answer(deals, .init(country: "AT", currency: "EUR", german: true)))?.entries.count == 2 && world.requests.count == 2, "another country has another list")
        world.pass(3700)
        world.answer("a.example", 200, "[3]")
        check(await answer(deals).entries.map(\.title) == ["Game 3"] && world.requests.count == 3, "asked again after its time")

        // The store is gone: the old list stands in for a day, and the store isn't bothered on every visit.
        world.pass(7300)
        world.answer("a.example", 500)
        var old = await answer(deals)
        check(old.entries.map(\.title) == ["Game 3"] && old.failure == .status(500), "the old list, and why")
        _ = await answer(deals)
        check(world.requests.count == 4, "not asked again right away")
        world.pass(DiscoverLoader.afterFailure + 1)
        _ = await answer(deals)
        check(world.requests.count == 5, "two minutes later it is")
        world.pass(24 * 3600)
        old = await answer(deals)
        check(old.entries.isEmpty && old.asked == nil && old.failure == .status(500), "after a day nothing stands in: prices have moved on")

        // A sale that ends meanwhile.
        let ending = source(.gog, "b.example", lifetime: 6 * 3600, sale: world.now.addingTimeInterval(1800))
        world.answer("b.example", 200, "[7]")
        check(await answer(ending).entries.count == 1, "on sale")
        world.pass(1801)
        let count = world.requests.count
        check(await answer(ending).entries.isEmpty && world.requests.count == count, "over: gone from the kept list, without asking")
        world.pass(1800)
        _ = await answer(ending)
        check(world.requests.count == count + 1, "after an hour the store has something new")
        // Nothing on sale is an answer too.
        let nothing = source(.epic, "c.example")
        world.answer("c.example", 200, "[]")
        _ = await answer(nothing)
        let empty = await answer(nothing)
        check(empty.entries.isEmpty && empty.failure == nil && world.requests.filter { $0.host == "c.example" }.count == 1, "an empty list is kept as well")
        // A clock that was put back.
        check(DiscoverLoader.needsAsking(.init(asked: world.now.addingTimeInterval(60), entries: []), lifetime: 7200, now: world.now), "a list from the future is asked anew")
        // After a game the store is asked at once: it did nothing wrong.
        world.gameRunning = true
        let fresh = source(.gog, "b.example", row: .new)
        check(await answer(fresh).failure == .gameRunning, "a game is running")
        world.gameRunning = false
        check(await answer(fresh).failure == nil, "and over")
        let odd = DiscoverSource(row: .new, provider: .epic, lifetime: 60) { _, _ in throw CocoaError(.coderInvalidValue) }
        check(await answer(odd).failure == .notUnderstood, "any other error is a failure too, so a row never waits for good")
        check(lines.all.contains("Discover: deals, Steam: 2 games") && lines.all.contains("Discover: deals, Steam: no answer, status 500"), "a line in the log for each: \(lines.all)")
    }

    final class Lines: @unchecked Sendable {
        private let lock = NSLock()
        private var lines: [String] = []
        func add(_ line: String) { lock.withLock { lines.append(line) } }
        var all: [String] { lock.withLock { lines } }
    }

    /// Steam's list, then one request for all of it, in the list's order.
    static func steamInTwoSteps() async {
        let world = World()
        func logo(_ id: Int) -> String { #"{"name":"x","logo":"https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/\#(id)/a/capsule_sm_120.jpg"}"# }
        func item(_ id: Int) -> String { #"{"appid":\#(id),"success":1,"type":0,"name":"Game \#(id)","platforms":{"windows":true}}"# }
        world.answer("store.steampowered.com", 200, #"{"items":[\#(logo(30)),\#(logo(10)),\#(logo(30)),\#(logo(20)),\#(logo(40))]}"#)
        world.answer("api.steampowered.com", 200, #"{"response":{"store_items":[\#(item(10)),\#(item(20)),\#(item(30))]}}"#)
        let games = try? await DiscoverSteam.listed(.deals, world.client(), germany)
        check(games?.map(\.title) == ["Game 30", "Game 10", "Game 20"], "the list's order, one it says nothing of is left out: \(games?.map(\.title) ?? [])")
        check(world.requests.map(\.host) == ["store.steampowered.com", "api.steampowered.com"], "two requests")
        world.answer("store.steampowered.com", 200, #"{"items":[]}"#)
        check(await (try? DiscoverSteam.listed(.deals, world.client(), germany))?.isEmpty == true && world.requests.count == 3, "nothing listed, nothing to ask for")
        world.answer("store.steampowered.com", 200, #"{"success":2}"#)
        do {
            _ = try await DiscoverSteam.listed(.deals, world.client(), germany)
            check(false, "an answer without a list is a failure")
        } catch { check(error as? DiscoverClient.Failure == .notUnderstood, "… that isn't understood") }
    }

    // MARK: - The rows

    @MainActor
    static func settled(_ model: DiscoverModel) async {
        for _ in 0..<500 where !(model.rows.count == DiscoverRow.allCases.count && !model.rows.values.contains { $0.asking }) { try? await Task.sleep(for: .milliseconds(4)) }
    }

    @MainActor
    static func model(_ world: World, _ sources: [DiscoverSource], cache kept: DiscoverCache? = nil) -> DiscoverModel {
        // Game 1 is tested on a Mac, the others aren't.
        let profile = try! JSONDecoder().decode(GameProfile.self, from: Data(#"{"source": "mac"}"#.utf8))
        return DiscoverModel(loader: DiscoverLoader(client: world.client(), cache: kept ?? cache(), note: { _ in }), sources: sources, region: { germany },
                             facts: { _ in DiscoverFacts(profiles: [1: profile]) }, now: { world.now })
    }

    @MainActor
    static func model() async {
        let world = World()
        world.answer("steam.example", 200, "[1, 2]")
        world.answer("gog.example", 500)
        world.answer("new.example", 429)
        world.answer("free.example", 200, "[]")
        let all = [source(.steam, "steam.example"), source(.gog, "gog.example"), source(.steam, "new.example", row: .new), source(.epic, "free.example", row: .freeToKeep),
                   source(.steam, "gone.example", row: .popular), source(.gog, "gone.example", row: .popular)]
        let model = model(world, all)
        check(model.rows.isEmpty && world.requests.isEmpty, "nothing is asked before the tab opens")
        model.open()
        await settled(model)
        check(model.rows[.deals]?.state == .loaded && model.cards(.deals).map(\.id) == [.steam(1), .steam(2)], "Steam's are there")
        check(model.rows[.deals]?.failures == [.gog: .status(500)], "GOG's failed, and only GOG's")
        check(model.rows[.new]?.state == .unreachable && model.rows[.new]?.failures[.steam] == .tooMany, "a row nobody answered for")
        check(model.rows[.freeToKeep]?.state == .empty, "a row with nothing in it")
        check(model.rows[.popular]?.state == .unreachable && model.rows[.popular]?.failures.count == 2, "both stores gone")
        model.onlyRunning = true
        check(model.cards(.deals).map(\.id) == [.steam(1)], "\"runs on my Mac\"")
        model.onlyRunning = false
        model.sort = .runsBest
        check(model.cards(.deals).map(\.id) == [.steam(1), .steam(2)], "sorted")
        check(model.cards(.new).isEmpty, "nothing to show there")

        // A game runs: what's kept shows, a row without anything says why.
        let playing = World()
        playing.gameRunning = true
        let paused = Self.model(playing, all)
        paused.open()
        await settled(paused)
        check(paused.rows[.deals]?.state == .gameRunning && playing.requests.isEmpty, "a game is running, and nothing was asked")
        playing.gameRunning = false
        playing.answer("steam.example", 200, "[1]")
        paused.open()
        await settled(paused)
        check(paused.rows[.deals]?.state == .loaded, "opened again after the game")

        // A sale that ends while the tab is open goes from the screen, without anyone asking.
        let ending = World()
        ending.answer("steam.example", 200, "[1]")
        let open = Self.model(ending, [source(.steam, "steam.example", sale: ending.now.addingTimeInterval(60))])
        open.open()
        for _ in 0..<500 where open.rows[.deals]?.asking != false { try? await Task.sleep(for: .milliseconds(4)) }
        check(open.cards(.deals).count == 1, "on sale")
        ending.pass(61)
        check(open.cards(.deals).isEmpty && ending.requests.count == 1, "over")
    }

    /// Leaving the tab in the middle of it.
    @MainActor
    static func leaving() async {
        let world = World(), gate = Gate()
        world.answer("steam.example", 200, "[1]")
        world.answer("gog.example", 200, "[2]")
        world.onRequest = { host in if host == "gog.example" { await gate.wait() } }
        let model = model(world, [source(.steam, "steam.example"), source(.gog, "gog.example"), source(.gog, "gog.example", row: .new)])
        model.open()
        for _ in 0..<500 where model.rows[.deals]?.state != .loaded { try? await Task.sleep(for: .milliseconds(4)) }
        check(model.cards(.deals).map(\.id) == [.steam(1)] && model.rows[.deals]?.asking == true, "Steam's part shows while GOG is still being asked")
        let count = world.requests.count
        model.close()
        check(model.rows[.deals]?.state == .loaded && model.rows[.deals]?.asking == false && model.rows[.new]?.state == .idle, "left: what's there stays")
        await gate.open()
        try? await Task.sleep(for: .milliseconds(60))
        check(model.cards(.deals).map(\.id) == [.steam(1)] && world.requests.count == count, "nothing more is asked or shown")
        world.onRequest = nil
        model.open()
        for _ in 0..<500 where model.rows[.deals]?.asking != false || model.rows[.new]?.asking != false { try? await Task.sleep(for: .milliseconds(4)) }
        check(model.cards(.deals).map(\.id) == [.steam(1), .gog("2")], "opened again: all of it")
    }

    actor Gate {
        private var isOpen = false
        private var waiting: [CheckedContinuation<Void, Never>] = []
        func wait() async { if !isOpen { await withCheckedContinuation { waiting.append($0) } } }
        func open() {
            isOpen = true
            for one in waiting { one.resume() }
            waiting = []
        }
    }
}
