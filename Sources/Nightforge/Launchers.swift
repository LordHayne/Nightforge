import AppKit

/// One store as the player sees it: the one state both launcher menus read (the four cards,
/// `LauncherPage`) and Settings › Stores go by.
struct LauncherState: Equatable, Identifiable {
    /// How its sign-in stands.
    enum Account: Equatable {
        case notSignedIn
        /// Its sign-in is open, or its answer is on its way.
        case signingIn
        /// `name` where the store gives one; Battle.net's files only hold the mail address, which stays out of it.
        case signedIn(name: String?)
        /// Steam for Mac is, and the setup for the Windows games was never done.
        case macOnly
        /// The store ended the sign-in. The games stay.
        case signedOut
        /// Signed in, but the last update didn't get through. The games still play.
        case unreachable(StoreSync)
        /// Battle.net for Mac isn't on this Mac.
        case noClient
    }

    /// What a press on the card, or on the row's button, does.
    enum Action: Equatable {
        case signIn, signInAgain, retry, manage, setUp, getClient
    }

    /// What the state is made from: read from the store or its client (`LibraryModel.refreshLaunchers`).
    struct Facts: Equatable {
        /// Its sign-in is open or being finished.
        var signingIn = false
        /// The store's games belong in the library.
        var connected = false
        /// The store or its client still holds the sign-in.
        var signedIn = false
        var clientMissing = false
        /// Steam for Mac is signed in, and Nightforge's Steam for the Windows games was never set up.
        var macOnly = false
        var name: String?
        var sync = StoreSync()
        var games = 0
    }

    let provider: Provider
    var account: Account
    var games: Int

    var id: String { provider.rawValue }

    init(_ provider: Provider, account: Account = .notSignedIn, games: Int = 0) {
        self.provider = provider
        self.account = account
        self.games = games
    }

    init(_ provider: Provider, facts: Facts) {
        self.init(provider, account: Self.account(facts), games: facts.games)
    }

    private static func account(_ facts: Facts) -> Account {
        if facts.signingIn { return .signingIn }
        if facts.clientMissing { return .noClient }
        if !facts.connected { return .notSignedIn }
        if !facts.signedIn || facts.sync.state == .signedOut { return .signedOut }
        if facts.sync.failed { return .unreachable(facts.sync) }
        if facts.macOnly { return .macOnly }
        return .signedIn(name: facts.name)
    }

    /// Counted in Settings › Stores' "3 of 4 signed in".
    var isSignedIn: Bool {
        switch account {
        case .signedIn, .macOnly, .unreachable: return true
        case .notSignedIn, .signingIn, .signedOut, .noClient: return false
        }
    }

    /// The card's line under the store's name.
    var status: String {
        switch account {
        case .notSignedIn: return L10n.t("Not signed in")
        case .signingIn: return L10n.t("Waiting for sign-in …")
        case .signedIn(let name?): return L10n.t("Signed in – %@", name)
        case .signedIn(nil): return L10n.t("Signed in")
        case .macOnly: return L10n.t("Only Mac games so far")
        case .signedOut: return L10n.t("Signed out")
        case .unreachable: return L10n.t("Not reachable")
        case .noClient: return L10n.t("Not installed")
        }
    }

    /// The card's quieter line.
    var detail: String {
        switch account {
        case .notSignedIn, .signingIn: return pitch
        case .signedIn: return games == 1 ? L10n.t("1 game in your library") : L10n.t("%ld games in your library", games)
        case .macOnly: return L10n.t("Your Windows games still need to be set up.")
        case .signedOut: return L10n.t("Your games stay here. Sign in again to download and to play online.")
        case .unreachable(let sync): return StoreSyncText.text(provider: provider, sync: sync) ?? ""
        case .noClient: return L10n.t("Battle.net for Mac isn't on this Mac yet. Nightforge shows what it has installed.")
        }
    }

