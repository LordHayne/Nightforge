// The ring and the list of the open updates (UpdatesBoard, UpdatesPanel): which game stands where, what Steam really loads,
// how often anything redraws, the real LibraryModel around them, and that nothing is cut off in small windows, in large
// text and on a TV: tests/UpdatesBoardTest/run.sh
import AppKit
import Combine
import Foundation
import SwiftUI

@MainActor var failures = 0
@MainActor func check(_ condition: @autoclosure () -> Bool, _ message: String) {
    if !condition() {
        failures += 1
        print("✗ \(message)")
    }
}

let start = Date(timeIntervalSince1970: 1_800_000_000)
func after(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

@MainActor func own(_ id: GameID, _ phase: PlayerUpdate.Phase) -> PlayerUpdate {
    PlayerUpdate(id: id, name: id.id, phase: phase, startsAfter: false, pressed: start)
}

// MARK: - The list

@MainActor func rules() {
    typealias Known = UpdatesRules.Known
    let reanimal = Known(id: .steam(1), name: "REANIMAL", update: 4_560), overwatch = Known(id: .steam(2), name: "Overwatch", update: 100)
    let anno = Known(id: .epic("anno"), name: "Anno 2070", update: 0), warcraft = Known(id: .battlenet("wow"), name: "World of Warcraft", update: 7)
    let oxyrail = Known(id: .steam(3), name: "OxyRail", update: nil), gog = Known(id: .gog("9"), name: "anno 1404", update: 0)
    let games = [reanimal, overwatch, warcraft, oxyrail, anno, gog]
    func list(_ games: [Known], player: [PlayerUpdate] = [], loads: [GameID: Int?] = [:], before: UpdatesList = .init()) -> UpdatesList {
        UpdatesRules.list(games, player: player, loads: loads, before: before)
    }
    func names(_ rows: [UpdatesList.Row]) -> [String] { rows.map(\.name) }

    var now = list(games)
    check(names(now.waiting) == ["anno 1404", "Anno 2070", "Overwatch", "REANIMAL", "World of Warcraft"], "every store's, by name: \(names(now.waiting))")
    check(now.open == 5 && now.fraction == 0 && now.loading.isEmpty && now.done.isEmpty, "none loads: an empty ring with its number")
    check(list([oxyrail]) == UpdatesList(), "all up to date: nothing")

    now = list(games, player: [own(.steam(1), .loading(38)), own(.epic("anno"), .waiting(.others))], loads: [.steam(2): 60])
    check(now.loading == [.init(id: .steam(2), name: "Overwatch", size: 100, percent: 60),
                          .init(id: .steam(1), name: "REANIMAL", size: 4_560, percent: 38)], "the player's and the one Steam loads by itself")
    check(now.open == 5 && abs(now.fraction - 0.49) < 0.001, "the number counts both, the ring what loads: \(now.fraction)")
    check(now.waiting.map(\.canCancel) == [false, true, false], "the player's own that waits can be called off")
    check(list(games, player: [own(.gog("9"), .loading(nil))]).loading.first?.canCancel == true, "so can one of GOG's that loads; Steam's can't")
    check(now.steamQueues && !list([reanimal, anno]).steamQueues, "Steam's one after the other: only with two of them")

    // What's left shrinks, the size in the list doesn't.
    var smaller = games
    smaller[0].update = 1_000
    let later = list(smaller, player: [own(.steam(1), .loading(80))], before: now)
    check(later.loading.first { $0.id == .steam(1) }?.size == 4_560, "the size is the whole one's")

    // Opened in the middle of it: the size is what the percent is a share of, not what's left.
    var halfway = games
    (halfway[0].update, halfway[0].whole) = (1_000, 5_000)
    check(list(halfway, player: [own(.steam(1), .loading(80))]).loading.first?.size == 5_000, "80 % of the whole, not of the rest")
    halfway[0].whole = 300
    halfway[0].update = 300
    check(list(halfway, before: now).waiting.first { $0.id == .steam(1) }?.size == 300, "the next, smaller update has its own size")

    // Through: under "Done", the newest first, until nothing is open.
    var through = games
    through[1].update = nil
    now = list(through, before: now)
    check(names(now.done) == ["Overwatch"] && now.done[0].size == 100 && now.done[0].percent == nil && now.open == 4, "up to date: done, and out of the number")
    through[4].update = nil
    now = list(through, before: now)
    check(names(now.done) == ["Anno 2070", "Overwatch"], "the newest first: \(names(now.done))")
    check(list(through, before: now) == now, "a scan with nothing new changes nothing")
    var again = through
    again[1].update = 9
    check(names(list(again, before: now).done) == ["Anno 2070"], "another update of it: open again")
    check(names(list(through.filter { $0.id != .epic("anno") }, before: now).done) == ["Overwatch"], "uninstalled: gone")
    check(list(games.filter { $0.id != .steam(2) }, before: list(games)).done.isEmpty, "gone while it waited (its drive, signed out) isn't done")
    let current = games.map { game in Known(id: game.id, name: game.name, update: nil) }
    check(!now.done.isEmpty && list(current, before: now) == UpdatesList(), "nothing open any more: no ring, no list, no old news")

    // Nothing to press for it, or hidden: it counts only while it loads.
    var quiet = reanimal
    quiet.quiet = true
    check(list([quiet]).open == 0 && list([quiet], loads: [.steam(1): nil]).open == 1, "a game with no button for it")

    check(UpdatesRules.pause(loading: true, gameOn: false, nobodyThere: false) == 3 && UpdatesRules.pause(loading: false, gameOn: false, nobodyThere: false) == 10
          && UpdatesRules.pause(loading: true, gameOn: true, nobodyThere: false) == 30 && UpdatesRules.pause(loading: true, gameOn: false, nobodyThere: true) == 30,
          "looks: often only while someone watches it load")
}

@MainActor func steamLoads() {
    func state(_ bytes: Double, flags: Int = 1030) -> UpdateState { UpdateState(flags: flags, toDownload: 1_000, downloaded: bytes) }
    var loads = SteamLoads()
    let a = GameID.steam(1), b = GameID.steam(2)
    check(loads.look([a: state(100), b: state(0, flags: 6)], running: { _ in true }, now: start) == [a: 10], "one loads, one waits")
    check(loads.look([a: state(50)], running: { _ in true }, now: after(10)) == [a: 10], "never back")
    check(loads.look([a: state(380)], running: { _ in false }, now: after(20)).isEmpty, "Steam has ended: its mark says nothing")
    check(loads.look([a: state(380, flags: 1030 | 512)], running: { _ in true }, now: after(30)).isEmpty, "paused")
    check(loads.look([a: state(380)], running: { _ in true }, now: after(40)) == [a: 38]
          && loads.look([a: state(380)], running: { _ in true }, now: after(339)) == [a: 38], "on again")
    check(loads.look([a: state(380)], running: { _ in true }, now: after(341)).isEmpty, "put off halfway: five minutes without a byte, it waits")
    check(loads.look([a: state(390)], running: { _ in true }, now: after(350)) == [a: 39], "a byte more: it loads")
}

// MARK: - The pad

@MainActor func pad() {
    check(PadRules.cardsLeave(.panel, dy: -1, ring: true) == .top && PadRules.cardsLeave(.panel, dy: -1, ring: false) == nil, "up from the launchers' cards: the ring, if there is one")
    check(PadRules.cardsLeave(.panel, dy: 1, ring: true) == nil && PadRules.cardsLeave(.top, dy: 1, ring: true) == .panel && PadRules.cardsLeave(.top, dy: 0, ring: true) == nil,
          "and down again")
    check(PadRules.back(.init(downloads: true, highlight: true)) == .downloads, "B closes the open list first")
}

// MARK: - Steam for Mac's own load

/// Its manifest says how far it is only once it pauses or ends; what it has received says it meanwhile.
@MainActor func macLoads() {
    let root = URL(fileURLWithPath: "/nowhere/Steam", isDirectory: true)
    var game = Game(appID: 892970, name: "Valheim", bottle: Bottle(name: "Steam for Mac", url: root), steamRoot: root, steamExeWindowsPath: "",
                    installDir: root.appendingPathComponent("steamapps/common/Valheim", isDirectory: true), sizeOnDisk: 0)
    let state = UpdateState(flags: 1030, toDownload: 1_000_000_000, downloaded: 0)
    let begun = Date(timeIntervalSince1970: 1_800_000_000)
    func percents(_ done: (Double) -> Double?) -> [Int??] {
        var loads = SteamLoads()
        return [0, 200, 400, 600].map { seconds in
            loads.look([game.gameID: LibraryModel.macProgress(game, state, fraction: { _ in done(seconds) })], running: { _ in true }, now: begun.addingTimeInterval(seconds))[game.gameID]
        }
    }
    game.platform = .mac
    let moving = percents { $0 / 1000 }
    check(moving == [.some(.some(0)), .some(.some(20)), .some(.some(40)), .some(.some(60))], "ten minutes of loading, its manifest silent: \(moving)")
    check(percents { _ in 0.3 }.last! == nil, "nothing comes in for five minutes: it waits again")
    check(LibraryModel.macProgress(game, state, fraction: { _ in nil }) == state, "not known: as the manifest says")
    var waits = state
    waits = UpdateState(flags: 6, toDownload: 1_000_000_000, downloaded: 0)
    check(LibraryModel.macProgress(game, waits, fraction: { _ in 0.5 }) == waits, "one that waits isn't asked about")
    game.platform = .windows
    check(LibraryModel.macProgress(game, state, fraction: { _ in 0.5 }) == state, "nor a Windows game")
}

// MARK: - The real model

/// What the scan leaves running comes in first: the launchers' cards (read off main, then a moment later) and the look at
/// the selected game's files. Each draws the model once, and on a busy Mac that lands in the middle of what's counted here.
@MainActor func scanSettled(_ model: LibraryModel) async {
    await model.launcherRefresh?.value
    while let update = model.launcherUpdate { await update.value }
    if let game = model.selected { _ = await model.insight(of: game) }
}

/// The player's updates with nothing behind them: no store asked, no Steam started.
@MainActor final class Idle: PlayerUpdateWork {
    func storeBusy(_ provider: Provider) -> Bool { false }
    func loadUpdate(_ id: GameID, progress: @escaping @MainActor (Double?) -> Void) async -> StoreUpdate { .skipped(.offline) }
    func updateStopped(_ id: GameID) async {}
    var facts = SteamUpdateWish.Facts()
    func steamUpdateFacts(for id: GameID) async -> SteamUpdateWish.Facts { facts }
    func startSteamForUpdates() async {}
    func wantSteamUpdate(_ id: GameID, _ wanted: Bool) {}
    func updateOver(_ id: GameID) async {}
    func updateEnded(_ update: PlayerUpdate, _ end: PlayerUpdateEnd) {}
    func keepAwake(playerUpdate name: String?) {}
}

@MainActor func model() async {
    let model = LibraryModel()
    ModelWorld.steamGame(10, "Waits", flags: 6, toDownload: 1_000_000, lastPlayed: 1_700_000_000)
    ModelWorld.steamGame(11, "Current", lastPlayed: 1_700_000_100)
    ModelWorld.steamGame(12, "Also waits", flags: 6, toDownload: 2_000_000)
    await ModelWorld.scan(model)
    let board = model.updatesBoard
    check(board.list.waiting.map(\.name) == ["Also waits", "Waits"] && board.list.open == 2, "the scan's updates are in the ring: \(board.list)")

    // The player's update moves there by itself.
    let work = Idle()
    work.facts = .init(update: UpdateState(flags: 1030, toDownload: 1_000_000, downloaded: 250_000), steamRunning: true, signedIn: true)
    model.playerUpdates.work = work
    model.playerUpdates.pause = .seconds(600)
    model.playerUpdates.log = { _ in }
    var redrawn = 0, modelRedrawn = 0
    let watch = [board.objectWillChange.sink { _ in redrawn += 1 }, model.objectWillChange.sink { _ in modelRedrawn += 1 }]
    model.playerUpdates.begin(.steam(10), name: "Waits", startsAfter: false)
    await model.playerUpdates.lookAtSteam()
    await ModelWorld.settle()
    await scanSettled(model)
    check(board.list.loading.map(\.size) == [1_000_000] && UpdatesPanel.state(board.list.loading[0], waiting: false)?.contains(Format.percent(25)) == true, "its size is the whole's: \(board.list.loading)")
    check(CoverCard.installedWords(updateOpen: true, updating: true) != CoverCard.installedWords(updateOpen: true, updating: false), "VoiceOver: it updates, or it waits")
    check(board.list.loading.map(\.percent) == [25] && board.list.waiting.map(\.name) == ["Also waits"], "the player's update loads: \(board.list)")
    (redrawn, modelRedrawn) = (0, 0)
    for step in 0..<20 {
        work.facts.update = UpdateState(flags: 1030, toDownload: 1_000_000, downloaded: 260_000 + Double(step) * 400)
        await model.playerUpdates.lookAtSteam()
        await ModelWorld.settle(2)
    }
    check(redrawn == 1 && modelRedrawn == 0, "twenty looks within one percent: the ring once, the library never (\(redrawn), \(modelRedrawn))")
    (redrawn, modelRedrawn) = (0, 0)
    for _ in 0..<20 { model.refreshUpdates() }
    check(redrawn == 0 && modelRedrawn == 0, "twenty looks with nothing new: nothing redraws (\(redrawn), \(modelRedrawn))")
    watch.forEach { $0.cancel() }

    // One panel at a time; it goes with a new page, and with the last open update.
    model.showingDownloads = true
    model.toggleUpdates()
    check(model.showingUpdates && !model.showingDownloads && model.topPanelOpen, "the updates in the downloads' place")
    model.showingDownloads = true
    check(!model.showingUpdates, "and back")
    model.showingDownloads = false
    PadFocus.shared.focus(UpdatesButton.id)
    model.toggleUpdates(byPad: true)
    check(PadFocus.shared.focused == UpdatesPanel.rowID(.steam(10)), "A on the ring: the highlight goes into the list")
    model.closeTopPanel()
    check(!model.showingUpdates && PadFocus.shared.focused == UpdatesButton.id, "B: closed, the highlight back on the ring")
    // △ from somewhere else on the page: back there, not up to the ring.
    PadFocus.shared.focus("home.play")
    model.toggleUpdates(byPad: true)
    model.toggleUpdates(byPad: true)
    check(!model.showingUpdates && PadFocus.shared.focused == "home.play", "closed: back where it was, got \(PadFocus.shared.focused ?? "nothing")")
    // From the games, where nothing is highlighted: nothing after it either.
    PadFocus.shared.clear()
    model.toggleUpdates(byPad: true)
    model.closeTopPanel()
    check(PadFocus.shared.focused == nil, "opened from the games: no highlight left, got \(PadFocus.shared.focused ?? "nothing")")
    // The keys and a click beside the panel close it the same way.
    PadFocus.shared.focus("home.play")
    model.toggleUpdates(byPad: true)
    (model.showingDownloads, model.showingUpdates) = (false, false)
    check(PadFocus.shared.focused == "home.play", "closed from outside: back where it was")
    PadFocus.shared.clear()

    for from in ["home", "library", "a page", "the launchers"] {
        switch from {
        case "library": model.goLibrary()
        case "a page":
            model.goHome()
            if let current = model.allGames.first(where: { $0.appID == 11 }) { model.reveal(current) }
            model.openDetail()
        case "the launchers": model.openLaunchers()
        default: model.goHome()
        }
        model.toggleUpdates()
        model.openUpdate(.steam(12))
        check(model.route.isDetail && model.selected?.appID == 12 && !model.showingUpdates, "from \(from): a row leads to the game's page (\(model.route), \(model.selected?.name ?? "-"))")
        check(model.launchingID == nil, "and starts nothing")
    }
    model.goHome()

    // Hidden: its name isn't in the list. Then all through: no ring, no list.
    if let game = model.allGames.first(where: { $0.appID == 12 }) { model.toggleHidden(game) }
    check(board.list.waiting.isEmpty && board.list.open == 1, "a hidden game's update isn't named")
    if let game = model.allGames.first(where: { $0.appID == 12 }) { model.toggleHidden(game) }
    await model.playerUpdates.callOff(.steam(10))
    ModelWorld.steamGame(10, "Waits", lastPlayed: 1_700_000_000)
    await ModelWorld.scan(model)
    check(board.list.done.map(\.name) == ["Waits"] && board.list.open == 1, "one is through: \(board.list)")
    model.toggleUpdates()
    ModelWorld.steamGame(12, "Also waits")
    // Steam was through with it before the library looked: the look at its manifest has it look again.
    let scanned = model.lastScan
    await model.lookAtSteamLoads()
    for _ in 0..<400 where model.lastScan == scanned || model.isScanning { await ModelWorld.settle(5) }
    check(board.list == UpdatesList() && !model.showingUpdates, "nothing open: no ring, no list")
}

// MARK: - Nothing cut off

/// Draws `content` off screen in a window of that size and gives the pad's controls in it, from the top left.
@MainActor func draw<V: View>(_ content: V, size: CGSize, scale: CGFloat, picture: String) async -> [String: CGRect] {
    let root = content.frame(width: size.width, height: size.height).font(size: 13)
        .environment(\.textScale, scale).environment(\.reduceMotion, true).preferredColorScheme(.dark)
    let window = NSWindow(contentRect: NSRect(x: -6_000, y: -6_000, width: size.width, height: size.height), styleMask: [.borderless],
                          backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: root)
    host.sizingOptions = []
    window.contentView = host
    window.orderFrontRegardless()
    defer {
        PadFocus.shared.clear()
        window.orderOut(nil)
        window.contentView = nil
    }
    for _ in 0..<10 {
        await ModelWorld.settle(40)
        host.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
    }
    if let folder = ProcessInfo.processInfo.environment["NIGHTFORGE_RENDER_OUT"], !folder.isEmpty,
       let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
        try? FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        host.cacheDisplay(in: host.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: folder).appendingPathComponent(picture + ".png"))
    }
    return PadFocus.shared.frames(in: window).mapValues { CGRect(x: $0.minX, y: size.height - $0.maxY, width: $0.width, height: $0.height) }
}

