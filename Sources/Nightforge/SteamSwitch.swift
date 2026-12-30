import Foundation

/// A Steam's sign-in as it logs it, the same in Nightforge's Windows Steam and in Steam for Mac.
enum SteamLogin {
    /// The sign-in state since Steam last started: the newest "SetLoginState: …" in steamui_login.txt
    /// after its "Client version" line – "WaitingForCredentials" while its sign-in window waits,
    /// "Success" once signed in.
    static func state(steamRoot: URL) -> String? {
        state(log: tail(steamRoot.appendingPathComponent("logs/steamui_login.txt")))
    }

    /// "[2026-10-26 10:29:48] [ None ] SetLoginState: WaitingForCredentials - OK"
    static func state(log: String) -> String? {
        let start = log.range(of: "Client version:", options: .backwards)?.upperBound ?? log.startIndex
        guard let marker = log[start...].range(of: "SetLoginState: ", options: .backwards) else { return nil }
        let rest = log[marker.upperBound...]
        let name = rest.prefix { $0.isLetter }
        return name.isEmpty ? nil : String(name)
    }

    /// Steam shows its sign-in window and waits, logged since `since`: its first start, or a
    /// remembered sign-in that has run out (every few months, or after a password change).
    static func waitingForCredentials(steamRoot: URL, since: Date) -> Bool {
        let log = steamRoot.appendingPathComponent("logs/steamui_login.txt")
        guard let modified = (try? log.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate,
              modified >= since
        else { return false }
        return state(steamRoot: steamRoot) == "WaitingForCredentials"
    }

    /// The account a Steam remembers (config/loginusers.vdf), by its SteamID: the most recent one.
    static func rememberedAccount(steamRoot: URL) -> String? {
        rememberedAccount(users: VDF.parse(contentsOf: steamRoot.appendingPathComponent("config/loginusers.vdf"))?["users"])
    }

    /// The name the remembered account shows in Steam; never its login name.
    static func personaName(steamRoot: URL) -> String? {
        personaName(users: VDF.parse(contentsOf: steamRoot.appendingPathComponent("config/loginusers.vdf"))?["users"])
    }

    static func personaName(users: VDF?) -> String? {
        guard let id = rememberedAccount(users: users), let name = users?[id]?["PersonaName"]?.string, !name.isEmpty else { return nil }
        return name
    }

    /// What names the Steam accounts this Mac knows, the Windows Steam's and Steam for Mac's: login name, shown name and
    /// account number (the one in userdata). Only to take them out of what leaves the Mac (GameLog.outbound).
    static func accountNames(steamRoots: [URL] = [Engine.steamRoot, MacSteam.root]) -> [String] {
        steamRoots.flatMap { accountNames(users: VDF.parse(contentsOf: $0.appendingPathComponent("config/loginusers.vdf"))?["users"]) }
    }

    static func accountNames(users: VDF?) -> [String] {
        (users?.object ?? [:]).flatMap { id, account -> [String] in
            [account["AccountName"]?.string, account["PersonaName"]?.string, SteamLicence.accountNumber(steamID: id)].compactMap { $0 }
        }
    }

    /// "MostRecent" 1 where Steam still writes it, else the one it signs in by itself ("AutoLogin"
    /// 1), else the newest.
    static func rememberedAccount(users: VDF?) -> String? {
        let accounts = users?.object ?? [:]
        func flag(_ id: String, _ key: String) -> Bool { accounts[id]?[key]?.string == "1" }
        func stamp(_ id: String) -> Int { accounts[id]?["timestamp"]?.string.flatMap { Int($0) } ?? 0 }
        let ids = accounts.keys.sorted()
        return ids.first { flag($0, "MostRecent") } ?? ids.first { flag($0, "AutoLogin") }
            ?? ids.max { stamp($0) < stamp($1) }
    }

    private static func tail(_ url: URL) -> String {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return "" }
        defer { try? handle.close() }
        let size = (try? handle.seekToEnd()) ?? 0
        try? handle.seek(toOffset: size > 65_536 ? size - 65_536 : 0)
        return String(decoding: (try? handle.readToEnd()) ?? Data(), as: UTF8.self)
    }
}

