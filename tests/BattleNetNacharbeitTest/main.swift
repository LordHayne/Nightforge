// Checks the Battle.net follow-up of 12.12.2026 (0.3.8): where the stage puts its words beside Blizzard's window, the
// free games' cards before they're installed, and what tells a first download from an update in product.db. No
// network, no Battle.net started.
import AppKit
import Foundation

@main
struct BattleNetNacharbeitTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func main() {
        TestDefaults.useWorkFolder()
        layout()
        words()
        cards()
        firstLoad()
        gamesFromList()
        if failures > 0 {
            print("\(failures) failure(s)")
            exit(1)
        }
        print("✓ Battle.net follow-up: the stage beside the window, free games' cards, first download")
    }

    // MARK: Beside the window

    static let stage = CGSize(width: 1400, height: 900)

    static func layout() {
        // Blizzard's sign-in window in the middle, as macOS puts it: room left and right, equal; the words keep the left.
        let middle = CGRect(x: 480, y: 150, width: 440, height: 560)
        let centred = BattleNetStageLayout.placement(window: middle, stage: stage)
        check(centred.side == .left, "equal room: the left, where the words always were: \(centred)")
        check(centred.area.maxX <= middle.minX && centred.area.minX >= 0, "and clear of the window: \(centred.area)")

        // To the left: the words go right.
        let leftWindow = CGRect(x: 40, y: 150, width: 700, height: 560)
        check(BattleNetStageLayout.placement(window: leftWindow, stage: stage).side == .right, "window on the left: words on the right")
        let rightWindow = CGRect(x: 700, y: 150, width: 650, height: 560)
        check(BattleNetStageLayout.placement(window: rightWindow, stage: stage).side == .left, "window on the right: words on the left")

        // A wide window fills the width: above or below, whichever has more room.
        let wide = CGRect(x: 60, y: 60, width: 1280, height: 520)
        let below = BattleNetStageLayout.placement(window: wide, stage: stage)
        check(below.side == .below && below.area.minY >= wide.maxY, "a wide window high up: words below it: \(below)")
        let low = CGRect(x: 60, y: 300, width: 1280, height: 480)
        check(BattleNetStageLayout.placement(window: low, stage: stage).side == .above, "a wide window low down: words above it")

        // The footer's room stays free.
        let footer = BattleNetStageLayout.placement(window: CGRect(x: 60, y: 60, width: 1280, height: 400), stage: stage, reserve: 70)
        check(footer.area.maxY <= stage.height - 70, "nothing under the footer's line: \(footer.area)")

        // A window as big as the stage: no room anywhere, still an answer inside the stage.
        let all = BattleNetStageLayout.placement(window: CGRect(x: -10, y: -10, width: 1420, height: 920), stage: stage)
        check(all.area.width >= 0 && all.area.height >= 0, "no room: still a rectangle, not a crash: \(all)")
        // A window partly off the stage.
        let off = BattleNetStageLayout.placement(window: CGRect(x: 1100, y: 100, width: 600, height: 500), stage: stage)
        check(off.side == .left && off.area.maxX <= 1100, "partly off the stage: the words on the side that's free")
    }

    static func words() {
        UserDefaults.standard.set("english", forKey: AppLanguage.storageKey)
        let signIn = BattleNetStageLayout.words(kind: nil, phase: .signIn)
        check(signIn.title == "Sign in once" && signIn.line.contains("Blizzard"), "the sign-in's own words with no stage: \(signIn)")
        let setup = BattleNetStageLayout.words(kind: .setup, phase: .installerOpen)
        check(setup.title == "Follow Blizzard's installer", "the installer's words: \(setup.title)")
        let page = BattleNetStageLayout.words(kind: .install(code: "s2", name: "StarCraft II"), phase: .pageOpen)
        check(page.line.contains("StarCraft II"), "the install page's words name the game")
        let after = BattleNetStageLayout.words(kind: .setup, phase: .signIn)
        check(after.title == "Sign in once", "after the installer, the sign-in's words")
    }

    // MARK: Free games

    static func cards() {
        check(BattleNetFree.codes == ["hsb", "s2", "hero"], "Hearthstone, StarCraft II, Heroes of the Storm")
        check(BattleNetFree.codes.allSatisfy { BattleNetLibrary.titles[$0]?.macVersion == true && BattleNetArt.releaseID(code: $0) != nil },
              "each has a Mac version and a cover")
        check(BattleNetFree.cards(have: [], switchOn: false, clientThere: true).isEmpty, "off: no cards")
        check(BattleNetFree.cards(have: [], switchOn: true, clientThere: false).isEmpty, "no client: no cards")
        let cards = BattleNetFree.cards(have: [], switchOn: true, clientThere: true)
        check(cards.map(\.gameID.id) == ["hsb", "s2", "hero"], "three cards: \(cards.map(\.gameID.id))")
        check(cards.allSatisfy { $0.provider == .battlenet && $0.install == .notInstalled && $0.pendingUpdate == nil && $0.sizeOnDisk == 0 },
              "not installed, no update, no size")
        check(cards.allSatisfy { $0.platform == .mac && $0.installsInBattleNet && $0.providers == [.battlenet] }, "Mac, Battle.net's, and installed in Battle.net")
        check(cards.allSatisfy { !$0.isInstalled && $0.shelfState == .notInstalled }, "never counted as on this Mac")
        check(cards.first?.name == "Hearthstone", "the name from the table")
        let have = BattleNetFree.cards(have: ["s2", "wow"], switchOn: true, clientThere: true)
        check(have.map(\.gameID.id) == ["hsb", "hero"], "a game the client lists (installed or loading) is its real card: \(have.map(\.gameID.id))")
        check(BattleNetFree.cards(have: [], switchOn: true, clientThere: true).allSatisfy { !["wow", "d3", "s1", "w3"].contains($0.gameID.id) },
              "nothing paid")
        var onDrive = cards[0]
        onDrive.missingDrive = "T7"
        check(!onDrive.installsInBattleNet, "a game on a drive that's unplugged is installed, not a card for the page")
        var steam = cards[0]
        steam = Game(gameID: .steam(1), name: "X", bottle: steam.bottle, steamRoot: steam.steamRoot, steamExeWindowsPath: "", installDir: steam.installDir, sizeOnDisk: 0)
        steam.install = .notInstalled
        check(!steam.installsInBattleNet, "another store's game is none of this")

        // The store filter counts them, "only on this Mac" doesn't.
        var filters = LibraryFilters()
        filters.store = .battlenet
        check(filters.admits(cards[0], level: { _ in .great }), "the Battle.net filter shows them")
        filters.store = nil
        filters.on = [.onMac]
        check(!filters.admits(cards[0], level: { _ in .great }), "\"Only on this Mac\" doesn't")

        // The install list leaves out what's installed or loading, not what's only a card.
        let onlyCards = Set<String>()
        check(BattleNetInstall.offers(installed: onlyCards, steamAppIDs: []).contains { $0.code == "s2" }, "the list still offers a game that's only a card")
    }

    // MARK: First download

    static func install(_ code: String, installed: Bool = true, playable: Bool = true, complete: Bool = true, progress: Double? = nil,
                        operation: ProductDB.Operation? = nil, total: UInt64 = 0) -> ProductDB.Install {
        var install = ProductDB.Install()
        install.code = code
        install.installPath = "/Users/Shared/Games/\(code)"
        install.installed = installed
        install.playable = playable
        install.updateComplete = complete
        install.progress = progress
        install.operation = operation
        install.totalBytes = total
        return install
    }

    static func firstLoad() {
        // StarCraft II as the Agent listed it on 12.12.: installed and playable early, not complete, at work.
        let loading = install("s2", complete: false, progress: 0.69, operation: .update, total: 28_950_000_000)
        let first = BattleNetFree.firstLoads([loading], known: [])
        check(first.loading == ["s2"] && first.known.isEmpty, "never seen whole, the Agent at work: the first download")

        let update = BattleNetFree.firstLoads([loading], known: ["s2"])
        check(update.loading.isEmpty, "seen whole before: an update, as before")

        let whole = install("s2", operation: nil)
        let done = BattleNetFree.firstLoads([whole], known: [])
        check(done.loading.isEmpty && done.known == ["s2"], "complete and quiet: known from now on")
        check(BattleNetFree.settled(whole) && !BattleNetFree.settled(loading), "settled means complete and no update at work")
        check(BattleNetFree.settled(install("wow", operation: .backfill)), "WoW's background fill leaves it settled")
        check(!BattleNetFree.settled(install("wow", operation: .repair)), "a repair doesn't")

        let waiting = install("hsb", complete: false, operation: nil)
        check(BattleNetFree.firstLoads([waiting], known: []).loading.isEmpty, "an update waiting for the player's press isn't a download")
        let other = BattleNetFree.firstLoads([install("bna", complete: false, operation: .update), install("agent", complete: false, operation: .update)], known: [])
        check(other.loading.isEmpty, "the client and the Agent aren't games")

        // The known set kept between runs.
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("nightforge-known-\(getpid())/seen.json")
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        check(BattleNetFree.loadKnown(file).isEmpty, "nothing kept at first")
        BattleNetFree.save(known: ["s2", "hsb"], to: file)
        check(BattleNetFree.loadKnown(file) == ["s2", "hsb"], "kept and read back")
        try? Data("not json".utf8).write(to: file)
        check(BattleNetFree.loadKnown(file).isEmpty, "a damaged file is nothing")
    }

    static func gamesFromList() {
        let loading = install("s2", complete: false, progress: 0.69, operation: .update, total: 28_950_000_000)
        let exists: (URL) -> Bool = { _ in true }
        let asUpdate = BattleNetLibrary.games([loading], client: .mac, exists: exists)
        check(asUpdate.first?.install == .installed && asUpdate.first?.pendingUpdate != nil, "as today: Play with an update waiting")
        let asLoad = BattleNetLibrary.games([loading], client: .mac, firstLoads: ["s2"], exists: exists)
        check(asLoad.count == 1 && asLoad[0].install == .downloading(0.69) && asLoad[0].pendingUpdate == nil, "first download: a card that loads, 69 %: \(asLoad)")
        check(asLoad[0].sizeOnDisk == 28_950_000_000, "with the size the Agent lists")
        let noFolder = BattleNetLibrary.games([loading], client: .mac, firstLoads: ["s2"], exists: { _ in false })
        check(noFolder.first?.install == .downloading(0.69), "also while its folder isn't there yet")
        let nan = install("s2", complete: false, progress: .infinity, operation: .update)
        check(BattleNetLibrary.games([nan], client: .mac, firstLoads: ["s2"], exists: exists).first?.install == .downloading(nil), "no figure from a file that says infinity")
        check(!asLoad[0].installsInBattleNet, "a loading game is no card for the page")
    }
}
