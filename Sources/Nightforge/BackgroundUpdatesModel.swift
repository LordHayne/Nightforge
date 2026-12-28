import IOKit.pwr_mgt
import Network
import SwiftUI

/// The background updates on the real Mac: Epic's games through legendary, GOG's through gogdl, with the same
/// `update` as "Update & Play". Steam's games are Steam's to update: Nightforge sets them to update at once before it
/// starts Steam and gives it the time (SteamAutoUpdate, SteamUpdateRound).
extension LibraryModel: UpdateWork {
    /// Looks for as long as Nightforge is open; off in Settings, a look costs nothing.
    func watchForUpdates() {
        backgroundUpdates.work = self
        Task { [weak self] in
            while !Task.isCancelled {
                guard let updater = self?.backgroundUpdates else { return }
                await updater.look()
                try? await Task.sleep(for: .seconds(updater.isUpdating ? 3 : 15))
            }
        }
    }

    var updatesEnabled: Bool { Prefs.backgroundUpdates }

    var updateConditions: UpdatePlanner.Conditions {
        UpdatePlanner.Conditions(
            onBattery: power.onBattery, weakCharger: chargerWarning != nil,
            lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled, network: NetworkCost.shared.isFree,
            gameOrStart: gameOnScreen || GameBackdrop.isRaised,
            userDownload: KeepAwake.isHolding || playerUpdates.isActive,  // something the player asked for is being fetched
            playerBusy: showsFirstStart || showingOptions || showingSettings || quickMenu != nil || move != nil
                || pendingMove != nil || uninstallingID != nil,
            open: route.isDetail ? selected?.gameID : nil)
    }

    func checkForUpdates() async {
        if epic.isSignedIn { await epic.refresh() }
        if gog.isSignedIn { await gog.refresh() }
        await scanInLine()
    }

    var updateCandidates: [UpdatePlanner.Candidate] {
        allGames.filter { game in
            let signedIn = game.provider == .epic ? epic.isSignedIn : game.provider == .gog && gog.isSignedIn
            return signedIn && game.pendingUpdate != nil && game.isInstalled && game.antiCheatBlock == nil && !isRunning(game)
        }.map {
            UpdatePlanner.Candidate(id: $0.gameID, name: $0.name, lastPlayed: $0.lastPlayed, free: ExternalDrive.free(at: $0.installDir))
        }
    }

    func runUpdate(_ id: GameID, progress: @escaping @MainActor (Double?) -> Void) async -> StoreUpdate {
        guard let game = allGames.first(where: { $0.gameID == id }) else { return .skipped(.offline) }
        GameLog.note("Background update: \(game.name) begins")
        let outcome = game.provider == .epic ? await epic.update(game, progress: progress) : await gog.update(game, progress: progress)
        GameLog.note("Background update: \(game.name) \(Task.isCancelled ? "called off" : "\(outcome)")")
        return outcome
    }

    func updateStopped(_ id: GameID) async {
        // Its tool takes a moment to go; "Update & Play" right behind it would follow the dying one.
        let parts = Set([id.id] + (epic.catalog.games.first { $0.appName == id.id }?.dlcs ?? []).map(\.appName))
        for _ in 0..<40 {
            let running = await Engine.offMain { id.provider == .epic ? EpicStore.runningDownloads() : GOGDL.runningDownloads() }
            guard running?.isDisjoint(with: parts) == false else { return }
            try? await Task.sleep(for: .milliseconds(250))
        }
    }

    func updateFinished(_ id: GameID) {
        filesChanged(of: id)
        reload(quiet: true)
    }

    func keepAwake(updating name: String?) { UpdateAwake.hold(name, for: .background) }

    func steamUpdateFacts() async -> SteamUpdateFacts? {
        guard SetupModel.isComplete else { return nil }
        let seen = await Engine.offMain {
            (updates: SteamAutoUpdate.standing(in: SteamAutoUpdate.ownLibraries(steamRoot: Engine.steamRoot, bottle: Engine.bottle)),
             macOpen: MacSteam.isRunning, down: Engine.steamRunningKnown == false)
        }
        // Down counts as asleep: an Epic or GOG game may have ended it for a session of its own (SteamOnDemand.starts).
        return SteamUpdateFacts(asleep: steamOnDemand.asleep || seen.down, macOpen: seen.macOpen || macSteamBusy || macDownloading, updates: seen.updates)
    }

    /// Steam for Mac is checked again here: it may have been opened since the look. Woken like any of its wakes, queued
    /// behind a start under way.
    func wakeSteamForUpdates() async -> Bool {
        guard !macSteamBusy, !macDownloading, await Engine.offMain({ !MacSteam.isRunning }) else { return false }
        wakeSteam(forUpdates: true)
        return true
    }

    var nobodyAtTheMac: Bool { IdleRest.nobodyThere(idle: InputRouter.secondsSinceUse) }

    var lastMacUpdates: MacUpdateRound.Last? {
        get { MacUpdateRound.Last(defaults: .standard) }
        set { newValue?.keep(in: .standard) }
    }