/// A Steam's own first cloud sync after it started, as cloud_log.txt tells it. Valheim, 8.11. 14:55:
/// Steam for Mac got the game 2 s after it started, while it was bringing down the Steam Controller
/// Configs (AppID 241100, change 5 → 6) that the Windows Steam had changed. Its background job and the
/// start's own step collided ("Job Canceled"), and Steam asked "Unable to Sync – Play anyway / Cancel"
/// (SynchronizingControllerConfig "syncfailed"). Valheim's own saves were in step, and two minutes
/// later, with nothing to bring down, the same start went through. So a Steam that has only just
/// started gets the game once that sync is done – never for long, and only a just-started one.
enum SteamCloudStart {
    private static let controllerConfigs = "[AppID 241100]"
    /// How long after its start Steam may still begin that sync (it did within 3 s).
    nonisolated static let beginsWithin: TimeInterval = 20
    /// How long after its start the sync may hold a game at all.
    nonisolated static let finishesWithin: TimeInterval = 30
    /// How many earlier starts of the same Steam the log has to show, none of them with that sync, before a Steam
    /// counts as one that doesn't do it. On the MacBook Pro M5 Pro neither Steam did in 50 starts (22./23.11.2026),
    /// and waiting for it held a game started right after Steam until Steam was 20 s old (16:47:56–16:48:16).
    nonisolated static let quietStarts = 3

    static func shouldWait(steamRoot: URL, now: Date = Date()) -> Bool {
        let url = steamRoot.appendingPathComponent("logs/cloud_log.txt")
        guard let handle = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? handle.close() }
        let size = (try? handle.seekToEnd()) ?? 0
        let from: UInt64 = size > 262_144 ? size - 262_144 : 0
        try? handle.seek(toOffset: from)
        let log = String(decoding: (try? handle.readToEnd()) ?? Data(), as: UTF8.self)
        return shouldWait(log: log, now: now) { before in
            // Where this start's line stands in the file: the same until Steam starts again.
            let key = QuietKey(path: url.path, startAt: from + UInt64(before.utf8.count))
            return quiet.withLock { kept in
                if let kept = kept[key] { return kept }
                let answer = neverSyncs(before)
                kept = [key: answer]
                return answer
            }
        }
    }

    /// What `neverSyncs` said about the starts before this one, kept by where this start's line stands (N5 of the audit
    /// addendum: each look took the whole log apart again).
    private struct QuietKey: Hashable { let path: String; let startAt: UInt64 }
    private static let quiet = LockedValue<[QuietKey: Bool]>([:])

    /// `log`: cloud_log.txt; its last "Client version:" line is this Steam's start.
    static func shouldWait(log: String, now: Date, neverSyncs: (Substring) -> Bool = neverSyncs) -> Bool {
        guard let start = log.range(of: "Client version:", options: .backwards) else { return false }
        let lineStart = log[..<start.lowerBound].lastIndex(where: \.isNewline).map { log.index(after: $0) } ?? log.startIndex
        guard let started = date(log[lineStart..<start.lowerBound]) else { return false }
        let age = now.timeIntervalSince(started)
        let lines = log[start.upperBound...].split(whereSeparator: \.isNewline).filter { $0.contains(controllerConfigs) }
        // Not looked at yet: it may still begin – unless this Steam never does (`neverSyncs`).
        guard !lines.isEmpty else { return age < beginsWithin && !neverSyncs(log[..<lineStart]) }
        var evaluated = false
        var toFetch = false
        for line in lines {
            if line.contains("Starting sync (eval") { evaluated = false }
            if line.contains("Need to sync from local change number") { toFetch = true }
            if line.contains("Eval complete") { evaluated = true }
            if line.contains("Download complete") || line.contains("Successfully synced to ChangeNumber") { toFetch = false }
        }
        return (!evaluated || toFetch) && age < finishesWithin
    }

    /// `before`: the log before this start. At least `quietStarts` starts in it, and none looked at the controller configs.
    static func neverSyncs(_ before: Substring) -> Bool {
        var starts = 0
        var rest = before[...]
        while starts < quietStarts, let found = rest.range(of: "Client version:") {
            starts += 1
            rest = rest[found.upperBound...]
        }
        return starts >= quietStarts && !before.contains(controllerConfigs)
    }

    /// "[2026-11-08 14:55:37] "
    private static func date(_ prefix: Substring) -> Date? {
        guard prefix.hasPrefix("["), let close = prefix.firstIndex(of: "]") else { return nil }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        return formatter.date(from: String(prefix[prefix.index(after: prefix.startIndex)..<close]))
    }
}

