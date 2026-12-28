// "Discover" in the real LibraryModel (made-up Mac, ModelWorld) with made-up stores and a made-up clock: L1 and R1 through the
// three sections, the way into a shelf and a game's page and back, the filter, the player's own games, what happens while a
// game runs or no store answers, when the stores are asked at all, and that the page and its line of hints follow the lists.
// Nothing leaves the test: the stores' answers come from `Stores`. tests/DiscoverTabTest/run.sh
import AppKit
import Foundation
import SwiftUI

@MainActor var failures = 0
@MainActor func check(_ condition: @autoclosure () -> Bool, _ message: @autoclosure () -> String) {
    if !condition() {
        failures += 1
        print("✗ \(message())")
    }
}

func pause(_ ms: Int) async { try? await Task.sleep(for: .milliseconds(ms)) }

/// The stores: what each has per row, how often they were asked, and whether they answer.
final class Stores: @unchecked Sendable {
    private let lock = NSLock()
    private var lists: [String: [DiscoverEntry]] = [:]
    private var count = 0
    private var silent = Set<Provider>()
    private var running = false
    private var clock = EpicFreeGames.date("2026-12-28T09:00:00Z")!
    private var held = false

    var asked: Int { lock.withLock { count } }
    var now: Date { lock.withLock { clock } }
    var gameRunning: Bool { get { lock.withLock { running } } set { lock.withLock { running = newValue } } }
    var away: Set<Provider> { get { lock.withLock { silent } } set { lock.withLock { silent = newValue } } }
    /// No answer comes until this is false again.
    var holds: Bool { get { lock.withLock { held } } set { lock.withLock { held = newValue } } }
    func pass(_ time: TimeInterval) { lock.withLock { clock += time } }
    func has(_ row: DiscoverRow, _ provider: Provider, _ entries: [DiscoverEntry]) { lock.withLock { lists[row.rawValue + provider.rawValue] = entries } }

    var sources: [DiscoverSource] {
        DiscoverSource.all.map { source in
            DiscoverSource(row: source.row, provider: source.provider, lifetime: source.lifetime) { client, _ in
                _ = try await client.json(URLRequest(url: URL(string: "https://\(source.provider.rawValue.lowercased()).example/\(source.row.rawValue)")!))
                return self.lock.withLock { self.lists[source.row.rawValue + source.provider.rawValue] ?? [] }
            }
        }
    }

    @MainActor func model(_ folder: URL) -> DiscoverModel {
        let client = DiscoverClient(gameRunning: { self.gameRunning }, transport: { request in
            let store = Provider.allCases.first { request.url!.host()!.hasPrefix($0.rawValue.lowercased() + ".") }!
            self.lock.withLock { self.count += 1 }
            while self.holds { try await Task.sleep(for: .milliseconds(5)) }
            if self.away.contains(store) { throw URLError(.notConnectedToInternet) }
            return (Data("[]".utf8), HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }, now: { self.now }, sleep: { _ in })
        return DiscoverModel(loader: DiscoverLoader(client: client, cache: .init(folder: folder), note: { _ in }), sources: sources,
                             region: { .init(country: "DE", currency: "EUR", german: true) }, facts: { _ in
            var facts = DiscoverFacts()
            facts.macOS = OperatingSystemVersion(majorVersion: 27, minorVersion: 0, patchVersion: 0)
            return facts
        }, now: { self.now })
    }
}

/// A game in a store. `mac`: it runs here (a Mac version for macOS 12), else nobody has tested it.
func game(_ id: Int, _ title: String, store: Provider = .steam, mac: Bool = true, cents: Int = 1999, discount: Int = 0, free: Date? = nil) -> DiscoverEntry {
    var entry = DiscoverEntry(gameID: GameID(provider: store, id: String(id)), title: title, page: URL(string: "https://\(store.rawValue.lowercased()).example/app/\(id)")!)
    entry.price = DiscoverPrice(cents: cents, currency: "EUR", text: "\(cents / 100),99 €", before: discount > 0 ? cents * 3 : nil, discount: discount)
    entry.mac = DiscoverMac(listed: mac, oldestMacOS: mac ? [12, 0] : nil)
    entry.released = EpicFreeGames.date("2026-12-20T09:00:00Z")
    entry.freeUntil = free
    return entry
}

/// The library view in a window that never shows.
@MainActor final class Page {
    let window: NSWindow
    private let host: NSView, size = CGSize(width: 1280, height: 800)