    func macUpdateFacts() async -> MacUpdateFacts? {
        let games = allGames.filter { $0.platform == .mac && $0.provider == .steam && $0.isInstalled }
        guard SetupModel.isComplete, !games.isEmpty, MacSteam.isInstalled else { return nil }
        var facts = MacUpdateFacts(busy: macUpdatesInTheWay || Engine.gameRanRecently, nobodyThere: nobodyAtTheMac)
        let began = steamSwitch.macUpdatesBegan
        let seen = await Engine.offMain { () -> MacUpdateFacts in
            var seen = MacUpdateFacts()
            let updates = SteamAutoUpdate.open(in: LibraryScanner.libraryFolders(steamRoot: MacSteam.root, bottle: MacSteam.bottle))
            (seen.updates, seen.names) = (updates.most, updates.names)
            (seen.running, seen.signedIn) = (MacSteam.isRunning, MacSteam.signedIn)
            func written(_ log: String) -> Date? {
                (try? FileManager.default.attributesOfItem(atPath: MacSteam.root.appendingPathComponent("logs/\(log)").path))?[.modificationDate] as? Date
            }
            if let began {
                seen.asksForSignIn = !seen.signedIn && MacSteam.waitingForCredentials(since: began)
                seen.lastSign = written("content_log.txt")
                // Its updater writes several lines a second while it's at it, and none once the client runs.
                seen.updatingItself = !seen.signedIn && (written("bootstrap_log.txt").map { $0 >= began && Date().timeIntervalSince($0) < 60 } ?? false)
                return seen
            }
            let account = MacSteam.account, windows = SteamLogin.rememberedAccount(steamRoot: Engine.steamRoot)
            seen.ready = account != nil && (windows == nil || windows == account) && OfflineReadiness.accountRemembered(steamRoot: MacSteam.root)
                // A drive that's unplugged: Steam for Mac isn't started without its games.
                && games.allSatisfy { FileManager.default.fileExists(atPath: LibraryScanner.steamapps(of: $0).appendingPathComponent("appmanifest_\($0.appID).acf").path) }
                && games.allSatisfy { ExternalDrive.free(at: $0.installDir) >= UpdatePlanner.minimumFree }
            // The Windows Steam at something of its own: coming up, updating itself, loading a game's update.
            seen.busy = Engine.isSteamRunning && (!Engine.steamSignedIn && !Engine.sessionReplaced()
                || SteamBootstrap(steamRoot: Engine.steamRoot) == .installing
                || SteamAutoUpdate.standing(in: SteamAutoUpdate.ownLibraries(steamRoot: Engine.steamRoot, bottle: Engine.bottle)) == .loading)
            return seen
        }
        facts.busy = facts.busy || seen.busy
        (facts.ready, facts.running, facts.signedIn) = (seen.ready, seen.running, seen.signedIn)
        (facts.asksForSignIn, facts.updatingItself) = (seen.asksForSignIn, seen.updatingItself)
        (facts.updates, facts.names, facts.lastSign) = (seen.updates, seen.names, seen.lastSign)
        if facts.signedIn { steamSwitch.macUpdatesSignedIn() }
        return facts
    }

    private var macUpdatesInTheWay: Bool {
        gameUnderWay || awaitingSteam || launchNeedsConfirmation || macSteamBusy || macDownloading || move != nil
            || uninstallingID != nil || GameTest.active || playerUpdates.holdsSteam
            || MacUpdateRound.makesRoom(windowsDownload: downloads.contains { SteamSwitch.usesWindowsSteam($0) }, nobodyThere: nobodyAtTheMac)
    }

    func beginMacUpdates() async -> Bool {
        // The player may be reading in a window of the Windows Steam's, without touching anything.
        guard await !SteamWindow.isOpen(), await Engine.offMain({ !MacSteam.isRunning }) else { return false }
        guard !macUpdatesInTheWay, nobodyAtTheMac else { return false }  // looked at last: it may have changed meanwhile
        await steamSwitch.beginMacUpdates().value
        return true
    }

    func endMacUpdates() {
        steamSwitch.endMacUpdates(facts: { [self] in
            var facts = steamFacts
            facts.moving = facts.moving || uninstallingID != nil
            return facts
        }, restartWindows: { await self.restartWindowsSteam() })
        reload(quiet: true)
    }

    /// Quitting: no update loads once Nightforge is gone, unlike a download the player asked for – neither the background's
    /// nor the player's own (GOG's record of it and a start afterwards need Nightforge). What's loaded stays for next time.
    func stopUpdatesForQuit() {
        guard backgroundUpdates.isUpdating || playerUpdates.runsTools else { return }
        epic.stopUpdateProcesses()
        gog.stopUpdateProcess()
    }
}

/// Like a download's hold (KeepAwake), apart from it: that one is set from every look at the library.
@MainActor
enum UpdateAwake {
    enum Owner { case background, player }

    private static var assertion: IOPMAssertionID = 0
    private static var holding = false
    private static var names: [Owner: String] = [:]

    static func hold(_ name: String?, for owner: Owner) {
        names[owner] = name
        let name = names[.player] ?? names[.background]
        if let name, !holding {
            holding = IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleSystemSleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                                  L10n.t("Nightforge is downloading %@", name) as CFString, &assertion) == kIOReturnSuccess
        } else if name == nil, holding {
            IOPMAssertionRelease(assertion)
            holding = false
        }
    }
}

/// What the Mac says about its network. Watched from the first question on.
final class NetworkCost: @unchecked Sendable {
    static let shared = NetworkCost()

    private let monitor = NWPathMonitor()
    private let free = LockedValue(false)
    private let online = LockedValue(true)
    private let started = LockedValue(false)

    /// One to load on unasked: not a personal hotspot, not Low Data Mode. Until the Mac has answered, no.
    var isFree: Bool {
        watch()
        return free.withLock { $0 }
    }

    /// There is a network at all. Until the Mac has answered, yes: nothing waits for a question.
    var isOnline: Bool {
        watch()
        return online.withLock { $0 }
    }

    private func watch() {
        guard started.withLock({ was in defer { was = true }; return !was }) else { return }
        monitor.pathUpdateHandler = { [free, online] path in
            let answer = path.status == .satisfied && !path.isExpensive && !path.isConstrained
            free.withLock { $0 = answer }
            let there = path.status != .unsatisfied
            online.withLock { $0 = there }
        }
        monitor.start(queue: .global(qos: .utility))
    }
}
