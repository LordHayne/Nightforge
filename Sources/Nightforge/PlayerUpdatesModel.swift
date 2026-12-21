import SwiftUI

/// "Update" on the real Mac: the big button's press, legendary and gogdl for Epic and GOG, Steam's restarts – and what
/// the player reads about it.
extension LibraryModel {
    /// The installed game's update can load without the game starting (PlayerUpdateRules.loadsAlone).
    func updatesAlone(_ game: Game) -> Bool {
        game.isInstalled && game.pendingUpdate != nil && game.antiCheatBlock == nil && !game.isVROnly
            && PlayerUpdateRules.loadsAlone(provider: game.provider, platform: game.platform, builtIn: game.bottle.isBuiltIn,
                                            signedIn: game.provider == .epic ? epic.isSignedIn : game.provider == .gog && gog.isSignedIn)
    }

    /// The big button on an installed game: "Update" loads and stays here, a second press has the game start afterwards,
    /// a third takes that back. `wantsPlay`: pressed as "Play" elsewhere – it loads and then starts.
    func playOrUpdate(_ game: Game, wantsPlay: Bool) {
        let id = game.gameID
        switch PlayerUpdateRules.press(playerUpdates.update(of: id), canLoad: updatesAlone(game), gaveUp: playerUpdates.gaveUp[id] != nil,
                                       wantsPlay: wantsPlay, now: Date()) {
        case .play: launchSelected()
        case .begin(let startsAfter): beginUpdate(game, startsAfter: startsAfter)
        case .startAfter(let wanted): playerUpdates.setStartsAfter(id, wanted)
        case .nothing: break
        }
    }

    private func beginUpdate(_ game: Game, startsAfter: Bool) {
        // Its size is known with Steam only; what can't fit isn't begun.
        let free = Self.freeSpace(at: SpaceCheck.existingFolder(for: game.installDir))
        if let pending = game.pendingUpdate, PlayerUpdateRules.shortfall(pending: pending, free: free) != nil {
            return sayNoRoom(for: game, needs: pending, free: free)
        }
        // Wine is x86_64, and so are the stores' tools: without Rosetta the update never comes.
        guard rosettaReady(for: "the update of \(game.name)", then: { [weak self] in self?.beginUpdate(game, startsAfter: startsAfter) })
        else { return }
        if playerUpdates.work == nil { playerUpdates.work = self }
        playerUpdates.begin(game.gameID, name: game.name, startsAfter: startsAfter)
    }

    private func sayNoRoom(for game: Game, needs: Int64, free: Int64) {
        errorMessage = L10n.t("There isn't enough space for the update of %@: it needs %@, %@ is free.", game.name, Format.bytes(needs), Format.bytes(free))
    }
}

extension LibraryModel: PlayerUpdateWork {
    func storeBusy(_ provider: Provider) -> Bool {
        // The background's own update steps aside, or is taken over (`loadUpdate`).
        guard !backgroundUpdates.isUpdating else { return false }
        return provider == .epic ? epic.isBusy : gog.isBusy
    }

    func loadUpdate(_ id: GameID, progress: @escaping @MainActor (Double?) -> Void) async -> StoreUpdate {
        if let running = backgroundUpdates.handOver(id, progress: progress) {
            GameLog.note("Update of \(id.id): the background was at it, taken over")
            return await withTaskCancellationHandler { await running.value } onCancel: { running.cancel() }
        }
        await backgroundUpdates.stepAside()  // the stores' tools load one thing at a time
        guard !Task.isCancelled, let game = allGames.first(where: { $0.gameID == id }) else { return .skipped(.offline) }
        return game.provider == .epic ? await epic.update(game, progress: progress) : await gog.update(game, progress: progress)
    }

    func wantSteamUpdate(_ id: GameID, _ wanted: Bool) {
        if let appID = Int(id.id) { SteamUpdateWishes.want(appID, wanted) }
    }

    func steamUpdateFacts(for id: GameID) async -> SteamUpdateWish.Facts {
        var facts = SteamUpdateWish.Facts(gameBusy: gameUnderWay || awaitingSteam || launchNeedsConfirmation, macBusy: macSteamBusy || macDownloading,
                                          moving: move != nil)
        guard let game = allGames.first(where: { $0.gameID == id }) else { return facts }
        facts.askedAt = SteamUpdateWishes.askedAt(game.appID)
        let asked = facts.askedAt
        let seen = await Engine.offMain {
            let look = SteamUpdateWishes.look(game, in: SteamAutoUpdate.ownLibraries(steamRoot: Engine.steamRoot, bottle: Engine.bottle))
            return (look: look, running: Engine.steamRunningKnown, signedIn: Engine.steamSignedIn, game: Engine.windowsGameRunningKnown,
                    asks: asked.map { SteamLogin.waitingForCredentials(steamRoot: Engine.steamRoot, since: $0) } ?? false,
                    updating: SteamBootstrap(steamRoot: Engine.steamRoot) == .installing)
        }
        (facts.update, facts.noRoom, facts.others) = seen.look
        (facts.steamRunning, facts.signedIn, facts.asksSignIn, facts.clientUpdating) = (seen.running, seen.signedIn, seen.asks, seen.updating)
        if seen.game != false { facts.gameBusy = true }  // without a process list one may be running
        facts.savesPending = await steamSwitch.savesPending(.windows)
        return facts
    }

