// Nightforge as VoiceOver finds it: tests/VoiceOverTest/run.sh
import AppKit
import Foundation
import SwiftUI

@MainActor var failures = 0
@MainActor func check(_ condition: @autoclosure () -> Bool, _ message: String) {
    if !condition() {
        failures += 1
        print("✗ \(message)")
    }
}

/// One thing VoiceOver stops at.
struct Stop {
    let depth: Int
    let role: String
    let name: String
    let value: String
    let hint: String
    let selected: Bool
    /// The stop it's in, counted from the top: two of the same name in one group can't be told apart.
    let parent: Int

    /// To press, to switch or to type in.
    var acts: Bool { ["AXButton", "AXCheckBox", "AXRadioButton", "AXPopUpButton", "AXMenuButton", "AXSlider", "AXTextField", "AXLink", "AXSwitch"].contains(role) }

    var line: String {
        String(repeating: "  ", count: depth) + role + " “\(name)”" + (value.isEmpty ? "" : " = \(value)") + (selected ? " [selected]" : "") + (hint.isEmpty ? "" : " (\(hint))")
    }
}

/// SwiftUI's own nodes answer the accessibility questions without being Swift's NSAccessibilityProtocol: asked by name.
@MainActor func ask(_ object: NSObject, _ question: String) -> Any? {
    let selector = NSSelectorFromString(question)
    return object.responds(to: selector) ? object.perform(selector)?.takeUnretainedValue() : nil
}

@MainActor func isSelected(_ object: NSObject) -> Bool {
    let selector = NSSelectorFromString("isAccessibilitySelected")
    guard object.responds(to: selector), let method = object.method(for: selector) else { return false }
    typealias Answer = @convention(c) (NSObject, Selector) -> Bool
    return unsafeBitCast(method, to: Answer.self)(object, selector)
}

@MainActor func stops(of object: NSObject, depth: Int = 0, parent: Int = -1, into list: inout [Stop]) {
    func text(_ question: String, of object: NSObject) -> String { ask(object, question).map { "\($0)" } ?? "" }
    let role = text("accessibilityRole", of: object)
    guard role != "AXScrollBar" else { return }  // macOS's own
    // A menu in a form is named by the title beside it.
    let title = (ask(object, "accessibilityTitleUIElement") as? NSObject).map { text("accessibilityLabel", of: $0) + text("accessibilityValue", of: $0) } ?? ""
    let name = [text("accessibilityLabel", of: object), text("accessibilityTitle", of: object), title].first { !$0.isEmpty } ?? ""
    let value = [text("accessibilityValue", of: object), text("accessibilityValueDescription", of: object)].first { !$0.isEmpty } ?? ""
    list.append(Stop(depth: depth, role: role, name: name, value: value, hint: text("accessibilityHelp", of: object), selected: isSelected(object), parent: parent))
    let own = list.count - 1
    for child in ask(object, "accessibilityChildren") as? [NSObject] ?? [] { stops(of: child, depth: depth + 1, parent: own, into: &list) }
}

/// SwiftUI builds the tree only while something asks for it, as VoiceOver does: said to this program alone, no setting of the Mac.
@MainActor func listenLikeVoiceOver() {
    let selector = NSSelectorFromString("accessibilitySetValue:forAttribute:")
    _ = NSApplication.shared.perform(selector, with: NSNumber(value: true), with: "AXEnhancedUserInterface")
}

/// What VoiceOver finds in `content`, top to bottom as it's drawn.
@MainActor func read<V: View>(_ content: V, _ name: String, size: CGSize = CGSize(width: 1512, height: 982)) async -> [Stop] {
    let root = ZStack { Theme.night; content }.frame(width: size.width, height: size.height).font(size: 13)
        .environment(\.reduceMotion, true).preferredColorScheme(.dark)
    let host = NSHostingView(rootView: root)
    host.sizingOptions = []
    let window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -9000, y: -9000), size: size), styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    window.orderFrontRegardless()
    defer { window.orderOut(nil); window.contentView = nil; PadFocus.shared.clear() }
    for _ in 0..<10 {
        try? await Task.sleep(for: .milliseconds(40))
        host.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
    }
    _ = host.accessibilityChildren()
    try? await Task.sleep(for: .milliseconds(120))
    var list: [Stop] = []
    stops(of: host, into: &list)
    if let folder = ProcessInfo.processInfo.environment["NIGHTFORGE_VOICE_OUT"] {
        try? list.map(\.line).joined(separator: "\n").write(toFile: folder + "/" + name + ".txt", atomically: true, encoding: .utf8)
    }
    return list
}

