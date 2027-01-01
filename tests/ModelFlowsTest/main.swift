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

@MainActor func clean() {
    try? FileManager.default.removeItem(at: ModelWorld.steamapps)
    try? FileManager.default.createDirectory(at: ModelWorld.steamapps, withIntermediateDirectories: true)
    for key in UserDefaults.standard.dictionaryRepresentation().keys { UserDefaults.standard.removeObject(forKey: key) }
    Toasts.shared.dismiss()
}

@MainActor func game(_ model: LibraryModel, _ name: String) -> Game? { model.allGames.first { $0.name == name } }

/// Waits until `done` holds, three seconds at most. A fixed pause is a bet on the Mac: 80 ms for a beat of 30 ms
/// was lost once with two series running (14.11.), and the series was red for nothing.
@MainActor func until(_ done: () -> Bool) async {
    let start = Date()
    while !done(), Date().timeIntervalSince(start) < 3 { await ModelWorld.settle(20) }
}

@MainActor func downloads() async {
    clean()
    let model = LibraryModel()
    ModelWorld.steamGame(10, "Finished Soon", flags: 1026, size: 1000, toDownload: 1000, downloaded: 500)
    ModelWorld.steamGame(11, "Second One", flags: 1026, size: 1000, toDownload: 1000, downloaded: 100)
    ModelWorld.steamGame(12, "Installed", lastPlayed: 1_700_000_000)
    await ModelWorld.scan(model)
    check(model.downloads.map(\.name).sorted() == ["Finished Soon", "Second One"], "what downloads is listed: \(model.downloads.map(\.name))")
    if case .downloading(let fraction?)? = game(model, "Finished Soon")?.install {
        check(abs(fraction - 0.5) < 0.001, "its progress: \(fraction)")
    } else {
        check(false, "a game on its way shows as downloading: \(String(describing: game(model, "Finished Soon")?.install))")
    }
    check(model.canUninstall(game(model, "Finished Soon")!), "a download can be cancelled")
    // The main button of a game on its way opens the downloads (E10, decided 25.12.2026); by mouse without a highlight.
    PadFocus.shared.clear()
    model.controllerConnected = false
    model.reveal(game(model, "Finished Soon")!)
    check(model.selected?.name == "Finished Soon", "the game on its way is the chosen one: \(model.selected?.name ?? "none")")
    model.primaryAction()
    check(model.showingDownloads && PadFocus.shared.focused == nil, "its button opens the downloads")
    model.showingDownloads = false
    model.controllerConnected = true
    model.primaryAction()
    check(model.showingDownloads && PadFocus.shared.focused == "downloads.close", "with the pad the highlight goes along")
    model.closeDownloads()
    check(PadFocus.shared.focused == nil, "and away again: it stood nowhere, the games had the pad")
    PadFocus.shared.focus("play")
    model.primaryAction()
    model.closeDownloads()
    check(PadFocus.shared.focused == "play", "from a game's page back to its button: \(PadFocus.shared.focused ?? "nowhere")")
    model.showingDownloads = true  // over the ring, as its own button does
    PadFocus.shared.focus("downloads.close")
    model.closeDownloads()
    check(PadFocus.shared.focused == "top.downloads", "opened over the ring: back to the ring")
    // The button itself takes the click then, too: `primaryAction` above is only what A and Return reach (final audit).
    let half = InstallState.downloading(0.5)
    func takes(_ install: InstallState, launching: Bool = false, asks: Bool = false, gone: Bool = false, uninstalling: Bool = false) -> Bool {
        PlayButton.takesClick(install: install, launching: launching, asksInSteam: asks, unavailable: gone, uninstalling: uninstalling)
    }
    check(takes(half) && !takes(half, gone: true) && !takes(half, uninstalling: true) && !takes(half, launching: true), "a click on a download opens the downloads")
    check(takes(.installed, launching: true, asks: true) && !takes(.installed, launching: true) && !takes(.installed, gone: true), "the rest as before")
    model.controllerConnected = false
    PadFocus.shared.clear()
    model.showingDownloads = true

    // One done: the panel stays for the other, the player hears of it.
    ModelWorld.steamGame(10, "Finished Soon")
    await ModelWorld.scan(model)
    check(model.downloads.map(\.name) == ["Second One"], "the finished one leaves the list")
    check(model.showingDownloads, "the panel stays while another downloads")
    check(Toasts.shared.current?.message.contains("Finished Soon") == true, "the finished game is announced: \(String(describing: Toasts.shared.current?.message))")
    check(Toasts.shared.current?.action != nil, "with a Play button")

    // A later scan says nothing new.
    Toasts.shared.dismiss()
    await ModelWorld.scan(model)
    check(Toasts.shared.current == nil, "announced once")

    // The last one: the panel goes with it.
    ModelWorld.steamGame(11, "Second One")
    await ModelWorld.scan(model)
    check(model.downloads.isEmpty && !model.showingDownloads, "the panel goes with the last download")

    // Two at once are one message.
    ModelWorld.steamGame(20, "One", flags: 1026, size: 1000, toDownload: 1000, downloaded: 1)
    ModelWorld.steamGame(21, "Two", flags: 1026, size: 1000, toDownload: 1000, downloaded: 1)
    await ModelWorld.scan(model)
    ModelWorld.steamGame(20, "One")
    ModelWorld.steamGame(21, "Two")
    Toasts.shared.dismiss()
    await ModelWorld.scan(model)
    check(Toasts.shared.current?.message.contains("2") == true, "two finished: a count: \(String(describing: Toasts.shared.current?.message))")

    // Cancelled from Steam: it just goes, no message that it's ready.
    ModelWorld.steamGame(30, "Cancelled", flags: 1026, size: 1000, toDownload: 1000, downloaded: 1)
    await ModelWorld.scan(model)
    ModelWorld.removeSteamGame(30, "Cancelled")
    Toasts.shared.dismiss()
    await ModelWorld.scan(model)
    check(Toasts.shared.current == nil, "a cancelled download isn't announced as ready")
    check(game(model, "Cancelled") == nil, "and is gone")
}

