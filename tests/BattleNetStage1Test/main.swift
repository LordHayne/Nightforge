// Checks stage 1 of the Battle.net work (0.3.8): cover and texts from GamesDB's answer (a made-up one in its
// shape, nothing of an account), the update wait on product.db's two real fixtures and on lists made here, the
// tidy-up rules, the product.db watch on a file in a temporary folder, and the phases' words. No network, no
// Battle.net.
import Foundation

@main
struct BattleNetStage1Test {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func main() async {
        TestDefaults.useWorkFolder()
        art()
        look()
        await waiting()
        tidy()
        await watch()
        phases()
        if failures > 0 {
            print("\(failures) failure(s)")
            exit(1)
        }
        print("✓ Battle.net stage 1: art and texts, update wait, tidy-up rules, product.db watch, phases")
    }

    // MARK: Art and texts

    static let answer = """
    {"external_id": "hs_beta", "game": {
      "first_release_date": "2014-03-11T00:00:00+0000",
      "title": {"*": "Hearthstone"},
      "summary": {"*": "Draw your deck &amp; play.<br>Second line."},
      "developers": [{"name": "Blizzard Entertainment"}, {"name": "Blizzard Entertainment"}],
      "publishers": [{"name": "Blizzard Entertainment"}],
      "genres": [{"name": {"*": "Strategy"}}, {"name": {"*": "Card game"}}, {"name": {"*": "A"}}, {"name": {"*": "B"}}, {"name": {"*": "C"}}],
      "vertical_cover": {"url_format": "https://images.gog.com/aaa{formatter}.{ext}?namespace=gamesdb"},
      "background": {"url_format": "https://images.gog.com/bbb{formatter}.{ext}?namespace=gamesdb"},
      "horizontal_artwork": {"url_format": "https://images.gog.com/ccc{formatter}.{ext}?namespace=gamesdb"}
    }}
    """

    static func art() {
        let ids = ["wow": "wow", "wow_classic": "wow_classic", "hsb": "hs_beta", "s2": "s2", "d3": "17459", "s1": "21297", "w3": "22323", "hero": "1214607983"]
        for (code, id) in ids {
            check(BattleNetArt.releaseID(code: code) == id, "\(code) is GamesDB's \(id)")
            check(BattleNetArt.url(code: code)?.absoluteString == "https://gamesdb.gog.com/platforms/battlenet/external_releases/\(id)", "the address for \(code): only the product's ID")
        }
        for code in ["wow_classic_era", "pro", "fenris", "osi", "bna", "agent", ""] {
            check(BattleNetArt.releaseID(code: code) == nil && BattleNetArt.url(code: code) == nil && !GameInfo.asksGamesDB(forBattleNet: code), "\(code): nothing asked, its tile stays")
        }
        let info = GameInfo.battleNet(fromGamesDB: Data(answer.utf8), code: "hsb", language: "english", now: Date(timeIntervalSince1970: 0))
        check(info?.cover?.absoluteString == "https://images.gog.com/aaa.jpg?namespace=gamesdb", "cover: \(String(describing: info?.cover))")
        check(info?.hero?.absoluteString == "https://images.gog.com/bbb.jpg?namespace=gamesdb", "background is the hero, not the wide artwork")
        check(info?.summary == "Draw your deck & play.", "text without markup, first paragraph: \(String(describing: info?.summary))")
        check(info?.developers == ["Blizzard Entertainment"] && info?.publishers == ["Blizzard Entertainment"], "each name once")
        check(info?.genres == ["Strategy", "Card game", "A", "B"], "four genres at most")
        check(info?.released.map { Calendar(identifier: .gregorian).dateComponents(in: TimeZone(identifier: "UTC")!, from: $0).year } == 2014, "release date")
        check(info?.source == GameID.battlenet("hsb").key, "the source is the game's own key")
        check(info?.controller == nil && info?.screenshots.isEmpty == true, "what GamesDB doesn't say stays unsaid")
        // No background: the store's wide artwork; plain http isn't taken.
        let wide = answer.replacingOccurrences(of: "\"background\": {\"url_format\": \"https://images.gog.com/bbb{formatter}.{ext}?namespace=gamesdb\"},", with: "")
        check(GameInfo.battleNet(fromGamesDB: Data(wide.utf8), code: "hsb", language: "english")?.hero?.absoluteString == "https://images.gog.com/ccc.jpg?namespace=gamesdb", "wide artwork stands in")
        let insecure = answer.replacingOccurrences(of: "https://images.gog.com/aaa", with: "http://images.gog.com/aaa")
        check(GameInfo.battleNet(fromGamesDB: Data(insecure.utf8), code: "hsb", language: "english")?.cover == nil, "only https")
        for bad in ["", "[]", "{}", "{\"game\": 3}", "not json"] {
            check(GameInfo.battleNet(fromGamesDB: Data(bad.utf8), code: "hsb", language: "english") == nil, "refused without a crash: \(bad)")
        }
        // A game with no pictures leaves the card's tile alone (the model sets art only with a cover or a hero).
        let bare = GameInfo.battleNet(fromGamesDB: Data("{\"game\": {}}".utf8), code: "s2", language: "german")
        check(bare != nil && bare?.cover == nil && bare?.hero == nil && bare?.summary == nil, "an empty game gives an empty answer")
        // It's kept like any other info.
        let kept = info.flatMap { try? JSONEncoder().encode($0) }.flatMap { try? JSONDecoder().decode(GameInfo.self, from: $0) }
        check(kept == info, "kept and read back as it was")
    }

