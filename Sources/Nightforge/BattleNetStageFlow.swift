import AppKit
import Foundation

/// The three ways Battle.net begins in Nightforge (docs/recherche/battlenet-integration.md, stage 2): setting the client
/// up, installing a game from its page, and Overwatch over Steam. Each runs on the sign-in stage, with Blizzard's window
/// framed on it only where the player has something to press there. Behind the `battleNetSetup` switch (BattleNetSetup).
extension LibraryModel {
    // MARK: Setting the client up

    /// "Get Battle.net": Blizzard's installer, fetched, checked and opened; then the client's own sign-in.
    func setUpBattleNet() {
        let stage = BattleNetStage.shared
        guard signingIn == nil else { return }
        guard BattleNetSetup.usesSetup(switchOn: BattleNetSetup.isOn) else {
            NSWorkspace.shared.open(BattleNetClient.downloadPage)
            return
        }
        signingIn = .battlenet
        stage.begin(.setup, phase: .fetching)
        stage.task = Task { [weak self] in
            let result = await BattleNetSetup.prepare()
            guard !Task.isCancelled, let self, stage.kind == .setup else { return }
            switch result {
            case .failure(let failure):
                GameLog.note("Battle.net setup: the installer wasn't used (\(failure)); Blizzard's page opens")
                self.signingIn = nil
                NSWorkspace.shared.open(BattleNetClient.downloadPage)
                self.errorMessage = BattleNetStage.failureText(failure)
            case .success(let installer):
                let running = await BattleNetSetup.open(installer)
                stage.installer = running?.processIdentifier
                stage.set(.installerOpen)
                GameLog.note("Battle.net setup: Blizzard's installer is checked and open")
                await self.waitForBattleNetClient(stage)
            }
        }
    }

    /// The installer's window is the player's; Nightforge frames it and waits for the client to be on the Mac.
    private func waitForBattleNetClient(_ stage: BattleNetStage) async {
        while !Task.isCancelled, stage.kind == .setup {
            await lookAtBattleNetWindow(stage)
            // Launch Services has to know it: that's what shows and starts it (connectBattleNet).
            if await Engine.offMain({ BattleNetClient.app != nil }) { break }
            try? await Task.sleep(for: .seconds(1))
        }
        guard !Task.isCancelled, stage.kind == .setup else { return }
        GameLog.note("Battle.net setup: the client is installed; its sign-in is next")
        stage.set(.signIn)
        stage.windowFrame = nil
        connectBattleNet()
    }

    // MARK: Installing a game

    /// What the list offers now: Mac titles not on this Mac yet, Overwatch when Steam's copy isn't in the library.
    var battleNetOffers: [BattleNetInstall.Offer] {
        let installed = Set(allGames.filter { $0.provider == .battlenet && !$0.installsInBattleNet }.map(\.gameID.id))
        let steam = Set(allGames.filter { $0.provider == .steam }.compactMap(\.gameID.steamAppID))
        return BattleNetInstall.offers(installed: installed, steamAppIDs: steam)
    }

    /// "Install in Battle.net" on a free game's card: the same way as from the list.
    func installInBattleNet(_ game: Game) {
        guard let offer = BattleNetInstall.catalog.first(where: { $0.code == game.gameID.id }) else { return }
        installFromBattleNet(offer)
    }

    func installFromBattleNet(_ offer: BattleNetInstall.Offer) {
        showsBattleNetInstall = false
        switch offer.way {
        case .steam(let appID): getOnSteam(offer, appID: appID)
        case .battleNet: openBattleNetPage(of: offer)
        }
    }

    /// Overwatch has no Mac version: Steam's free copy, on the way a free Steam game is added (`addDemoLicense`).
    private func getOnSteam(_ offer: BattleNetInstall.Offer, appID: Int) {
        var hit = StoreHit(gameID: .steam(appID), name: offer.name)
        hit.free = true
        pendingDemoLicense = StoreHits.game(hit, info: nil, blocks: [:])
    }

    private func openBattleNetPage(of offer: BattleNetInstall.Offer) {
        let stage = BattleNetStage.shared
        guard signingIn == nil, BattleNetClient.isInstalled else { return }
        let kind = BattleNetStage.Kind.install(code: offer.code, name: offer.name)
        signingIn = .battlenet
        stage.begin(kind, phase: .pageOpen)
        stage.task = Task { [weak self] in
            await self?.watchBattleNetInstall(offer, kind: kind, stage: stage)
        }
    }