    init(_ model: LibraryModel) {
        let host = NSHostingView(rootView: LibraryView().environmentObject(model).frame(width: size.width, height: size.height)
            .environment(\.reduceMotion, true).preferredColorScheme(.dark))
        host.sizingOptions = []
        window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -9000, y: -9000), size: size), styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        self.host = host
    }

    /// The pixels of the lowest strip, where the line of hints stands.
    func hints() async -> Data {
        host.layoutSubtreeIfNeeded()
        await pause(700)
        let strip = CGRect(x: 0, y: host.isFlipped ? size.height - 60 : 0, width: size.width, height: 60)
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: 60, bitsPerSample: 8, samplesPerPixel: 4,
                                   hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = strip.size
        host.cacheDisplay(in: strip, to: rep)
        return Data(bytes: rep.bitmapData!, count: rep.bytesPerRow * rep.pixelsHigh)
    }

    func close() { window.contentView = nil }
}

@main struct DiscoverTabTest {
    static let stores = Stores()
    static let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    @MainActor static var opened: [String] = []

    @MainActor static func tab(_ model: LibraryModel, _ stores: Stores = stores, _ folder: URL = folder) {
        model.discover = model.discoverTab(stores.model(folder), folder: folder, now: { stores.now })
        model.discover.openPage = { opened.append($0.absoluteString) }
    }

    /// Until the stores have answered.
    @MainActor static func answered(_ model: LibraryModel) async {
        for _ in 0..<400 where model.discover.data.rows.count < DiscoverRow.allCases.count || model.discover.data.rows.values.contains(where: \.asking) { await pause(10) }
    }

    @MainActor static func today(_ model: LibraryModel) -> [String] { model.discover.today.map { "\($0.slot.rawValue): \($0.card.title)" } }