    /// What the store brings. Battle.net's says what's really there: the Mac client's games, which its client starts. Windows
    /// Battle.net isn't wired in, and Overwatch comes through Steam.
    private var pitch: String {
        switch provider {
        case .steam: return L10n.t("Your Steam library, Mac and Windows versions alike")
        case .epic: return L10n.t("Your Epic games – Nightforge downloads them itself")
        case .gog: return L10n.t("Games without copy protection – Nightforge downloads them itself")
        case .battlenet: return L10n.t("Starts what Battle.net for Mac has installed: WoW, Hearthstone and more. Overwatch runs through Steam.")
        }
    }

    /// The card's button; nil while its sign-in is being finished.
    var action: Action? {
        switch account {
        case .notSignedIn: return .signIn
        case .signingIn: return nil
        case .signedIn, .unreachable: return .manage
        case .macOnly: return .setUp
        case .signedOut: return .signInAgain
        case .noClient: return .getClient
        }
    }

    /// The card's button says it in full.
    var actionLabel: String { action.map(label) ?? status }

    func label(_ action: Action) -> String {
        switch action {
        case .signIn: return L10n.t("Sign In to %@", provider.label)
        case .signInAgain: return L10n.t("Sign In Again")
        case .retry: return L10n.t("Try Again")
        case .manage: return L10n.t("Manage")
        case .setUp: return L10n.t("Set Up Windows Games")
        case .getClient: return L10n.t("Get %@", provider.label)
        }
    }

    /// The card's button in a word or two, for the hint bar.
    func shortLabel(_ action: Action) -> String {
        switch action {
        case .signIn, .signInAgain: return L10n.t("Sign In")
        case .retry: return L10n.t("Try Again")
        case .manage: return L10n.t("Manage")
        case .setUp: return L10n.t("Set Up")
        case .getClient: return L10n.t("Get")
        }
    }

    /// Where the pad's highlight marks the card.
    static func cardID(_ provider: Provider) -> String { "launcher.\(provider.rawValue)" }

    /// The stores that ended their sign-in, in a sentence – the dot on the gear and the line in Settings › Stores; nil while
    /// there's none. Never signed in to is a choice and one that can't be reached comes back by itself: neither says a word.
    static func signedOutLine(_ launchers: [LauncherState]) -> String? {
        let ended = launchers.filter { $0.account == .signedOut }.map(\.provider.label)
        guard let last = ended.last else { return nil }
        guard ended.count > 1 else { return L10n.t("%@ is signed out.", last) }
        return L10n.t("%@ and %@ are signed out.", ended.dropLast().joined(separator: ", "), last)
    }

    /// Plain type in place of a logo: the app draws no store's mark. A tone of its own per store
    /// (canvas 7.11., "Buchstabe mit Farbring"), in the letter and a ring: no brand colour.
    var letter: String { String(provider.label.prefix(1)) }

    /// The store's tone, as 0xRRGGBB.
    static func tint(_ provider: Provider) -> Int {
        switch provider {
        case .steam: return 0x6F93BD
        case .epic: return 0xD4D6DA
        case .gog: return 0xA47DDB
        case .battlenet: return 0x4F9BE8
        }
    }
}

/// The two stores that live in a client of their own, as their files show them. Read off the main
/// thread (`read`), like everything that touches the disk here.
struct LauncherClients: Equatable {
    var steamSignedIn = false
    /// Nightforge's own Steam, for the Windows games, is there.
    var steamSetUp = false
    /// The name Steam shows; never the login name.
    var steamName: String?
    var battleNetInstalled = false
    var battleNetSignedIn = false

    nonisolated static func read() -> LauncherClients {
        var clients = LauncherClients()
        // Once Nightforge's Steam is there, its sign-in counts: Steam for Mac's says nothing about the Windows games (issue 74).
        clients.steamSetUp = Engine.isSteamInstalled
        clients.steamSignedIn = Engine.isSteamSignedIn || (!clients.steamSetUp && MacSteam.hasSignedIn)
        clients.steamName = SteamLogin.personaName(steamRoot: Engine.steamRoot) ?? SteamLogin.personaName(steamRoot: MacSteam.root)
        clients.battleNetInstalled = BattleNetClient.app != nil
        clients.battleNetSignedIn = BattleNetClient.isSignedIn()
        return clients
    }
}