    /// Queued like any start of Steam, so a game's start waits for it. The manifests are written on the way
    /// (Engine.startSteam, SteamUpdateWishes), whichever start of Steam comes first.
    func startSteamForUpdates() async {
        // As before a Windows game: a Steam for Mac of Nightforge's own goes, and a Windows Steam it was quit for comes back.
        await steamSwitch.makeWayForWindows(facts: steamFacts, phase: { _ in }, restartWindows: { await self.restartWindowsSteam() })
        let previous = steamStartup
        let start = Task {
            await previous?.value
            // A Play pressed meanwhile goes first, and that start before may have been the one.
            guard SteamUpdateWishes.needsStart, !gameUnderWay, !awaitingSteam, !macSteamBusy, move == nil,
                  let wine = await Engine.installedWine(),
                  let running = await Engine.offMain({ Engine.windowsGameRunningKnown == false ? Engine.steamRunningKnown : nil })
            else { return }
            _ = steamOnDemand.wakeNow()  // up again from here on, if it slept
            if running {
                try? await Engine.restartSteamInBackground(wine, reason: "the player wants a game's update now")
            } else {
                try? await Engine.ensureSteamRunning(wine)
            }
            watchWokenSteam(wine)
        }
        steamStartup = start
        await start.value
    }

    func updateOver(_ id: GameID) async {
        filesChanged(of: id)
        await scanInLine()
    }

    func updateEnded(_ update: PlayerUpdate, _ end: PlayerUpdateEnd) {
        let game = allGames.first { $0.gameID == update.id }
        let inSight = selected?.gameID == update.id && (route == .home || route.isDetail)
        switch end {
        case .updated:
            break
        case .addOnFailed(let addOn, let reason):
            Toasts.shared.show(L10n.t("The add-on %@ didn't update: %@", addOn, reason))
        case .stopped(let reason):
            errorMessage = L10n.t("The update of %@ stopped: %@. Press Update to carry on where it stopped.", update.name, reason)
        case .steam(.noRoom):
            if let game {
                sayNoRoom(for: game, needs: game.pendingUpdate ?? 0, free: Self.freeSpace(at: SpaceCheck.existingFolder(for: game.installDir)))
            }
        case .offline, .steam:
            // On its page the line under the button says it.
            if !inSight, let line = PlayerUpdateText.gaveUp(end, provider: update.id.provider) { Toasts.shared.show("\(update.name): \(line)") }
        }
        guard end.isThrough else { return }
        if PlayerUpdateRules.startsNow(end, startsAfter: update.startsAfter, gameUnderWay: gameUnderWay), let game, uninstallingID != game.id {
            startFromButton(game)
        } else if end == .updated, !inSight || gameUnderWay {
            Toasts.shared.show(L10n.t("%@ was updated", update.name))
        }
    }

    func keepAwake(playerUpdate name: String?) { UpdateAwake.hold(name, for: .player) }
}

/// The words for an update the player asked for: the button's, and the short line under it.
enum PlayerUpdateText {
    static func button(_ phase: PlayerUpdate.Phase) -> String {
        switch phase {
        case .waiting: return L10n.t("Update waiting")
        case .loading(let percent?): return L10n.t("Updating · %ld %%", percent)
        case .loading(nil): return L10n.t("Updating …")
        }
    }

    /// Why it waits, if it does, and what the next press does.
    static func line(_ update: PlayerUpdate) -> String {
        var parts: [String] = []
        if case .waiting(let what) = update.phase {
            switch what {
            case .steam: parts.append(L10n.t("Waiting for Steam."))
            case .others: parts.append(L10n.t("%@ is loading something else first.", update.id.provider.label))
            case .game: parts.append(L10n.t("Loads once the running game is closed."))
            case .macSteam: parts.append(L10n.t("Loads once Steam for Mac is done."))
            }
        }
        parts.append(update.startsAfter ? L10n.t("Starts afterwards. Press again to take that back.") : L10n.t("Press again to start it afterwards."))
        return parts.joined(separator: " ")
    }

    /// Why the button offers the start instead of "Update".
    static func gaveUp(_ end: PlayerUpdateEnd, provider: Provider) -> String? {
        switch end {
        case .offline: return L10n.t("%@ can't be reached. “Play” starts it without the update.", provider.label)
        case .steam(.signIn): return L10n.t("Steam wants you to sign in again. “Update & Play” takes you there.")
        case .steam(.notBegun), .steam(.stalled): return L10n.t("Steam didn't load the update by itself. “Update & Play” loads it right before the start.")
        case .steam(.noRoom), .updated, .addOnFailed, .stopped: return nil
        }
    }
}

/// The short line under the big button while the game's update is the player's – and why the button says something else
/// after one that couldn't load.
struct PlayerUpdateNote: View {
    let game: Game
    @ObservedObject var updater: PlayerUpdater

    private var text: String? {
        if let update = updater.update(of: game.gameID) { return PlayerUpdateText.line(update) }
        guard game.pendingUpdate != nil, let end = updater.gaveUp[game.gameID] else { return nil }
        return PlayerUpdateText.gaveUp(end, provider: game.provider)
    }

    var body: some View {
        if let text {
            Text(text)
                .font(size: 13, weight: .medium)
                .foregroundStyle(Theme.muted)
                .frame(minWidth: 320, maxWidth: 620, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