/// Which of the two Steams runs. Both sign in with the same account, and Steam keeps one session
/// per account, login ID and public IP – the login ID comes from the Mac's local address, so the
/// second Steam to sign in signs the first one out ("Session Replaced"), and it stays out. The
/// remembered sign-in survives that: started again, a Steam signs in by itself, without a window
/// (216 of 216 restarts on the dev Mac, 29.10.2026). So Nightforge keeps one of them running – the
/// one the next game needs – and quits the other instead of letting it be signed out: a signed-out
/// Steam keeps running, its downloads stall, its cloud syncs fail ("Failed sync … login=false"
/// 28 times on 26./27.10.2026) and its windows come up (docs/PLAN-STEAM-FUER-MAC-EINRICHTUNG.md).
///
/// - Resting state: the Windows Steam (most games, Play starts at once), Steam for Mac quit.
/// - A Mac version starts: the Windows Steam goes (`makeWayForMac`).
/// - It has ended: once its save is in the Steam Cloud, Steam for Mac quits and the Windows Steam
///   starts again, hidden (`afterMacGame`) – the next Windows game doesn't wait for a sign-in.
/// - Never while the other side plays, starts or uploads a save.
/// - A Steam for Mac the player opened stays as it is.
@MainActor
final class SteamSwitch {
    /// What the switch goes by, read fresh each time.
    struct Facts: Equatable {
        var macSteamRunning = false
        /// Nightforge started the Steam for Mac that runs (MacSteam.startedByNightforge).
        var macSteamOurs = false
        /// A Mac version runs or starts.
        var macGameBusy = false
        /// A Mac version downloads – it has its turn (LibraryModel.takeTurnsDownloading).
        var macDownload = false
        var windowsSteamRunning = false
        /// A Windows game runs or starts on Nightforge's Steam.
        var windowsGameBusy = false
        /// A game moves to another drive (DriveMoves), which stops and starts its Steam itself.
        var moving = false
    }

    /// A game that ended, whose Steam may still be putting its save into the cloud.
    struct Session {
        let appID: Int
        let steamRoot: URL
        let endedAt: Date
    }

    /// How long a switch waits for a save to reach the cloud: in the background after a game, and
    /// while a start waits for it. Steam that hasn't confirmed by then syncs on its next start.
    nonisolated static let backgroundPatience: TimeInterval = 180
    nonisolated static let launchPatience: TimeInterval = 60

    private(set) var lastSession: [Platform: Session] = [:]
    /// Nightforge quit its Windows Steam for Steam for Mac; it starts again when that's done.
    private(set) var windowsStopped = false
    /// A Mac version's start has the account, until it's handed back. A Windows Steam signing in now signs
    /// Steam for Mac out under the game: its save can't go up, and the next start asks about a "PC" that
    /// never uploaded (Valheim, 8.11. 16:08:52). So its background starts wait (Engine.holdsBack).
    private(set) var macHasAccount = false {
        didSet { Engine.windowsSteamHeldBack = macHasAccount }
    }
    private var afterMac: Task<Void, Never>?
    /// Steam for Mac has its turn to bring its games up to date, with nobody at the Mac (MacUpdateRound), since then.
    private(set) var macUpdatesBegan: Date?
    var macUpdating: Bool { macUpdatesBegan != nil }
    private var macUpdatesStart: Task<Void, Never>?
    /// The switch back has got to starting the Windows Steam: a start waits for that to finish
    /// rather than calling it off halfway (settle).
    private var restartingWindows = false

    // MARK: - The rules

    /// After a Mac version: Steam for Mac goes, unless the player opened it, another Mac version
    /// runs or starts, a Mac download has its turn, or a game moves to another drive.
    nonisolated static func switchesBackAfterMac(_ facts: Facts) -> Bool {
        facts.macSteamRunning && facts.macSteamOurs && !facts.macGameBusy && !facts.macDownload && !facts.windowsGameBusy
            && !facts.moving
    }

