// Checks what Epic's and GOG's downloads do when they can't go on: tests/DownloadLineTest/run.sh
import Foundation

/// A download tool that says what the test wrote down for it, and hangs while the test wants it to.
struct StandIn {
    let folder: URL

    init(_ component: String, _ name: String) {
        folder = ComponentStore.shared.root.appendingPathComponent("\(component)/0.0.0-stand-in", isDirectory: true)
        let fm = FileManager.default
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let script = """
        #!/bin/sh
        dir="$(cd "$(dirname "$0")" && pwd)"
        case "$*" in *install*|*download*) ;; *) exit 0 ;; esac
        echo "$*" >> "$dir/calls"
        n=0
        while [ -e "$dir/hang" ] && [ $n -lt 200 ]; do sleep 0.05; n=$((n + 1)); done
        cat "$dir/say" 2>/dev/null
        exit 1
        """
        let program = folder.appendingPathComponent(name)
        try? Data(script.utf8).write(to: program)
        try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: program.path)
        for note in [".sha256", ".runs-packed"] { fm.createFile(atPath: folder.appendingPathComponent(note).path, contents: nil) }
    }

    /// The downloads it was asked for, in order.
    var calls: [String] {
        ((try? String(contentsOf: folder.appendingPathComponent("calls"), encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }

    func says(_ log: String) { try? Data(log.utf8).write(to: folder.appendingPathComponent("say")) }

    func hangs(_ on: Bool) {
        let file = folder.appendingPathComponent("hang")
        if on { FileManager.default.createFile(atPath: file.path, contents: nil) } else { try? FileManager.default.removeItem(at: file) }
    }

    func forget() { try? FileManager.default.removeItem(at: folder.appendingPathComponent("calls")) }
}

@main
struct DownloadLineTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    @MainActor
    static func until(_ what: () async -> Bool) async -> Bool {
        for _ in 0..<200 {
            if await what() { return true }
            try? await Task.sleep(for: .milliseconds(25))
        }
        return await what()
    }

    static func settle() async { try? await Task.sleep(for: .milliseconds(400)) }

    static func write<T: Encodable>(_ value: T, _ file: URL) {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(value).write(to: file)
    }

    static func read<T: Decodable>(_ type: T.Type, _ file: URL) -> T? {
        (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }

    static let gone = "NightforgeGone-\(UUID().uuidString.prefix(8))"
    static let loginFailed = "[cli] INFO: Logging in...\n[cli] ERROR: Login failed! Cannot continue with download process.\n"
    static let noInternet = "[Core] ERROR: HTTP request for login failed: ConnectionError(MaxRetryError(\"Max retries exceeded with url\")), please try again later.\n"
        + loginFailed

    // MARK: - The rules

    static func rules() {
        let fm = FileManager.default
        let volumes = fm.temporaryDirectory.appendingPathComponent("volumes-\(UUID().uuidString)", isDirectory: true)
        try? fm.createDirectory(at: volumes.appendingPathComponent("T7"), withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: volumes) }
        func wait(_ signedIn: Bool = true, _ online: Bool = true, _ folder: String = "/Users/x/Games") -> DownloadLine.Wait? {
            DownloadLine.wait(signedIn: signedIn, online: online, folder: URL(fileURLWithPath: folder), volumes: volumes)
        }
        check(wait() == nil && wait(true, true, "/Volumes/T7/Nightforge Games/GOG Games") == nil, "nothing in the way: it goes on")
        check(wait(false) == .signedOut && wait(true, false) == .offline, "signed out, no network: it waits")
        check(wait(true, true, "/Volumes/Old/Nightforge Games/Epic Games") == .drive("Old"), "its drive unplugged: it waits for that")

        check(DownloadLine.holdsUp(nil) && DownloadLine.holdsUp(.offline) && !DownloadLine.holdsUp(.signedOut) && !DownloadLine.holdsUp(.drive("Old")),
              "a move waits for what may start by itself, not for what needs the player")

        check(DownloadLine.connectionLost(inLog: noInternet), "a sign-in that didn't get through is the network, not the account")
        check(!DownloadLine.connectionLost(inLog: loginFailed), "one Epic turned down isn't")
        check(DownloadLine.connectionLost(inLog: "requests.exceptions.ConnectionError: HTTPSConnectionPool(host='x', port=443)\n\(GOGDL.endMark)1"), "gogdl's trace")
        check(!DownloadLine.connectionLost(inLog: "[V2] ERROR: Failed to get secure link\n\(GOGDL.endMark)1"), "GOG that says no isn't")
        check(!DownloadLine.connectionLost(inLog: "Read timed out\n[cli] ERROR: Not enough available disk space\n"), "a full disk goes first")
        let early = "Read timed out, retrying\n" + String(repeating: "[DLManager] INFO: = Progress: 1.00%\n", count: 60) + loginFailed
        check(!DownloadLine.connectionLost(inLog: early) && !DownloadLine.connectionLost(inLog: ""), "one it got over long before doesn't count, nor an empty log")

        var hold = DownloadHold()
        let now = Date(timeIntervalSince1970: 2_000_000_000)
        check(!hold.holds(at: now), "nothing went wrong: no waiting")
        hold.lost(at: now)
        check(hold.holds(at: now.addingTimeInterval(59)) && !hold.holds(at: now.addingTimeInterval(60)), "a minute after the first")
        var at = now, pauses: [TimeInterval] = []
        for _ in 0..<6 {
            at = hold.until!
            hold.lost(at: at)
            pauses.append(hold.until!.timeIntervalSince(at))
        }
        check(pauses == [120, 240, 480, 600, 600, 600], "then longer each time, ten minutes at most: \(pauses)")
        check(!hold.holds(at: now.addingTimeInterval(-86_400)), "a clock set back doesn't hold it for a day")
        hold.lost(at: at.addingTimeInterval(86_400))
        check(hold.until == at.addingTimeInterval(86_460), "the next day it's a minute again")
        hold.over()
        check(hold == DownloadHold(), "one that came through ends it")

        check(PlayButton.download(0.42, paused: false) == L10n.t("Downloading … %ld%%", 42) && PlayButton.download(nil, paused: false) == L10n.t("Preparing download …"),
              "the button while it loads")
        check(PlayButton.download(0.42, paused: true) == L10n.t("Paused · %ld%%", 42) && PlayButton.download(nil, paused: true) == L10n.t("Paused"),
              "and while it stands still")
        check(LibraryModel.freeSpace(at: fm.temporaryDirectory) >= ExternalDrive.free(at: fm.temporaryDirectory) && ExternalDrive.free(at: fm.temporaryDirectory) > 0,
              "free space is never less than the plain count: 0 where macOS doesn't answer stopped every download there")
    }

    /// Steam holds its manifests in memory and writes them back when it ends.
    static func steam() {
        let steamapps = FileManager.default.temporaryDirectory.appendingPathComponent("steamapps-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: steamapps, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: steamapps) }
        let file = steamapps.appendingPathComponent("appmanifest_7.acf")
        let paused = "\"AppState\"\n{\n\t\"appid\"\t\t\"7\"\n\t\"StateFlags\"\t\t\"1538\"\n\t\"UpdateResult\"\t\t\"12\"\n}\n"
        func put() { try? Data(paused.utf8).write(to: file) }
        func text() -> String { (try? String(contentsOf: file, encoding: .utf8)) ?? "" }
        put()
        SteamResumes.want(.init(appID: 7, steamapps: steamapps, mac: false))
        SteamResumes.applyBeforeStart(mac: true)
        check(text() == paused, "Steam for Mac's start isn't the Windows Steam's")
        SteamResumes.applyBeforeStart(mac: false)
        check(text().contains("\"StateFlags\"\t\t\"1026\"") && text().contains("\"UpdateResult\"\t\t\"0\""), "the pause comes off before Steam starts: \(text())")
        put()
        SteamResumes.applyBeforeStart(mac: false)
        check(text() == paused, "once: a pause after that is the player's")
    }

    // MARK: - Epic

    static let epicFolder = Engine.supportDir.appendingPathComponent("Epic", isDirectory: true)
    static var epicLine: [String] { read([String].self, epicFolder.appendingPathComponent("downloads.json")) ?? [] }

    static func signInToEpic() {
        try? FileManager.default.createDirectory(at: Legendary.configDir, withIntermediateDirectories: true)
        try? Data(#"{"displayName": "Player"}"#.utf8).write(to: epicFolder.appendingPathComponent("account.json"))
        try? Data(#"{"displayName": "Player"}"#.utf8).write(to: Legendary.configDir.appendingPathComponent("user.json"))
    }

    /// A store with these in line, and what it says of failed ones.
    @MainActor
    static func epic(_ line: [String], online: @escaping () -> Bool, destinations: [String: String] = [:]) -> (store: EpicStore, failed: LockedValue<[String]>) {
        write(line, epicFolder.appendingPathComponent("downloads.json"))
        write(destinations, epicFolder.appendingPathComponent("destinations.json"))
        for app in ["Alpha", "Beta", "Extra"] { try? FileManager.default.removeItem(at: Legendary.log(for: app)) }
        signInToEpic()
        let store = EpicStore()
        store.online = online
        let failed = LockedValue<[String]>([])
        store.downloadFailed = { name, reason, _ in failed.withLock { $0.append("\(name): \(reason)") } }
        return (store, failed)
    }

    @MainActor
    static func epicLineOfDownloads() async {
        let legendary = StandIn(Legendary.componentID, "legendary")
        let network = LockedValue(false)
        write(EpicLibrary(games: [EpicGame(appName: "Alpha", title: "Alpha", folder: "Alpha"),
                                  EpicGame(appName: "Beta", title: "Beta", folder: "Beta", dlcs: [EpicDLC(appName: "Extra", title: "Extra")])], loaded: Date()),
              epicFolder.appendingPathComponent("library.json"))
        func game(_ store: EpicStore, _ app: String) async -> Game? { await store.library().first { $0.gameID == .epic(app) } }

        // Opened again without a network.
        legendary.says(loginFailed)
        var (store, failed) = epic(["Alpha", "Beta"], online: { network.withLock { $0 } })
        let first = await game(store, "Alpha"), second = await game(store, "Beta")
        check(first?.downloadPaused == true && second?.downloadPaused == true && second?.install == .downloading(nil), "no network: both stand in line, paused")
        await settle()
        check(legendary.calls.isEmpty && failed.withLock { $0 }.isEmpty && epicLine == ["Alpha", "Beta"], "nothing started, nothing said, nothing lost: \(legendary.calls)")

        // The network is back, and goes away again under the first one.
        network.withLock { $0 = true }
        legendary.hangs(true)
        check(await game(store, "Alpha")?.downloadPaused == false, "back: not paused")
        check(await until { legendary.calls.count == 1 } && legendary.calls.first?.hasPrefix("install Alpha ") == true, "and the first one starts: \(legendary.calls)")
        network.withLock { $0 = false }
        legendary.hangs(false)
        await settle()
        check(legendary.calls.count == 1 && failed.withLock { $0 }.isEmpty && epicLine == ["Alpha", "Beta"], "it ends without a network: it keeps its place, the next waits too")
        check(await game(store, "Alpha")?.downloadPaused == true, "and shows as paused")

        // A router without internet: macOS calls that a network.
        network.withLock { $0 = true }
        legendary.says(noInternet)
        legendary.forget()
        _ = await store.library()
        check(await until { legendary.calls.count == 1 }, "it's tried once")
        await settle()
        _ = await store.library()
        await settle()
        check(legendary.calls.count == 1 && failed.withLock { $0 }.isEmpty && epicLine == ["Alpha", "Beta"], "no internet: held for a while, not tried over and over: \(legendary.calls)")

        // What is wrong with the download itself is said, once for each.
        legendary.says("[cli] ERROR: Install of a broken manifest\n")
        legendary.forget()
        (store, failed) = epic(["Alpha", "Beta"], online: { true })
        _ = await store.library()
        check(await until { failed.withLock { $0.count } == 2 }, "both are said")
        await settle()
        check(failed.withLock { $0 } == ["Alpha: Install of a broken manifest", "Beta: Install of a broken manifest"] && epicLine.isEmpty && legendary.calls.count == 2,
              "one after the other, and the line is empty: \(failed.withLock { $0 })")

        // Signing out under a download.
        legendary.hangs(true)
        legendary.forget()
        (store, failed) = epic(["Alpha", "Beta"], online: { true })
        _ = await store.library()
        check(await until { legendary.calls.count == 1 }, "one is on its way")
        await store.disconnect()
        legendary.hangs(false)
        await settle()
        check(!store.isConnected && !store.isSignedIn && !store.isBusy, "signed out, and what's in line holds nothing else up")
        check(legendary.calls.count == 1 && failed.withLock { $0 }.isEmpty && epicLine == ["Alpha", "Beta"], "no error, no next one, both keep their place: \(legendary.calls) \(failed.withLock { $0 })")

        // The drive one goes to is unplugged: the other goes on.
        legendary.hangs(true)
        legendary.forget()
        (store, failed) = epic(["Alpha", "Beta"], online: { true }, destinations: ["Alpha": "/Volumes/\(gone)/Nightforge Games/Epic Games"])
        check(await game(store, "Alpha")?.downloadPaused == true, "its drive is gone: paused")
        check(await until { legendary.calls.count == 1 } && legendary.calls.first?.hasPrefix("install Beta ") == true, "the one for the Mac goes on: \(legendary.calls)")
        check(await game(store, "Beta")?.downloadPaused == false, "and isn't paused")
        legendary.says("[cli] INFO: Finished installation process in 1.00 seconds.\n")
        let installed = #"{"Beta": {"app_name": "Beta", "version": "1", "install_path": "\#(Legendary.gamesDir.path)/Beta", "install_size": 5}, "Extra": {"app_name": "Extra", "version": "1", "is_dlc": true}}"#
        try? Data(installed.utf8).write(to: Legendary.configDir.appendingPathComponent("installed.json"))
        legendary.hangs(false)
        check(await until { _ = await store.library(); return epicLine == ["Alpha"] }, "done: it leaves the line: \(epicLine)")
        await settle()
        check(!store.isBusy && failed.withLock { $0 }.isEmpty && legendary.calls.count == 1, "what waits for a drive holds nothing else up")

        // An add-on that can't come now: its game is ready.
        try? Data(#"{"Beta": {"app_name": "Beta", "version": "1", "install_path": "\#(Legendary.gamesDir.path)/Beta", "install_size": 5}}"#.utf8)
            .write(to: Legendary.configDir.appendingPathComponent("installed.json"))
        (store, failed) = epic(["Beta", "Extra"], online: { false })
        check(await until { await game(store, "Beta")?.install == .installed }, "a game on the Mac doesn't wait for its add-on without a network")
        check(await game(store, "Beta")?.pendingUpdate != nil && failed.withLock { $0 }.isEmpty, "that comes with its next update")
        try? FileManager.default.removeItem(at: Legendary.configDir.appendingPathComponent("installed.json"))
    }

    // MARK: - GOG

    static let gogFolder = Engine.supportDir.appendingPathComponent("GOG", isDirectory: true)
    static var gogLine: [String] { (read([GOGJob].self, gogFolder.appendingPathComponent("downloads.json")) ?? []).map(\.id) }

    @MainActor
    static func gog(_ line: [GOGJob], online: @escaping () -> Bool) -> (store: GOGStore, failed: LockedValue<[String]>) {
        write(line, gogFolder.appendingPathComponent("downloads.json"))
        try? Data(#"{"username": "Player"}"#.utf8).write(to: gogFolder.appendingPathComponent("account.json"))
        let store = GOGStore()
        store.online = online
        let failed = LockedValue<[String]>([])
        store.downloadFailed = { name, reason in failed.withLock { $0.append("\(name): \(reason)") } }
        return (store, failed)
    }

    static func log(_ id: String, _ text: String) {
        try? FileManager.default.createDirectory(at: GOGDL.logsDir, withIntermediateDirectories: true)
        try? Data(text.utf8).write(to: GOGDL.log(for: id))
    }

    @MainActor
    static func gogLineOfDownloads() async {
        let gogdl = StandIn(GOGDL.componentID, "gogdl")
        let network = LockedValue(false)
        write(GOGLibrary(games: [GOGGame(id: "11", title: "Eleven"), GOGGame(id: "22", title: "Twenty-two")], loaded: Date()), gogFolder.appendingPathComponent("library.json"))
        write(["11.windows": GOGSize(build: "1", download: 500, install: 900, language: "en-US", folder: "Eleven"),
               "22.windows": GOGSize(build: "1", download: 500, install: 900, language: "en-US", folder: "Twenty-two")], gogFolder.appendingPathComponent("sizes.json"))
        let both = [GOGJob(id: "11", platform: .windows), GOGJob(id: "22", platform: .windows)]
        func game(_ store: GOGStore, _ id: String) async -> Game? { await store.library().first { $0.gameID == .gog(id) } }

        // It ended while Nightforge was away, for want of a network that still isn't there.
        let half = "[PROGRESS] INFO: = Progress: 42.00 420/1000, Running for: 00:00:10, ETA: 00:01:00\n"
        log("11", half + "\(GOGDL.endMark)1\n")
        var (store, failed) = gog(both, online: { network.withLock { $0 } })
        let waiting = await game(store, "11")
        check(waiting?.install == .downloading(0.42) && waiting?.downloadPaused == true, "it keeps how far it got, paused: \(String(describing: waiting?.install))")
        await settle()
        check(gogdl.calls.isEmpty && failed.withLock { $0 }.isEmpty && gogLine == ["11", "22"], "nothing started, nothing said, nothing lost")
        check((try? String(contentsOf: GOGDL.log(for: "11"), encoding: .utf8)) == half, "how it ended is off its log: judged once, not at every look")

        network.withLock { $0 = true }
        gogdl.says("requests.exceptions.ConnectionError: HTTPSConnectionPool(host='x', port=443): Max retries exceeded\n")
        _ = await store.library()
        check(await until { gogdl.calls.count == 1 }, "the network is back: it goes on")
        await settle()
        _ = await store.library()
        await settle()
        check(gogdl.calls.count == 1 && failed.withLock { $0 }.isEmpty && gogLine == ["11", "22"], "no internet behind it: held for a while: \(gogdl.calls)")

        // Signing out under a download.
        gogdl.hangs(true)
        gogdl.forget()
        gogdl.says("")
        (store, failed) = gog(both, online: { true })
        _ = await store.library()
        check(await until { gogdl.calls.count == 1 }, "one is on its way")
        await store.disconnect()
        gogdl.hangs(false)
        await settle()
        check(!store.isConnected && gogdl.calls.count == 1 && failed.withLock { $0 }.isEmpty && gogLine == ["11", "22"],
              "signed out: no error, no next one, both keep their place: \(gogdl.calls) \(failed.withLock { $0 })")

        // Done, and its drive unplugged before Nightforge looked: not "its files aren't where they should be".
        try? FileManager.default.removeItem(at: GOGDL.log(for: "22"))
        log("11", half + "\(GOGDL.endMark)0\n")
        gogdl.forget()
        gogdl.hangs(true)
        (store, failed) = gog([GOGJob(id: "11", platform: .windows, base: "/Volumes/\(gone)/Nightforge Games/GOG Games"), both[1]], online: { true })
        check(await game(store, "11")?.downloadPaused == true, "its drive is gone: paused")
        check(await until { gogdl.calls.count == 1 } && gogdl.calls.first?.contains(" 22 ") == true, "the one for the Mac goes on: \(gogdl.calls)")
        check(gogLine == ["11", "22"] && failed.withLock { $0 }.isEmpty && FileManager.default.fileExists(atPath: GOGDL.log(for: "11").path), "the finished one is looked at again once the drive is back")
        gogdl.says("[V2] ERROR: Failed to get secure link\n")
        gogdl.hangs(false)
        check(await until { failed.withLock { $0 } == ["Twenty-two: Failed to get secure link"] }, "what's wrong with a download itself is said: \(failed.withLock { $0 })")
        check(gogLine == ["11"] && !store.isBusy, "and it leaves the line; what waits for a drive holds nothing else up")
    }

    /// GOG's library with a purchase GamesDB has trouble with.
    @MainActor
    static func gogPurchases() async {
        try? Data(#"{"username": "Player"}"#.utf8).write(to: gogFolder.appendingPathComponent("account.json"))
        try? FileManager.default.createDirectory(at: GOGDL.configDir, withIntermediateDirectories: true)
        try? Data("{}".utf8).write(to: GOGDL.authFile)
        let known = GOGRelease(id: "11", title: "Eleven")
        write(GOGReleases(items: ["11": known, "22": GOGRelease(id: "22", title: "Twenty-two"), "33": GOGRelease(id: "33", title: "33", type: "none")], checked: Date()),
              gogFolder.appendingPathComponent("releases.json"))
        let owned = LockedValue(["11", "22", "33"])
        let answers = LockedValue<[String: Result<String, GOGFetchError>]>([:])
        let asked = LockedValue<[String]>([])
        let store = GOGStore()
        store.online = { true }
        store.authenticate = { .signedIn(token: "tok", user: "1") }
        store.fetch = { url, _ in
            if url.host == "galaxy-library.gog.com" {
                let items = owned.withLock { $0 }.map { #"{"platform_id": "gog", "external_id": "\#($0)", "owned": true}"# }
                return Data(#"{"items": [\#(items.joined(separator: ","))]}"#.utf8)
            }
            guard url.host == "gamesdb.gog.com" else { throw GOGFetchError.status(404) }
            asked.withLock { $0.append(url.lastPathComponent) }
            return Data(try (answers.withLock { $0[url.lastPathComponent] } ?? .failure(.status(404))).get().utf8)
        }
        func release(_ id: String, _ title: String) -> String { #"{"external_id": "\#(id)", "type": "game", "title": {"*": "\#(title)"}, "supported_operating_systems": []}"# }

        // One new product never answers; the one bought after it still shows.
        owned.withLock { $0 += ["44"] }
        answers.withLock { $0["44"] = .failure(.status(500)) }
        await store.refresh()
        check(store.sync.state == .ok, "one product GamesDB has trouble with isn't GOG out of reach: \(store.sync.state)")
        owned.withLock { $0 += ["55"] }
        answers.withLock { $0["55"] = .success(release("55", "Fifty-five")) }
        await store.refresh()
        check(store.catalog.games.map(\.title).contains("Fifty-five"), "the next purchase shows: \(store.catalog.games.map(\.title))")

        // Bought before GamesDB has it.
        answers.withLock { $0["44"] = .success(release("44", "Forty-four")) }
        owned.withLock { $0 += ["66"] }
        await store.refresh()
        check(!store.catalog.games.contains { $0.id == "66" }, "GamesDB doesn't have it yet")
        asked.withLock { $0 = [] }
        answers.withLock { $0["66"] = .success(release("66", "Sixty-six")) }
        await store.refresh()
        check(asked.withLock { $0 } == ["66"] && store.catalog.games.contains { $0.id == "66" }, "asked again at the next look, and there: \(asked.withLock { $0 })")
        asked.withLock { $0 = [] }
        await store.refresh()
        check(asked.withLock { $0 }.isEmpty, "then not any more, nor what never was a game")

        var releases = GOGReleases(items: ["1": known], checked: Date(), missed: ["1": Date(timeIntervalSince1970: 1_000_000)])
        check(releases.asks("1", at: Date(timeIntervalSince1970: 1_000_000 + 86_399)) && !releases.asks("1", at: Date(timeIntervalSince1970: 1_000_000 + 86_400)), "for a day")
        releases.missed = nil
        check(!releases.asks("1", at: Date()) && releases.asks("2", at: Date()), "known: not asked, unknown: asked")
        check((try? JSONDecoder().decode(GOGReleases.self, from: Data(#"{"items": {}}"#.utf8))) != nil, "a file from before opens")

        // Hardly anything answers on a fresh library: the last one stays.
        let before = store.catalog
        owned.withLock { $0 = (100..<110).map(String.init) }
        answers.withLock { answers in for id in 100..<110 { answers["\(id)"] = .failure(.status(503)) } }
        await store.refresh()
        check(store.sync.failed && store.catalog == before, "most of it unknown: the library from last time stays, and that's said")
    }

    static func main() async {
        TestDefaults.useWorkFolder()
        FakeProcesses.installEmpty()
        rules()
        steam()
        await epicLineOfDownloads()
        await gogLineOfDownloads()
        await gogPurchases()
        print(failures == 0 ? "✓ Downloads that wait keep their place, GOG's purchases" : "✗ \(failures) failures")
        exit(failures == 0 ? 0 : 1)
    }
}
