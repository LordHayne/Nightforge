// Checks Epic Games without Epic: what Nightforge reads from legendary, unpacking legendary once,
// Epic's sign-in code, and the store offline with the library from last time: tests/EpicTest/run.sh
import Foundation

@main
struct EpicTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    /// Which legendary downloads run, without a process list (extra review, 3.11.): not known is not "none" –
    /// the first look with `ps` down says nothing, and a look that was made before stands.
    static func runningDownloads() {
        let memory = LockedValue<Set<String>?>(nil)
        defer { FakeProcesses.installEmpty() }
        FakeProcesses.installDown()
        check(EpicStore.runningDownloads(remembered: memory) == nil, "no list and no earlier look: not known – a second download of the game must not start")
        FakeProcesses.installEmpty()
        check(EpicStore.runningDownloads(remembered: memory) == [], "a list without a download: none")
        FakeProcesses.installDown()
        check(EpicStore.runningDownloads(remembered: memory) == [], "no list after that look: the look stands")
    }

    @MainActor
    static func main() async {
        // No real process list: a hanging ps on this Mac doesn't stop the series (tests/Shared/FakeProcesses.swift).
        FakeProcesses.installEmpty()
        guard FileManager.default.homeDirectoryForCurrentUser.path.contains("/home") else {
            print("✗ runs only in its own home (tests/EpicTest/run.sh)")
            exit(1)
        }
        runningDownloads()
        libraryList()
        installs()
        progress()
        updates()
        sizes()
        addOns()
        launch()
        signIn()
        packed()
        await refusesUnpacked()
        profiles()
        legendaryRuns()
        forgetDrive()
        await endDownloads()
        await uninstallLeftover()
        await store()

        print(failures == 0 ? "✓ Epic" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }

    static let list = #"""
    [{"app_name": "Sugar", "app_title": "Rocket League", "asset_infos": {"Windows": "GameAsset(app_name='Sugar')"},
      "metadata": {"namespace": "9773aa1aa54f4f7b80e44bef04986cea", "categories": [{"path": "applications"}, {"path": "games"}],
                   "keyImages": [{"type": "DieselGameBox", "url": "https://cdn1.epicgames.com/wide.jpg"},
                                 {"type": "DieselGameBoxTall", "url": "https://cdn1.epicgames.com/tall.jpg"},
                                 {"type": "DieselGameBoxLogo", "url": "https://cdn1.epicgames.com/logo.png"},
                                 {"type": "Thumbnail", "url": "http://insecure.example/thumb.jpg"}],
                   "customAttributes": {"FolderName": {"type": "STRING", "value": "rocketleague"},
                                        "CloudSaveFolder": {"type": "STRING", "value": "{AppData}/RL"},
                                        "CanRunOffline": {"type": "STRING", "value": "true"}}},
      "dlcs": [{"app_name": "SugarDLC", "app_title": "Season Pass", "metadata": {"categories": [{"path": "addons"}, {"path": "addons/durable"}]}},
               {"app_name": "SugarOST", "app_title": "Soundtrack", "metadata": {"categories": [{"path": "addons"}, {"path": "digitalextras"}]}},
               {"app_name": "../evil", "app_title": "Evil", "metadata": {}}]},
     {"app_name": "Net", "app_title": "Online Only Game",
      "metadata": {"customAttributes": {"CanRunOffline": {"type": "STRING", "value": "false"}}}},
     {"app_name": "Ubi", "app_title": "Far Cry", "metadata": {"customAttributes": {"ThirdPartyManagedApp": {"value": "Uplay"}}}},
     {"app_name": "Wolf", "app_title": "Ship Game", "metadata": {"namespace": "ns-wolf", "categories": [{"path": "games"}],
                   "customAttributes": {"ThirdPartyManagedProvider": {"value": "UbisoftConnect"}}}},
     {"app_name": "Ea1", "app_title": "Racer", "metadata": {"customAttributes": {"ThirdPartyManagedApp": {"value": "Origin"}}}},
     {"app_name": "Odd1", "app_title": "Strange", "metadata": {"customAttributes": {"ThirdPartyManagedProvider": {"value": "SomeLauncher"}}}},
     {"app_name": "discord", "app_title": "Discord", "metadata": {"categories": [{"path": "applications"}, {"path": "software"}]}},
     {"app_name": "dsc", "app_title": "Death Stranding Content",
      "metadata": {"categories": [{"path": "applications"}, {"path": "digitalextras"}, {"path": "games"}]}},
     {"app_name": "../x", "app_title": "Escape", "metadata": {}},
     {"app_name": "Odd", "app_title": "Odd Folder", "metadata": {"customAttributes": {"FolderName": {"value": "../.."}}},
      "dlcs": [{"app_name": "OddDLC", "app_title": "Odd Expansion", "metadata": {}}]},
     {"app_name": "NoTitle", "app_title": "", "metadata": {}}]
    """#

    static func libraryList() {
        let games = EpicLibrary.games(fromList: Data(list.utf8)) ?? []
        check(games.map(\.appName) == ["Sugar", "Net", "Ubi", "Wolf", "Ea1", "Odd1", "Odd"],
              "programs, extras and odd entries are left out, games another launcher runs stay: \(games.map(\.appName))")
        let managed = Dictionary(uniqueKeysWithValues: games.map { ($0.appName, $0.managedBy) })
        check(managed["Ubi"] == .ubisoftConnect && managed["Wolf"] == .ubisoftConnect && managed["Ea1"] == .eaApp
              && managed["Odd1"] == .other && managed["Sugar"] == .some(nil), "which launcher runs them: \(managed)")
        check(OtherLauncher.from(app: nil, provider: nil) == nil && OtherLauncher.from(app: "EADesktop", provider: nil) == .eaApp
              && OtherLauncher.from(app: "Uplay", provider: "UbisoftConnect") == .ubisoftConnect, "the launcher from either attribute")
        check(OtherLauncher.ubisoftConnect.name == "Ubisoft Connect" && OtherLauncher.eaApp.name == "EA app" && OtherLauncher.other.name == nil
              && OtherLauncher.ubisoftConnect.runsLine == L10n.t("Runs through %@", "Ubisoft Connect")
              && OtherLauncher.other.runsLine == L10n.t("Runs through another launcher"), "the names and the card's line")
        let rl = games.first
        check(rl?.title == "Rocket League" && rl?.namespace == "9773aa1aa54f4f7b80e44bef04986cea", "title and namespace")
        check(rl?.cover?.absoluteString == "https://cdn1.epicgames.com/tall.jpg", "the portrait cover is the tall box art")
        check(rl?.hero?.absoluteString == "https://cdn1.epicgames.com/wide.jpg" && rl?.logo != nil, "hero and logo")
        check(rl?.folder == "rocketleague" && rl?.cloudSaves == true, "its folder and that Epic keeps its saves")
        check(rl?.canRunOffline == true && games.first { $0.appName == "Net" }?.canRunOffline == false
              && games.last?.canRunOffline == nil, "Epic's say on offline play is read, nil where it says nothing")
        check(EpicLibrary.onlineOnlyBlocks(installed: nil, listed: false), "not installed, Epic says online only: the block holds")
        check(!EpicLibrary.onlineOnlyBlocks(installed: nil, listed: true), "not installed, Epic says offline works: no block")
        check(!EpicLibrary.onlineOnlyBlocks(installed: nil, listed: nil), "nothing known: no block, as before")
        check(EpicLibrary.onlineOnlyBlocks(installed: false, listed: true), "installed: legendary's own answer decides")
        check(!EpicLibrary.onlineOnlyBlocks(installed: true, listed: false), "installed and can run offline: no block")
        check(games.last?.folder == "Odd" && games.last?.managedBy == nil, "a folder name that would climb out falls back to the app name")
        check(EpicLibrary.games(fromList: Data("not json".utf8)) == nil, "no list, no games (the old ones stay)")
        check(rl?.dlcs == [EpicDLC(appName: "SugarDLC", title: "Season Pass")],
              "its add-ons, without soundtracks and odd names: \(String(describing: rl?.dlcs))")
        let older = #"{"games": [{"appName": "X", "title": "Old", "namespace": "", "folder": "X", "cloudSaves": false}]}"#
        let decoded = try? JSONDecoder().decode(EpicLibrary.self, from: Data(older.utf8))
        check(decoded?.games.first?.title == "Old" && decoded?.games.first?.dlcs == nil
              && decoded?.games.first?.managedBy == nil, "a library.json from before add-ons and launchers still loads")
    }

    static func installs() {
        let json = #"""
        {"Sugar": {"app_name": "Sugar", "install_path": "/G/rocketleague", "executable": "Binaries\\Win64\\RocketLeague.exe",
                   "install_size": 26000000000, "version": "++Prime+Update50-CL-1", "can_run_offline": true, "is_dlc": false},
         "SugarDLC": {"app_name": "SugarDLC", "install_path": "/G/rocketleague", "is_dlc": true},
         "Rel": {"app_name": "Rel", "install_path": "relative/path"}}
        """#
        let all = EpicInstall.all(fromJSON: Data(json.utf8))
        check(Set(all.keys) == ["Sugar"], "DLCs and odd paths aren't games of their own: \(all.keys.sorted())")
        let rl = all["Sugar"]
        check(rl?.path.path == "/G/rocketleague" && rl?.size == 26_000_000_000 && rl?.canRunOffline == true, "where, how big, offline")
        check(rl?.executable == #"Binaries\Win64\RocketLeague.exe"#, "its program")
        // legendary writes down what the last update added as the size: the folder, counted once per build, says instead.
        let zero = all.mapValues { install in var install = install; install.size = 0; return install }
        let counted = ["Sugar": EpicSize(version: "++Prime+Update50-CL-1", download: 0, install: 27_000_000_000)]
        check(EpicStore.sized(zero["Sugar"]!, measured: counted).size == 27_000_000_000, "the counted size of this build")
        check(EpicStore.sized(rl!, measured: ["Sugar": EpicSize(version: "older", download: 0, install: 5)]).size == 26_000_000_000, "not that of another build")
        check(EpicStore.unmeasured(all, measured: [:]).map(\.appName) == ["Sugar"] && EpicStore.unmeasured(all, measured: counted).isEmpty, "counted once per build")
        check(EpicInstall.versions(fromJSON: Data(json.utf8)) == ["Sugar": "++Prime+Update50-CL-1", "SugarDLC": "", "Rel": ""],
              "the versions of everything installed, add-ons too")
        let assets = #"{"Windows": [{"app_name": "Sugar", "build_version": "++Prime+Update51-CL-2"}], "Mac": [{"app_name": "Sugar", "build_version": "mac"}]}"#
        check(EpicInstall.latestVersions(fromAssets: Data(assets.utf8)) == ["Sugar": "++Prime+Update51-CL-2"], "the newest Windows build")
    }

    static func progress() {
        let log = """
        [cli] INFO: Preparing download for "Rocket League" (Sugar)...
        [cli] INFO: Install size: 25000.50 MiB
        [cli] INFO: Download size: 12000.00 MiB (Compression savings: 52.0%)
        [DLManager] INFO: = Progress: 12.34% (123/996), Running for 00:01:10, ETA: 00:12:34
        [DLManager] INFO:  - Downloaded: 1480.00 MiB, Written: 3000.00 MiB
        [DLManager] INFO:  + Download\t- 21.50 MiB/s (raw) / 44.00 MiB/s (decompressed)
        """
        let state = Legendary.progress(inLog: log)
        check(state.fraction.map { abs($0 - 1480.0 / 12000) < 0.0001 } == true, "how far, by what it fetched: \(String(describing: state.fraction))")
        check(state.fetched == 1480 * 1_048_576 && state.written == 3000 * 1_048_576, "fetched and written so far")
        check(state.secondsLeft == nil, "legendary's guess at the time goes by its tasks: not taken")
        let early = Legendary.progress(inLog: "[DLManager] INFO: = Progress: 12.34% (123/996), Running for 00:01:10, ETA: 00:12:34")
        check(early.fraction.map { abs($0 - 0.1234) < 0.0001 } == true && early.secondsLeft == 754, "no count of the bytes: its own words")
        // Hogwarts Legacy's update, 8.12.2026: 47.8 % of the tasks, 98 % fetched, and "1:40 left" for the last 17 s.
        let update = """
        [cli] INFO: Install size: 51000.00 MiB
        [cli] INFO: Download size: 1980.00 MiB (Compression savings: 0.0%)
        [DLManager] INFO: = Progress: 47.80% (4780/10000), Running for 00:01:32, ETA: 00:01:40
        [DLManager] INFO:  - Downloaded: 1944.36 MiB, Written: 23449.00 MiB
        """
        check(Legendary.progress(inLog: update).fraction.map { abs($0 - 0.982) < 0.001 } == true, "the share fetched, not the tasks")
        check(Legendary.progress(inLog: update.replacingOccurrences(of: "1944.36", with: "1980.00")).fraction == 0.99, "all fetched, still writing: not done yet")
        check(state.speed.map { abs($0 - 21.5 * 1_048_576) < 1 } == true, "how fast (raw)")
        check(state.downloadSize == 12_582_912_000 && state.installSize == Int64(25000.5 * 1_048_576), "sizes")
        check(!state.finished && state.failure == nil, "still going")
        let done = Legendary.progress(inLog: log + "\n[cli] INFO: Finished installation process in 600.00 seconds.")
        check(done.finished && done.fraction == 1, "done")
        let full = Legendary.progress(inLog: log + "\n ! Failure: Not enough available disk space! 12.00 GiB < 25.00 GiB\n[cli] CRITICAL: Installation cannot proceed, exiting.")
        check(full.failure?.contains("Not enough available disk space") == true, "why it stopped: \(full.failure ?? "-")")
        check(Legendary.progress(inLog: "").fraction == nil, "nothing yet: no share")
        // legendary's downloader runs in processes of its own: stopping legendary stops them too.
        let table = "  1     0\n 500     1\n 501   500\n 502   500\n 510   501\n 600     1\n 601   600\nbad line\n"
        check(Set(Legendary.descendants(of: 500, in: table)) == [501, 502, 510], "legendary's helpers, and theirs")
        check(Legendary.descendants(of: 601, in: table).isEmpty, "none: nothing else is touched")
    }

    /// A removed download ends even when legendary hangs (extra review, 3.11.): SIGTERM, and after the patience SIGKILL
    /// to it and its helpers – only while they still run a program from legendary's folder, since a number from an old
    /// list may belong to another program by now. The stand-ins are the test's own; the list holds only them.
    static func endDownloads() async {
        guard let standIn = ProcessInfo.processInfo.environment["STAND_IN"] else {
            check(false, "run.sh builds the stand-in")
            return
        }
        let fm = FileManager.default
        let legendary = ComponentStore.shared.root.appendingPathComponent(Legendary.componentID, isDirectory: true)
        let component = legendary.appendingPathComponent("0.0.0-stand-in", isDirectory: true)
        let elsewhere = fm.temporaryDirectory.appendingPathComponent("not-legendary-\(UUID().uuidString)", isDirectory: true)
        for folder in [component, elsewhere] {
            try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
            try? fm.copyItem(atPath: standIn, toPath: folder.appendingPathComponent("legendary").path)
        }
        var started: [Process] = []
        defer {
            for process in started where process.isRunning { kill(process.processIdentifier, SIGKILL) }
            FakeProcesses.installEmpty()
            try? fm.removeItem(at: legendary)
            try? fm.removeItem(at: elsewhere)
        }
        func start(_ folder: URL, _ arguments: [String]) -> pid_t {
            let process = Process()
            process.executableURL = folder.appendingPathComponent("legendary")
            process.arguments = arguments
            guard (try? process.run()) != nil else { return 0 }
            started.append(process)
            return process.processIdentifier
        }
        func alive(_ pid: pid_t) -> Bool { FakeProcesses.row(of: pid) != nil }
        func gone(_ pids: [pid_t]) async -> Bool {
            for _ in 0..<20 where pids.contains(where: alive) { try? await Task.sleep(for: .milliseconds(50)) }
            return !pids.contains(where: alive)
        }
        let hung = start(component, ["family"]), polite = start(component, ["polite"]), other = start(elsewhere, [])
        guard hung > 0, polite > 0, other > 0 else {
            check(false, "the stand-ins started")
            return
        }
        // Its helper comes after its trap: once that's there, it ignores SIGTERM. Not a fixed wait, which a busy Mac runs past.
        for _ in 0..<100 where FakeProcesses.children(of: hung).isEmpty { try? await Task.sleep(for: .milliseconds(50)) }
        let helper = FakeProcesses.children(of: hung).first ?? 0
        check(helper > 0, "the hanging one has a helper of its own")
        FakeProcesses.install { FakeProcesses.rows(of: [hung, polite, other], descendants: true) }

        let clock = ContinuousClock()
        var began = clock.now
        await Legendary.end([hung, polite, other], under: legendary, patience: .milliseconds(600))
        let took = clock.now - began
        check(await gone([hung, helper, polite]), "a legendary that ignores SIGTERM is killed after the patience, its helper too")
        check(took >= .milliseconds(600) && took < .seconds(4), "after the patience, not later and never forever: \(took)")
        check(alive(other), "a number that belongs to a program elsewhere by now is left alone")

        let listens = start(component, ["polite", "family"])
        try? await Task.sleep(for: .milliseconds(300))
        let itsHelper = FakeProcesses.children(of: listens).first ?? 0
        FakeProcesses.install { FakeProcesses.rows(of: [listens, other], descendants: true) }
        began = clock.now
        await Legendary.end([listens], under: legendary, patience: .seconds(10))
        let quick = clock.now - began
        let ended = await gone([listens, itsHelper])
        check(quick < .seconds(3) && itsHelper > 0 && ended, "one that ends on SIGTERM isn't waited for: \(quick)")
        began = clock.now
        await Legendary.end([0, 1, getpid()], under: legendary, patience: .seconds(10))
        check(clock.now - began < .seconds(1), "no numbers of its own (0, launchd, Nightforge): nothing to wait for")
    }

    /// A game whose folder won't go (a folder in use, no permission) says so, as for a Steam game, and the rest still goes.
    @MainActor
    static func uninstallLeftover() async {
        let fm = FileManager.default
        let folder = Legendary.gamesDir.appendingPathComponent("Stuck", isDirectory: true)
        let locked = folder.appendingPathComponent("Saved", isDirectory: true)
        try? fm.createDirectory(at: locked, withIntermediateDirectories: true)
        fm.createFile(atPath: locked.appendingPathComponent("save.dat").path, contents: Data("mine".utf8))
        try? fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: locked.path)
        defer {
            try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked.path)
            try? fm.removeItem(at: folder)
        }
        try? fm.createDirectory(at: Legendary.log(for: "Stuck").deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data("log".utf8).write(to: Legendary.log(for: "Stuck"))
        let game = Game(gameID: .epic("Stuck"), name: "Stuck", bottle: Engine.bottle, steamRoot: Engine.steamRoot,
                        steamExeWindowsPath: "", installDir: folder, sizeOnDisk: 0)
        do {
            try await EpicStore().uninstall(game)
            check(false, "a folder that stays isn't taken for a removed game")
        } catch {
            check(fm.fileExists(atPath: locked.appendingPathComponent("save.dat").path), "the folder stayed: \(error.localizedDescription)")
        }
        check(!fm.fileExists(atPath: Legendary.log(for: "Stuck").path), "the rest still goes: its log")
        try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked.path)
        do {
            try await EpicStore().uninstall(game)
            check(!fm.fileExists(atPath: folder.path), "once it can go, it goes")
        } catch { check(false, "and without a word: \(error)") }

        // An installed game: its folder goes first, and legendary forgets the game only after that. A folder that
        // stays keeps the game installed, so it can be removed again (outside review of 9c45b18).
        let installedFolder = Legendary.gamesDir.appendingPathComponent("Kept", isDirectory: true)
        let keptLocked = installedFolder.appendingPathComponent("Saved", isDirectory: true)
        try? fm.createDirectory(at: keptLocked, withIntermediateDirectories: true)
        fm.createFile(atPath: keptLocked.appendingPathComponent("save.dat").path, contents: Data("mine".utf8))
        try? fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: keptLocked.path)
        let installedFile = Legendary.configDir.appendingPathComponent("installed.json")
        let before = try? Data(contentsOf: installedFile)
        defer {
            try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: keptLocked.path)
            try? fm.removeItem(at: installedFolder)
            if let before { try? before.write(to: installedFile) } else { try? fm.removeItem(at: installedFile) }
        }
        try? fm.createDirectory(at: Legendary.configDir, withIntermediateDirectories: true)
        try? JSONSerialization.data(withJSONObject: ["Kept": ["app_name": "Kept", "install_path": installedFolder.path, "executable": "Kept.exe"]])
            .write(to: installedFile)
        let kept = Game(gameID: .epic("Kept"), name: "Kept", bottle: Engine.bottle, steamRoot: Engine.steamRoot,
                        steamExeWindowsPath: "", installDir: installedFolder, sizeOnDisk: 0)
        do {
            try await EpicStore().uninstall(kept)
            check(false, "an installed game whose folder stays isn't taken for removed")
        } catch {
            let still = EpicInstall.all(fromJSON: (try? Data(contentsOf: installedFile)) ?? Data())["Kept"]
            check(still != nil, "legendary wasn't asked, so the game stays installed and can be removed again: \(error.localizedDescription)")
            // The folder's own error, before legendary: there's no legendary in this home, so asking it first would fail otherwise.
            check((error as NSError).domain == NSCocoaErrorDomain && !(error is EpicError), "the folder went first: \(error)")
        }
        check(EpicStore.uninstallArguments("Kept", filesGone: true) == ["uninstall", "Kept", "-y", "--skip-uninstaller", "--keep-files"],
              "with its folder gone, legendary only forgets the game")
        check(EpicStore.uninstallArguments("Kept", filesGone: false) == ["uninstall", "Kept", "-y", "--skip-uninstaller"],
              "a game outside the games folders: legendary removes its own files, as before")
    }

    /// "Update & Play": what legendary's update log means for the start.
    static func updates() {
        let start = "[cli] INFO: Preparing download for \"Rocket League\" (Sugar)...\n"
        let done = Legendary.progress(inLog: start + """
            [cli] INFO: Install size: 25000.50 MiB
            [cli] INFO: Download size: 300.00 MiB (Compression savings: 52.0%)
            [DLManager] INFO: = Progress: 100.00% (996/996), Running for 00:00:30, ETA: 00:00:00
            [cli] INFO: Finished installation process in 31.00 seconds.
            """)
        check(EpicStore.updateOutcome(done, status: 0) == .updated, "updated: the game starts")
        let current = Legendary.progress(inLog: start + "[cli] INFO: Download size is 0, the game is either already up to date or has not changed. Exiting...")
        check(EpicStore.updateOutcome(current, status: 0) == .updated, "nothing to fetch: it starts")
        let offline = Legendary.progress(inLog: "[cli] ERROR: Login failed! Cannot continue with download process.")
        check(EpicStore.updateOutcome(offline, status: 1) == .skipped(.offline), "Epic out of reach: the version on the Mac starts")
        check(EpicStore.updateOutcome(Legendary.progress(inLog: ""), status: 1) == .skipped(.offline), "legendary said nothing: it starts as it is")
        let locked = Legendary.progress(inLog: "[cli] CRITICAL: Failed to acquire installed data lock, only one instance of Legendary may install/import/move applications at a time.")
        check(EpicStore.updateOutcome(locked, status: 0) == .skipped(.busy), "another download has legendary: it starts as it is")
        let full = Legendary.progress(inLog: start + " ! Failure: Not enough available disk space! 0.20 GiB < 0.29 GiB\n[cli] CRITICAL: Installation cannot proceed, exiting.")
        if case .failed(let reason) = EpicStore.updateOutcome(full, status: 1) {
            check(reason == L10n.t("there isn't enough space"), "no room for the update: says so in the player's words: \(reason)")
        } else {
            check(false, "no room for the update: it doesn't start quietly with the old files")
        }
        // legendary's own words are English and about its files: the player gets theirs, an unknown line stays as it is.
        check(Legendary.spoken("Login failed! Cannot continue with download process.", code: 1) == L10n.t("signing in to Epic Games didn't work"), "sign-in")
        check(Legendary.spoken("No saved credentials", code: 1) == L10n.t("signing in to Epic Games didn't work"), "signed out")
        check(Legendary.spoken("Failed to acquire installed data lock, only one instance of Legendary may install", code: 1)
              == L10n.t("another Epic download is still running"), "one at a time")
        check(Legendary.spoken("Game executable could not be found", code: 1) == "Game executable could not be found", "a line nobody knows")
        check(Legendary.spoken(nil, code: 3) == L10n.t("no reason given (code %d)", 3), "no line at all")
        let halfway = Legendary.progress(inLog: start + "[DLManager] INFO: = Progress: 40.00% (400/996), Running for 00:00:10, ETA: 00:00:15")
        check(EpicStore.updateOutcome(halfway, status: 15) == .failed(L10n.t("no reason given (code %d)", 15)),
              "stopped halfway: the game waits for the rest")
    }

    /// `legendary info --json`: what a game comes to before it's downloaded.
    static func sizes() {
        let info = #"""
        {"game": {"app_name": "Sugar", "title": "Rocket League", "version": "++Prime+Update51-CL-2", "is_dlc": false,
                  "owned_dlc": [{"app_name": "SugarDLC", "title": "Season Pass", "installable": [{"appId": "SugarDLC"}], "id": "d1"}]},
         "install": null,
         "manifest": {"size": 1234, "type": "binary", "version": 21, "build_version": "++Prime+Update51-CL-2",
                      "disk_size": 26843545600, "download_size": 12884901888, "install_tags": [""]}}
        """#
        let size = EpicSize.from(info: Data(info.utf8))
        check(size == EpicSize(version: "++Prime+Update51-CL-2", download: 12_884_901_888, install: 26_843_545_600),
              "download and disk size of the newest build: \(String(describing: size))")
        check(EpicSize.from(info: Data(#"{"game": {"app_name": "Ubi"}, "install": null, "manifest": null}"#.utf8)) == nil,
              "no manifest (no Windows build): no size")
        check(EpicSize.from(info: Data("Log in failed!".utf8)) == nil, "no answer: no size")
    }

    /// Add-ons: a game and its add-ons download as one, and an update brings them along.
    static func addOns() {
        let gib: Int64 = 1 << 30
        func part(_ done: Bool, _ fraction: Double?, log size: Int64? = nil, said: Int64? = nil) -> EpicStore.JobPart {
            var progress = Legendary.Progress()
            progress.fraction = fraction
            progress.downloadSize = size
            return EpicStore.JobPart(done: done, progress: progress, size: said)
        }
        let dlcHalf = EpicStore.jobProgress([part(true, 1, log: 10 * gib), part(false, 0.5, log: 2 * gib)])
        check(dlcHalf.size == 12 * gib && dlcHalf.fraction.map { abs($0 - 11.0 / 12) < 0.0001 } == true,
              "the game done, its add-on half way: 11 of 12 GB \(String(describing: dlcHalf.fraction))")
        let gameQuarter = EpicStore.jobProgress([part(false, 0.25, log: 8 * gib), part(false, nil, said: 2 * gib)])
        check(gameQuarter.size == 10 * gib && gameQuarter.fraction.map { abs($0 - 0.2) < 0.0001 } == true,
              "an add-on not started counts with the size Epic said: \(String(describing: gameQuarter.fraction))")
        func bytes(_ done: Bool, fetched: Int64?, written: Int64?, load: Int64?, install: Int64?) -> EpicStore.JobPart {
            var progress = Legendary.Progress()
            (progress.fetched, progress.written, progress.downloadSize, progress.installSize) = (fetched, written, load, install)
            return EpicStore.JobPart(done: done, progress: progress, size: nil)
        }
        let both = EpicStore.jobBytes([bytes(true, fetched: 10 * gib, written: 20 * gib, load: 10 * gib, install: 20 * gib),
                                       bytes(false, fetched: gib, written: 3 * gib, load: 2 * gib, install: 4 * gib)])
        check(both.fetched == 11 * gib && both.written == 23 * gib, "the bytes of the game and its add-on add up: \(both)")
        let before = EpicStore.jobBytes([EpicStore.JobPart(done: true, progress: nil, size: 10 * gib),
                                         bytes(false, fetched: gib, written: 3 * gib, load: 2 * gib, install: 4 * gib)])
        check(before.fetched == 11 * gib && before.written == nil, "the game down since an earlier session: what's on the disk isn't known")
        check(EpicStore.jobBytes([part(false, 0.4)]).fetched == nil && EpicStore.jobBytes([]).fetched == nil, "no count in the log: none")
        check(EpicStore.jobProgress([part(false, 0.4)]).fraction == 0.4, "no size known: the part under way says")
        check(EpicStore.jobProgress([part(false, nil, said: gib)]).fraction == nil, "nothing started: no share yet")

        let latest = ["G": "2", "D1": "5", "D2": "1"]
        check(EpicStore.updateParts("G", addOns: ["D1"], versions: ["G": "1", "D1": "5"], latest: latest, empty: []) == ["G"],
              "a newer build of the game")
        check(EpicStore.updateParts("G", addOns: ["D1"], versions: ["G": "2", "D1": "4"], latest: latest, empty: []) == ["D1"],
              "an add-on behind")
        check(EpicStore.updateParts("G", addOns: ["D1", "D2"], versions: ["G": "1", "D1": "5"], latest: latest, empty: []) == ["G", "D2"],
              "an add-on bought later comes with the update, after the game")
        check(EpicStore.updateParts("G", addOns: ["D2"], versions: ["G": "2"], latest: latest, empty: ["D2"]).isEmpty,
              "an add-on with nothing to download doesn't keep asking")
        check(EpicStore.updateParts("G", addOns: ["D1"], versions: ["G": "2", "D1": "5"], latest: latest, empty: []).isEmpty,
              "all up to date: nothing")
        check(EpicStore.updateParts("X", addOns: [], versions: ["X": "1"], latest: [:], empty: []).isEmpty, "no newer build known: nothing")

        check(AddOns.line(["Season Pass"]) == L10n.t("Your add-on: %@ – it downloads and updates with the game.", "Season Pass"), "one add-on")
        check(AddOns.line(["A", "B", "C", "D", "E"])
              == L10n.t("Your add-ons: %@ – they download and update with the game.", L10n.t("%@ and %ld more", "A, B, C", 2)),
              "many: the first three and how many more")
    }

    static func launch() {
        let json = #"""
        {"game_parameters": ["-nomovie"], "game_executable": "Binaries/Win64/RocketLeague.exe",
         "game_directory": "/G/rocketleague", "egl_parameters": ["-AUTH_LOGIN=unused", "-AUTH_PASSWORD=abc123",
         "-AUTH_TYPE=exchangecode", "-epicapp=Sugar", "-epicenv=Prod", "-epicovt=/Users/a/Epic/legendary/tmp/x.ovt", "-EpicPortal"],
         "launch_command": [], "working_directory": "/G/rocketleague/Binaries/Win64", "user_parameters": ["-windowed"],
         "environment": {}, "pre_launch_command": "", "pre_launch_wait": false}
        """#
        let command = Legendary.launchCommand(fromJSON: Data(json.utf8))
        check(command?.executable.path == "/G/rocketleague/Binaries/Win64/RocketLeague.exe", "the game's program")
        check(command?.workingDirectory.path == "/G/rocketleague/Binaries/Win64", "where it runs")
        check(command?.arguments.first == "-nomovie" && command?.arguments.contains("-AUTH_PASSWORD=abc123") == true
              && command?.arguments.contains("-windowed") == true, "game, player and Epic parameters")
        check(command?.arguments.contains(#"-epicovt=Z:\Users\a\Epic\legendary\tmp\x.ovt"#) == true, "the ownership token as Wine sees it")
        check(Legendary.launchCommand(fromJSON: Data(#"{"game_directory": ""}"#.utf8)) == nil, "no program, no start")
        check(EpicStore.gameLanguage(preferred: ["de-AT", "en-US"]) == "de", "games start in the Mac's language")
        check(EpicStore.gameLanguage(preferred: []) == "en" && EpicStore.gameLanguage(preferred: ["x;rm"]) == "en", "else English")

        let inPrefix = Engine.prefix.appendingPathComponent("drive_c/Program Files/Epic Games/rocketleague/Binaries/Win64/RL.exe")
        check(Engine.windowsPath(of: inPrefix) == #"C:\Program Files\Epic Games\rocketleague\Binaries\Win64\RL.exe"#,
              "a game in the Windows environment starts by its Windows path: \(Engine.windowsPath(of: inPrefix))")
        check(Engine.windowsPath(of: URL(fileURLWithPath: "/Volumes/T7/a.exe")) == #"Z:\Volumes\T7\a.exe"#, "elsewhere through Z:")
        var game = Game(gameID: .epic("Sugar"), name: "Rocket League", bottle: Engine.bottle, steamRoot: Engine.steamRoot,
                        steamExeWindowsPath: "", installDir: inPrefix, sizeOnDisk: 0)
        game.installDirName = "rocketleague"
        check(game.windowsFolderMarker == #"\Epic Games\rocketleague\"#, "a running Epic game is found by its folder")
    }

    static func signIn() {
        let page = #"{"warning":"Do not share this code with any 3rd party service.","redirectUrl":"https://localhost/launcher/authorized?code=0a1b2c","authorizationCode":"0a1b2c3d4e","exchangeCode":null,"sid":null}"#
        check(EpicSignIn.code(fromPage: page) == "0a1b2c3d4e", "the code from Epic's last page")
        check(EpicSignIn.code(fromPage: #"{"authorizationCode": null}"#) == nil, "no code yet")
        check(EpicSignIn.code(fromPage: #"{"authorizationCode": "a b;rm"}"#) == nil, "only a plain code goes to legendary")
        check(EpicSignIn.signInURL.absoluteString.hasPrefix("https://www.epicgames.com/id/login?redirectUrl="), "Epic's own sign-in page")

        // Epic's last page without a code, or a page that fails after it began: said, no spinner for good (audit A13).
        MainActor.assumeIsolated {
            let watcher = EpicSignIn.PageWatcher()
            var phases: [StoreSignInPage.Phase] = [], codes: [String] = []
            watcher.changed = { phases.append($0) }
            watcher.found = { codes.append($0) }
            watcher.lastPage(page)
            check(codes == ["0a1b2c3d4e"] && phases.isEmpty, "a code goes on")
            watcher.lastPage(#"{"authorizationCode": null}"#)
            watcher.lastPage(nil)
            check(codes.count == 1 && phases == [.failed, .failed], "no code: the page says it didn't answer")
        }
        check(SignInPageWatcher.failed(NSError(domain: NSURLErrorDomain, code: NSURLErrorNotConnectedToInternet)), "no connection counts")
        check(!SignInPageWatcher.failed(NSError(domain: NSURLErrorDomain, code: NSURLErrorCancelled)), "a page called off doesn't")
        check(!SignInPageWatcher.failed(NSError(domain: "WebKitErrorDomain", code: 102)), "nor the address with the code stopped on purpose")
    }

    /// A drive that's gone (Sonic Mania on the old stick): its games leave legendary's list with their manifests, the
    /// Mac's stay. Files before and after.
    @MainActor
    static func forgetDrive() {
        let fm = FileManager.default
        let gone = "NightforgeGone-\(UUID().uuidString.prefix(8))"
        let manifests = Legendary.configDir.appendingPathComponent("manifests", isDirectory: true)
        let installedFile = Legendary.configDir.appendingPathComponent("installed.json")
        let destinationsFile = Engine.supportDir.appendingPathComponent("Epic/destinations.json")
        try? fm.createDirectory(at: manifests, withIntermediateDirectories: true)
        let onDrive = "/Volumes/\(gone)/Nightforge Games/Epic Games/SonicMania"
        let here = Legendary.gamesDir.appendingPathComponent("Calluna").path
        func entry(_ app: String, _ path: String, version: String, dlc: Bool = false) -> String {
            #""\#(app)": {"app_name": "\#(app)", "install_path": "\#(path)", "platform": "Windows", "version": "\#(version)", "is_dlc": \#(dlc), "install_size": 5}"#
        }
        func setUp() {
            let json = "{" + [entry("Mania", onDrive, version: "1.07"), entry("ManiaDLC", onDrive, version: "2.0", dlc: true),
                              entry("Other", "/Volumes/\(gone)/Nightforge Games/Epic Games/Other", version: "3"),
                              entry("Calluna", here, version: "1.33")].joined(separator: ", ") + "}"
            try? Data(json.utf8).write(to: installedFile)
            for name in ["Mania_Windows_1.07", "ManiaDLC_Windows_2.0", "Other_Windows_3", "Calluna_Windows_1.33"] {
                fm.createFile(atPath: manifests.appendingPathComponent(name + ".manifest").path, contents: Data("m".utf8))
            }
            try? Data(#"{"Mania": "/Volumes/\#(gone)/Nightforge Games/Epic Games", "Calluna": "\#(Legendary.gamesDir.path)"}"#.utf8).write(to: destinationsFile)
        }
        func installed() -> [String] {
            ((try? JSONSerialization.jsonObject(with: Data(contentsOf: installedFile))) as? [String: Any])?.keys.sorted() ?? []
        }
        func manifestNames() -> [String] { ((try? fm.contentsOfDirectory(atPath: manifests.path)) ?? []).sorted() }
        func destinations() -> [String] {
            ((try? JSONSerialization.jsonObject(with: Data(contentsOf: destinationsFile))) as? [String: String])?.keys.sorted() ?? []
        }

        setUp()
        check(EpicStore().forgetDrive(gone, only: "Calluna") == 0 && installed() == ["Calluna", "Mania", "ManiaDLC", "Other"],
              "a game that isn't on the drive isn't forgotten")
        check(EpicStore().forgetDrive(gone, only: "Mania") == 2, "one game, and its add-on, forgotten")
        check(installed() == ["Calluna", "Other"], "legendary's list without Sonic Mania and its add-on: \(installed())")
        check(manifestNames() == ["Calluna_Windows_1.33.manifest", "Other_Windows_3.manifest"], "their manifests went with them: \(manifestNames())")
        check(destinations() == ["Calluna"], "where it was to be downloaded on the drive is forgotten: \(destinations())")

        setUp()
        check(EpicStore().forgetDrive(gone) == 3, "the whole drive")
        check(installed() == ["Calluna"], "only the Mac's game is left: \(installed())")
        check(manifestNames() == ["Calluna_Windows_1.33.manifest"], "and its manifest: \(manifestNames())")
        check(destinations() == ["Calluna"] && fm.fileExists(atPath: Legendary.configDir.path), "the Mac's place stays")
        check(EpicStore().forgetDrive(gone) == 0, "nothing is left to forget")
        // The returned bytes still make a list legendary reads: the entries came through as they were.
        let kept = (try? JSONSerialization.jsonObject(with: Data(contentsOf: installedFile)) as? [String: [String: Any]])?["Calluna"]
        check(kept?["install_path"] as? String == here && kept?["version"] as? String == "1.33", "the entry that stays is as it was")
        try? fm.removeItem(at: installedFile)
        try? fm.removeItem(at: manifests)
        try? fm.removeItem(at: destinationsFile)
    }

    /// A program packed like legendary: a few files, a link, an archive it reads in place – and a
    /// second one that tries to write outside its folder.
    static func packed() {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("epic-packed-\(UUID().uuidString)", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: dir) }

        let library = Data(repeating: 0x41, count: 5000)
        let deflated = (try? (library as NSData).compressed(using: .zlib) as Data) ?? Data()
        let good = archive([("Python.framework/Versions/3.14/Python", "b", Data([0x78, 0x9C]) + deflated, true),
                            ("certifi/cacert.pem", "x", Data("certs".utf8), false),
                            ("Python", "n", Data("Python.framework/Versions/3.14/Python\0".utf8), false),
                            ("PYZ.pyz", "z", Data("modules".utf8), false)])
        let binary = dir.appendingPathComponent("tool/legendary")
        try? fm.createDirectory(at: binary.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? good.write(to: binary)
        // The folder with a program's sign-in tokens is the player's alone, whatever mask the program writes with.
        let tokens = dir.appendingPathComponent("tokens")
        try? fm.createDirectory(at: tokens, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o755])
        PackedApp.keepPrivate(tokens)
        check((try? fm.attributesOfItem(atPath: tokens.path))?[.posixPermissions] as? Int == 0o700, "the tokens' folder is private")
        check(PackedApp.entries(in: good)?.entries.map(\.name) == ["Python.framework/Versions/3.14/Python", "certifi/cacert.pem", "Python", "PYZ.pyz"],
              "the archive's table")
        check(PackedApp.environment(binary: binary).isEmpty, "nothing unpacked yet: it unpacks itself as usual")
        check((try? PackedApp.unpackOnce(binary)) == true, "unpacks")
        let unpacked = PackedApp.folder(for: binary)
        check((try? Data(contentsOf: unpacked.appendingPathComponent("Python.framework/Versions/3.14/Python"))) == library, "a library, inflated")
        check((try? String(contentsOf: unpacked.appendingPathComponent("certifi/cacert.pem"), encoding: .utf8)) == "certs", "a data file")
        check((try? fm.destinationOfSymbolicLink(atPath: unpacked.appendingPathComponent("Python").path)) == "Python.framework/Versions/3.14/Python",
              "a link")
        check(!fm.fileExists(atPath: unpacked.appendingPathComponent("PYZ.pyz").path), "the module archive stays in the program")
        let environment = PackedApp.environment(binary: binary)
        check(environment["_PYI_APPLICATION_HOME_DIR"] == unpacked.path && environment["_PYI_ARCHIVE_FILE"] == binary.path,
              "then it runs from there")
        check((try? PackedApp.unpackOnce(binary)) == true, "once is enough")

        let evil = archive([("../outside.txt", "x", Data("x".utf8), false)])
        let evilBinary = dir.appendingPathComponent("evil/legendary")
        try? fm.createDirectory(at: evilBinary.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? evil.write(to: evilBinary)
        check((try? PackedApp.unpackOnce(evilBinary)) == false, "a name that climbs out stops the unpacking")
        check(!fm.fileExists(atPath: dir.appendingPathComponent("outside.txt").path), "and nothing lands outside")
        let link = archive([("lib", "n", Data("../../etc\0".utf8), false)])
        try? link.write(to: evilBinary)
        check((try? PackedApp.unpackOnce(evilBinary)) == false, "a link out of the folder too")
        check(PackedApp.entries(in: Data("no archive here".utf8)) == nil, "a plain file has no table")
    }

    /// A program whose bootloader won't run from the unpacked copy (gogdl 1.4.0): it ends with
    /// PyInstaller's security message and 255, is noted, runs again as it comes – and from then on.
    static func refusesUnpacked() async {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("epic-refuses-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: dir) }
        let binary = dir.appendingPathComponent("tool/gogdl")
        try? fm.createDirectory(at: PackedApp.folder(for: binary), withIntermediateDirectories: true)
        fm.createFile(atPath: PackedApp.folder(for: binary).appendingPathComponent(".complete").path, contents: nil)
        let runs = dir.appendingPathComponent("runs")
        let script = """
            #!/bin/sh
            echo run >> "\(runs.path)"
            if [ -n "$_PYI_APPLICATION_HOME_DIR" ]; then
              echo "[PYI-45608:ERROR] Security validation failure: unexpected name of application's home directory!" >&2
              exit 255
            fi
            echo '"1.4.0"'
            """
        try? Data(script.utf8).write(to: binary)
        try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: binary.path)

        check(PackedApp.refused(status: 255, log: "[PYI-45608:ERROR] Security validation failure: unexpected name of application's home directory!\n"),
              "the bootloader's refusal")
        check(!PackedApp.refused(status: 255, log: "Traceback …"), "not every 255")
        check(!PackedApp.refused(status: 1, log: "Security validation failure"), "nor that text with another code")
        check(!PackedApp.environment(binary: binary).isEmpty && !PackedApp.knowsHowToRun(binary), "unpacked and not tried yet")

        let output = try? await PackedApp.run(binary, arguments: [], directory: dir, timeout: 30) { PackedApp.environment(binary: binary) }
        check(output?.status == 0 && output?.text == "\"1.4.0\"\n", "it runs as it comes the same time: \(output?.text ?? "nil")")
        check(PackedApp.refusesUnpacked(binary) && PackedApp.environment(binary: binary).isEmpty, "and is noted")
        check(!fm.fileExists(atPath: PackedApp.folder(for: binary).path), "the unpacked copy goes")
        check(PackedApp.isReady(binary) && PackedApp.knowsHowToRun(binary), "ready without it")
        check((try? PackedApp.unpackOnce(binary)) == false && !fm.fileExists(atPath: PackedApp.folder(for: binary).path),
              "and isn't unpacked again")
        _ = try? await PackedApp.run(binary, arguments: [], directory: dir, timeout: 30) { PackedApp.environment(binary: binary) }
        let count = ((try? String(contentsOf: runs, encoding: .utf8)) ?? "").split(separator: "\n").count
        check(count == 3, "one refused start, then one start per run: \(count)")

        // One that runs from it is noted too, so a download's start doesn't try first.
        let fine = dir.appendingPathComponent("fine/legendary")
        try? fm.createDirectory(at: PackedApp.folder(for: fine), withIntermediateDirectories: true)
        fm.createFile(atPath: PackedApp.folder(for: fine).appendingPathComponent(".complete").path, contents: nil)
        try? Data("#!/bin/sh\necho ok\n".utf8).write(to: fine)
        try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: fine.path)
        _ = try? await PackedApp.run(fine, arguments: [], directory: dir, timeout: 30) { PackedApp.environment(binary: fine) }
        check(!PackedApp.refusesUnpacked(fine) && PackedApp.knowsHowToRun(fine) && !PackedApp.environment(binary: fine).isEmpty,
              "a program that runs from the unpacked copy keeps it")
    }

    /// PyInstaller's layout: some bytes, the entries, their table, then the cookie.
    static func archive(_ files: [(name: String, kind: Character, data: Data, compressed: Bool)]) -> Data {
        func be(_ value: Int) -> Data { Data([UInt8(value >> 24 & 0xFF), UInt8(value >> 16 & 0xFF), UInt8(value >> 8 & 0xFF), UInt8(value & 0xFF)]) }
        let lead = Data("#!bootloader".utf8)
        var body = Data()
        var table = Data()
        for file in files {
            let offset = body.count
            body += file.data
            let name = Data(file.name.utf8) + Data([0, 0, 0, 0])
            var entry = be(18 + name.count) + be(offset) + be(file.data.count) + be(file.data.count)
            entry += Data([file.compressed ? 1 : 0, UInt8(file.kind.asciiValue!)]) + name
            table += entry
        }
        let packageLength = body.count + table.count + 88
        var cookie = PackedApp.magic + be(packageLength) + be(body.count) + be(table.count) + be(314)
        cookie += Data("Python".utf8) + Data(repeating: 0, count: 58)
        return lead + body + table + cookie
    }

    static func profiles() {
        let json = #"{"formatVersion": 1, "games": {"570": {"name": "Dota 2", "antiCheatOnline": ["VAC"]},"#
            + #""epic.fn": {"name": "Fortnite", "source": "anticheat", "antiCheat": ["Easy Anti-Cheat"]}}}"#
        let epic = ProfileStore.decodeEpic(Data(json.utf8))
        check(Set(epic.keys) == ["fn"] && epic["fn"]?.antiCheat == ["Easy Anti-Cheat"], "Epic games' profiles by namespace")
    }

    /// The store with Epic's files from last time and no way to reach Epic (no legendary here).
    @MainActor
    static func store() async {
        let fm = FileManager.default
        let epicFolder = Engine.supportDir.appendingPathComponent("Epic", isDirectory: true)
        try? fm.createDirectory(at: Legendary.configDir, withIntermediateDirectories: true)
        let threeDaysAgo = Date().addingTimeInterval(-3 * 86_400)
        var known = EpicLibrary(games: EpicLibrary.games(fromList: Data(list.utf8)) ?? [], loaded: threeDaysAgo)
        known.games.append(EpicGame(appName: "fn", title: "Fortnite", namespace: "fn", folder: "Fortnite"))
        try? JSONEncoder().encode(known).write(to: epicFolder.appendingPathComponent("library.json"))
        let installPath = Legendary.gamesDir.appendingPathComponent("rocketleague").path
        let installed = #"{"Sugar": {"app_name": "Sugar", "install_path": "\#(installPath)", "executable": "RL.exe", "install_size": 1000, "version": "1"}}"#
        try? Data(installed.utf8).write(to: Legendary.configDir.appendingPathComponent("installed.json"))
        try? Data(#"{"Windows": [{"app_name": "Sugar", "build_version": "2"}, {"app_name": "Odd", "build_version": "7"}, {"app_name": "OddDLC", "build_version": "3"}, {"app_name": "fn", "build_version": "new"}]}"#.utf8)
            .write(to: Legendary.configDir.appendingPathComponent("assets.json"))
        // Sizes Epic gave earlier: Odd's for its newest build, Fortnite's for an older one.
        try? JSONEncoder().encode(["Odd": EpicSize(version: "7", download: 2_000_000_000, install: 5_000_000_000),
                                   "OddDLC": EpicSize(version: "3", download: 1_000_000_000, install: 2_000_000_000),
                                   "fn": EpicSize(version: "old", download: 1, install: 2)])
            .write(to: epicFolder.appendingPathComponent("sizes.json"))
        // As the app's own copy: one fetched online counts only with its signature (ProfileFilesTest).
        let profiles = Engine.supportDir.appendingPathComponent("bundled-profiles.json")
        try? Data(#"{"formatVersion": 1, "games": {"epic.fn": {"name": "Fortnite", "antiCheat": ["Easy Anti-Cheat"]}}}"#.utf8)
            .write(to: profiles)
        // A start takes an Epic game's profile by its namespace (Control's is "epic.calluna"; its app name is Calluna).
        check(EpicStore.namespace(of: "fn") == "fn" && EpicStore.namespace(of: "Missing") == nil,
              "an Epic game's namespace, from the library on disk")
        check(await ProfileStore(bundledURL: profiles).profile(for: .epic("fn"))?.antiCheat == ["Easy Anti-Cheat"],
              "an Epic game starts with its profile")
        check(await ProfileStore(bundledURL: profiles).profile(for: .epic("Missing")) == nil, "one the library doesn't know has none")

        let store = EpicStore(profiles: ProfileStore(bundledURL: profiles))
        check(await store.library().isEmpty, "not connected: no Epic games")
        try? Data(#"{"displayName": "Player"}"#.utf8).write(to: epicFolder.appendingPathComponent("account.json"))
        try? Data(#"{"displayName": "Player", "account_id": "1"}"#.utf8).write(to: Legendary.configDir.appendingPathComponent("user.json"))
        check(store.isConnected && store.isSignedIn && store.accountName == "Player", "connected and signed in, as Player")

        let games = await store.library()
        check(games.count == 8, "the library from last time is there at once: \(games.map(\.name))")
        let rl = games.first { $0.gameID == .epic("Sugar") }
        check(rl?.install == .installed && rl?.installDir.path == installPath && rl?.sizeOnDisk == 1000, "Rocket League is installed")
        check(rl?.pendingUpdate != nil, "and Epic has a newer build of it")
        check(rl?.art?.cover?.absoluteString == "https://cdn1.epicgames.com/tall.jpg", "with Epic's cover")
        check(rl?.provider == .epic && rl?.appID == 0 && rl?.platform == .windows, "an Epic game run through Wine")
        check(rl.map { var g = $0; g.onlineOnly = false; return OfflineReadiness.of(g, analysis: nil, accountRemembered: true) } == OfflineReadiness.startOnlineOnce,
              "never played: start it online once (an update waiting doesn't stop Epic games offline)")
        check(rl?.onlineOnly == true && rl.map { var g = $0; g.lastPlayed = Date(); return OfflineReadiness.of(g, analysis: nil, accountRemembered: true) } == OfflineReadiness.epicOnline,
              "not approved for offline by Epic: needs internet")
        check(rl.map { OfflineReadiness.of($0, analysis: nil, accountRemembered: false) } == OfflineReadiness.epicSignedOut, "signed out: not yet")
        let odd = games.first { $0.gameID == .epic("Odd") }
        check(odd?.install == .notInstalled && odd?.installDir.deletingLastPathComponent().path == Legendary.gamesDir.path,
              "a game not downloaded goes into Epic's folder in the Windows environment")
        check(odd?.sizeOnDisk == 7_000_000_000 && odd?.downloadSize == 3_000_000_000,
              "its size is known before the download, with its add-on: on disk (the space check) and the download")
        check(odd?.addOns == ["Odd Expansion"] && rl?.addOns == ["Season Pass"], "the game page names the add-ons")
        check(SpaceCheck.shortfall(needed: odd?.sizeOnDisk ?? 0, free: 1_000_000_000) != nil, "so a download that won't fit is caught")
        let fortnite = games.first { $0.gameID == .epic("fn") }
        check(fortnite?.sizeOnDisk == 0 && fortnite?.downloadSize == nil, "a size from an older build isn't shown")
        check(await store.size(of: odd!) == EpicSize(version: "7", download: 3_000_000_000, install: 7_000_000_000),
              "a known size is answered without asking Epic")
        check(games.first { $0.gameID == .epic("fn") }?.antiCheatBlock?.antiCheat == ["Easy Anti-Cheat"],
              "anti-cheat games are marked like Steam's")

        // A game another launcher runs: a card with the launcher's name, nothing to download or start.
        let wolf = games.first { $0.gameID == .epic("Wolf") }
        check(wolf?.install == .notInstalled && wolf?.antiCheatBlock?.otherLauncher == .ubisoftConnect
              && wolf?.antiCheatBlock?.antiCheat.isEmpty == true && wolf?.antiCheatBlock?.geforceNow == nil && wolf?.playsInCloud == false,
              "Ubisoft's game shows as a card that says so, with no cloud button where no profile has one")
        check(PrimaryHint.word(for: wolf!, running: false) == nil, "and no Download")
        check(Compatibility.rate(.init(antiCheatBlock: wolf?.antiCheatBlock)).level.stopsGame, "it doesn't count as playable")
        // Refused by the store itself (refuseOtherLauncher), before legendary is looked for: there is none here, so any other
        // error would mean that it was asked for.
        var refused: [String] = [], requested = false
        do { try await store.install(wolf!, context: StoreContext(requested: { requested = true })) } catch { refused.append(error.localizedDescription) }
        do { _ = try await store.launchCommand(for: wolf!) } catch { refused.append(error.localizedDescription) }
        let sentence = L10n.t("Nightforge can't start games from another launcher yet.")
        check(refused == [sentence, sentence], "legendary is never asked to install or start it: \(refused)")
        let line = (try? Data(contentsOf: epicFolder.appendingPathComponent("downloads.json"))).flatMap { try? JSONDecoder().decode([String].self, from: $0) } ?? []
        check(!requested && line.isEmpty && !store.isBusy, "nor does it stand in line: \(line)")
        // Another of Epic's games gets as far as legendary, which isn't there: the refusal is the launcher's, not everyone's.
        var other = ""
        do { _ = try await store.launchCommand(for: rl!) } catch { other = error.localizedDescription }
        check(!other.isEmpty && other != sentence, "Epic's own game isn't refused: \(other)")
        var onMac = LibraryFilters(); onMac.on = [.onMac]
        var wolfHere = wolf!; wolfHere.install = .installed
        check(!onMac.admits(wolfHere, level: { _ in .great }) && onMac.admits(rl!, level: { _ in .great }),
              "installed some other way, it still isn't one to play")

        // Epic can't be reached: the games stay, and the store says since when they are.
        await store.refresh()
        check(store.sync.failed, "Epic not reached")
        check(store.sync.lastSuccess.map { abs($0.timeIntervalSince(threeDaysAgo)) < 1 } == true, "the library is from three days ago")
        check(await store.library().count == 8, "and nothing has gone from it")

        // Epic ended the sign-in (legendary drops it): the games stay, and signing in again is the way out.
        try? fm.removeItem(at: Legendary.configDir.appendingPathComponent("user.json"))
        check(store.isConnected && !store.isSignedIn, "still connected, no longer signed in")
        check(await store.size(of: fortnite!) == nil, "signed out: Epic isn't asked for a size")
        await store.refresh()
        check(store.sync.state == .signedOut && store.sync.failed, "says Epic signed the player out")
        check(StoreSyncText.text(provider: .epic, sync: store.sync)?.contains("Epic Games") == true, "the library's banner says so")
        check(StoreSyncText.text(provider: .epic, sync: StoreSync(state: .ok, lastSuccess: Date())) == nil
              && StoreSyncText.text(provider: .epic, sync: StoreSync(state: .syncing)) == nil, "all well: no banner")
        let away = StoreSyncText.text(provider: .epic, sync: StoreSync(state: .failed("Couldn't reach Epic Games"), lastSuccess: threeDaysAgo))
        check(away == L10n.t("%@ – your %@ games are from %@ and still play.", "Couldn't reach Epic Games", "Epic Games", Format.relative(threeDaysAgo)),
              "out of reach: how old the games are, and that they still play: \(away ?? "-")")
        check(StoreSyncText.text(provider: .epic, sync: StoreSync(state: .failed("x")))
              == L10n.t("%@ – your %@ games show up as soon as it answers.", "x", "Epic Games"), "never loaded: they come when Epic answers")
        check(await store.library().count == 8, "and the games are still there")

        store.recordSession(rl!, minutes: 42, endedAt: threeDaysAgo)
        let played = await store.library().first { $0.gameID == .epic("Sugar") }
        check(played?.playtimeMinutes == 42 && played?.lastPlayed.map { abs($0.timeIntervalSince(threeDaysAgo)) < 1 } == true,
              "Nightforge counts Epic games' play time itself")
        check(await EpicStore().library().first { $0.gameID == .epic("Sugar") }?.playtimeMinutes == 42, "it's kept")

        // Installed but never in the list here, and a game whose drive is unplugged.
        let unplugged = "nightforge-test-\(UUID().uuidString)"
        let lone = Legendary.gamesDir.appendingPathComponent("Lone Game").path
        let more = #"{"Sugar": {"install_path": "\#(installPath)", "install_size": 1000, "version": "2"},"#
            + #""Lone": {"install_path": "\#(lone)", "install_size": 5, "version": "1", "can_run_offline": true},"#
            + #""Odd": {"install_path": "/Volumes/\#(unplugged)/Epic Games/Odd", "install_size": 7, "version": "7"}}"#
        try? Data(more.utf8).write(to: Legendary.configDir.appendingPathComponent("installed.json"))
        let later = await EpicStore().library()
        let loneGame = later.first { $0.gameID == .epic("Lone") }
        check(loneGame?.name == "Lone Game" && loneGame?.install == .installed && loneGame?.onlineOnly == false,
              "installed, not in the list: still there, by its folder's name, playable offline")
        let oddGame = later.first { $0.gameID == .epic("Odd") }
        check(oddGame?.install == .notInstalled && oddGame?.missingDrive == unplugged, "on an unplugged drive: waits for it")
    }

    /// What legendary is started with, and what Nightforge makes of what it says.
    static func legendaryRuns() {
        let binary = FileManager.default.temporaryDirectory.appendingPathComponent("nightforge-epic-\(UUID().uuidString)/legendary")
        let environment = Legendary.environment(program: binary)
        check(environment["LEGENDARY_CONFIG_PATH"] == Legendary.configDir.path && environment["WINEPREFIX"] == Engine.prefix.path
              && environment["NO_COLOR"] == "1" && environment["PATH"] != nil,
              "legendary gets its own folder, the Windows environment and no terminal colours")
        check(environment["_PYI_APPLICATION_HOME_DIR"] == nil, "nothing unpacked: it unpacks itself")
        let output = Legendary.Output(status: 1, output: Data("[]".utf8),
                                      log: "[cli] INFO: Logging in\n[cli] ERROR: Login failed: invalid token\n[cli] INFO: done\n")
        check(output.text == "[]" && output.error == "Login failed: invalid token", "the last error legendary gave: \(output.error ?? "nil")")
        check(Legendary.Output(status: 1, output: Data(), log: "[cli] CRITICAL: No saved credentials").error == "No saved credentials",
              "a critical one counts too")
        check(Legendary.Output(status: 0, output: Data(), log: "[cli] INFO: fine").error == nil, "no error, none made up")
        check(Legendary.log(for: "Sugar").lastPathComponent == "Sugar.log" && Legendary.log(for: "Sugar").path.hasPrefix(Engine.supportDir.path),
              "one log per download, in Nightforge's folder")
        let messages = [EpicError.unavailable, .signInFailed(.confirm), .signInFailed(.unknown), .failed("disk full")].map(\.errorDescription)
        check(Set(messages.compactMap { $0 }).count == 4 && messages[1] == EpicSignIn.Refusal.confirm.text && messages[3] == "disk full",
              "every failure says what happened")
    }
}