    // MARK: The update

    static func install(_ code: String, installed: Bool = true, playable: Bool = true, complete: Bool = true,
                        operation: ProductDB.Operation? = nil, progress: Double? = nil) -> ProductDB.Install {
        var install = ProductDB.Install()
        install.code = code
        install.installPath = "/Users/Shared/Games/\(code)"
        install.installed = installed
        install.playable = playable
        install.updateComplete = complete
        install.operation = operation
        install.progress = progress
        return install
    }

    static func look() {
        check(BattleNetUpdate.look(nil, code: "wow") == .unknown, "no file, no word")
        check(BattleNetUpdate.look([install("hsb")], code: "wow") == .unknown, "not in the list")
        check(BattleNetUpdate.look([install("wow")], code: "wow") == .done, "playable and complete")
        check(BattleNetUpdate.look([install("wow", complete: false)], code: "wow") == .waiting, "not complete, nothing under way: the player hasn't pressed Update")
        check(BattleNetUpdate.look([install("wow", playable: false, complete: false)], code: "wow") == .waiting, "not playable yet")
        check(BattleNetUpdate.look([install("wow", complete: false, operation: .update, progress: 0.4)], code: "wow") == .running(0.4), "under way, how far")
        check(BattleNetUpdate.look([install("wow", complete: false, operation: .repair)], code: "wow") == .running(nil), "a repair holds it too, no figure yet")
        check(BattleNetUpdate.look([install("wow", operation: .update, progress: .infinity)], code: "wow") == .running(nil), "a figure that isn't one is none")
        check(BattleNetUpdate.look([install("wow", operation: .update, progress: 7)], code: "wow") == .running(1), "never past its end")
        check(BattleNetUpdate.look([install("wow", operation: .backfill)], code: "wow") == .done, "WoW's background fill leaves it playable")
        // The real files (Hearthstone, code hsb): downloading, and installed.
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("BattleNetTest/fixtures")
        let installing = BattleNetLibrary.read(folder.appendingPathComponent("product-installing.db"))
        let installed = BattleNetLibrary.read(folder.appendingPathComponent("product-installed.db"))
        check(installing != nil && installed != nil, "the fixtures read")
        if case .running = BattleNetUpdate.look(installing, code: "hsb") {} else {
            check(false, "a download under way is running: \(BattleNetUpdate.look(installing, code: "hsb"))")
        }
        check(BattleNetUpdate.look(installed, code: "hsb") == .done, "the installed one is done")
    }