/// Blizzard's Mac client, as far as a sign-in goes: it stays Blizzard's. Password and two-factor
/// code stay in its window, and Nightforge only reads which state its sign-in was last in.
enum BattleNetClient {
    nonisolated static let bundleID = "net.battle.app"
    /// Blizzard's page for the client, for a Mac that hasn't got it.
    nonisolated static let downloadPage = URL(string: "https://download.battle.net/en-us/desktop")!

    nonisolated static var app: URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) }

    nonisolated static var logs: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Battle.net/Logs", isDirectory: true)
    }

    /// Whether the newest client start that says so has the player. A start that hasn't got that far
    /// yet (or the short log every start writes beside its real one) says nothing, and the one before counts.
    nonisolated static func isSignedIn(logs: URL? = nil) -> Bool {
        let folder = logs ?? Self.logs
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        // Their names hold the time they were started.
        for name in names.filter({ $0.hasPrefix("battle.net-") && $0.hasSuffix(".log") }).sorted().reversed().prefix(6) {
            // Bytes it can't read as text mustn't hide the sign-in, so not `String(contentsOf:)`.
            guard let data = try? Data(contentsOf: folder.appendingPathComponent(name)),
                  let signedIn = signedIn(log: String(decoding: data, as: UTF8.self)) else { continue }
            return signedIn
        }
        return false
    }

    /// The account loaded: the client has the player, after its sign-in page or with a remembered
    /// sign-in, which shows no page at all (7.11.). At its end the client writes "Incomplete": that's
    /// it shutting down, no sign-out.
    nonisolated static let accountReady = "Account manager state has changed to: Ready"
    /// Its sign-in page asks: "Login" and "LoginCredential". Its other states say nothing: "Done" and
    /// "None" come and go while it hands over, and it loads a fresh sign-in page behind a finished one.
    nonisolated static let pageAsks = "UAuth: browser state changed: Login"

    /// What a client log says of the sign-in, by whichever of the two came last: true signed in,
    /// false asked and not through, nil nothing either way. Only these two lines are looked for: the
    /// ones around them can hold the account's mail address and country, and the log is never kept.
    nonisolated static func signedIn(log: String) -> Bool? {
        let ready = log.range(of: accountReady, options: .backwards)?.lowerBound
        let asks = log.range(of: pageAsks, options: .backwards)?.lowerBound
        switch (ready, asks) {
        case let (ready?, asks?): return ready > asks
        case (_?, nil): return true
        case (nil, _?): return false
        case (nil, nil): return nil
        }
    }

    /// Its window, for the sign-in, or in front again when it's up already.
    @MainActor
    static func show() {
        guard let app else { return }
        NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration())
    }

    /// Out of sight, where it goes on running.
    @MainActor
    static func hide() {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).forEach { $0.hide() }
    }
}

extension LibraryModel {
    /// The stores' state, fresh from their files. Called whenever it may have moved (a scan, a store
    /// changing, Nightforge coming back to the front): the views only read `launchers`.
    func refreshLaunchers() {
        launcherRefresh?.cancel()
        launcherRefresh = Task { [weak self] in
            let clients = await Engine.offMain { LauncherClients.read() }
            guard !Task.isCancelled, let self else { return }
            self.launcherClients = clients
            // Signed in on this Mac and never disconnected: its games come in by themselves.
            if !self.battleNet.isLinked,
               BattleNetStore.links(linked: false, unlinked: self.battleNet.wasUnlinked, clientSignedIn: clients.battleNetSignedIn) {
                self.battleNet.link()
                self.reload(quiet: true)
            }
            self.updateLaunchers()
        }
    }