/// A symbol nobody named goes by macOS's own name for its drawing ("Lb-Rechteck, Unten Abgerundet, Gefüllt").
let drawingWords = ["gefüllt", "kreis", "rechteck", "pfeil", "häkchen", "warndreieck", "zahnrad"]

/// Everything to press or to change has a name of its own in its group, a switch says how it stands, no symbol is read by its
/// drawing, and the page has a title to jump to.
@MainActor func judge(_ list: [Stop], _ page: String, title: Bool = true, pressable: Bool = true) {
    let acting = list.filter(\.acts)
    check(!pressable || !acting.isEmpty, "\(page): VoiceOver finds something to press")
    for stop in acting {
        check(!stop.name.isEmpty, "\(page): a \(stop.role) without a name (\(stop.hint) \(stop.value))")
        if ["AXCheckBox", "AXSwitch", "AXSlider", "AXPopUpButton"].contains(stop.role) { check(!stop.value.isEmpty, "\(page): “\(stop.name)” says how it stands") }
    }
    for (group, stops) in Dictionary(grouping: acting, by: \.parent) {
        for (name, same) in Dictionary(grouping: stops, by: \.name) where same.count > 1 {
            check(false, "\(page): “\(name)” is there \(same.count) times in “\(group >= 0 ? list[group].name : "")”")
        }
    }
    for stop in list where ["AXImage", "AXButton"].contains(stop.role) {
        check(!drawingWords.contains { stop.name.lowercased().contains($0) }, "\(page): “\(stop.name)” is the drawing's name, not what it means")
    }
    for stop in list where stop.role == "AXUnknown" { check(!stop.name.isEmpty, "\(page): a value without a name: \(stop.value)") }
    if title { check(list.contains { $0.role == "AXHeading" }, "\(page): a title to jump to") }
}

@main struct Main {
    static func main() async {
        await start()
        await all()
        await MainActor.run {
            if failures == 0 { print("✓ VoiceOver: everything to press has a name, every switch its state") } else { print("✗ \(failures) failures") }
            exit(failures == 0 ? 0 : 1)
        }
    }

    @MainActor static func start() { ModelWorld.begin() }

    @MainActor static func look<V: View>(_ view: V, _ page: String, title: Bool = true) async {
        judge(await read(view, page), page, title: title)
    }

    @MainActor static func all() async {
        UserDefaults.standard.set("german", forKey: AppLanguage.storageKey)
        listenLikeVoiceOver()
        DialogRoom.assumedWindow = CGSize(width: 1512, height: 982)
        for (id, name) in [(10, "Far Cry 3"), (11, "Dead Island 2"), (12, "Valheim")] { ModelWorld.steamGame(id, name, lastPlayed: 1_700_000_000 + id) }
        for (id, name) in [(13, "Hades"), (14, "Control")] { ModelWorld.steamGame(id, name, flags: 1026, toDownload: 1_000_000, downloaded: 400_000) }
        let model = LibraryModel()
        await ModelWorld.scan(model)
        await pages(model)
        guard let game = model.allGames.first(where: \.isInstalled) else { return check(false, "a game") }
        await settings(model)
        await sheets(model, game)
        await lists(model, game)
        await firstStart()
    }

    @MainActor static func pages(_ model: LibraryModel) async {
        await look(LibraryView().environmentObject(model), "home")
        model.goLibrary()
        await look(LibraryView().environmentObject(model), "library")
        model.openDetail()
        check(model.route.isDetail, "a game's page is open")
        await look(LibraryView().environmentObject(model), "game")
        await discover(model)
        model.goHome()
    }

