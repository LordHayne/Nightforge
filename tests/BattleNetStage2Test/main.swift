// Checks stage 2 of the Battle.net work (0.3.8): the setup's installer address, signature check and unpacking on
// folders made here, the install list and the look at product.db for a download, the stage's words, Blizzard's windows
// (owners, sizes, where they lie on the stage), the switches' defaults, and the update hint's new words. No network, no
// download, no Battle.net started: the installed client is only read, when there is one.
import AppKit
import Foundation

@main
struct BattleNetStage2Test {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func main() async {
        TestDefaults.useWorkFolder()
        setup()
        signature()
        unpacking()
        install()
        look()
        await words()
        windows()
        switches()
        hint()
        if failures > 0 {
            print("\(failures) failure(s)")
            exit(1)
        }
        print("✓ Battle.net stage 2: setup and signature, install list, product.db look, stage words, Blizzard's windows, switches")
    }

    // MARK: Setup

    static func setup() {
        let url = BattleNetSetup.installerURL
        check(url.scheme == "https" && url.host == "downloader.battle.net", "the installer comes from Blizzard's downloader over https: \(url)")
        check(url.query?.contains("os=mac") == true && url.query?.contains("BATTLENET_APP") == true, "for the Mac, the Battle.net app")
        check(BattleNetSetup.teamID.count == 10 && BattleNetSetup.teamID == BattleNetSetup.teamID.uppercased(), "a team ID is ten capital characters")
        check(BattleNetSetup.requirement.contains("anchor apple generic") && BattleNetSetup.requirement.contains("\"\(BattleNetSetup.teamID)\""),
              "the requirement names the team: \(BattleNetSetup.requirement)")
        check(BattleNetSetup.plausible(status: 200, mimeType: "application/zip", size: 3_753_037), "Blizzard's installer: a zip of 3.7 MB")
        check(BattleNetSetup.plausible(status: 200, mimeType: "application/octet-stream", size: 3_000_000), "served as plain bytes")
        check(!BattleNetSetup.plausible(status: 404, mimeType: "application/zip", size: 3_000_000), "a 404 isn't it")
        check(!BattleNetSetup.plausible(status: 200, mimeType: "text/html", size: 14_676), "a web page isn't it")
        check(!BattleNetSetup.plausible(status: 200, mimeType: "application/zip", size: 0), "an empty answer isn't it")
        check(!BattleNetSetup.plausible(status: 200, mimeType: "application/zip", size: 900 << 20), "nor is a huge one")
        check(!BattleNetSetup.plausible(status: nil, mimeType: nil, size: 3_000_000), "nor one without an answer")
        check(BattleNetSetup.usesSetup(switchOn: true) && !BattleNetSetup.usesSetup(switchOn: false), "the switch decides")
    }

    // MARK: The signature