    /// A store of Nightforge's own or the library changed, which a download does many times a
    /// second: the state follows at most three times a second, and the clients' files stay unread.
    func storeChanged() {
        guard launcherUpdate == nil else { return }
        launcherUpdate = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            self?.launcherUpdate = nil
            self?.updateLaunchers()
        }
    }

    private func updateLaunchers() {
        let states = Provider.allCases.map { LauncherState($0, facts: launcherFacts($0, clients: launcherClients)) }
        if states != launchers { launchers = states }
    }

    private func launcherFacts(_ provider: Provider, clients: LauncherClients) -> LauncherState.Facts {
        var facts = LauncherState.Facts(signingIn: signingIn == provider, games: visibleCount(of: provider))
        switch provider {
        case .steam:
            facts.connected = clients.steamSignedIn
            facts.signedIn = clients.steamSignedIn
            facts.macOnly = clients.steamSignedIn && !clients.steamSetUp
            facts.name = clients.steamName
        case .epic:
            facts.signingIn = facts.signingIn || epic.connecting
            facts.connected = epic.isConnected
            facts.signedIn = epic.isSignedIn
            facts.name = epic.accountName
            facts.sync = epic.sync
        case .gog:
            facts.signingIn = facts.signingIn || gog.connecting
            facts.connected = gog.isConnected
            facts.signedIn = gog.isSignedIn
            facts.name = gog.accountName
            facts.sync = gog.sync
        case .battlenet:
            facts.connected = BattleNetStore.links(linked: battleNet.isLinked, unlinked: battleNet.wasUnlinked,
                                                   clientSignedIn: clients.battleNetSignedIn)
            facts.signedIn = clients.battleNetSignedIn
            facts.clientMissing = !clients.battleNetInstalled
        }
        return facts
    }

    var signedInLaunchers: Int { launchers.filter(\.isSignedIn).count }

    /// The four cards show, on their own page or in the first start.
    var showsLauncherCards: Bool {
        route == .launchers || (route == .home && showsFirstStart && setup.stage == .launchers)
    }

    /// The highlight goes on `provider`'s card, else the first store still to set up or sign in to.
    func focusLauncherCards(_ provider: Provider? = nil) {
        let target = provider ?? lastLauncher ?? launchers.first { $0.action == .setUp || $0.action == .signIn }?.provider ?? .steam
        PadFocus.shared.focus(LauncherState.cardID(target))
    }

    /// The card's button.
    func perform(_ action: LauncherState.Action, on provider: Provider) {
        lastLauncher = provider
        switch action {
        case .signIn, .signInAgain: connect(provider)
        case .retry: refreshStores(force: true)
        case .manage: managedLauncher = provider
        case .setUp: setUpEngine()
        case .getClient: setUpBattleNet()  // Blizzard's page itself unless `battleNetSetup` is on
        }
    }

    /// Opens the store's sign-in, at once.
    func connect(_ provider: Provider) {
        switch provider {
        case .steam: connectSteam()
        case .epic: connectEpic()
        case .gog: connectGOG()
        case .battlenet: connectBattleNet()
        }
    }

    /// Steam's own window, which Steam signs in in. Nightforge's Steam isn't there yet on a Mac that
    /// never went through the first start: that sets it up and leads to the same window.
    private func connectSteam() {
        guard Engine.isSteamInstalled else { return setUpEngine() }
        signingIn = .steam
        Task {
            await SteamWindow.reveal()
            setup.reopenSteam()
        }
        watchClientSignIn(.steam)
    }

    /// Battle.net for Mac's own window. A client that's signed in already only has to be linked.
    func connectBattleNet() {
        Task {
            let clients = await Engine.offMain { LauncherClients.read() }
            guard clients.battleNetInstalled else { return }
            if clients.battleNetSignedIn {
                clientSignedIn(.battlenet)
                return
            }
            signingIn = .battlenet
            BattleNetClient.show()
            watchClientSignIn(.battlenet)
        }
    }

    /// A client signs in in its own window: its files tell when it's done.
    private func watchClientSignIn(_ provider: Provider) {
        signInWatch?.cancel()
        signInWatch = Task { [weak self] in
            while !Task.isCancelled {
                // Blizzard's window, where macOS put it: the stage frames it and moves its words aside (BattleNetStageFollow).
                if provider == .battlenet, let self, self.signingIn == provider { await self.lookAtBattleNetWindow(BattleNetStage.shared) }
                try? await Task.sleep(for: .seconds(2))
                let clients = await Engine.offMain { LauncherClients.read() }
                guard !Task.isCancelled, let self, self.signingIn == provider else { return }
                if provider == .steam ? clients.steamSignedIn : clients.battleNetSignedIn {
                    self.clientSignedIn(provider)
                    return
                }
            }
        }
    }

    /// The client has the player: it goes out of sight, and Nightforge is in front with the new state.
    private func clientSignedIn(_ provider: Provider) {
        signingIn = nil
        switch provider {
        case .steam:
            // As after the first start: Steam opens its big window now, and works in the background.
            Task {
                guard let wine = await Engine.installedWine() else { return }
                try? await Engine.restartSteamInBackground(wine, reason: "Steam is signed in, so it goes to the background")
            }
        case .battlenet:
            battleNet.link()
            BattleNetClient.hide()
        case .epic, .gog:
            break
        }
        comeForward()
        reload(quiet: true)
        refreshLaunchers()
        Toasts.shared.show(L10n.t("%@ is connected – your games are in the library", provider.label))
    }

    /// B or Esc on the stage: back to where it was opened from, and nothing has changed.
    func cancelSignIn() {
        guard let provider = signingIn else { return }
        signInWatch?.cancel()
        switch provider {
        case .epic, .gog:
            signInPageDone(provider, code: nil)
        case .steam:
            signingIn = nil
            Task { await SteamWindow.hide() }
        case .battlenet:
            signingIn = nil
            BattleNetClient.hide()
        }
        comeForward()
    }

    var phoneSignInShown: Bool { signingIn == .gog && signInOnPhone }

    /// A fresh QR code, with a fresh token. The code that comes back goes the way the page's does.
    func openPhoneSignIn() {
        phoneSignIn.open { [weak self] in self?.signInPageDone(.gog, code: $0) }
    }

    /// GOG's stage: from the phone to the keyboard and back.
    func switchSignInWay() {
        if signingIn == .gog { signInOnPhone.toggle() }
    }

    /// A on the stage, and Return where no store's page has the keys.
    func signInPrimary() {
        guard let provider = signingIn else { return }
        switch provider {
        case .steam, .battlenet:
            showSignInWindow(provider)
        case .epic:
            if SignInWords.saysKeyboard(provider, controller: controllerConnected) { cancelSignIn() }
        case .gog:
            if signInOnPhone, phoneSignIn.state == .expired { openPhoneSignIn() }
        }
    }

    /// Brings a client's own window forward again, over the curtain.
    func showSignInWindow(_ provider: Provider) {
        if provider == .steam {
            setup.reopenSteam()
        } else if BattleNetStage.shared.isActive {
            showBattleNetStageWindow()
        } else {
            BattleNetClient.show()
        }
    }

    /// Battle.net's games leave the library; the client stays as it is.
    func disconnectBattleNet() {
        battleNet.unlink()
        reload(quiet: true)
        refreshLaunchers()
    }

    /// The manage dialog's "Disconnect".
    func disconnect(_ provider: Provider) {
        switch provider {
        case .epic: disconnectEpic()
        case .gog: disconnectGOG()
        case .battlenet: disconnectBattleNet()
        case .steam: break  // Steam's account is Steam's own
        }
    }

    /// The manage dialog's way to the client's own window.
    func openClient(_ provider: Provider) {
        switch provider {
        case .steam: openSteam()
        case .battlenet: BattleNetClient.show()
        case .epic, .gog: break
        }
    }
}