    /// A list that changes with each look, and a clock that doesn't tick.
    final class Script: @unchecked Sendable {
        var lists: [[ProductDB.Install]?]
        var looks = 0
        var alive: [Bool] = []
        var heard: [Double?] = []
        init(_ lists: [[ProductDB.Install]?]) { self.lists = lists }
        func next() -> [ProductDB.Install]? {
            defer { looks += 1 }
            return lists[min(looks, lists.count - 1)]
        }
    }

    static func run(_ script: Script, alive: Bool = true) async -> BattleNetUpdate.Outcome {
        await BattleNetUpdate.wait(code: "wow", read: { script.next() }, clientAlive: { alive }, pause: { _ in }, running: { script.heard.append($0) })
    }

    static func waiting() async {
        let waits = [install("wow", complete: false)]
        let going = { (fraction: Double) in [install("wow", complete: false, operation: .update, progress: fraction)] }
        let script = Script([waits, waits, going(0.1), going(0.1), going(0.6), [install("wow")]])
        check(await run(script) == .updated && script.looks == 6, "waits through the player's pause and the update, then starts: \(script.looks) looks")
        check(script.heard == [0.1, 0.6], "progress is passed on when it changes, not at every look: \(script.heard)")
        check(await run(Script([[install("wow")]])) == .updated, "already through: no wait")
        check(await run(Script([[]])) == .gone, "the game left the list")
        let flicker = Script([nil, nil, [install("wow")]])
        check(await run(flicker) == .updated, "a file being written is no word")
        check(await run(Script([waits]), alive: false) == .clientEnded, "the client is gone")
        let never = Script([waits])
        let task = Task { await run(never) }
        task.cancel()
        check(await task.value == .gaveUp, "B calls the wait off")
    }

    // MARK: Tidying up

    static func tidy() {
        let now = Date()
        check(BattleNetTidy.startedByNightforge(clientLaunched: now.addingTimeInterval(3), ourStart: now), "the client that came up with our start")
        check(!BattleNetTidy.startedByNightforge(clientLaunched: now.addingTimeInterval(3600), ourStart: now), "one the player started later isn't ours")
        check(!BattleNetTidy.startedByNightforge(clientLaunched: now.addingTimeInterval(-3600), ourStart: now), "nor one that was up long before")
        check(!BattleNetTidy.startedByNightforge(clientLaunched: nil, ourStart: now) && !BattleNetTidy.startedByNightforge(clientLaunched: now, ourStart: nil), "no times, no claim")
        check(!BattleNetTidy.busy([install("wow"), install("bna")]), "nothing under way")
        check(BattleNetTidy.busy([install("wow"), install("hsb", operation: .update)]), "a download or update")
        check(BattleNetTidy.busy([install("wow", operation: .backfill)]), "a background fill too")
        check(BattleNetTidy.busy(nil), "unreadable counts as busy: nothing is known")
        let idle = [install("wow")]
        check(BattleNetTidy.mayQuitClient(on: true, startedByNightforge: true, installs: idle, gameRunning: false), "idle, ours, switched on: it goes")
        check(!BattleNetTidy.mayQuitClient(on: false, startedByNightforge: true, installs: idle, gameRunning: false), "switched off (the default): it stays")
        check(!BattleNetTidy.mayQuitClient(on: true, startedByNightforge: false, installs: idle, gameRunning: false), "not ours: it stays")
        check(!BattleNetTidy.mayQuitClient(on: true, startedByNightforge: true, installs: [install("wow", operation: .update)], gameRunning: false), "an update under way: it stays")
        check(!BattleNetTidy.mayQuitClient(on: true, startedByNightforge: true, installs: idle, gameRunning: true), "a game is running: it stays")
        check(!BattleNetTidy.mayQuitClient(on: true, startedByNightforge: true, installs: nil, gameRunning: false), "no list: it stays")
        UserDefaults.standard.removeObject(forKey: BattleNetTidy.switchKey)
        check(!BattleNetTidy.isOn && BattleNetTidy.switchKey == "battleNetTidyClient", "off until the player turns it on")
        UserDefaults.standard.set(true, forKey: BattleNetTidy.switchKey)
        check(BattleNetTidy.isOn, "and on when he does")
        UserDefaults.standard.removeObject(forKey: BattleNetTidy.switchKey)
    }