@MainActor func layout() async {
    let long = "The Elder Scrolls V: Skyrim Special Edition – Anniversary Upgrade"
    try? FileManager.default.removeItem(at: ModelWorld.steamapps)
    try? FileManager.default.createDirectory(at: ModelWorld.steamapps, withIntermediateDirectories: true)
    ModelWorld.steamGame(1, "REANIMAL", flags: 6, toDownload: 4_560_000_000, lastPlayed: 1_700_000_000)
    ModelWorld.steamGame(2, long, flags: 6, toDownload: 123_456_000_000)
    ModelWorld.steamGame(3, "Overwatch", flags: 6, toDownload: 1)
    ModelWorld.steamGame(4, "Another " + long, flags: 6, toDownload: 1)
    ModelWorld.steamGame(5, "Loads", flags: 1026, toDownload: 1_000_000_000, downloaded: 400_000_000)
    let few = LibraryModel()
    await ModelWorld.scan(few)
    let idle = Idle()  // Steam has begun none: the player's waits, with "Cancel" beside its name
    func prepare(_ model: LibraryModel) {
        model.playerUpdates.work = idle
        model.playerUpdates.pause = .seconds(600)
        model.playerUpdates.log = { _ in }
        model.playerUpdates.begin(.steam(4), name: "Another " + long, startsAfter: false)
        model.updatesBoard.steam = [.steam(1): 38, .steam(2): 7]
        model.refreshUpdates()
    }
    prepare(few)
    check(few.updatesBoard.list.loading.count == 2, "the updates are there: \(few.updatesBoard.list)")

    let screens: [(name: String, size: CGSize, scale: CGFloat, tv: Bool)] = [
        ("klein", CGSize(width: 980, height: 640), TextLevels.normal, false), ("klein-gross", CGSize(width: 980, height: 640), TextLevels.larger, false),
        // As tight as the smallest window gets with a pad's L1 and R1 and the battery in the bar.
        ("eng", CGSize(width: 830, height: 640), TextLevels.larger, false),
        ("mac", CGSize(width: 1440, height: 880), TextLevels.normal, false), ("tv", CGSize(width: 1920, height: 1080), TextLevels.tv, true),
        ("tv-gross", CGSize(width: 1920, height: 1080), TextLevels.tvLarger, true), ("tv-1280", CGSize(width: 1280, height: 720), TextLevels.tvLarger, true),
    ]
    // The long list's games come only once the short one is drawn: that model looks at the disk again by itself while a game
    // loads, and on a busy Mac it had them all before its last pictures (25.12.2026).
    var many = few
    for kind in ["wenige", "viele"] {
        if kind == "viele" {
            for index in 100..<140 { ModelWorld.steamGame(index, "Game \(index)", flags: 6, toDownload: 1_000_000) }
            many = LibraryModel()
            await ModelWorld.scan(many)
            prepare(many)
            check(many.updatesBoard.list.open == 44, "and many of them: \(many.updatesBoard.list.open)")
        }
        let model = many
        for language in [AppLanguage.german, .english] {
            UserDefaults.standard.set(language.rawValue, forKey: AppLanguage.storageKey)
            for screen in screens {
                Theme.margins = TVRules.margins(onTV: screen.tv, screen: screen.size)
                DialogRoom.assumedWindow = screen.size
                let area = CGRect(origin: .zero, size: screen.size).insetBy(dx: Theme.gutter - 1, dy: 0)
                let what = "\(screen.name)-\(kind)-\(language.rawValue)"
                model.showingUpdates = true
                // The bar and the list, never LibraryView: that one starts what the whole app starts.
                let view = ZStack(alignment: .topLeading) {
                    Theme.night
                    VStack(alignment: .leading, spacing: 0) {
                        TopBar().padZone(.top)
                        if let game = model.allGames.first(where: { $0.appID == 1 }) {
                            GameDetail(game: game, compact: true).padding(.leading, Theme.gutter).frame(width: max(360, min(600, screen.size.width * 0.36 + 24 - Theme.gutter)) + Theme.gutter)
                        }
                    }
                    TopPanel()
                }
                let controls = await draw(view.environmentObject(model), size: screen.size, scale: screen.scale, picture: what)
                model.showingUpdates = false
                guard let ring = controls[UpdatesButton.id] else { check(false, "\(what): the ring is there"); continue }
                // The bar's outermost: "Home" on the left, the launchers on the right with the clock after them.
                for (id, frame) in controls where id.hasPrefix("top.") {
                    check(area.contains(CGRect(x: frame.minX, y: 1, width: frame.width, height: 1)), "\(what): \(id) reaches past the window's margins: \(frame)")
                    check(id == UpdatesButton.id || !frame.insetBy(dx: 1, dy: 1).intersects(ring), "\(what): the ring lies over \(id)")
                }
                let rows = controls.filter { $0.key.hasPrefix("updates.") }
                check(rows.count >= (kind == "wenige" ? 5 : 4) && rows["updates.steam.1"] != nil, "\(what): the list's rows are there: \(rows.count)")
                check(model.updatesBoard.list.loading.count == 2, "\(what): two of them load")
                for (id, frame) in rows {
                    check(frame.minX >= area.minX && frame.maxX <= area.maxX, "\(what): \(id) reaches past the side: \(frame)")
                    check(frame.minY > ring.maxY, "\(what): \(id) lies under the top bar: \(frame)")
                }
                if kind == "wenige" {
                    if let name = rows["updates.steam.4"], let cancel = rows["updates.steam.4.cancel"] {
                        check(name.contains(cancel) && abs(name.width - (rows["updates.steam.3"]?.width ?? 0)) < 1, "\(what): \"Cancel\" stands in its row, which is as wide as the others: \(name), \(cancel)")
                    } else {
                        check(false, "\(what): the player's own can be called off here")
                    }
                    // All of them to be seen, and the long name on more lines than the short one's.
                    check(rows.values.allSatisfy { $0.maxY < screen.size.height - Theme.margins.bottom }, "\(what): the rows end above the foot")
                    check((rows["updates.steam.2"]?.height ?? 0) > (rows["updates.steam.1"]?.height ?? 0) + 8, "\(what): a long name wraps instead of losing its end")
                }
            }
        }
    }
    UserDefaults.standard.removeObject(forKey: AppLanguage.storageKey)

    // Down with the pad reaches every one of the forty-odd.
    Theme.margins = TVRules.normal
    let size = CGSize(width: 980, height: 640)
    DialogRoom.assumedWindow = size
    let window = NSWindow(contentRect: NSRect(x: -6_000, y: -6_000, width: size.width, height: size.height), styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: UpdatesPanel(board: many.updatesBoard).padZone(.panel).environmentObject(many).environment(\.reduceMotion, true)
        .frame(width: size.width, height: size.height, alignment: .top))
    host.sizingOptions = []
    window.contentView = host
    window.orderFrontRegardless()
    await ModelWorld.settle(200)
    host.layoutSubtreeIfNeeded()
    var reached: Set<String> = []
    for _ in 0..<60 {
        PadFocus.shared.move(dx: 0, dy: 1, in: window, within: .panel)
        await ModelWorld.settle(260)  // the list scrolls to it, a held direction steps no faster than its reveal
        if let id = PadFocus.shared.focused { reached.insert(id) }
    }
    check(reached.count == 44, "the pad reaches every row: \(reached.count)")
    let row = UpdatesPanel.rowID(.steam(4))
    PadFocus.shared.focus(row)
    await ModelWorld.settle(260)
    PadFocus.shared.move(dx: 1, dy: 0, in: window, within: .panel)
    check(PadFocus.shared.focused == row + ".cancel", "right of its row: \"Cancel\" (\(PadFocus.shared.focused ?? "-"))")
    PadFocus.shared.move(dx: -1, dy: 0, in: window, within: .panel)
    check(PadFocus.shared.focused == row, "and left again: the row (\(PadFocus.shared.focused ?? "-"))")
    PadFocus.shared.clear()
    window.orderOut(nil)
    window.contentView = nil
    DialogRoom.assumedWindow = nil
}

@main
struct UpdatesBoardTest {
    @MainActor static func main() async {
        ModelWorld.begin()
        check(!EpicFreeGames.isOn, "nothing here asks a store")
        rules()
        steamLoads()
        macLoads()
        pad()
        await model()
        await layout()
        if failures > 0 {
            print("\(failures) failure(s)")
            exit(1)
        }
        print("✓ UpdatesBoardTest")
    }
}