    /// Before a Mac version starts: the Windows Steam goes, unless a Windows game still needs it
    /// (then the start doesn't get this far – LibraryModel.otherSteamFree).
    nonisolated static func stopsWindowsForMac(_ facts: Facts) -> Bool {
        facts.windowsSteamRunning && !facts.windowsGameBusy
    }

    /// Before a Windows game starts: Steam for Mac goes when Nightforge started it and no Mac
    /// version needs it.
    nonisolated static func quitsMacForWindows(_ facts: Facts) -> Bool {
        facts.macSteamRunning && facts.macSteamOurs && !facts.macGameBusy
    }

    /// The Windows Steam starts again: Nightforge quit it for Steam for Mac and it isn't back, or
    /// Steam for Mac signed it out.
    nonisolated static func restartsWindows(stoppedByNightforge: Bool, running: Bool, replaced: Bool) -> Bool {
        stoppedByNightforge ? !running : running && replaced
    }

    // MARK: - Whose downloads go on

    /// What decides whose downloads go on (LibraryModel.takeTurnsDownloading), read fresh each time.
    struct DownloadFacts: Equatable {
        var macDownload = false
        /// A Windows game downloads through Nightforge's Steam (not Epic's or GOG's: they need no Steam).
        var windowsDownload = false
        var macReady = false
        var macSignedIn = false
        var windowsSignedIn = false
        var macStalled = false
        var windowsRunning = false
        /// Steam for Mac signed the Windows Steam out.
        var windowsReplaced = false
        /// Nightforge quit the Windows Steam for Steam for Mac.
        var windowsStopped = false
    }

    enum DownloadTurn: Equatable { case mac, windows }

    /// The game comes through Nightforge's Windows Steam. Epic's and GOG's games live in the same bottle, without it.
    nonisolated static func usesWindowsSteam(_ game: Game) -> Bool {
        game.provider == .steam && game.platform == .windows && game.bottle.isBuiltIn
    }

    /// Whose turn it is now, nil to leave things as they are: the signed-in Steam finishes first, then
    /// the other is signed in.
    nonisolated static func downloadTurn(_ facts: DownloadFacts) -> DownloadTurn? {
        if facts.macDownload, facts.macReady, !facts.macSignedIn, !(facts.windowsDownload && facts.windowsSignedIn), !facts.macStalled {
            return .mac
        }
        if facts.windowsDownload, facts.windowsRunning ? facts.windowsReplaced : facts.windowsStopped, !(facts.macDownload && facts.macSignedIn) {
            return .windows
        }
        return nil
    }

    /// Whether the Mac downloads got nowhere since their last turn (`lastTurn`: each one's progress then). Each by
    /// itself: a download that finished, or one that only just began, says nothing about the others. As a sum, the
    /// one that finished took its share away, and whatever came after it counted as stuck for the rest of the session.
    nonisolated static func macDownloadsStalled(_ progress: [String: Double], since lastTurn: [String: Double]?) -> Bool {
        guard let lastTurn else { return false }
        return progress.allSatisfy { id, fraction in lastTurn[id].map { fraction <= $0 } ?? false }
    }

    // MARK: - Saves on their way to the cloud

    /// A game ended: its Steam uploads its save now, which a switch must not cut off.
    func ended(_ game: Game, at date: Date) {
        guard game.provider == .steam else { return }
        lastSession[game.platform] = Session(appID: game.appID, steamRoot: game.steamRoot, endedAt: date)
    }

    /// The save of the last game on `platform` isn't confirmed in the cloud yet (CloudSaves).
    func savesPending(_ platform: Platform, now: Date = Date()) async -> Bool {
        guard let session = lastSession[platform], now.timeIntervalSince(session.endedAt) < Self.backgroundPatience else { return false }
        let state = await Task.detached(priority: .utility) {
            CloudSaves.state(appID: session.appID, steamRoot: session.steamRoot, endedAt: session.endedAt)
        }.value
        return state == .syncing
    }

    /// Waits until it is, for up to `limit` and while `keepWaiting` says so.
    func waitForSaves(_ platform: Platform, limit: TimeInterval, while keepWaiting: () -> Bool = { true }) async {
        let start = Date()
        while !Task.isCancelled, keepWaiting(), Date().timeIntervalSince(start) < limit, await savesPending(platform) {
            try? await Task.sleep(for: .seconds(2))
        }
    }