    @MainActor static func main() async {
        ModelWorld.begin()
        for number in 1...3 { ModelWorld.steamGame(1000 + number, "Game \(number)", lastPlayed: 1_700_000_000 - number) }
        let model = LibraryModel()
        await ModelWorld.scan(model)
        check(model.discoverMustWait, "a test never asks a real store")

        stores.has(.popular, .steam, [game(1, "Popular"), game(1002, "Game 2"), game(2, "Untested", mac: false, discount: 90), game(3, "On sale", discount: 50)]
            + (10..<40).map { game($0, "More \($0)", mac: $0 % 2 == 0) })
        stores.has(.popular, .gog, [game(700, "Only here", store: .gog, mac: false)])
        stores.has(.deals, .steam, [game(4, "Cheap", discount: 20), game(1002, "Game 2", discount: 30)])
        stores.has(.deals, .gog, [game(701, "On sale", store: .gog, cents: 2499, discount: 10)])
        stores.has(.new, .steam, [game(5, "Fresh"), game(6, "Also untested", mac: false)])
        stores.has(.freeToKeep, .epic, [game(800, "Gift", store: .epic, mac: false, cents: 0, free: EpicFreeGames.date("2026-12-29T16:00:00Z"))])

        await asks(model)
        await sections(model)
        await pages(model)
        await filter(model)
        await own(model)
        await stepping(model)
        await playing(model)
        await silence(model)
        await line()
        await keys()
        print(failures == 0 ? "✓ The Discover tab" : "✗ \(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }

    /// Only while the tab is on the screen.
    @MainActor static func asks(_ model: LibraryModel) async {
        tab(model)
        model.goLibrary()
        model.goHome()
        await pause(50)
        check(stores.asked == 0 && model.discover.data.rows.isEmpty, "Home and the library ask no store: \(stores.asked)")
        model.goDiscover()
        check(model.discover.todayFace == .loading, "first the empty places")
        await answered(model)
        check(stores.asked == DiscoverSource.all.count, "each list once: \(stores.asked)")
        check(today(model) == ["deal: On sale", "free: Gift", "new: Fresh", "popular: Popular"], "today's games: \(today(model))")
        model.goHome()
        model.goDiscover()
        await answered(model)
        check(stores.asked == DiscoverSource.all.count, "back within minutes: nothing is asked again")

        // Hours later: coming forward or back from a game asks again, but only with the tab on the screen.
        stores.pass(7 * 3600)
        model.goLibrary()
        model.refreshDiscover()
        await pause(50)
        check(stores.asked == DiscoverSource.all.count, "in the library nothing is asked: \(stores.asked)")
        model.goDiscover()
        await answered(model)
        let twice = stores.asked
        check(twice == 2 * DiscoverSource.all.count, "opening the tab asks again: \(twice)")
        stores.pass(7 * 3600)
        model.refreshDiscover()
        await answered(model)
        check(stores.asked == 3 * DiscoverSource.all.count, "with the tab there, coming back does: \(stores.asked)")
        let source = (try? String(contentsOfFile: "Sources/Nightforge/LibraryModel.swift", encoding: .utf8)) ?? ""
        for moment in ["didBecomeActiveNotification", "func comeBack("] {
            check(source.range(of: moment).map { source[$0.upperBound...].prefix(2600).contains("refreshDiscover()") } == true, "\(moment) looks at the tab")
        }

        // Left while the stores are still busy: what's under way is dropped.
        let slow = Stores(), other = folder.appendingPathComponent("slow")
        slow.holds = true
        tab(model, slow, other)
        model.goHome()
        model.goDiscover()
        for _ in 0..<200 where slow.asked == 0 { await pause(5) }
        model.goLibrary()
        check(!model.discover.data.rows.values.contains(where: \.asking), "leaving ends the asking")
        slow.holds = false
        let count = slow.asked
        await pause(80)
        check(slow.asked == count && model.discover.today.isEmpty, "and nothing more goes out: \(count) → \(slow.asked)")
        tab(model)
        model.goHome()
        model.goDiscover()
        await answered(model)
        check(today(model).count == 4, "the kept lists are there at once")
    }

    @MainActor static func sections(_ model: LibraryModel) async {
        func shoulder(_ part: PadPart) {
            if let next = InputRouter.section(for: part, route: model.route, inFront: true, dialog: false, firstStart: false) { model.go(to: next) }
        }
        model.goHome()
        var way = [model.route]
        for part in [PadPart.r1, .r1, .r1, .l1, .l1, .l1] { shoulder(part); way.append(model.route) }
        check(way == [.home, .library, .discover, .discover, .library, .home, .home], "R1 and L1 go one section at a time and stop at the ends: \(way)")
        // E at the keyboard, as L for the library: there from anywhere, and back Home from any of its pages.
        way = []
        for step in [model.toggleDiscover, model.toggleDiscover, model.toggleLibrary, model.toggleDiscover, { model.openShelf(.new) }, model.toggleDiscover] { step(); way.append(model.route) }
        check(way == [.discover, .home, .library, .discover, .shelf(.new), .home], "E goes to Discover and back: \(way)")
        for route in [Route.shelf(.new), .storeGame(.steam(5), from: .new), .storeGame(.steam(5), from: nil), .discover] {
            check(route.level == .discover && InputRouter.section(for: .l1, route: route, inFront: true, dialog: false, firstStart: false) == .library
                  && InputRouter.section(for: .r1, route: route, inFront: true, dialog: false, firstStart: false) == nil, "from \(route): the library, and nothing further right")
        }
    }

    /// Into a shelf and a game's page, and back the same way; Forward goes in again.
    @MainActor static func pages(_ model: LibraryModel) async {
        model.goDiscover()
        check(model.heroGame == nil, "the tab has no game of the library's selected")
        model.activate()
        check(model.route == .storeGame(.steam(3), from: nil), "opening the panel: its page, \(model.route)")
        check(model.backTarget == .discover, "back to Today")
        model.back()
        check(model.route == .discover, "… and it is")
        model.openShelf(.popular)
        model.discover.choose(model.discover.cards(.popular)[1], on: .popular)
        let chosen = model.discover.chosenCard(.popular)!
        model.activate()
        check(model.route == .storeGame(chosen.id, from: .popular), "a cover's page")
        model.back()
        check(model.route == .shelf(.popular) && model.discover.chosenCard(.popular)?.id == chosen.id, "back to the shelf, on the same cover")
        model.forward()
        check(model.route == .storeGame(chosen.id, from: .popular), "Forward opens it again")
        model.back()
        model.back()
        model.back()
        check(model.route == .home, "three steps back from a page: Home, \(model.route)")

        // Two stores, on two shelves: the page has both prices, and a button for each.
        model.goDiscover()
        let page = model.discover.card(.steam(3), from: .popular)
        check(page?.offers.map(\.entry.gameID.provider) == [.steam, .gog], "both stores' prices: \(page?.offers.map(\.entry.gameID.key) ?? [])")
        check(model.discover.card(GameID(provider: .gog, id: "701"), from: .deals)?.offers.map(\.entry.gameID.provider) == [.gog, .steam], "from either")
        check(model.discover.card(.steam(1), from: .popular)?.offers.count == 1, "others have the one")
        model.openShelf(.popular)
        model.discover.choose(model.discover.cards(.popular).first { $0.title == "Popular" }!, on: .popular)
        model.activate()
        opened = []
        model.activate()
        check(opened == ["https://steam.example/app/1"], "the page's button opens the store in the browser: \(opened)")
        var odd = game(9, "Odd")
        odd = DiscoverEntry(gameID: odd.gameID, title: odd.title, page: URL(string: "steam://run/9")!)
        model.openInStore(odd)
        check(opened.count == 1, "and nothing but a web page: no store's program is started")
    }

    @MainActor static func filter(_ model: LibraryModel) async {
        model.openShelf(.popular)
        let all = model.discover.cards(.popular)
        check(all.contains { $0.title == "Untested" } && all.contains { $0.title == "Only here" }, "without the filter all of them")
        model.toggleDiscoverFilter()
        let shown = model.discover.cards(.popular)
        check(!shown.isEmpty && shown.count < all.count && shown.allSatisfy(\.verdict.runs), "with it only what runs here: \(shown.count) of \(all.count)")
        check(today(model).contains("free: Gift"), "Today stays as it is")
        model.openShelf(.freeToKeep)
        check(model.discover.face(.freeToKeep) == .filtered && model.discover.cards(.freeToKeep).isEmpty, "a shelf with only untested ones says so: \(model.discover.face(.freeToKeep))")
        model.toggleDiscoverFilter()
        check(model.discover.face(.freeToKeep) == .games, "off again")
    }

    /// Games that are the player's already.
    @MainActor static func own(_ model: LibraryModel) async {
        let card = model.discover.cards(.deals).first { $0.title == "Game 2" }!
        check(model.discover.owned(card) == .steam(1002), "marked on the shelf")
        check(!today(model).contains { $0.hasSuffix("Game 2") }, "not in Today")
        check(model.discover.owned(model.discover.cards(.deals).first { $0.title == "Cheap" }!) == nil, "others aren't")
        model.openShelf(.deals)
        model.discover.choose(card, on: .deals)
        model.activate()
        opened = []
        model.activate()
        check(opened.isEmpty && model.route.isDetail && model.selected?.appID == 1002, "its button leads to the player's own: \(model.route)")

        // Bought in the meantime: the library's next look takes it out of Today.
        model.goHome()
        model.goDiscover()
        await answered(model)
        check(today(model).contains("new: Fresh"), "before")
        ModelWorld.steamGame(5, "Fresh")
        await ModelWorld.scan(model)
        check(!today(model).contains("new: Fresh"), "after: \(today(model))")
        ModelWorld.removeSteamGame(5, "Fresh")
        await ModelWorld.scan(model)
        check(today(model).contains("new: Fresh"), "and gone again: back")
    }

    @MainActor static func stepping(_ model: LibraryModel) async {
        model.goHome()
        model.goDiscover()
        await answered(model)
        let tab = model.discover
        tab.choose(.deal)
        check(!model.moveInDiscover(dx: -1, dy: 0) && tab.pick?.slot == .deal, "left of the first panel is nothing")
        check(model.moveInDiscover(dx: 1, dy: 0) && tab.pick?.slot == .free, "one to the right")
        tab.choose(.popular)
        check(!model.moveInDiscover(dx: 1, dy: 0) && tab.pick?.slot == .popular, "nor right of the last")
        tab.choose(.deal)
        model.activate()
        check(model.moveInDiscover(dx: 1, dy: 0) && model.route == .storeGame(GameID(provider: .epic, id: "800"), from: nil), "on a page of Today's: the next one's page")
        model.back()
        check(tab.pick?.slot == .free, "and back to that panel")

        model.openShelf(.popular)
        tab.columns = 7
        tab.jump(toStart: true, on: .popular)
        let cards = tab.cards(.popular)
        check(model.discoverPlace == .shelf(games: true, topRow: true) && !model.moveInDiscover(dx: 0, dy: -1), "the top row")
        check(model.moveInDiscover(dx: 0, dy: 1) && tab.place(.popular, in: cards) == 7 && model.discoverPlace == .shelf(games: true, topRow: false), "a row down")
        check(model.moveInDiscover(dx: -1, dy: 0) && tab.place(.popular, in: cards) == 6, "left over the row's end")
        for _ in 0..<cards.count { model.moveInDiscover(dx: 0, dy: 1) }
        check(tab.place(.popular, in: cards) >= cards.count - 7 && !model.moveInDiscover(dx: 0, dy: 1), "down to the last row and no further")
        check(DiscoverTab.shelf(-1, from: .deals) == nil && DiscoverTab.shelf(1, from: .deals) == .popular && DiscoverTab.shelf(1, from: .freeToKeep) == nil, "L2 and R2 stop at the ends")
        check(Set(DiscoverTab.shelves) == Set(DiscoverRow.allCases), "every row has its word")
    }

    /// While a game runs no store is asked; what's kept is there, and nothing kept says why.
    @MainActor static func playing(_ model: LibraryModel) async {
        let fresh = Stores(), other = folder.appendingPathComponent("playing")
        fresh.gameRunning = true
        fresh.has(.popular, .steam, [game(1, "Popular")])
        model.goHome()
        tab(model, fresh, other)
        model.goDiscover()
        await answered(model)
        check(fresh.asked == 0, "a game runs: no store is asked, \(fresh.asked)")
        check(model.discover.todayFace == .gameRunning && model.discover.face(.popular) == .gameRunning, "and the page says so: \(model.discover.todayFace)")
        check(model.discover.away(nil).isEmpty, "no store is to blame for it")
        // The game is over: the model opens the tab anew (comeBack), as it does when Nightforge comes forward.
        fresh.gameRunning = false
        model.discover.open()
        await answered(model)
        check(fresh.asked == DiscoverSource.all.count && today(model) == ["popular: Popular"], "after it they are: \(fresh.asked), \(today(model))")
        fresh.gameRunning = true
        fresh.pass(7 * 3600)
        let count = fresh.asked
        model.discover.open()
        await answered(model)
        check(fresh.asked == count && model.discover.todayFace == .games, "what's kept stays there while the next game runs: \(model.discover.todayFace)")

        // What the real tab goes by: the library's own word on a game under way.
        check(LibraryModel.discoverMustWait(gameUnderWay: true, test: false) && !LibraryModel.discoverMustWait(gameUnderWay: false, test: false),
              "it asks while no game is under way, and only then")
        let source = (try? String(contentsOfFile: "Sources/Nightforge/LibraryModel.swift", encoding: .utf8)) ?? ""
        check(source.contains("DiscoverModel(gameRunning: { [weak self] in await self?.discoverMustWait ?? true })"), "and the tab's model goes by that")
    }

    @MainActor static func silence(_ model: LibraryModel) async {
        let away = Stores(), other = folder.appendingPathComponent("away")
        away.away = [.steam, .gog, .epic]
        away.has(.popular, .steam, [game(1, "Popular")])
        away.has(.popular, .gog, [game(702, "From GOG", store: .gog)])
        model.goHome()
        tab(model, away, other)
        model.goDiscover()
        await answered(model)
        check(model.discover.todayFace == .unreachable && model.discover.face(.deals) == .unreachable, "no store answers: \(model.discover.todayFace)")
        check(model.discover.away(nil) == [.steam, .gog, .epic] && model.discover.away(.new) == [.steam, .gog], "which: \(model.discover.away(nil))")
        check(DiscoverRow.allCases.allSatisfy { !$0.browserPages.isEmpty && $0.browserPages.allSatisfy { $0.page.scheme == "https" } }, "each shelf has a way into the browser")

        // "Try Again" really tries, also within the two minutes a silent store is left alone otherwise.
        let count = away.asked
        model.discover.open()
        await answered(model)
        check(away.asked == count, "coming back to the page asks nobody again so soon: \(count) → \(away.asked)")
        model.discover.open(again: true)
        await answered(model)
        check(away.asked == count + DiscoverSource.all.count, "the button does: \(count) → \(away.asked)")

        // One of them comes back: its games are there, and the others are still named.
        away.away = [.steam, .epic]
        away.pass(DiscoverLoader.afterFailure + 1)
        model.discover.open()
        await answered(model)
        check(model.discover.todayFace == .games && today(model) == ["popular: From GOG"], "GOG alone: \(today(model))")
        check(model.discover.away(nil) == [.steam, .epic], "\(model.discover.away(nil)) still away")

        let empty = Stores()
        tab(model, empty, folder.appendingPathComponent("empty"))
        model.goHome()
        model.goDiscover()
        await answered(model)
        check(model.discover.todayFace == .empty && model.discover.face(.new) == .empty, "answers without a game: \(model.discover.todayFace)")
    }

    /// The arrow keys through the real pages in a window: what is highlighted, and what Return and F do. The pad's cross takes the
    /// same steps (InputRouter.stepOnDiscover).
    @MainActor static func keys() async {
        let shown = Stores()
        shown.has(.popular, .steam, [game(1, "Popular"), game(2, "Second"), game(3, "On sale", discount: 50), game(1002, "Game 2"), game(6, "Untested", mac: false)] + (10..<30).map { game($0, "More \($0)") })
        shown.has(.popular, .gog, [game(701, "On sale", store: .gog, cents: 2499)])
        shown.has(.new, .steam, [game(5, "Fresh")])
        let model = LibraryModel(), router = InputRouter(), focus = PadFocus.shared
        await ModelWorld.scan(model)
        tab(model, shown, folder.appendingPathComponent("keys"))
        model.goDiscover()
        await answered(model)
        let page = Page(model)
        _ = await page.hints()
        let codes: [String: UInt16] = ["←": 123, "→": 124, "↓": 125, "↑": 126, "↵": 36, "F": 3]
        /// Presses the keys one after the other; the last one's result.
        @discardableResult func press(_ keys: String) async -> Bool {
            var taken = false
            for key in keys {
                taken = router.handleDiscoverKey(codes[String(key)]!, key == "F" ? "f" : "", in: page.window, model)
                await pause(60)
            }
            return taken
        }
        focus.clear()
        check(model.discover.pick?.slot == .deal, "Today starts at the first panel: \(today(model))")
        await press("→")
        check(model.discover.pick?.slot == .new && focus.focused == nil, "→: the next panel, \(String(describing: model.discover.pick?.slot))")
        await press("↓")
        check(focus.focused == "discover.to.deals", "↓: the first word at the foot, \(focus.focused ?? "-")")
        await press("→")
        check(focus.focused == "discover.to.popular", "→: the next word, \(focus.focused ?? "-")")
        await press("↑")
        check(focus.focused == nil && model.discover.pick?.slot == .new, "↑: back to the panels")
        await press("↑")
        check(focus.focused == "top.discover", "↑ again: the header, on Discover, \(focus.focused ?? "-")")
        await press("↓↓→↵")
        check(model.route == .shelf(.popular), "Return on a word: its shelf, \(model.route)")
        _ = await page.hints()
        focus.clear()

        // On the shelf: the covers, above them the names and the filter.
        await press("→")
        check(model.discover.place(.popular, in: model.discover.cards(.popular)) == 1, "→: the next cover, \(model.discover.chosenCard(.popular)?.title ?? "-")")
        await press("↓")
        check(!model.discover.isInTopRow(.popular), "↓: the next row")
        await press("↑↑")
        check(focus.focused == "discover.shelf.popular", "↑ from the top row: the shelf's name, \(focus.focused ?? "-")")
        await press("→→→")
        check(focus.focused == "discover.filter", "→ along the names to the filter, \(focus.focused ?? "-")")
        await press("↵")
        check(model.discover.data.onlyRunning, "Return switches it")
        await press("↓")
        check(focus.focused == nil, "↓: back to the covers")
        await press("F")
        _ = await page.hints()
        check(!model.discover.data.onlyRunning, "F switches it from there")
        let returned = await press("↵")
        check(!returned, "Return on a cover is the page's own")
        await press("↑←")
        check(focus.focused == "discover.shelf.deals", "← : the shelf before, \(focus.focused ?? "-")")

        // A page with two stores: from button to button, the header above.
        model.openStoreGame(model.discover.cards(.popular).first { $0.title == "On sale" }!)
        focus.clear()
        _ = await page.hints()
        await press("↓")
        let first = focus.focused
        check(first == "discover.store.steam", "the page's first button, \(first ?? "-")")
        await press("→")
        check(focus.focused == "discover.store.gog", "→: the other store's, \(focus.focused ?? "-")")
        opened = []
        await press("↵")
        check(opened == ["https://gog.example/app/701"], "Return opens it: \(opened)")
        let filtered = await press("F")
        check(!filtered, "F is nothing's there")
        await press("↑")
        check(focus.focused == "top.discover", "↑: the header, \(focus.focused ?? "-")")
        model.back()

        // One of the player's own: the button leads to it.
        model.openStoreGame(model.discover.cards(.popular).first { $0.title == "Game 2" }!)
        focus.clear()
        _ = await page.hints()
        await press("↓")
        check(focus.focused == "discover.owned", "its one button, \(focus.focused ?? "-")")
        page.close()

        // No store answers: the ways out are in reach.
        let away = Stores()
        away.away = [.steam, .gog, .epic]
        tab(model, away, folder.appendingPathComponent("keys-away"))
        model.goHome()
        model.goDiscover()
        await answered(model)
        let empty = Page(model)
        _ = await empty.hints()
        focus.clear()
        var way: [String] = []
        for code in [UInt16(125), 124, 124, 124, 125] {
            _ = router.handleDiscoverKey(code, "", in: empty.window, model)
            await pause(40)
            way.append(focus.focused ?? "-")
        }
        check(way.prefix(4) == ["discover.again", "discover.browser.steam", "discover.browser.gog", "discover.browser.epic"], "once more, or a store in the browser: \(way)")
        check(way.last?.hasPrefix("discover.to.") == true, "and the shelves below: \(way)")
        focus.clear()
        empty.close()
    }

    /// The line of hints gets its "Open" when the first list arrives: nothing in the library model has changed by then.
    @MainActor static func line() async {
        let slow = Stores()
        slow.holds = true
        slow.has(.popular, .steam, [game(1, "Popular")])
        let model = LibraryModel()
        await ModelWorld.scan(model)
        tab(model, slow, folder.appendingPathComponent("line"))
        model.goDiscover()
        let page = Page(model)
        let before = await page.hints()
        slow.holds = false
        await answered(model)
        let after = await page.hints()
        model.objectWillChange.send()
        let redrawn = await page.hints()
        check(model.discover.todayFace == .games && before != after, "the line follows the lists")
        check(after == redrawn, "and has all of it by itself")
        page.close()
    }
}