    /// Opens the page, then looks at product.db: once the download is under way the client steps back and the stage
    /// shows how far it is; when the game is through the stage ends and its card is in the library. Nothing under way
    /// after minutes is no error: the page stays open for the player.
    private func watchBattleNetInstall(_ offer: BattleNetInstall.Offer, kind: BattleNetStage.Kind, stage: BattleNetStage) async {
        BattleNetClient.showInstallPage(code: offer.code)
        GameLog.note("Battle.net install: \(offer.name)'s page is open, waiting for the Agent")
        var seenDownload = false
        var gone = 0
        var tick = 0
        while !Task.isCancelled, stage.kind == kind {
            await lookAtBattleNetWindow(stage)
            if tick % 2 == 0 {
                let (installs, alive) = await Engine.offMain {
                    (BattleNetLibrary.read(BattleNetLibrary.Client.mac.database), !BattleNetClient.running.isEmpty)
                }
                gone = alive ? 0 : gone + 1
                let look = BattleNetInstall.look(installs, code: offer.code)
                switch BattleNetInstall.step(look, seenDownload: seenDownload, goneLooks: gone) {
                case .keepWaiting:
                    break
                case .showProgress(let fraction):
                    if !seenDownload {
                        seenDownload = true
                        BattleNetClient.hide()  // the client steps back; the stage has the progress
                        stage.windowFrame = nil
                        GameLog.note("Battle.net install: the Agent is downloading \(offer.name)")
                    }
                    stage.set(.downloading(fraction))
                case .finished:
                    GameLog.note("Battle.net install: \(offer.name) is through")
                    signingIn = nil
                    BattleNetClient.hide()
                    comeForward()
                    reload(quiet: true)
                    Toasts.shared.show(L10n.t("%@ is installed", offer.name))
                    return
                case .clientGone:
                    GameLog.note("Battle.net install: the client is gone, the stage ends")
                    signingIn = nil
                    return
                }
            }
            tick += 1
            try? await Task.sleep(for: .seconds(1))
        }
    }

    // MARK: Blizzard's window on the stage

    /// Where Blizzard's window stands, for the frame around it, and the pad's pointer into it once.
    func lookAtBattleNetWindow(_ stage: BattleNetStage) async {
        let extra: Set<pid_t> = stage.installer.map { [$0] } ?? []
        let windows = await Engine.offMain { BattleNetWindow.onScreen(extra: extra) }
        guard let window = windows.first, let home = BattleNetWindow.stageWindow() else {
            if stage.windowFrame != nil { stage.windowFrame = nil }
            return
        }
        let height = NSScreen.screens.first?.frame.height ?? home.frame.maxY
        let rect = BattleNetWindow.stageRect(of: window.frame, windowFrame: home.frame, mainDisplayHeight: height)
        if stage.windowFrame != rect { stage.windowFrame = rect }
        BattleNetWindow.bringPointer(to: window, brought: &stage.pointerBrought)
    }

    /// A on the stage: Blizzard's window in front again.
    func showBattleNetStageWindow() {
        let stage = BattleNetStage.shared
        switch stage.kind {
        case .setup?:
            if let pid = stage.installer, let app = NSRunningApplication(processIdentifier: pid) {
                app.activate(from: .current, options: [.activateAllWindows])
            } else {
                BattleNetClient.show()
            }
        case .install(let code, _)?:
            BattleNetClient.showInstallPage(code: code)
        case nil:
            BattleNetClient.show()
        }
    }
}

extension BattleNetClient {
    /// The client is on this Mac: Launch Services knows it, or it stands where Blizzard's installer puts it.
    nonisolated static var isInstalled: Bool {
        app != nil || FileManager.default.fileExists(atPath: "/Applications/Battle.net.app/Contents/Info.plist")
    }

    /// The game's page in the client, to install from; the client itself when the scheme has no page.
    @MainActor
    static func showInstallPage(code: String) {
        if let page = BattleNetInstall.page(code: code), NSWorkspace.shared.open(page) { return }
        show()
    }
}