    // MARK: The watch

    @MainActor
    static func watch() async {
        let one = BattleNetWatch.signature([install("wow", complete: false, operation: .update, progress: 0.1)])
        let two = BattleNetWatch.signature([install("wow", complete: false, operation: .update, progress: 0.9)])
        check(one == two, "progress alone is no change")
        check(one != BattleNetWatch.signature([install("wow")]), "an update through is")
        check(BattleNetWatch.signature([install("a"), install("b")]) == BattleNetWatch.signature([install("b"), install("a")]), "the order isn't")
        check(BattleNetWatch.signature(nil) == nil, "unreadable: no signature")

        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("bnet-watch-\(UUID().uuidString)", isDirectory: true)
        let agent = folder.appendingPathComponent("Agent", isDirectory: true)
        try? FileManager.default.createDirectory(at: agent, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = agent.appendingPathComponent("product.db")
        let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("BattleNetTest/fixtures")
        try? FileManager.default.copyItem(at: fixtures.appendingPathComponent("product-installing.db"), to: file)
        let watch = BattleNetWatch(file: file, quiet: .milliseconds(100))
        var changes = 0
        watch.run(connected: true) { changes += 1 }
        try? await Task.sleep(for: .milliseconds(300))
        // The same list written again: no change. The installed one replacing it: one.
        try? Data(contentsOf: fixtures.appendingPathComponent("product-installing.db")).write(to: file)
        try? await Task.sleep(for: .milliseconds(700))
        check(changes == 0, "the same list written again brings no scan: \(changes)")
        try? Data(contentsOf: fixtures.appendingPathComponent("product-installed.db")).write(to: file, options: .atomic)
        for _ in 0..<30 where changes == 0 { try? await Task.sleep(for: .milliseconds(100)) }
        check(changes == 1, "the game coming through brings one scan: \(changes)")
        watch.run(connected: false) { changes += 1 }
        try? Data(contentsOf: fixtures.appendingPathComponent("product-installing.db")).write(to: file, options: .atomic)
        try? await Task.sleep(for: .milliseconds(700))
        check(changes == 1, "not connected: no watching")
        let none = BattleNetWatch(file: folder.appendingPathComponent("nowhere/product.db"), quiet: .milliseconds(100))
        none.run(connected: true) { changes += 1 }
        none.stop()
        check(true, "a client with no list is no trouble")
    }

    // MARK: Words

    static func phases() {
        let phase = LaunchPhase.updateInBattleNetWindow
        for language in ["english", "german"] {
            UserDefaults.standard.set(language, forKey: AppLanguage.storageKey)
            check(!phase.title.isEmpty && !phase.hint.isEmpty && !phase.title.contains("%"), "its words in \(language): \(phase.title)")
            check(phase.curtainTitle == phase.title && phase.curtainSentence == phase.hint, "the player acts: the curtain says where")
            for text in ["Update in Battle.net", "Update in Battle.net · %@", "%@ isn't in Battle.net's list any more, so it didn't start.",
                         "The update of %@ didn't finish. Start the game again to try once more."] {
                check(language == "english" || L10n.t(text) != text, "German for “\(text)”")
            }
        }
        UserDefaults.standard.set("english", forKey: AppLanguage.storageKey)
        check(LibraryModel.startAsksPlayer(needsConfirmation: false, phase: .updateInBattleNetWindow, savesToChoose: false), "the update's window takes the curtain away")
        check(LibraryModel.startAsksPlayer(needsConfirmation: false, phase: .signInInBattleNetWindow, savesToChoose: false), "so does the sign-in's, now that the curtain is up from the click")
        check(!LibraryModel.startAsksPlayer(needsConfirmation: false, phase: .startingBattleNet, savesToChoose: false), "the client starting needs nobody")
        check(BattleNetStart.blocker(code: "hsb", pendingUpdate: true, clientThere: true) == .updateFirst, "an update waiting is still told apart")
    }
}