/// A download that ends while a game has the Mac: its setup waits and follows, instead of coming with the first Play.
@MainActor func setsUpLater() async {
    clean()
    // The queue by itself, by the number of its look and not by the clock: a game has the Mac for ten looks, then it's free for
    // one look less than it takes, then the next game has it until the twentieth.
    let calm = PrepareQueue.calmLooks
    var looks = 0, done: [String] = [], at: [Int] = [], working = 0, together = 0
    let queue = PrepareQueue(busy: { looks += 1; return looks <= 10 || (looks >= 10 + calm && looks <= 20) }, setUp: { game in
        working += 1
        together = max(together, working)
        at.append(looks)
        await ModelWorld.settle(20)
        working -= 1
        done.append(game.id)
    })
    queue.pause = .milliseconds(1)
    queue.add(.steam(1)); queue.add(.steam(2)); queue.add(.steam(1))
    check(queue.waiting == [.steam(1), .steam(2)], "each game waits once: \(queue.waiting)")
    await until { done.count == 2 }
    check(at.first == 20 + calm, "not while a game has the Mac, nor in the short gap between two: at look \(at)")
    check(at == [20 + calm, 20 + 2 * calm] && done == ["1", "2"] && together == 1, "one after the other, the Mac free for each: \(done) at \(at), \(together) at once")
    check(queue.waiting.isEmpty, "then nobody waits")
    queue.add(.steam(3))
    await until { done.count == 3 }
    check(done.last == "3", "and a later one starts it again: \(done)")

    // The model: `move` stands for the busy Mac here (a running game is one of this Mac's processes).
    try? FileManager.default.createDirectory(at: GameLog.url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try? Data().write(to: GameLog.url)  // only an existing log gets lines
    let model = LibraryModel()
    model.prepareLater.pause = .milliseconds(5)
    for (id, name) in [(50, "Ends Meanwhile"), (51, "Gone Again")] {
        ModelWorld.steamGame(id, name, flags: 1026, size: 1000, toDownload: 1000, downloaded: 1)
    }
    ModelWorld.steamGame(52, "On The Move")
    await ModelWorld.scan(model)
    model.move = GameMove(game: game(model, "On The Move")!, drive: "T7", progress: CopyProgress())
    ModelWorld.steamGame(50, "Ends Meanwhile")
    ModelWorld.steamGame(51, "Gone Again")
    await ModelWorld.scan(model)
    check(Set(model.prepareLater.waiting) == [.steam(50), .steam(51)], "both downloads ended, both wait: \(model.prepareLater.waiting)")
    ModelWorld.removeSteamGame(51, "Gone Again")
    await ModelWorld.scan(model)
    model.move = nil
    await until { model.prepareLater.waiting.isEmpty }
    check(model.prepareLater.waiting.isEmpty, "the Mac is free: nobody waits any more")
    // Without an engine in this home nothing is installed: the log says whose turn it was.
    let log = (try? String(contentsOf: GameLog.url, encoding: .utf8)) ?? ""
    check(log.contains("Ends Meanwhile: its setup follows now"), "the game's setup follows")
    check(!log.contains("Gone Again: its setup"), "one uninstalled meanwhile gets none")

    // With the Mac free it starts at once, as before.
    ModelWorld.steamGame(53, "At Once", flags: 1026, size: 1000, toDownload: 1000, downloaded: 1)
    await ModelWorld.scan(model)
    ModelWorld.steamGame(53, "At Once")
    await ModelWorld.scan(model)
    check(model.prepareLater.waiting.isEmpty, "a free Mac: no waiting")
}

/// What a session leaves to say (AfterPlay): a line that goes by itself, one question at most, the sheet for a save that
/// couldn't go up.
@MainActor func afterPlay() async {
    clean()
    typealias Ask = AfterPlay
    check(Ask.question(crashed: false, offersCompatible: true, rated: true, askedBefore: false) == nil, "an ordinary evening with a rated game: nothing to ask")
    check(Ask.question(crashed: false, offersCompatible: true, rated: false, askedBefore: true) == nil, "nor with one that was asked about once")
    check(Ask.question(crashed: false, offersCompatible: true, rated: false, askedBefore: false) == .firstRound, "the first one asks how it ran")
    check(Ask.question(crashed: true, offersCompatible: true, rated: false, askedBefore: false) == .crashed, "a crash comes first, and is the only question")
    check(Ask.question(crashed: true, offersCompatible: true, rated: true, askedBefore: true) == .crashed, "whatever was said before")
    check(Ask.question(crashed: true, offersCompatible: false, rated: true, askedBefore: false) == nil, "a crash with nothing to offer asks nothing")

    try? FileManager.default.createDirectory(at: GameLog.url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try? Data().write(to: GameLog.url)
    let model = LibraryModel()
    ModelWorld.steamGame(60, "Evening Game")
    await ModelWorld.scan(model)
    guard let evening = game(model, "Evening Game") else { return check(false, "the game is there") }
    let id = evening.gameID

    // The crash report: only one from the session's end, and none when the player ended it from Nightforge's menu.
    let now = Date(), dump = evening.installDir.appendingPathComponent("crash.dmp")
    var round = SessionSummary(game: evening, minutes: 57, totalBefore: 100, startedAt: now.addingTimeInterval(-57 * 60), endedAt: now)
    func written(_ before: TimeInterval) {
        try? Data("MDMP".utf8).write(to: dump)
        try? FileManager.default.setAttributes([.modificationDate: now.addingTimeInterval(-before)], ofItemAtPath: dump.path)
    }
    var asks = await Ask.question(after: round)
    check(asks == .firstRound, "no report: the first round's question: \(String(describing: asks))")
    written(5)
    asks = await Ask.question(after: round)
    check(asks == .crashed, "a report from its end: it crashed: \(String(describing: asks))")
    written(40 * 60)
    asks = await Ask.question(after: round)
    check(asks == .firstRound, "one it played on after for 40 minutes: no crash")
    written(5)
    LaunchHealth.playerQuit(id, at: now.addingTimeInterval(-8))
    asks = await Ask.question(after: round)
    check(asks == .firstRound, "ended from Nightforge's menu: what it writes then is no crash of the player's")
    clean()  // the settings with it
    ModelWorld.steamGame(60, "Evening Game")
    written(5)

    // Asked once: after a crash until the player's graphics change, after a first round for good.
    Ask.noteAsked(.crashed, id)
    asks = await Ask.question(after: round)
    check(asks == .firstRound, "left as it is: not asked again with the same graphics")
    GameOptionsStore.choose(.custom, for: id)
    asks = await Ask.question(after: round)
    check(asks == .crashed, "other graphics: asked again")
    GameOptionsStore.choose(.compatible, for: id)
    check(!Ask.offersCompatible(evening), "on “Most compatible” already: nothing to offer")
    GameOptionsStore.save(GameOptions(), for: id)
    var mac = evening
    mac.platform = .mac
    check(!Ask.offersCompatible(mac), "a Mac version has no such setting")
    Ask.noteAsked(.crashed, id)
    Ask.noteAsked(.firstRound, id)
    asks = await Ask.question(after: round)
    check(asks == nil, "asked about its first round: a line from now on")

    // The line, with Steam's record of the save: under way it stays, then says so in place and goes by itself.
    let record = Engine.steamRoot.appendingPathComponent("userdata/1/60/remotecache.vdf")
    func cloud(_ state: Int, _ date: Date) {
        try? FileManager.default.createDirectory(at: record.deletingLastPathComponent(), withIntermediateDirectories: true)
        let text = "\"60\"\n{\n\t\"save.dat\"\n\t{\n\t\t\"syncstate\"\t\t\"\(state)\"\n\t}\n}\n"
        try? text.write(to: record, atomically: true, encoding: .utf8)
        try? FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: record.path)
    }
    let toasts = Toasts.shared
    cloud(3, now)
    model.sayAfterPlay(round, question: Task { nil })
    await until { toasts.current != nil }
    let first = toasts.current
    check(first?.message == L10n.t("%@ played", Format.playtime(57)) && first?.note?.symbol == nil && first?.stays == true,
          "how long, and the save under way: \(String(describing: first))")
    check(model.sessionSummary == nil, "no sheet for an ordinary round")
    cloud(1, Date())
    await until { toasts.current?.stays == false }
    check(toasts.current?.note == Toasts.Note(L10n.t("Save backed up"), symbol: "checkmark.icloud", good: true), "the save is up: \(String(describing: toasts.current?.note))")
    check(toasts.current?.id == first?.id, "said in the same line")
    let start = Date()
    while toasts.current != nil, Date().timeIntervalSince(start) < 8 { await ModelWorld.settle(50) }
    check(toasts.current == nil && Date().timeIntervalSince(start) > 3, "it goes by itself after a few seconds: \(Date().timeIntervalSince(start))")

    // The next start takes a waiting line away, and nothing comes after it.
    cloud(3, now)
    model.sayAfterPlay(round, question: Task { nil })
    await until { toasts.current != nil }
    model.endAfterPlay()
    check(toasts.current == nil, "the next start: the line goes")
    cloud(1, Date())
    await ModelWorld.settle(2300)
    check(toasts.current == nil && model.sessionSummary == nil, "and stays away")

    // A question: the sheet and no line. Nothing at all in a run of game tests.
    model.sayAfterPlay(round, question: Task { .firstRound })
    await until { model.sessionSummary != nil }
    check(model.sessionSummary?.question == .firstRound && toasts.current == nil, "a question brings the sheet")
    model.endAfterPlay()
    check(model.sessionSummary == nil, "the next start closes it")
    GameTest.active = true
    model.sayAfterPlay(round, question: Task { .firstRound })
    await ModelWorld.settle(100)
    check(model.sessionSummary == nil && toasts.current == nil, "game tests: neither")
    GameTest.active = false

    // GOG's save that couldn't go up: the sheet, without a question – or the line, with another sheet open.
    let gog = Game(gameID: GameID(provider: .gog, id: "60"), name: "From GOG", bottle: Engine.bottle, steamRoot: Engine.steamRoot,
                   steamExeWindowsPath: "", installDir: evening.installDir, sizeOnDisk: 1)
    round = SessionSummary(game: gog, minutes: 5, totalBefore: 0, startedAt: now, endedAt: now)
    model.storeSaves[gog.gameID] = .failed
    model.sayAfterPlay(round, question: Task { nil })
    await until { model.sessionSummary != nil }
    check(model.sessionSummary != nil && model.sessionSummary?.question == nil && toasts.current == nil, "the save stayed here: the sheet says so")
    model.endAfterPlay()
    // Different saves here and there: the sheet the first time, the line from then on, and the sheet again after they agreed once.
    model.storeSaves[gog.gameID] = .conflict
    model.sayAfterPlay(round, question: Task { nil })
    await until { model.sessionSummary != nil }
    check(model.sessionSummary != nil && toasts.current == nil, "two different saves: the sheet says so, once")
    model.endAfterPlay()
    model.sayAfterPlay(round, question: Task { nil })
    await until { toasts.current != nil }
    check(model.sessionSummary == nil && toasts.current?.note == Toasts.Note(L10n.t("Two different saves"), symbol: "exclamationmark.icloud"), "after that the line")
    toasts.dismiss()
    model.storeSaves[gog.gameID] = .synced
    model.sayAfterPlay(round, question: Task { nil })
    await until { toasts.current != nil }
    toasts.dismiss()
    check(AfterPlay.opensSheet(.conflict, gog.gameID), "they agreed since: the next time counts as the first")
    model.storeSaves[gog.gameID] = .failed
    model.showingSettings = true
    model.sayAfterPlay(round, question: Task { nil })
    await until { toasts.current != nil }
    check(model.sessionSummary == nil && toasts.current?.note?.symbol == "exclamationmark.icloud", "at something else by then: only the line")
    model.showingSettings = false
    toasts.dismiss()

    // "Rate …" in the game's menu, once it has been played or rated.
    check(!model.menuActions(for: evening).contains(.rate), "never played, never rated: nothing to rate")
    GameRatings.save(GameRating(good: false, issues: [.stutters, .sound]), for: id)
    check(model.menuActions(for: evening).contains(.rate), "a rating can be changed")
    model.perform(.rate, on: evening)
    check(model.ratingGame?.id == evening.id && model.openSheets == ["ratingGame"], "its sheet: \(model.openSheets)")
    model.closeAllSheets()
    check(model.ratingGame == nil, "a quit closes it")
    check(GameRating(good: false, issues: [.stutters, .sound]).label == "\(L10n.t("With problems")) (\(L10n.t("Stutters")), \(L10n.t("Sound")))", "the answer in a line")
    toasts.dismiss()
}

@MainActor func staysOnItsGame() async {
    clean()
    let model = LibraryModel()
    ModelWorld.steamGame(40, "Alpha", lastPlayed: 1_700_000_300)
    ModelWorld.steamGame(41, "Beta", lastPlayed: 1_700_000_200)
    ModelWorld.steamGame(42, "Gamma", lastPlayed: 1_700_000_100)
    await ModelWorld.scan(model)
    model.goLibrary()
    model.filters.sort = .recent
    guard let index = model.games.firstIndex(where: { $0.name == "Gamma" }) else { return check(false, "Gamma is shown") }
    model.select(index)
    model.openDetail()
    guard case .detail = model.route else { return check(false, "its page opens") }

    // Another game was just played: the order changes under the page.
    ModelWorld.steamGame(42, "Gamma", lastPlayed: 1_700_000_100)
    ModelWorld.steamGame(41, "Beta", lastPlayed: 1_700_000_900)
    await ModelWorld.scan(model)
    check(model.selected?.name == "Gamma", "the page stays on its game when the order changes: \(String(describing: model.selected?.name))")
    check(model.route.isDetail, "and stays open")
    model.back()
    check(model.route == .library && model.selected?.name == "Gamma", "back in the library on the same game")
    check(model.forwardTarget?.isDetail == true, "forward leads to the page again")
    model.forward()
    check(model.route.isDetail && model.selected?.name == "Gamma", "forward reopens its page")

    // The game goes while its page is open.
    ModelWorld.removeSteamGame(42, "Gamma")
    await ModelWorld.scan(model)
    check(model.route == .library, "its game gone, the page leaves to where it came from: \(model.route)")
    check(model.selected != nil, "with something selected")
    check(model.forwardTarget == nil, "and nothing to go forward to")

    // From Home.
    model.goHome()
    model.selectOnHome(place: 0)
    let first = model.selected
    model.openDetail()
    check(model.route == .detail(gameID: first?.id ?? "", from: .home), "a page opened from Home says so")
    model.back()
    check(model.route == .home && model.selected?.id == first?.id, "and goes back there")

    // The search: Home opens the library for it, and comes back without it.
    model.searchText = "bet"
    check(model.route == .library && model.games.map(\.name) == ["Beta"], "a search shows in the library: \(model.games.map(\.name))")
    check(model.backTarget == nil, "back first drops the search")
    model.back()
    check(model.searchText.isEmpty && model.route == .library, "and stays in the library")
    model.back()
    check(model.route == .home, "then Home")

    // A search that finds nothing, then a detail isn't reachable.
    model.searchText = "zzzz"
    check(model.games.isEmpty && model.selected == nil, "nothing found, nothing selected")
    model.openDetail()
    check(model.route == .library, "no page without a game")
    model.searchText = ""
}

@MainActor func marks() async {
    clean()
    let model = LibraryModel()
    ModelWorld.steamGame(50, "Marked", lastPlayed: 1_700_000_500)
    ModelWorld.steamGame(51, "Other", lastPlayed: 1_700_000_400)
    await ModelWorld.scan(model)
    let marked = game(model, "Marked")!

    model.togglePinned(marked)
    check(model.isPinned(marked), "pinned")
    model.toggleHidden(marked)
    check(model.isHidden(marked) && !model.isPinned(marked), "hiding takes the pin away")
    check(!model.games.contains { $0.id == marked.id }, "and out of what's shown")
    // Undo.
    Toasts.shared.current?.action?.run()
    check(!model.isHidden(marked) && model.isPinned(marked), "Undo brings the game and its pin back")

    // Hidden, the list of hidden games shows it; the last one brought back closes the list.
    model.toggleHidden(marked)
    model.goLibrary()
    model.toggleShowingHidden()
    check(model.showingHidden && model.games.map(\.name) == ["Marked"], "the hidden list: \(model.games.map(\.name))")
    model.toggleHidden(model.games[0])
    check(!model.showingHidden && !model.hiddenGames.contains(marked.gameID), "the last one back closes it")

    // Off Home until played; a pin brings it back.
    model.goHome()
    await ModelWorld.scan(model)
    let onHome = game(model, "Marked")!
    check(model.isOnHome(onHome), "on Home to begin with")
    model.removeFromHome(onHome)
    check(!model.isOnHome(onHome), "off Home")
    check(model.games.contains { $0.id == onHome.id }, "the collection keeps it")
    Toasts.shared.current?.action?.run()
    check(model.isOnHome(onHome), "Undo puts it back")
    model.removeFromHome(onHome)
    model.togglePinned(onHome)
    check(model.isOnHome(onHome) && model.offHome.isEmpty, "a pin brings it back: \(model.offHome)")

    // Play Later: the list's last game gone, the library is back.
    model.goLibrary()
    model.toggleLater(onHome)
    check(model.isLater(onHome) && model.laterCount == 1, "on the list")
    model.filters.later = true
    check(model.games.map(\.name) == ["Marked"], "the list shows it")
    model.toggleLater(onHome)
    check(!model.filters.later && model.games.count == 2, "its last game gone, the whole library")

    // The pinned games' order (Settings › Home), and what happens to it.
    ModelWorld.steamGame(52, "Third", lastPlayed: 1_700_000_300)
    await ModelWorld.scan(model)
    for name in ["Other", "Third"] where !model.isPinned(game(model, name)!) { model.togglePinned(game(model, name)!) }
    func pinned() -> [String] { model.pinnedHomeGames.map(\.name) }
    check(pinned() == ["Marked", "Other", "Third"], "pinned games by name to begin with: \(pinned())")
    model.movePin(game(model, "Third")!, by: -1)
    check(pinned() == ["Marked", "Third", "Other"], "a place up: \(pinned())")
    model.movePin(game(model, "Marked")!, by: -1)
    check(pinned() == ["Marked", "Third", "Other"], "past the top nothing happens: \(pinned())")
    check(model.homeRail.prefix(3).map { model.games[$0].name } == ["Marked", "Third", "Other"], "Home goes by that order: \(model.homeRail.map { model.games[$0].name })")
    let sameOrder = LibraryModel()
    await ModelWorld.scan(sameOrder)
    check(sameOrder.pinnedHomeGames.map(\.name) == ["Marked", "Third", "Other"], "it's there at the next start")
    model.togglePinned(game(model, "Third")!)
    model.togglePinned(game(model, "Third")!)
    check(pinned() == ["Marked", "Other", "Third"], "pinned again it goes behind, not to a place it once had: \(pinned())")
    model.setHomeSource(.pinned, false)
    check(model.homeSources.isOn(.pinned) == false, "the source goes off")
    model.setHomeSource(.pinned, true)
    model.togglePinned(game(model, "Other")!)
    model.togglePinned(game(model, "Third")!)

    // They stay.
    model.toggleHidden(game(model, "Other")!)
    let later = LibraryModel()
    await ModelWorld.scan(later)
    check(later.isPinned(game(later, "Marked")!), "a pin is there at the next start")
    check(later.isHidden(game(later, "Other")!), "as is what's hidden")
    check(!later.games.contains { $0.name == "Other" }, "and it's not shown")
}

@MainActor func twoStores() async {
    clean()
    ModelWorld.gogLibrary([("1207658924", "Twin Game"), ("1207658925", "Only On GOG")])
    let model = LibraryModel()
    ModelWorld.steamGame(60, "Twin Game", lastPlayed: 1_700_000_000)
    await ModelWorld.scan(model)
    check(model.allGames.filter { $0.name == "Twin Game" }.count == 2, "each store's entry: \(model.allGames.map(\.name))")
    let cards = model.cards.filter { $0.name == "Twin Game" }
    check(cards.count == 1, "one card")
    guard let card = cards.first else { return }
    check(card.provider == .steam && card.isInstalled, "the card is the copy on the Mac: \(card.provider)")
    check(card.providers.contains(.gog) && card.providers.contains(.steam), "it knows both stores")
    check(model.visibleCount == 2, "counted once: \(model.visibleCount)")

    // A mark holds for both stores.
    model.toggleHidden(card)
    check(model.isHidden(model.allGames.first { $0.name == "Twin Game" && $0.provider == .gog }!), "hidden in every store")
    Toasts.shared.current?.action?.run()

    // Pick the store: the page stays on the card.
    model.goLibrary()
    guard let index = model.games.firstIndex(where: { $0.name == "Twin Game" }) else { return check(false, "the card is shown") }
    model.select(index)
    model.openDetail()
    model.chooseStore(.gog, for: card)
    check(model.selected?.provider == .gog, "the store picked: \(String(describing: model.selected?.provider))")
    check(model.route.isDetail && model.selected?.name == "Twin Game", "the page stays on its card")
    // Picked store isn't installed; a store it doesn't have can't be picked.
    model.chooseStore(.epic, for: model.selected!)
    check(model.selected?.provider == .gog, "a store it isn't in")

    // A game on GOG only downloads through GOG, whose sign-in has run out here: nothing starts, the store's asked for.
    check(!model.canUninstall(game(model, "Only On GOG")!), "nothing to remove of a game that isn't on the Mac")
}

@MainActor func rules() async {
    clean()
    let model = LibraryModel()
    ModelWorld.steamGame(70, "Safe", lastPlayed: 1_700_000_000)
    ModelWorld.steamGame(71, "Folder Gone")
    await ModelWorld.scan(model)
    let safe = game(model, "Safe")!

    check(model.canMove(safe), "an installed game can move")
    check(model.canUninstall(safe), "and go")
    check(model.canForgetDrive, "nothing's going on")

    // A game moving: what Steam would be stopped for has to wait, and nothing else moves or goes.
    let progress = CopyProgress()
    model.move = GameMove(game: safe, drive: "T7", progress: progress)
    // The hint bar asks at every drawing: only a press hears about it.
    Toasts.shared.dismiss()
    check(model.heldByMove(safe) && Toasts.shared.current == nil, "asked by a view: no message")
    check(!model.menuActions(for: safe).isEmpty && Toasts.shared.current == nil, "nor by the quick menu")
    check(model.waitsForMove(safe), "the moving game waits")
    check(Toasts.shared.current != nil, "a press says why")
    Toasts.shared.dismiss()
    check(model.waitsForMove(game(model, "Folder Gone")!), "another game of the same Steam too: Steam is closed")
    check(!model.canMove(game(model, "Folder Gone")!), "one move at a time")
    check(!model.canUninstall(safe), "no uninstall meanwhile")
    check(!model.canForgetDrive, "no drive forgotten meanwhile")
    model.cancelMove()
    check(progress.cancelled, "Cancel reaches the copy")
    model.move?.phase = .finishing
    let again = CopyProgress()
    model.move = GameMove(game: safe, drive: "T7", phase: .finishing, progress: again)
    model.cancelMove()
    check(!again.cancelled, "once the store has been told, it can't be called off")
    model.move = nil

    // The folder is gone behind Steam's back.
    try? FileManager.default.removeItem(at: game(model, "Folder Gone")!.installDir)
    check(!model.canMove(game(model, "Folder Gone")!), "no move without its folder")

    // Questions: the same way out from each.
    model.requestUninstall(safe)
    check(model.pendingUninstall?.id == safe.id, "the question is asked")
    model.closeAllSheets()
    check(model.pendingUninstall == nil, "and closes with the rest")
    // The answer comes after something began that the removal would cut off (a move here; a game started from its own
    // app the same way): nothing goes, and it says why.
    model.requestUninstall(safe)
    model.move = GameMove(game: game(model, "Folder Gone")!, drive: "T7", progress: CopyProgress())
    model.confirmUninstall()
    await ModelWorld.settle(100)
    check(model.pendingUninstall == nil && model.uninstallingID == nil && FileManager.default.fileExists(atPath: safe.installDir.path),
          "an answer that comes too late removes nothing")
    check(model.errorMessage?.contains("Safe") == true, "and says why: \(String(describing: model.errorMessage))")
    model.errorMessage = nil
    model.move = nil
    model.answerSaveChoice(takeNewer: true)  // no question open: nothing happens
    check(model.saveChoice == nil, "an answer without a question")
    model.showingSettings = true
    model.openLaunchers()
    check(!model.showingSettings && model.route == .launchers, "the launchers come out of Settings")
    model.goHome()

    // Nothing a Play can do while the sheet is gone: the state a start leaves.
    check(model.launchHint == nil && !model.gameOnScreen, "no start under way")
}

@MainActor func unpluggedAndFull() async {
    clean()
    let model = LibraryModel()
    // A library on a drive that isn't plugged in, knowing one game.
    let list = """
    "libraryfolders"
    {
    \t"0"
    \t{
    \t\t"path"\t\t"C:\\\\Program Files (x86)\\\\Steam"
    \t\t"apps" { }
    \t}
    \t"1"
    \t{
    \t\t"path"\t\t"/Volumes/NightforgeNoSuchDrive/SteamLibrary"
    \t\t"apps"
    \t\t{
    \t\t\t"80"\t\t"1000"
    \t\t}
    \t}
    }

    """
    try? list.write(to: ModelWorld.steamapps.appendingPathComponent("libraryfolders.vdf"), atomically: true, encoding: .utf8)
    ModelWorld.steamGame(81, "Here", lastPlayed: 1_700_000_000)
    await ModelWorld.scan(model)
    check(game(model, "Here") != nil, "the games on the Mac are read with a drive missing")

    // Steam stopped the download for lack of room, and there's enough now.
    let disk = LibraryModel.freeSpace(at: ModelWorld.steamapps)
    ModelWorld.steamGame(82, "Paused For Room", flags: 1026 | 512, size: 4096, toDownload: 4096, downloaded: 1, updateResult: 12)
    // A library's first download: Steam stopped before it made any folder for it.
    try? FileManager.default.removeItem(at: ModelWorld.steamapps.appendingPathComponent("common"))
    await ModelWorld.scan(model)
    guard let paused = game(model, "Paused For Room") else { return check(false, "the paused download is listed") }
    if let needed = paused.downloadNeedsSpace {
        check(needed > 0 && needed <= disk, "it says what it needs: \(needed)")
        model.goLibrary()
        guard let index = model.games.firstIndex(where: { $0.id == paused.id }) else { return check(false, "it's shown") }
        model.select(index)
        model.primaryAction()  // resumes: there's room
        let manifest = (try? String(contentsOf: ModelWorld.steamapps.appendingPathComponent("appmanifest_82.acf"), encoding: .utf8)) ?? ""
        check(manifest.contains("\"StateFlags\"\t\t\"1026\""), "unpaused in Steam's manifest")
        check(manifest.contains("\"UpdateResult\"\t\t\"0\""), "with the error gone")
        check(model.errorMessage == nil, "without a word: \(String(describing: model.errorMessage))")
    } else {
        check(false, "a download Steam stopped for room says so: \(paused.install)")
    }
    await ModelWorld.settle(100)
}

/// "Download" on a Windows game with no game engine on the Mac: a question with the way to the setup, not silence (audit 0.4, D16).
@MainActor func downloadWithoutEngine() async {
    clean()
    let model = LibraryModel()
    ModelWorld.steamGame(83, "Installed Here", lastPlayed: 1_700_000_000)
    await ModelWorld.scan(model)
    guard var wanted = game(model, "Installed Here") else { return check(false, "the game is listed") }
    wanted.install = .notInstalled
    model.steam.engine = { nil }
    model.download(wanted)
    await until { model.engineQuestion != nil || model.errorMessage != nil || model.rosettaQuestion != nil }
    check(model.engineQuestion?.name == "Installed Here" && model.errorMessage == nil, "it's asked, by the game's name: \(model.openSheets)")
    check(model.openSheets == ["engineQuestion"], "one question: \(model.openSheets)")
    model.closeAllSheets()
    check(model.engineQuestion == nil, "a quit closes it")
    model.couldNotDownload(wanted, EpicError.failed("something else"))
    check(model.engineQuestion == nil && model.errorMessage == "something else", "any other error is said as before")
    model.errorMessage = nil
}

@MainActor func gogGames() async {
    clean()
    try? FileManager.default.removeItem(at: ModelWorld.gogFolder)
    let big: Int64 = 400_000_000_000_000  // more than any Mac has
    let onDrive = URL(fileURLWithPath: "/Volumes/NightforgeNoSuchDrive/Nightforge Games/GOG/Far Away", isDirectory: true)
    ModelWorld.gogLibrary([("1207700001", "Enormous"), ("1207700002", "Far Away")])
    try? FileManager.default.createDirectory(at: GOGDL.configDir, withIntermediateDirectories: true)
    try? Data("{}".utf8).write(to: GOGDL.authFile)  // signed in
    let sizes = ["1207700001.windows": GOGSize(build: "1", download: big, install: big, language: "en-US", folder: "Enormous")]
    try? JSONEncoder().encode(sizes).write(to: ModelWorld.gogFolder.appendingPathComponent("sizes.json"))
    let installs = ["1207700002": GOGInstall(id: "1207700002", path: onDrive, platform: .windows, build: "1", language: "en-US", size: 1000)]
    try? JSONEncoder().encode(installs).write(to: ModelWorld.gogFolder.appendingPathComponent("installed.json"))

    let model = LibraryModel()
    ModelWorld.steamGame(90, "Removable", size: 5_000_000)
    await ModelWorld.scan(model)
    model.goLibrary()

    func open(_ name: String) -> Game? {
        guard let index = model.games.firstIndex(where: { $0.name == name }) else { check(false, "\(name) is shown: \(model.games.map(\.name))"); return nil }
        model.select(index)
        return model.games[index]
    }

    // A game that doesn't fit: nothing starts, the player picks what makes room.
    guard open("Enormous") != nil else { return }
    model.primaryAction()
    await ModelWorld.settle(50)
    guard let request = model.pendingSpace else { return check(false, "a game that doesn't fit asks first") }
    check(request.game.name == "Enormous" && request.needed == big && request.shortfall > 0, "it says how much: \(request.needed), \(request.shortfall)")
    check(!model.gog.isBusy, "and nothing downloads")
    check(request.candidates.allSatisfy { model.canUninstall($0) }, "only what can go is offered")
    // No game picked: it still doesn't fit, and says so with both sizes.
    model.freeUpAndDownload([])
    check(model.pendingSpace == nil, "the sheet closes")
    for _ in 0..<80 where model.errorMessage == nil { await ModelWorld.settle(25) }
    check(model.errorMessage?.contains("Enormous") == true, "it says it's still too little: \(String(describing: model.errorMessage))")
    check(!model.gog.isBusy, "and still nothing downloads")
    model.errorMessage = nil

    // Unplugged: "Connect … to Play", never a second copy.
    guard let away = open("Far Away") else { return }
    check(away.missingDrive == "NightforgeNoSuchDrive" && away.install == .notInstalled, "a game on an unplugged drive says which: \(String(describing: away.missingDrive)) \(away.install)")
    check(!model.canUninstall(away) && !model.canMove(away), "it can't be removed or moved from here")
    model.primaryAction()
    await ModelWorld.settle(50)
    check(model.pendingSpace == nil && !model.gog.isBusy, "Download doesn't start beside the copy on the drive")

    // A move that can't start says why, and nothing changes.
    let removable = model.allGames.first { $0.name == "Removable" }!
    let tooBig = MoveTarget(choice: nil, macFree: 0, needed: big)
    model.startMove(removable, to: tooBig)
    check(model.move == nil && model.errorMessage != nil, "not enough room on the Mac: said, and no move: \(String(describing: model.errorMessage))")
    model.errorMessage = nil
    let gone = ExternalDrive(name: "Gone", url: URL(fileURLWithPath: "/Volumes/NightforgeNoSuchDrive"), format: "apfs", readOnly: false, free: big, total: big)
    model.startMove(removable, to: MoveTarget(choice: DriveChoice(drive: gone, needed: 1)))
    check(model.move == nil && model.errorMessage?.contains("Gone") == true, "a drive gone meanwhile: said: \(String(describing: model.errorMessage))")
    model.errorMessage = nil
    model.download(SpaceRequest(game: removable, needed: 1, free: 0, shortfall: 1, candidates: [], drives: [], committed: 0, margin: 0), on: DriveChoice(drive: gone, needed: 1))
    check(model.pendingSpace == nil && model.errorMessage?.contains("Gone") == true, "a download onto a drive gone meanwhile: \(String(describing: model.errorMessage))")
    model.errorMessage = nil

    // A drive forgotten: its games count as not on the Mac and can come down again.
    let forgotten = await model.forgetDrive("NightforgeNoSuchDrive", only: away)
    check(forgotten, "the drive is forgotten: \(String(describing: model.errorMessage))")
    await ModelWorld.scan(model)
    let fresh = model.allGames.first { $0.name == "Far Away" }
    check(fresh?.missingDrive == nil && fresh?.install == .notInstalled, "and the game can be downloaded: \(String(describing: fresh?.missingDrive))")
    let record = (try? Data(contentsOf: ModelWorld.gogFolder.appendingPathComponent("installed.json"))) ?? Data()
    check(!String(decoding: record, as: UTF8.self).contains("1207700002"), "its record goes")
    try? FileManager.default.removeItem(at: GOGDL.authFile)
    try? FileManager.default.removeItem(at: ModelWorld.gogFolder)
}

/// A manifest whose sizes are nonsense (a bad write, a damaged disk): whatever adds sizes up goes on working. Every
/// download press adds up what the others still need, and Settings › Storage adds up all games.
@MainActor func hugeSizes() async {
    clean()
    try? FileManager.default.removeItem(at: ModelWorld.gogFolder)
    ModelWorld.gogLibrary([("1207700005", "Sane GOG Game")])
    try? FileManager.default.createDirectory(at: GOGDL.configDir, withIntermediateDirectories: true)
    try? Data("{}".utf8).write(to: GOGDL.authFile)
    let sizes = ["1207700005.windows": GOGSize(build: "1", download: 400_000_000_000_000, install: 400_000_000_000_000, language: "en-US", folder: "Sane")]
    try? JSONEncoder().encode(sizes).write(to: ModelWorld.gogFolder.appendingPathComponent("sizes.json"))
    let model = LibraryModel()
    func damaged(_ appID: Int, _ name: String, _ size: String, downloading: Bool) {
        let dir = ModelWorld.steamapps.appendingPathComponent("common/\(name)", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let text = """
        "AppState"
        {
        \t"appid"\t\t"\(appID)"
        \t"name"\t\t"\(name)"
        \t"StateFlags"\t\t"\(downloading ? 1026 : 4)"
        \t"installdir"\t\t"\(name)"
        \t"SizeOnDisk"\t\t"\(size)"
        \t"BytesToDownload"\t\t"\(downloading ? size : "0")"
        \t"BytesDownloaded"\t\t"0"
        }

        """
        try? text.write(to: ModelWorld.steamapps.appendingPathComponent("appmanifest_\(appID).acf"), atomically: true, encoding: .utf8)
    }
    damaged(100, "Huge One", "9223372036854775807", downloading: false)
    damaged(101, "Huge Two", "9223372036854775000", downloading: false)
    damaged(102, "Huge Down", "9223372036854775807", downloading: true)
    damaged(103, "Huge Exp", "1e300", downloading: true)
    damaged(104, "Below Zero", "-5", downloading: false)
    await ModelWorld.scan(model)
    check(model.allGames.count >= 5, "the damaged ones are listed: \(model.allGames.map(\.name))")
    let total = model.allGames.reduce(Int64(0)) { $0 + $1.sizeOnDisk }  // what Settings › Storage does
    check(total > 0, "adding every game up")
    check(model.allGames.allSatisfy { $0.sizeOnDisk >= 0 }, "no size below zero: \(model.allGames.map(\.sizeOnDisk))")
    for game in model.allGames { _ = SpaceCheck.remaining(game) }
    _ = SpaceCheck.committed(by: model.allGames, except: model.allGames[0]) { _ in true }

    model.goLibrary()
    guard let index = model.games.firstIndex(where: { $0.name == "Sane GOG Game" }) else { return check(false, "the sane game is shown") }
    model.select(index)
    model.primaryAction()
    await ModelWorld.settle(50)
    check(model.pendingSpace != nil, "Download still asks: \(String(describing: model.errorMessage))")
    if let request = model.pendingSpace {
        _ = SpaceCheck.preselect(request.candidates, shortfall: request.shortfall)
        _ = request.required
    }
    model.closeAllSheets()
    check(!Format.bytes(total).isEmpty, "and they can be shown")
    try? FileManager.default.removeItem(at: GOGDL.authFile)
    try? FileManager.default.removeItem(at: ModelWorld.gogFolder)
}

/// Removing a game for good, the keys on each level, and "Download Again" for a game on a drive that's gone.
@MainActor func removingAndKeys() async {
    clean()
    try? FileManager.default.removeItem(at: ModelWorld.gogFolder)
    let folder = GOGDL.windowsGamesDir.appendingPathComponent("On The Mac", isDirectory: true)
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try? Data("game".utf8).write(to: folder.appendingPathComponent("game.exe"))
    ModelWorld.gogLibrary([("1207700010", "On The Mac"), ("1207700011", "Enormous Later")])
    try? FileManager.default.createDirectory(at: GOGDL.configDir, withIntermediateDirectories: true)
    try? Data("{}".utf8).write(to: GOGDL.authFile)
    let big: Int64 = 400_000_000_000_000
    let sizes = ["1207700011.windows": GOGSize(build: "1", download: big, install: big, language: "en-US", folder: "Enormous Later")]
    try? JSONEncoder().encode(sizes).write(to: ModelWorld.gogFolder.appendingPathComponent("sizes.json"))
    let drive = URL(fileURLWithPath: "/Volumes/NightforgeNoSuchDrive/Nightforge Games/GOG/Enormous Later", isDirectory: true)
    let installs = ["1207700010": GOGInstall(id: "1207700010", path: folder, platform: .windows, build: "1", language: "en-US", size: 1000),
                    "1207700011": GOGInstall(id: "1207700011", path: drive, platform: .windows, build: "1", language: "en-US", size: big)]
    try? JSONEncoder().encode(installs).write(to: ModelWorld.gogFolder.appendingPathComponent("installed.json"))

    let model = LibraryModel()
    ModelWorld.steamGame(110, "Next To It", lastPlayed: 1_700_000_000)
    await ModelWorld.scan(model)
    guard let onMac = game(model, "On The Mac"), onMac.isInstalled else { return check(false, "the GOG game is on the Mac") }

    // The keys: the library's A opens the page, Home's last tile the library.
    model.goLibrary()
    model.activate()
    check(model.route.isDetail, "A in the library opens the game's page, it doesn't start it")
    model.back()
    model.goHome()
    model.selectOnHome(place: model.homeRail.count)
    check(model.homeOnAllGames && model.heroGame == nil, "the All games tile selects no game")
    model.openDetail()
    check(model.route == .home, "and has no page")
    model.activate()
    check(model.route == .library, "A on it opens the library")

    // Removing asks first, then the folder and the record go; the game stays in the account.
    model.requestUninstall(onMac)
    check(model.pendingUninstall?.id == onMac.id, "asked first")
    check(FileManager.default.fileExists(atPath: folder.path), "and nothing's gone yet")
    model.confirmUninstall()
    for _ in 0..<120 where FileManager.default.fileExists(atPath: folder.path) { await ModelWorld.settle(25) }
    await ModelWorld.settle(100)
    check(!FileManager.default.fileExists(atPath: folder.path), "the folder goes")
    check(model.uninstallingID == nil, "and it's over")
    await ModelWorld.scan(model)
    check(game(model, "On The Mac")?.install == .notInstalled, "still in the account, to download again: \(String(describing: game(model, "On The Mac")?.install))")
    check(model.errorMessage == nil, "without a word: \(String(describing: model.errorMessage))")

    // Download Again: forgotten on the drive, then asked like any download.
    guard let away = game(model, "Enormous Later"), away.onUnpluggedDrive else { return check(false, "the game on the drive that's gone") }
    model.redownload(away)
    for _ in 0..<200 where model.pendingSpace == nil { await ModelWorld.settle(25) }
    check(model.pendingSpace?.game.name == "Enormous Later", "Download Again ends in the same question as any download: \(String(describing: model.errorMessage))")
    model.closeAllSheets()
    try? FileManager.default.removeItem(at: GOGDL.authFile)
    try? FileManager.default.removeItem(at: ModelWorld.gogFolder)
}

/// The question about Apple's D3DMetal: left unanswered it takes back what it recorded, and says why the game doesn't start.
@MainActor func d3dMetalQuestion() async {
    clean()
    D3DMetalSupply.forget()
    let model = LibraryModel()
    ModelWorld.steamGame(120, "Needs DirectX 12", lastPlayed: 1_700_000_000)
    await ModelWorld.scan(model)
    let game = game(model, "Needs DirectX 12")!
    Toasts.shared.dismiss()

    model.askAboutD3DMetal(for: game)
    check(model.d3dMetalDialog?.step == .choose && model.d3dMetalDialog?.game?.id == game.id, "the question is put for its game")
    check(model.d3dMetalDialog?.licenseAccepted == false, "with Apple's licence, the first time")
    model.askAboutD3DMetal(for: game)  // a second press
    let dialog = model.d3dMetalDialog?.id
    model.askAboutD3DMetal(for: game)
    check(model.d3dMetalDialog?.id == dialog, "one question at a time")

    // Answered, and it can't be set up here: it stays open and says so.
    model.downloadD3DMetal()
    check(D3DMetalSupply.choice()?.source == .nightforge, "the answer is recorded")
    for _ in 0..<400 {
        if case .failed? = model.d3dMetalDialog?.step { break }
        await ModelWorld.settle(25)
    }
    guard case .failed? = model.d3dMetalDialog?.step else { return check(false, "no network, no engine: it says so: \(String(describing: model.d3dMetalDialog?.step))") }

    // Closed like that: the answer goes again, the game says why it didn't start.
    model.d3dMetalDialog = nil
    model.d3dMetalDismissed()
    check(D3DMetalSupply.choice() == nil, "what it recorded is taken back")
    check(Toasts.shared.current?.message.contains("Needs DirectX 12") == true, "the player hears why: \(String(describing: Toasts.shared.current?.message))")
    Toasts.shared.dismiss()

    // A question only for what isn't there: asked for nothing, it closes without a word about a game.
    model.askAboutD3DMetal(for: nil)
    model.askToRemoveD3DMetal()
    check(model.d3dMetalDialog?.step == .confirmRemoval, "Remove asks once more")
    model.d3dMetalDialog = nil
    model.d3dMetalDismissed()
    check(Toasts.shared.current == nil, "from Settings no game is spoken of")
    await ModelWorld.settle(100)
}

/// Saves on their way to the cloud hold a switch of the Steams up, not longer than they have to.
@MainActor func savesBeforeSwitch() async {
    clean()
    let model = LibraryModel()
    ModelWorld.steamGame(95, "Saved", lastPlayed: 1_700_000_000)
    await ModelWorld.scan(model)
    let game = game(model, "Saved")!
    let record = Engine.steamRoot.appendingPathComponent("userdata/123/95/remotecache.vdf")
    try? FileManager.default.createDirectory(at: record.deletingLastPathComponent(), withIntermediateDirectories: true)
    func write(state: String) {
        try? "\"95\"\n{\n\t\"save.dat\"\n\t{\n\t\t\"syncstate\"\t\t\"\(state)\"\n\t}\n}\n".write(to: record, atomically: true, encoding: .utf8)
    }
    let steamSwitch = SteamSwitch()
    write(state: "2")
    var pending = await steamSwitch.savesPending(.windows)
    check(!pending, "nothing ended yet, nothing pending")

    steamSwitch.ended(game, at: Date())
    pending = await steamSwitch.savesPending(.windows)
    check(pending, "a game just ended and its file out of step: pending")
    pending = await steamSwitch.savesPending(.mac)
    check(!pending, "that's the Windows Steam's, not Steam for Mac's")
    pending = await steamSwitch.savesPending(.windows, now: Date().addingTimeInterval(SteamSwitch.backgroundPatience + 1))
    check(!pending, "not waited for past its patience")

    // The wait ends as soon as the cloud has it.
    Task { @MainActor in
        try? await Task.sleep(for: .milliseconds(1200))
        write(state: "1")
    }
    let began = Date()
    var phases: [LaunchPhase] = []
    await steamSwitch.makeWayForMac(facts: SteamSwitch.Facts(), phase: { phases.append($0) })
    let waited = Date().timeIntervalSince(began)
    check(phases.contains(.savingToCloud), "the start says it waits for the cloud: \(phases)")
    check(waited >= 1 && waited < 8, "and goes on once it's up: \(waited) s")
    check(!steamSwitch.windowsStopped, "a Steam that doesn't run isn't stopped")

    // Another game's end doesn't reach Steam for Epic: only Steam's games have that wait.
    let bystander = SteamSwitch()
    let epic = Game(gameID: .epic("x"), name: "E", bottle: game.bottle, steamRoot: game.steamRoot, steamExeWindowsPath: "", installDir: game.installDir, sizeOnDisk: 0)
    bystander.ended(epic, at: Date())
    check(bystander.lastSession.isEmpty, "only Steam's games wait for Steam's cloud")
    await bystander.waitForSaves(.windows, limit: 5)  // returns at once
    try? FileManager.default.removeItem(at: record.deletingLastPathComponent())
}

/// Scans run one at a time: only the three places that keep to that may start one.
func scansInLine() {
    let source = (try? String(contentsOfFile: "Sources/Nightforge/LibraryModel.swift", encoding: .utf8)) ?? ""
    let starts = source.components(separatedBy: "await rescan()").count - 1
    MainActor.assumeIsolated {
        check(starts == 3, "await rescan() only from reload, a scan's own tail and scanInLine: \(starts)")
    }
}

/// The keyboard for the controller through the real model, and what the pad's buttons may do with nothing to do.
@MainActor func padKeyboardAndWaysOut() async {
    clean()
    let empty = LibraryModel()
    check(empty.openPadKeyboard() == nil, "an empty library: nothing to search, no keyboard")
    check(empty.padKeyboard == nil && !empty.searchBarFloats, "and no bar floating for it")
    empty.closePadKeyboard()
    check(empty.padKeyboard == nil, "closing nothing does nothing")

    ModelWorld.steamGame(70, "Keyed", lastPlayed: 1_700_000_000)
    ModelWorld.steamGame(71, "Other", lastPlayed: 1_700_000_100)
    let model = LibraryModel()
    await ModelWorld.scan(model)
    check(model.route == .home, "it starts at home")
    guard let session = model.openPadKeyboard() else { return check(false, "a keyboard with games to search") }
    check(model.padKeyboard === session && model.route == .library, "it opens over the library, where the hits show")
    check(model.searchBarFloats, "and the search bar floats up with it")
    await until { model.searchBarRaised }
    check(model.searchBarRaised, "after a beat for the field to be measured")
    let again = model.openPadKeyboard()
    check(again != nil && model.padKeyboard === again, "opened over itself: one keyboard, the newest")
    model.closePadKeyboard()
    check(model.padKeyboard == nil && !model.searchBarRaised, "closed, the bar goes back")
    await until { !model.searchBarFloats }
    check(!model.searchBarFloats, "and is in its place once it has arrived")

    // Reopened while the last one's bar is still on its way back: that way back mustn't end the new one's float.
    _ = model.openPadKeyboard()
    await ModelWorld.settle(60)
    model.closePadKeyboard()
    _ = model.openPadKeyboard()
    await ModelWorld.settle(500)
    check(model.searchBarFloats && model.padKeyboard != nil, "a keyboard opened right after closing keeps its bar")
    model.closePadKeyboard()
    await ModelWorld.settle(500)

    // With no curtain and no question the pad's and the key's ways out touch nothing.
    let before = model.route
    check(!model.curtainEscapeOpen, "no curtain: no way out on offer")
    model.askAboutStuckStart()
    model.answerQuestion(.ok)
    check(model.route == before && model.errorMessage == nil, "B and A with nothing to answer do nothing")
}

/// A quit closes every sheet over the library through its state (Quit.closeModelSheets): one it doesn't know stays
/// up, what AppKit ends of it comes back with the next redraw, and `NSApp.terminate` under a sheet does nothing –
/// "didn't go through: a sheet is still open (SheetPresentationWindow)", twice on 14.11.
@MainActor func quitClosesEverySheet() {
    clean()
    let model = LibraryModel()
    check(model.openSheets.isEmpty, "nothing is up at first: \(model.openSheets)")
    model.offersConsoleMode = true
    check(model.openSheets == ["offersConsoleMode"], "the console-mode request is named for wine.log: \(model.openSheets)")
    model.closeAllSheets()
    check(!model.offersConsoleMode, "the console-mode request goes with a quit")
    model.showsPowerMenu = true
    model.pendingPower = .quitNightforge
    model.closeAllSheets()
    check(!model.showsPowerMenu, "and the power sheet with its own \"Quit Nightforge?\"")
    model.powerMenuClosed()
    check(model.pendingPower == nil, "gone, it forgets its question")
    model.errorMessage = "A late word"
    model.showingSettings = true
    model.showsPowerMenu = true
    check(model.openSheets == ["showingSettings", "errorMessage", "showsPowerMenu"], "what's up, by its state: \(model.openSheets)")
    model.closeAllSheets()
    model.closeAllSheets()  // a quit closes them again while one is up
    check(model.openSheets.isEmpty, "all of them go, and closing twice changes nothing: \(model.openSheets)")
}

/// The power sheet as the pad and the keyboard go through it: open on the first line, ask in the same sheet, back to
/// where the highlight was.
@MainActor func powerMenu() async {
    clean()
    ModelWorld.steamGame(870_780, "Control")
    let model = LibraryModel()
    await ModelWorld.scan(model)
    var slept = 0
    model.sleepMac = { slept += 1 }  // before anything else here: the Mac this runs on stays awake
    let focus = PadFocus.shared
    focus.focus("top.settings")
    model.openPowerMenu(byPad: true)
    check(model.showsPowerMenu && model.pendingPower == nil, "it opens with its lines")
    check(focus.focused == "power.sleep", "by pad the highlight is on the first one: \(focus.focused ?? "none")")
    model.askPower(.quitNightforge)
    check(model.showsPowerMenu && model.pendingPower == .quitNightforge, "a line asks in the same sheet")
    check(focus.focused == "power.cancel", "with the highlight on Cancel")
    // B on the question: one level back, to the line that asked (R5, decided 25.12.2026).
    model.backToPowerLines()
    check(model.showsPowerMenu && model.pendingPower == nil && focus.focused == PowerMenu.Entry.quitNightforge.focusID,
          "back to the lines, the highlight on the one that asked: \(focus.focused ?? "none")")
    model.askPower(.quitNightforge)
    model.closePowerMenu()
    model.backToPowerLines()
    check(model.pendingPower == .quitNightforge, "a second press as the sheet goes: the lines don't flash up")
    check(!model.showsPowerMenu && model.pendingPower == .quitNightforge, "called off: the question stays its own until the sheet has gone")
    model.confirmPower()
    check(!model.showsPowerMenu, "a press that came too late does nothing")
    model.powerMenuClosed()
    check(model.pendingPower == nil && focus.focused == "top.settings", "and the highlight is back where it was")

    focus.clear()
    model.openPowerMenu()
    check(model.showsPowerMenu && focus.focused == nil, "by mouse: no highlight")
    model.askPower(.quitNightforge)
    check(focus.focused == nil, "nor on its question")
    model.askPower(.sleepMac)
    check(slept == 0, "under a question the lines do nothing")
    model.closePowerMenu()
    model.powerMenuClosed()

    // Sleep acts at once, once, and leaves no question behind for when the Mac wakes.
    focus.focus("top.settings")
    model.openPowerMenu(byPad: true)
    model.askPower(.sleepMac)
    check(slept == 1 && !model.showsPowerMenu && model.pendingPower == nil, "sleep doesn't ask, and the sheet goes")
    model.askPower(.sleepMac)
    model.confirmPower()
    check(slept == 1, "a second press on the way out does nothing")
    model.powerMenuClosed()
    check(focus.focused == "top.settings", "awake again, the highlight is where it was")
    for entry in PowerMenu.Entry.allCases {
        check((entry.question(steamLoading: false) != nil) == entry.asks, "\(entry): a question exactly when it asks")
    }
    focus.clear()

    model.errorMessage = "Something to read first"
    model.openPowerMenu(byPad: true)
    check(!model.showsPowerMenu, "not over another sheet")
    model.errorMessage = nil
    focus.clear()

    // What quitting does to Steam: told as it is when Steam still has a download to finish.
    check(!model.steamLoadsOn, "nothing loads: Steam shuts down with Nightforge")
    ModelWorld.steamGame(2_322_010, "God of War", flags: 1026, toDownload: 1000, downloaded: 100)
    await ModelWorld.scan(model)
    check(model.downloads.count == 1 && model.steamLoadsOn == !model.downloadStanding.mayDoze, "a Steam download: only while it's really on its way")
    let quit = PowerMenu.Entry.quitNightforge, restart = PowerMenu.Entry.restartNightforge
    check(quit.question(steamLoading: true)?.message != quit.question(steamLoading: false)?.message, "quitting says that Steam finishes it first")
    check(restart.question(steamLoading: true)?.message == restart.question(steamLoading: false)?.message, "a restart doesn't wait for it")
}

/// The launch option row on a Steam game's page (SteamLaunchChoice): Thomas found it missing on the Wukong benchmark's page
/// (28.11.2026) though Steam has two options for it there. The row read the options itself, in a task on a Group that is
/// empty until they're read – and SwiftUI runs no task on an empty Group. The page laid out off screen, like a window.
@MainActor func launchOptionRow() async {
    clean()
    ModelWorld.steamGame(3_132_990, "Black Myth: Wukong Benchmark Tool")
    ModelWorld.steamGame(870_780, "Control")
    // As this Mac's Windows Steam has them (appinfo.vdf, 28.11.2026); Control with one option.
    ModelWorld.appinfo([
        (3_132_990, [("b1_benchmark.exe", "", "default", "Run Benchmark Tool"),
                     ("b1_benchmark.exe", "-saferender", "", "Run Benchmark Tool (Compatibility Mode)")]),
        (870_780, [("Control.exe", "", "none", "")]),
    ])
    let model = LibraryModel()
    await ModelWorld.scan(model)
    guard let bench = game(model, "Black Myth: Wukong Benchmark Tool"), let control = game(model, "Control") else {
        check(false, "both games are found: \(model.allGames.map(\.name))")
        return
    }
    let options = await model.launchOptionChoices(for: bench)
    check(options?.labels == ["Run Benchmark Tool", "Run Benchmark Tool (Compatibility Mode)"],
          "the model offers the benchmark's two options: \(String(describing: options?.labels))")

    let window = NSWindow(contentRect: NSRect(x: -6_000, y: -6_000, width: 900, height: 1_400), styleMask: [.borderless],
                          backing: .buffered, defer: false)
    func page(_ shown: Game) async -> Bool {
        window.contentView = NSHostingView(rootView: GameDetail(game: shown, compact: false).environmentObject(model))
        window.orderFrontRegardless()
        PadFocus.shared.focus("detail.launchOption")
        let start = Date()
        while PadFocus.shared.focusedItem(in: window) == nil, Date().timeIntervalSince(start) < 3 { await ModelWorld.settle(50) }
        let found = PadFocus.shared.focusedItem(in: window) != nil
        PadFocus.shared.clear()
        return found
    }
    let onBench = await page(bench), onControl = await page(control)
    check(onBench, "the benchmark's page shows the row with its launch option")
    check(!onControl, "Control's page, with one option, doesn't")
    window.orderOut(nil)
    window.contentView = nil
}

@main struct Main {
    static func main() async {
        await ModelWorld.begin()
        quitClosesEverySheet()
        await powerMenu()
        await downloads()
        await setsUpLater()
        await afterPlay()
        await staysOnItsGame()
        await marks()
        await twoStores()
        await rules()
        await unpluggedAndFull()
        await downloadWithoutEngine()
        await gogGames()
        await savesBeforeSwitch()
        await hugeSizes()
        await removingAndKeys()
        await d3dMetalQuestion()
        await padKeyboardAndWaysOut()
        scansInLine()
        await launchOptionRow()
        await MainActor.run {
            if failures == 0 { print("✓ The model's flows: downloads, marks, two stores, moves, questions") } else { print("✗ \(failures) failures") }
            exit(failures == 0 ? 0 : 1)
        }
    }
}