    // MARK: - Switching

    /// After a Mac version ended: back to the resting state in the background, once its save is up.
    /// `restartWindows` starts the Windows Steam again, queued like any of its starts.
    func afterMacGame(facts: @escaping () -> Facts, restartWindows: @escaping () async -> Void) {
        guard let session = lastSession[.mac] else { return }
        afterMac?.cancel()
        afterMac = Task {
            guard await MacSteam.quitWhenSynced(appID: session.appID, endedAt: session.endedAt, limit: Self.backgroundPatience,
                                                while: { Self.switchesBackAfterMac(facts()) })
            else { return }
            // Called off meanwhile for a start, which sees to the Windows Steam itself.
            guard !Task.isCancelled else { return }
            restartingWindows = true
            defer { restartingWindows = false }
            await restartWindowsIfNeeded(restartWindows)
        }
    }

    /// Before a Mac version starts. A switch back still waiting for a save is called off (one that
    /// is quitting Steam for Mac finishes); a Windows game's save goes up first; then the Windows
    /// Steam makes way. One that is still starting is stopped before Steam for Mac starts – it
    /// would sign in after it and sign it out. A signed-in (or already signed-out) one goes
    /// alongside: Steam for Mac signing in signs it out anyway, and nothing waits for it.
    func makeWayForMac(facts: Facts, phase: (LaunchPhase) -> Void) async {
        if afterMac != nil || macUpdating { phase(.startingSteamForMac) }  // a switch back under way: no wait without a word
        await settle()
        macTakesAccount()
        var facts = facts
        facts.windowsSteamRunning = Engine.isSteamRunning  // a switch back may have just started it
        if await savesPending(.windows) {
            phase(.savingToCloud)
            await waitForSaves(.windows, limit: Self.launchPatience)
        }
        guard Self.stopsWindowsForMac(facts), let wine = await Engine.installedWine() else { return }
        windowsStopped = true
        GameLog.note("Steam switch: the Windows Steam makes way for Steam for Mac at \(GameLog.clock())")
        if Engine.steamSignedIn || Engine.sessionReplaced() {
            Task { try? await Engine.stopSteam(wine, reason: nil) }  // "Steam switch: …" just above
        } else {
            phase(.startingSteamForMac)
            try? await Engine.stopSteam(wine, reason: nil)  // "Steam switch: …" just above
        }
    }

    /// A Mac download's turn (LibraryModel.takeTurnsDownloading): the Windows Steam goes alongside.
    func stopWindowsForMacDownload() {
        guard Engine.isSteamRunning else { return }
        windowsStopped = true
        Task {
            guard let wine = await Engine.installedWine() else { return }
            try? await Engine.stopSteam(wine, reason: "a download for Steam for Mac takes its turn")
        }
    }

    /// Steam for Mac's turn to update its games: the Windows Steam goes, then Steam for Mac starts out of sight – with its
    /// windows held back even if its sign-in has run out. The account is its own from the first line on, before any wait:
    /// a start that comes meanwhile finds it so (`settle`).
    func beginMacUpdates(stopWindows: @escaping () async -> Bool = SteamSwitch.stopWindowsForMacUpdates) -> Task<Void, Never> {
        macUpdatesBegan = Date()
        macTakesAccount()
        let back = afterMac  // a switch back still under way finishes first
        let start = Task {
            await back?.value
            guard !Task.isCancelled else { return }
            macTakesAccount()  // the switch back gave it back
            if await stopWindows() { windowsStopped = true }
            guard !Task.isCancelled else { return }
            MacSteam.hold(true)
            MacSteam.start()
            // Until macOS lists it: a start that takes over now has to find it running, or it would be there twice.
            for _ in 0..<40 where !MacSteam.isRunning { try? await Task.sleep(for: .milliseconds(250)) }
        }
        macUpdatesStart = start
        return start
    }

    /// True when it was running, and so has to come back afterwards.
    nonisolated static func stopWindowsForMacUpdates() async -> Bool {
        guard Engine.isSteamRunning, let wine = await Engine.installedWine() else { return false }
        try? await Engine.stopSteam(wine, reason: "Steam for Mac gets its turn to update its games")
        return true
    }