    static func signature() {
        // Apple's own app: signed, whole, and the mechanism says yes to a requirement it meets …
        let calculator = URL(fileURLWithPath: "/System/Applications/Calculator.app")
        if FileManager.default.fileExists(atPath: calculator.path) {
            check(BattleNetSetup.signedByBlizzard(calculator, requirement: "anchor apple"), "the check passes an app that meets the requirement")
            // … and no to Blizzard's team: a signed app of someone else is turned away.
            check(!BattleNetSetup.signedByBlizzard(calculator), "Apple's app isn't Blizzard's")
        }
        // Nothing signed at all.
        let work = FileManager.default.temporaryDirectory.appendingPathComponent("nightforge-stage2-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: work) }
        let fake = work.appendingPathComponent("Battle.net-Setup.app/Contents/MacOS", isDirectory: true)
        try? FileManager.default.createDirectory(at: fake, withIntermediateDirectories: true)
        try? "#!/bin/sh\nexit 0\n".write(to: fake.appendingPathComponent("Battle.net-Setup"), atomically: true, encoding: .utf8)
        check(!BattleNetSetup.signedByBlizzard(work.appendingPathComponent("Battle.net-Setup.app")), "an unsigned app named like the installer is turned away")
        check(!BattleNetSetup.signedByBlizzard(work.appendingPathComponent("not-there.app")), "so is a path with nothing at it")
        // The team ID on the real client, when one is installed here (read only).
        let client = URL(fileURLWithPath: "/Applications/Battle.net.app")
        if FileManager.default.fileExists(atPath: client.path) {
            check(BattleNetSetup.signedByBlizzard(client), "the installed client carries the team ID the setup asks for")
        }
    }

    // MARK: Unpacking

    static func unpacking() {
        let fm = FileManager.default
        let work = fm.temporaryDirectory.appendingPathComponent("nightforge-stage2-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: work) }
        func make(_ path: String) { try? fm.createDirectory(at: work.appendingPathComponent(path), withIntermediateDirectories: true) }
        check(BattleNetSetup.installerApp(in: work) == nil, "nothing there, no app")
        make("__MACOSX")
        make("Battle.net-Setup.app/Contents")
        check(BattleNetSetup.installerApp(in: work)?.lastPathComponent == "Battle.net-Setup.app", "the app at the top")
        try? fm.removeItem(at: work)
        make("inside/Battle.net-Setup.app")
        check(BattleNetSetup.installerApp(in: work)?.lastPathComponent == "Battle.net-Setup.app", "or one folder down")
        try? fm.removeItem(at: work)
        make(".hidden.app")
        check(BattleNetSetup.installerApp(in: work) == nil, "a hidden one isn't taken")
    }

    // MARK: The install list

    static func install() {
        let catalog = BattleNetInstall.catalog
        check(catalog.map(\.code) == ["wow", "wow_classic", "hsb", "s2", "d3", "s1", "w3", "hero", "pro"], "the common Mac titles, then Overwatch: \(catalog.map(\.code))")
        check(catalog.dropLast().allSatisfy { $0.way == .battleNet && BattleNetArt.releaseID(code: $0.code) != nil }, "each Mac title has its art")
        check(catalog.last?.way == .steam(appID: 2_357_570), "Overwatch over Steam")
        check(!catalog.contains { $0.code == "fenris" }, "no Diablo IV")
        check(!catalog.contains { $0.code == "wow_classic_era" }, "no Classic Era: no art, no page of its own")
        check(catalog.first { $0.code == "hsb" }?.name == "Hearthstone", "names come from the library's table")

        let all = BattleNetInstall.offers(installed: [], steamAppIDs: [])
        check(all.count == 9, "nothing there: all nine")
        let some = BattleNetInstall.offers(installed: ["wow", "hsb"], steamAppIDs: [])
        check(!some.contains { $0.code == "wow" || $0.code == "hsb" } && some.count == 7, "what's installed isn't offered")
        let steam = BattleNetInstall.offers(installed: [], steamAppIDs: [2_357_570])
        check(!steam.contains { $0.code == "pro" } && steam.count == 8, "Overwatch not when Steam's copy is in the library")
        check(BattleNetInstall.offers(installed: ["pro"], steamAppIDs: []).allSatisfy { $0.code != "pro" }, "nor when Battle.net lists it")

        check(BattleNetInstall.page(code: "hsb")?.absoluteString == "battlenet://WTCG", "Hearthstone's page: \(String(describing: BattleNetInstall.page(code: "hsb")))")
        check(BattleNetInstall.page(code: "wow")?.absoluteString == "battlenet://WoW", "WoW's page")
        check(BattleNetInstall.page(code: "wow_classic")?.absoluteString == "battlenet://WoW", "Classic is on WoW's page")
        check(BattleNetInstall.page(code: "pro") == nil && BattleNetInstall.page(code: "bna") == nil, "no page for Overwatch (no Mac version) or the client")
    }

    // MARK: product.db

    static func install(_ code: String, installed: Bool = false, playable: Bool = false, progress: Double? = nil,
                        operation: ProductDB.Operation? = nil) -> ProductDB.Install {
        var install = ProductDB.Install()
        install.code = code
        install.installed = installed
        install.playable = playable
        install.progress = progress
        install.operation = operation
        return install
    }

    static func look() {
        typealias Look = BattleNetInstall.Look
        check(BattleNetInstall.look(nil, code: "s2") == Look.none, "no file: nothing")
        check(BattleNetInstall.look([install("wow")], code: "s2") == Look.none, "not in the list: nothing")
        check(BattleNetInstall.look([install("s2")], code: "s2") == Look.none, "listed, nothing under way, not installed: the page is still the player's")
        check(BattleNetInstall.look([install("s2", progress: 0, operation: .update)], code: "s2") == .downloading(nil), "a first download, no figure yet")
        check(BattleNetInstall.look([install("s2", progress: 0.25, operation: .update)], code: "s2") == .downloading(0.25), "with its figure")
        check(BattleNetInstall.look([install("s2", progress: .infinity, operation: .update)], code: "s2") == .downloading(nil), "a figure that isn't one is none")
        check(BattleNetInstall.look([install("s2", progress: 3, operation: .update)], code: "s2") == .downloading(1), "and one past the end is the end")
        check(BattleNetInstall.look([install("s2", installed: true, playable: true)], code: "s2") == .ready, "through: ready")
        check(BattleNetInstall.look([install("wow", installed: true, playable: true, operation: .backfill)], code: "wow") == .ready, "WoW's background fill leaves it playable")
        check(BattleNetInstall.look([install("s2", installed: true, playable: true, operation: .update)], code: "s2") == .downloading(nil), "an update under way isn't ready")
        let steps: [(BattleNetInstall.Look, Bool, Int, BattleNetInstall.Step)] = [
            (.none, false, 0, .keepWaiting),
            (.none, false, 29, .keepWaiting),
            (.none, false, 30, .clientGone),
            (.none, true, 99, .keepWaiting),
            (.downloading(0.5), false, 0, .showProgress(0.5)),
            (.downloading(nil), true, 0, .showProgress(nil)),
            (.ready, true, 0, .finished),
            (.ready, false, 0, .finished),
        ]
        for (look, seen, gone, expected) in steps {
            check(BattleNetInstall.step(look, seenDownload: seen, goneLooks: gone) == expected, "\(look), seen \(seen), gone \(gone): \(expected)")
        }
    }

    // MARK: Words

    @MainActor static func words() {
        typealias Stage = BattleNetStage
        let kinds: [(Stage.Kind?, Stage.Phase)] = [
            (.setup, .fetching), (.setup, .installerOpen),
            (.install(code: "s2", name: "StarCraft II"), .pageOpen), (.install(code: "s2", name: "StarCraft II"), .downloading(0.4)),
        ]
        let texts = [
            "Setting up Battle.net", "Nightforge gets Blizzard's installer and checks that it is Blizzard's.", "Follow Blizzard's installer",
            "Its window is open. Nightforge carries on by itself once Battle.net is installed.", "Press Install in the Battle.net window",
            "%@'s page is open. Nightforge shows the progress once the download starts.", "%@ is downloading",
            "Battle.net downloads in the background. The game appears in your library when it's done.", "%@ is installed",
            "The installer isn't signed by Blizzard, so Nightforge didn't open it. Blizzard's download page is open instead.",
            "Nightforge couldn't get Blizzard's installer. Blizzard's download page is open: get Battle.net from there.",
            "Install Games", "Install in Battle.net", "Get from Steam", "Everything on this list is on your Mac already.",
            "Blizzard does the download in Battle.net. Overwatch has no Mac version: it comes through Steam.",
        ]
        for language in ["english", "german"] {
            UserDefaults.standard.set(language, forKey: AppLanguage.storageKey)
            for (kind, phase) in kinds {
                let words = Stage.words(kind: kind, phase: phase)
                check(words != nil && !(words!.title.isEmpty) && !(words!.line.isEmpty), "words for \(String(describing: kind)) \(phase) in \(language)")
                check(!(words?.title.contains("%") ?? false) && !(words?.line.contains("%") ?? false), "no placeholder left in them (\(language))")
            }
            for text in texts {
                check(language == "english" || L10n.t(text) != text, "German for “\(text)”")
            }
            check(Stage.failureText(.notFromBlizzard) != Stage.failureText(.notFetched), "the two failures say different things")
        }
        UserDefaults.standard.set("english", forKey: AppLanguage.storageKey)
        check(Stage.words(kind: .install(code: "s2", name: "StarCraft II"), phase: .pageOpen)?.line.contains("StarCraft II") == true, "the game's name is in the line")
        check(Stage.words(kind: .setup, phase: .signIn) == nil, "the sign-in keeps the stage's stock words")
        check(Stage.words(kind: nil, phase: .pageOpen) == nil, "no stage, no words")
        check(Stage.words(kind: .setup, phase: .pageOpen) == nil, "a phase of the other kind says nothing")

        let stage = BattleNetStage()
        check(!stage.isActive, "no stage at first")
        stage.begin(.setup, phase: .fetching)
        check(stage.isActive, "begun")
        stage.set(.signIn)
        check(!stage.isActive, "in its sign-in the stock stage stands")
        stage.end()
        check(stage.kind == nil && stage.windowFrame == nil, "ended: nothing left")
    }

    // MARK: Blizzard's windows

    static func windowEntry(owner: Int, layer: Int = 0, width: Double, height: Double, alpha: Double = 1, number: Int) -> [String: Any] {
        [kCGWindowOwnerPID as String: owner, kCGWindowLayer as String: layer, kCGWindowAlpha as String: alpha, kCGWindowNumber as String: number,
         kCGWindowBounds as String: ["X": 100.0, "Y": 50.0, "Width": width, "Height": height]]
    }

    static func windows() {
        let processes: [(pid: pid_t, command: String)] = [
            (10, "/Applications/Battle.net.app/Contents/MacOS/Battle.net"),
            (11, "/Applications/Battle.net.app/Contents/Frameworks/Battle.net Helper.app/Contents/MacOS/Battle.net Helper"),
            (12, "/private/var/x/Battle.net-Setup.app/Contents/MacOS/Battle.net-Setup"),
            (13, "/Applications/Steam.app/Contents/MacOS/steam_osx"),
        ]
        check(BattleNetWindow.windowOwners(in: processes) == [10, 11, 12], "the client, its helper and the installer, not Steam")
        check(BattleNetWindow.windowOwners(in: processes, extra: [99]).contains(99), "the installer's own process comes along")
        let list = [
            windowEntry(owner: 13, width: 800, height: 600, number: 1),
            windowEntry(owner: 10, width: 28, height: 28, number: 2),
            windowEntry(owner: 10, layer: 25, width: 800, height: 600, number: 3),
            windowEntry(owner: 10, width: 800, height: 600, alpha: 0, number: 4),
            windowEntry(owner: 10, width: 1000, height: 700, number: 5),
            windowEntry(owner: 12, width: 520, height: 420, number: 6),
        ]
        let found = BattleNetWindow.windows(list, owners: [10, 12])
        check(found.map(\.number) == [5, 6], "Blizzard's real windows, front to back: \(found.map(\.number))")
        check(found.first?.frame == CGRect(x: 100, y: 50, width: 1000, height: 700), "with their frames")

        // A window of the screen on a stage that fills a Nightforge window.
        let screen = CGRect(x: 600, y: 300, width: 400, height: 300)
        let home = CGRect(x: 100, y: 200, width: 1400, height: 900)  // AppKit's y up; the main display is 1200 high
        let rect = BattleNetWindow.stageRect(of: screen, windowFrame: home, mainDisplayHeight: 1200, outset: 10)
        // Its top edge on the screen is 300 from the top; Nightforge's window starts 1200 - 1100 = 100 from the top.
        check(rect == CGRect(x: 490, y: 190, width: 420, height: 320), "where it lies on the stage: \(rect)")
        check(BattleNetWindow.stageRect(of: screen, windowFrame: home, mainDisplayHeight: 1200, outset: 0).origin == CGPoint(x: 500, y: 200), "without room: the same corner")
    }

    // MARK: The switches

    static func switches() {
        let defaults = UserDefaults.standard
        for key in [BattleNetSetup.switchKey, BattleNetWindow.switchKey] { defaults.removeObject(forKey: key) }
        check(BattleNetSetup.switchKey == "battleNetSetup" && BattleNetWindow.switchKey == "battleNetFrame", "their names")
        check(!BattleNetSetup.isOn && !BattleNetWindow.framesOnCurtain, "off unless the player turned them on")
        defaults.set(true, forKey: BattleNetSetup.switchKey)
        defaults.set(true, forKey: BattleNetWindow.switchKey)
        check(BattleNetSetup.isOn && BattleNetWindow.framesOnCurtain, "on after `defaults write`")
        for key in [BattleNetSetup.switchKey, BattleNetWindow.switchKey] { defaults.removeObject(forKey: key) }

        // The curtain goes for Battle.net's window as it always did, unless the frame switch is on.
        check(!LibraryModel.steamAsksOnCurtain(savesToChoose: false, battleNet: true), "Battle.net's window takes the curtain away (as before)")
        check(LibraryModel.steamAsksOnCurtain(savesToChoose: false, battleNet: true, battleNetFrames: true), "with the switch the curtain stays and frames it")
        check(!LibraryModel.steamAsksOnCurtain(savesToChoose: true, battleNet: true, battleNetFrames: true), "the saves' sheet always takes it away")
        check(LibraryModel.steamAsksOnCurtain(savesToChoose: false), "Steam's questions stay on it")
        check(!BattleNetWindow.curtainFrames(switchOn: false) && BattleNetWindow.curtainFrames(switchOn: true), "the decision follows the switch")
        for phase: LaunchPhase in [.battleNetAsks, .signInInBattleNetWindow, .updateInBattleNetWindow] {
            check(SteamQuestion.kind(licence: false, task: nil, phase: phase) == .battleNet, "\(phase): Battle.net's question")
        }
        check(SteamQuestion.kind(licence: false, task: nil, phase: .signInInSteamWindow) == .signIn, "Steam's sign-in stays itself")
        check(SteamQuestion.title(.battleNet) == "Battle.net is waiting for you" && SteamQuestion.note(.battleNet) == nil, "the heading says Battle.net, not Steam")
    }

    // MARK: The update hint

    static func hint() {
        for (language, text) in [("english", "Press Update in the Battle.net window. The game starts by itself afterwards."),
                                 ("german", "Drücke im Battle.net-Fenster auf Aktualisieren. Das Spiel startet danach von selbst.")] {
            UserDefaults.standard.set(language, forKey: AppLanguage.storageKey)
            check(LaunchPhase.updateInBattleNetWindow.hint == text, "the update's hint in \(language): \(LaunchPhase.updateInBattleNetWindow.hint)")
            check(LaunchPhase.updateInBattleNetWindow.curtainSentence == text, "and on the curtain (\(language))")
        }
        UserDefaults.standard.set("english", forKey: AppLanguage.storageKey)
    }
}