    /// "Discover" with made-up games of made-up stores: Today, a shelf, a game's page, and no store answering.
    @MainActor static func discover(_ model: LibraryModel) async {
        @Sendable nonisolated func game(_ id: Int, _ title: String, mac: Bool) -> DiscoverEntry {
            var entry = DiscoverEntry(gameID: .steam(id), title: title, page: URL(string: "https://store.steampowered.com/app/\(id)")!)
            entry.price = DiscoverPrice(cents: 999, currency: "EUR", text: "9,99 €", before: 1999, beforeText: "19,99 €", discount: 50)
            entry.mac = DiscoverMac(listed: mac, oldestMacOS: mac ? [12, 0] : nil)
            return entry
        }
        func tab(_ answers: Bool) -> DiscoverTab {
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            let client = DiscoverClient(gameRunning: { false }, transport: { _ in throw URLError(.notConnectedToInternet) })
            let sources = [DiscoverSource(row: .popular, provider: .steam, lifetime: 3600) { _, _ in
                guard answers else { throw DiscoverClient.Failure.noAnswer("test") }
                return [game(901, "First Find", mac: true), game(12, "Valheim", mac: true), game(902, "Second Find", mac: false)]
            }, DiscoverSource(row: .deals, provider: .steam, lifetime: 3600) { _, _ in [] }, DiscoverSource(row: .new, provider: .steam, lifetime: 3600) { _, _ in [] },
                DiscoverSource(row: .freeToKeep, provider: .steam, lifetime: 3600) { _, _ in [] }]
            return model.discoverTab(DiscoverModel(loader: DiscoverLoader(client: client, cache: .init(folder: folder), note: { _ in }), sources: sources), folder: folder)
        }
        func answered() async {
            for _ in 0..<200 where model.discover.data.rows.count < 4 || model.discover.data.rows.values.contains(where: \.asking) { try? await Task.sleep(for: .milliseconds(10)) }
        }
        model.goHome()
        model.discover = tab(true)
        model.goDiscover()
        await answered()
        check(model.discover.todayFace == .games, "Discover has games")
        await look(LibraryView().environmentObject(model), "discover")
        model.openShelf(.popular)
        await look(LibraryView().environmentObject(model), "discover-shelf")
        model.openStoreGame(model.discover.cards(.popular)[0])
        await look(LibraryView().environmentObject(model), "discover-game")
        model.goHome()
        model.discover = tab(false)
        model.goDiscover()
        await answered()
        model.openShelf(.popular)
        check(model.discover.face(.popular) == .unreachable, "no store answers")
        await look(LibraryView().environmentObject(model), "discover-unreachable")
    }

    @MainActor static func settings(_ model: LibraryModel) async {
        for tab in SettingsView.Tab.allCases { await look(SettingsView(tab: tab).environmentObject(model), "settings-\(tab)") }
        // The folded part open: CrossOver's folder and an own Wine have a field each.
        UserDefaults.standard.set("/Bottles", forKey: Prefs.Keys.bottlesRoot)
        await look(SettingsView(tab: .advanced).environmentObject(model), "settings-own-wine")
        UserDefaults.standard.removeObject(forKey: Prefs.Keys.bottlesRoot)
        // Every button of the pad by its printed name, not by the symbol's.
        for style in [PadSymbols.Style.xbox, .playstation] {
            for row in PadGuideRow.all(PadSymbols(style: style)) {
                check(!row.name.isEmpty && !row.name.contains("✕") && !row.name.contains("△") && !row.name.contains("□") && !row.name.contains("○"), "\(row.id) has a name to say: \(row.name)")
            }
        }
    }

