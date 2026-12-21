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
             macOpen: MacSteam.isRunning)
        }
        return SteamUpdateFacts(asleep: steamOnDemand.asleep, macOpen: seen.macOpen || macSteamBusy || macDownloading, updates: seen.updates)
    }

    /// Steam for Mac is checked again here: it may have been opened since the look. Woken like any of its wakes, queued
    /// behind a start under way.
    func wakeSteamForUpdates() async -> Bool {
        guard !macSteamBusy, !macDownloading, await Engine.offMain({ !MacSteam.isRunning }) else { return false }
        wakeSteam()
        return true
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

/// Whether the network is one to load on unasked: not a personal hotspot, not Low Data Mode. Watched from the
/// first question on; until the Mac has answered, no.
final class NetworkCost: @unchecked Sendable {
    static let shared = NetworkCost()

    private let monitor = NWPathMonitor()
    private let free = LockedValue(false)
    private let started = LockedValue(false)

    var isFree: Bool {
        if started.withLock({ was in defer { was = true }; return !was }) {
            monitor.pathUpdateHandler = { [free] path in
                let answer = path.status == .satisfied && !path.isExpensive && !path.isConstrained
                free.withLock { $0 = answer }
            }
            monitor.start(queue: .global(qos: .utility))
        }
        return free.withLock { $0 }
    }
}

/// Home's one quiet line about updates in the background; nothing when there's nothing to say.
struct UpdatesNote: View {
    @ObservedObject var updater: BackgroundUpdater

    var body: some View {
        if let text = updater.note {
            Label(text, systemImage: updater.updating == nil ? "checkmark.circle" : "arrow.down.circle")
                .font(size: 12, weight: .medium)
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .frame(height: 30)
                .background(GlassBackground(glass: .regular, shape: Capsule()))
        }
    }
}