    /// Signed in, its windows are the window guard's to hide again, which lets the player call them up.
    func macUpdatesSignedIn() {
        if macUpdating { MacSteam.hold(false) }
    }

    /// The updates' turn is over: Steam for Mac quits and the Windows Steam starts again if it ran before – as after a Mac
    /// version (`switchesBackAfterMac`), so not when a game or a download needs Steam for Mac by now. Nothing to do when a
    /// start has taken over (`settle`).
    func endMacUpdates(facts: @escaping () -> Facts, restartWindows: @escaping () async -> Void) {
        guard macUpdating else { return }
        let start = macUpdatesStart
        start?.cancel()
        macUpdatesOver()
        afterMac = Task {
            await start?.value
            while facts().moving, !Task.isCancelled { try? await Task.sleep(for: .seconds(1)) }  // it stops and starts its Steam itself
            guard !Task.isCancelled else { return }
            let now = facts()
            if now.macSteamRunning {
                guard Self.switchesBackAfterMac(now) else { return }
                await Task { await MacSteam.quit() }.value
            }
            guard !Task.isCancelled else { return }
            restartingWindows = true
            defer { restartingWindows = false }
            await restartWindowsIfNeeded(restartWindows)
        }
    }

    private func macUpdatesOver() {
        (macUpdatesBegan, macUpdatesStart) = (nil, nil)
        MacSteam.hold(false)
        macGivesAccountBack()
    }

    /// Before a Windows game starts through Nightforge's Steam, or the Windows downloads get their
    /// turn: Steam for Mac goes when it should (its last game's save first), and a Windows Steam
    /// that Nightforge quit or Steam for Mac signed out starts again – `restartWindows`, which
    /// returns once it has signed in.
    func makeWayForWindows(facts: Facts, phase: (LaunchPhase) -> Void, restartWindows: () async -> Void) async {
        if afterMac != nil || macUpdating { phase(.startingSteam) }  // a switch back under way: no wait without a word
        var facts = facts
        if await settle() { (facts.macSteamRunning, facts.macSteamOurs) = (MacSteam.isRunning, MacSteam.startedByNightforge) }
        macGivesAccountBack()
        if Self.quitsMacForWindows(facts) {
            GameLog.note("Steam switch: Steam for Mac makes way for the Windows Steam at \(GameLog.clock())")
            if await savesPending(.mac) {
                phase(.savingToCloud)
                await waitForSaves(.mac, limit: Self.launchPatience)
            }
            phase(.signingIn)
            await Task { await MacSteam.quit() }.value
        }
        if Self.restartsWindows(stoppedByNightforge: windowsStopped, running: Engine.isSteamRunning, replaced: false) {
            GameLog.note("Steam switch: the Windows Steam starts again at \(GameLog.clock())")
            phase(.startingSteam)
            windowsStopped = false
            await restartWindows()
        }
    }

    /// A switch back under way: called off while it waits for a save, waited for once it quits
    /// Steam for Mac, and to the end once it starts the Windows Steam – called off then, that Steam
    /// would come up behind the start's back. Steam for Mac's turn to update its games ends here too: it's left running, for
    /// the start to use or to quit. True then.
    @discardableResult
    private func settle() async -> Bool {
        let updating = macUpdating
        if updating {
            GameLog.note("Steam switch: a start takes over from Steam for Mac's updates at \(GameLog.clock())")
            let start = macUpdatesStart
            start?.cancel()
            await start?.value
            if macUpdating { macUpdatesOver() }
        }
        guard let task = afterMac else { return updating }
        if !restartingWindows { task.cancel() }
        await task.value
        afterMac = nil
        return updating
    }

    func macTakesAccount() { macHasAccount = true }
    func macGivesAccountBack() { macHasAccount = false }

    private func restartWindowsIfNeeded(_ restart: () async -> Void) async {
        macGivesAccountBack()
        guard Self.restartsWindows(stoppedByNightforge: windowsStopped, running: Engine.isSteamRunning,
                                   replaced: Engine.sessionReplaced())
        else { return }
        windowsStopped = false
        await restart()
    }
}