    @MainActor static func sheets(_ model: LibraryModel, _ game: Game) async {
        var options = GameOptions()
        options.preset = .custom
        GameOptionsStore.save(options, for: game.gameID)
        await look(GameOptionsSheet(game: game, insight: nil, report: {}).environmentObject(model), "options")
        GameOptionsStore.save(GameOptions(), for: game.gameID)
        await look(PowerSheet().environmentObject(model), "power")
        await look(ManageLauncherSheet(provider: .steam).environmentObject(model), "manage")
        await look(FailedLaunchSheet(failed: FailedLaunch(game: game, tried: ["DXMT", "DXVK"])).environmentObject(model), "failed")
        let request = SpaceRequest(game: game, needed: 50_000_000_000, free: 10_000_000_000, shortfall: 40_000_000_000, candidates: model.allGames, kept: 9_000_000_000)
        await look(SpaceSheet(request: request).environmentObject(model), "space")
        await look(TightSheet(request: request).environmentObject(model), "tight")
        await look(DestinationSheet(request: request).environmentObject(model), "destination")
        await look(MoveSheet(game: game, targets: [MoveTarget(choice: nil, macFree: 500_000_000_000, needed: 1)]).environmentObject(model), "move")
        await look(SaveChoiceSheet(choice: LibraryModel.SaveChoice(game: game, from: .mac, newer: SaveTransfer.Newer(theirs: Date(), ours: Date(timeIntervalSinceNow: -9_000)))).environmentObject(model), "saves")
        await look(SessionSummarySheet(summary: SessionSummary(game: game, minutes: 42, totalBefore: 100)).environmentObject(model), "summary")
        await look(SessionSummarySheet(summary: SessionSummary(game: game, minutes: 42, totalBefore: 100, question: .firstRound)).environmentObject(model), "first round")
        await look(SessionSummarySheet(summary: SessionSummary(game: game, minutes: 42, totalBefore: 100, question: .crashed)).environmentObject(model), "crashed")
        await look(RateSheet(game: game).environmentObject(model), "rate")
        await look(D3DMetalSheet(opened: D3DMetalDialog(licenseAccepted: false, downloadable: true)).environmentObject(model), "d3dmetal")
        await look(BattleNetInstallSheet().environmentObject(model), "battlenet")
    }

    @MainActor static func lists(_ model: LibraryModel, _ game: Game) async {
        await look(DownloadsPanel().environmentObject(model), "downloads")
        let board = UpdatesBoard()
        let steam = { (id: Int) in GameID(provider: .steam, id: String(id)) }
        board.show(UpdatesList(loading: [.init(id: steam(1), name: "Hades II", size: 45_600_000_000, percent: 38, canCancel: true)],
                               waiting: [.init(id: steam(2), name: "Control", canCancel: true), .init(id: steam(3), name: "Valheim", canCancel: true)],
                               done: [.init(id: steam(4), name: "Portal 2")]))
        await look(UpdatesPanel(board: board).environmentObject(model), "updates")
        await look(LauncherPage().environmentObject(model), "launchers")
        model.goLibrary()
        model.openQuickMenu(at: 0)
        await look(GameMenuLayer(anchor: nil).environmentObject(model), "quickmenu", title: false)
        model.closeQuickMenu()
        for station in TourStation.allCases {
            await look(TourCard(station: station, symbols: PadSymbols(), controller: false, next: {}, skip: {}), "tour-\(station)")
        }
        let pictures = (1...3).map { Screenshot(thumbnail: URL(fileURLWithPath: "/none/\($0)s.jpg"), full: URL(fileURLWithPath: "/none/\($0).jpg")) }
        await look(ScreenshotLightbox(lightbox: Lightbox(game: game.gameID, screenshots: pictures, index: 1)).environmentObject(model), "lightbox", title: false)
    }

    @MainActor static func firstStart() async {
        let setup = SetupModel()
        let mac = MacSteamPrep()
        await look(SetupView(setup: setup, macSteam: mac), "welcome")
        setup.replay(setupDone: true)
        setup.begin()
        setup.checking(LibraryCheck(total: 3, checked: 2))
        judge(await read(SetupView(setup: setup, macSteam: mac), "check"), "check", pressable: false)
        setup.reveal(LibraryReveal(great: 2, tweaks: 1, untested: 3, no: 1))
        judge(await read(SetupView(setup: setup, macSteam: mac), "reveal"), "reveal", pressable: false)
    }
}
