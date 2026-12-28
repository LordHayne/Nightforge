import Foundation

struct Bottle: Hashable {
    let name: String
    let url: URL
    /// Nightforge's own prefix, run with the downloaded engine instead of CrossOver.
    var isBuiltIn = false
}

enum InstallState: Hashable {
    case installed
    /// Owned on Steam but not on this Mac yet.
    case notInstalled
    /// Steam is downloading it; nil while Steam hasn't worked out the size yet.
    case downloading(Double?)
    /// Not owned: a hit from a store's search.
    case inStore
}

struct Game: Identifiable, Hashable {
    /// Which store it's from and its ID there: the key for everything Nightforge keeps per game.
    let gameID: GameID
    let name: String
    let bottle: Bottle
    /// macOS path of the Steam install inside the bottle
    let steamRoot: URL
    /// Windows path of steam.exe, as Wine sees it
    let steamExeWindowsPath: String
    let installDir: URL
    let sizeOnDisk: Int64
    /// Far more than any game, and low enough that sizes can be added up: a damaged manifest's Int64.max took
    /// Download (what the others still need is added up at each press) and Settings › Storage down with it.
    static let largestSize: Int64 = 1 << 56
    var lastPlayed: Date?
    var playtimeMinutes: Int?
    var install: InstallState = .installed
    /// Needs a VR headset, which Nightforge can't use yet.
    var isVROnly = false
    /// Steam stopped its download for lack of disk space: the space it needs for it (download and
    /// unpacking). Steam leaves such a download paused for good, so it waits for the player.
    var downloadNeedsSpace: Int64?
    /// Steam's download of it is paused (StateFlags 512), by the player or by Steam. Epic's and GOG's: it can't go on now.
    var downloadPaused = false
    /// Epic's and GOG's downloads: what this one waits for, its turn included (`DownloadLine.standing`).
    var downloadWait: DownloadLine.Wait?
    /// Installed in a Steam library on a drive that isn't connected (its name, "T7"): plays once
    /// it's plugged in, and must not be downloaded again meanwhile.
    var missingDrive: String?
    /// Add-ons the player owns for it, which download and update with it (Epic's DLCs), by name.
    var addOns: [String] = []
    /// Not on the Mac yet: what the download comes to, when that's less than `sizeOnDisk` (Epic's
    /// files come compressed). Steam's games say only the one size.
    var downloadSize: Int64?
    /// While it downloads, `sizeOnDisk` is what comes down (the size its progress is a share of): this
    /// is what it takes on disk once it's down, when that's more. Epic's and GOG's files come
    /// compressed, and Steam unpacks into more than it downloads (BytesToStage).
    var installedSize: Int64?
    /// While it downloads: the bytes fetched so far as its store's downloader counts them (Epic, GOG), which its speed goes by.
    var fetched: Int64?
    /// … and what of `installedSize` is on the disk already, for the room it still needs. Nil when nothing says.
    var unpacked: Int64?
    /// What it takes on the disk now: of a download only what's written so far. Steam for Mac reserves all of it at once.
    var takesNow: Int64 {
        guard case .downloading(let fraction) = install else { return sizeOnDisk }
        let whole = max(sizeOnDisk, installedSize ?? 0)
        if platform == .mac, provider == .steam { return whole }
        return unpacked ?? (Double(whole) * min(max(fraction ?? 0, 0), 1)).clampedBytes
    }
    /// Installed, with an update Steam has to download before it starts: what's left of it
    /// (0 while Steam hasn't worked the size out).
    var pendingUpdate: Int64?
    /// … and what it comes to in all, with what's down already. Only Steam says that.
    var updateSize: Int64?
    /// Name of the folder under steamapps/common (needed to ask Steam for a download).
    var installDirName = ""
    /// Steam also sells a macOS version (which may or may not run on current Macs).
    var macNative = false
    /// That Mac version is 64-bit, so it runs on current macOS.
    var mac64 = false
    /// … and built for Apple silicon, not only for Intel Macs.
    var macAppleSilicon = false
    /// Download size of the Mac version.
    var macSize: Int64 = 0
    /// Steam has a Windows version of it (nearly always).
    var windowsBuild = true
    /// Playable with a controller (from the couch) – or only in part, or not.
    var controller = ControllerSupport.none
    /// … and a store said so: Steam always does, Epic and GOG only through the same game on Steam
    /// (GameInfoStore) or GOG's own page.
    var controllerKnown = false
    /// How it's played: single-player, online or local co-op, split screen (GameInfo).
    var playModes: Set<PlayMode> = []
    /// An Epic or GOG game's twin on Steam: its profile, art and store data go by that app ID.
    var steamTwin: Int?
    /// Its anti-cheat stops it on a Mac (Windows versions only).
    var antiCheatBlock: AntiCheatBlock?
    /// Steam lists no single-player mode: there's nothing to play without going online.
    var onlineOnly = false
    /// The version Nightforge runs: Windows through Wine, or Mac through Steam for Mac.
    var platform = Platform.windows
    /// Steam has both versions and Nightforge can run either, so the options offer the choice.
    var switchable = false
    /// Why this version (only for switchable games).
    var versionReason: VersionChoice.Reason?
    /// Mac version in use while the Windows one is still installed in Nightforge's own Steam: its size.
    var windowsLeftover: Int64?
    /// … and where that Windows version lies.
    var windowsLeftoverDir: URL?
    /// The Mac version Nightforge switches to once it's on the Mac, while the installed Windows
    /// version is still the one played: not downloaded yet, or downloading.
    var macPending: InstallState?
    /// That download is paused or out of room (`downloadPaused`, `downloadNeedsSpace`): the Mac may sleep.
    var macPendingStopped = false
    /// Keeps a game's place in the list when it changes version.
    var listID: String?
    /// Where another store keeps the game's art (Steam's comes from its own cache and CDN).
    var art: StoreArt?
    /// Store hits only: price as shown in the store, and the Metacritic score.
    var storePrice: String?
    var metascore: Int?
    /// … and it costs nothing: Steam adds its licence when asked to install it, as for a demo. Not
    /// for another store's hits: those are taken on their store page.
    var storeFree = false
    /// … and the address of its page, in a store other than Steam (whose pages go by the app ID).
    var storePage: URL?
    /// A demo, standing in for the game it's the demo of (that game's app ID): the account doesn't own it.
    var demoOf: Int?
    /// … and Steam still has to add the demo's free licence to the account, which takes one click in Steam.
    var demoNeedsLicense = false
    /// Steam took the download request but won't fetch it – the account doesn't own the game – so it
    /// shows as a store entry, not as a download that never starts. Cancelling removes the request.
    var downloadRefused = false
    /// The same game from the player's other stores (DuplicateGames): one card for all of them. This
    /// entry is the store it starts, downloads and uninstalls through; the others follow in the
    /// order they'd take over.
    var others: [Game] = []

    init(gameID: GameID, name: String, bottle: Bottle, steamRoot: URL, steamExeWindowsPath: String,
         installDir: URL, sizeOnDisk: Int64, lastPlayed: Date? = nil, playtimeMinutes: Int? = nil) {
        self.gameID = gameID
        self.name = name
        self.bottle = bottle
        self.steamRoot = steamRoot
        self.steamExeWindowsPath = steamExeWindowsPath
        self.installDir = installDir
        self.sizeOnDisk = min(max(sizeOnDisk, 0), Self.largestSize)
        self.lastPlayed = lastPlayed
        self.playtimeMinutes = playtimeMinutes
    }

    /// A Steam game.
    init(appID: Int, name: String, bottle: Bottle, steamRoot: URL, steamExeWindowsPath: String,
         installDir: URL, sizeOnDisk: Int64, lastPlayed: Date? = nil, playtimeMinutes: Int? = nil) {
        self.init(gameID: .steam(appID), name: name, bottle: bottle, steamRoot: steamRoot, steamExeWindowsPath: steamExeWindowsPath,
                  installDir: installDir, sizeOnDisk: sizeOnDisk, lastPlayed: lastPlayed, playtimeMinutes: playtimeMinutes)
    }

    /// Steam's app ID; 0 for games from other stores, which never reach Steam's paths with it.
    var appID: Int { gameID.steamAppID ?? 0 }
    var provider: Provider { gameID.provider }

    var id: String {
        listID ?? (provider == .steam ? "\(bottle.name)#\(appID)" : "\(bottle.name)#\(gameID.key)")
    }
    var isInstalled: Bool { install == .installed }

    /// There's a game folder to show: installed, or on its way down – not after an uninstall, not
    /// on a drive that's unplugged.
    var hasFolder: Bool {
        if case .downloading = install { return true }
        return isInstalled
    }

    /// What a running Windows version shows in `ps` (Wine gives its Windows path): Steam's games run
    /// from steamapps\common, Epic's from Program Files\Epic Games, GOG's from Program Files\GOG Games.
    var windowsFolderMarker: String {
        switch provider {
        case .steam: return "\\steamapps\\common\\\(installDirName)\\"
        case .epic: return "\\Epic Games\\\(installDirName)\\"
        case .gog: return "\\GOG Games\\\(installDirName)\\"
        // Wherever the client put it: `installDirName` is the whole path below the drive (BattleNetLibrary).
        case .battlenet: return "\\\(installDirName)\\"
        }
    }
    /// Its files are in Nightforge's own folder (the Windows environment, GOG's Mac versions), not
    /// on an external drive: "Remove Nightforge completely" takes them along.
    var inNightforgeFolder: Bool {
        (bottle.isBuiltIn || (provider == .gog && platform == .mac)) && DriveLibrary.drive(of: installDir) == nil
    }
    /// One of the player's own games: not a store entry, nor the demo of a game they don't own.
    var inLibrary: Bool { install != .inStore && demoOf == nil }
    /// What the library's count counts: the player's own games, and a demo that's on the Mac (or
    /// downloading) – it shows under "Installed" like one of them.
    var counted: Bool { inLibrary || install != .inStore && shown.shelfState != .notInstalled }
    /// Anti-cheat stops it on a Mac, but GeForce Now streams it: Play goes there instead.
    var playsInCloud: Bool {
        antiCheatBlock?.geforceNowURL != nil && (install == .notInstalled || install == .installed)
    }

    /// Nightforge has no way to start it: its anti-cheat, another launcher or a headset stands before that. What only
    /// "doesn't start yet" can still be tried.
    var hasNoWay: Bool {
        isVROnly || (platform == .windows && antiCheatBlock != nil && antiCheatBlock?.notYet == nil)
    }

    /// The stores the player has it in, the one it starts through first.
    var providers: [Provider] { [provider] + others.map(\.provider) }
    /// Each store's entry of the game, the one it starts through first.
    var entries: [Game] { [self] + others }
    /// What Nightforge keeps per store for it: options, marks, what a start taught it.
    var gameIDs: [GameID] { [gameID] + others.map(\.gameID) }
    /// `id` is the entry of one of its stores.
    func holds(_ id: String?) -> Bool { self.id == id || others.contains { $0.id == id } }
    /// What its cover and the library show: a download under way in one of its stores, else the
    /// store it starts through.
    var shown: Game {
        if case .downloading = install { return self }
        return others.first { if case .downloading = $0.install { return true } else { return false } } ?? self
    }
    /// Controller support as a store says it; nil when none does.
    var knownController: ControllerSupport? { provider == .steam || controllerKnown ? controller : nil }
    /// Its Steam app ID, or that of the same game on Steam: what profiles and Steam's data go by.
    var steamAppID: Int? { gameID.steamAppID ?? steamTwin }
}

extension Game {
    /// What the Steam catalog says about the game: VR only, controller, its Mac version.
    mutating func adoptCatalogFacts(_ app: CatalogApp) {
        isVROnly = app.vrOnly
        controller = app.controller
        controllerKnown = true
        playModes = app.modes
        onlineOnly = !app.singlePlayer
        macNative = app.macNative
        mac64 = app.mac64
        macAppleSilicon = app.macAppleSilicon
        macSize = app.macSize
        windowsBuild = app.windows
        demoOf = app.demoOf
        demoNeedsLicense = app.demoOf != nil && !app.owned
    }
}

/// Reads installed Steam games straight from the bottles' appmanifest files.
/// No login, no network, no background service.
enum LibraryScanner {
    /// Redistributables and runtimes Steam installs as "apps".
    static let ignoredAppIDs: Set<Int> = [228980, 1070560, 1391110, 1628350, 1493710, 2180100, 2805730]

    static func defaultBottlesRoot() -> URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/CrossOver/Bottles", isDirectory: true)
    }

    static func scan(bottlesRoot: URL, extraBottles: [Bottle] = []) -> [Game] {
        let fm = FileManager.default
        var games: [Game] = extraBottles.flatMap { scan(bottle: $0) }

        // The chosen folder may itself be a single bottle/prefix.
        if fm.fileExists(atPath: bottlesRoot.appendingPathComponent("drive_c").path) {
            games += scan(bottle: Bottle(name: bottlesRoot.lastPathComponent, url: bottlesRoot))
        } else if let entries = try? fm.contentsOfDirectory(
            at: bottlesRoot,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) {
            for dir in entries where (try? dir.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
                games += scan(bottle: Bottle(name: dir.lastPathComponent, url: dir))
            }
        }

        return sorted(games)
    }

    /// Installed games first (most recently played first), then downloads, then the rest of the
    /// Steam library alphabetically.
    static func sorted(_ games: [Game]) -> [Game] {
        func rank(_ game: Game) -> Int {
            // Switched to its Mac version but still playable (Play fetches it): keeps its place.
            if game.windowsLeftover != nil { return 0 }
            switch game.shelfState {
            case .installed: return 0
            case .downloading: return 1
            case .notInstalled: return 2
            case .inStore: return 3
            }
        }
        return games.sorted { a, b in
            if rank(a) != rank(b) { return rank(a) < rank(b) }
            if a.shelfState == .notInstalled {
                return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
            }
            switch (a.lastPlayed, b.lastPlayed) {
            case let (x?, y?): return x > y
            case (.some, nil): return true
            case (nil, .some): return false
            default: return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
            }
        }
    }

    static func scan(bottle: Bottle, macSteam: URL = MacSteam.root) -> [Game] {
        let fm = FileManager.default
        let candidates: [(folder: String, exe: String)] = [
            ("Program Files (x86)", #"C:\Program Files (x86)\Steam\steam.exe"#),
            ("Program Files", #"C:\Program Files\Steam\steam.exe"#),
        ]

        var result: [Game] = []
        var seen = Set<Int>()

        for candidate in candidates {
            let steamRoot = bottle.url.appendingPathComponent("drive_c/\(candidate.folder)/Steam", isDirectory: true)
            guard fm.fileExists(atPath: steamRoot.appendingPathComponent("steam.exe").path) else { continue }

            let usage = readUsage(steamRoot: steamRoot)
            var found: [(game: Game, manifest: URL)] = []

            for steamapps in libraryFolders(steamRoot: steamRoot, bottle: bottle) {
                for manifest in manifests(in: steamapps) {
                    guard let game = readManifest(
                        manifest, steamapps: steamapps, bottle: bottle,
                        steamRoot: steamRoot, steamExe: candidate.exe, usage: usage
                    ), !seen.contains(game.appID) else { continue }
                    seen.insert(game.appID)
                    found.append((game, manifest))
                }
            }
            result += markRefused(found, steamRoot: steamRoot, beside: bottle.isBuiltIn ? macSteam : steamRoot)

            // What Steam knows about each game: VR only, a Mac version. Games the account doesn't own
            // (an expired free weekend, a store page looked at) come as their demo or from the store.
            // Nightforge's own Steam shares the account with Steam for Mac, which may know of a purchase first.
            let catalog = SteamCatalog.library(steamRoot: steamRoot, beside: bottle.isBuiltIn ? macSteam : steamRoot)
            let known = Dictionary(catalog.map { ($0.appID, $0) }, uniquingKeysWith: { first, _ in first })
            for index in result.indices {
                guard let app = known[result[index].appID] else { continue }
                result[index].adoptCatalogFacts(app)
            }

            // Nightforge's own Steam: show the whole library, not only what's on disk.
            if bottle.isBuiltIn {
                let steamapps = steamRoot.appendingPathComponent("steamapps", isDirectory: true)
                for app in catalog
                where !seen.contains(app.appID) && !ignoredAppIDs.contains(app.appID) {
                    seen.insert(app.appID)
                    var game = Game(
                        appID: app.appID, name: app.name, bottle: bottle, steamRoot: steamRoot,
                        steamExeWindowsPath: candidate.exe,
                        installDir: steamapps.appendingPathComponent("common/\(app.installDir)", isDirectory: true),
                        sizeOnDisk: app.size,
                        lastPlayed: played(usage[app.appID], installed: false, installedAt: nil),
                        playtimeMinutes: usage[app.appID]?.playtimeMinutes
                    )
                    game.install = app.owned || app.demoOf != nil ? .notInstalled : .inStore
                    game.installDirName = app.installDir
                    game.adoptCatalogFacts(app)
                    result.append(game)
                }
            }
        }
        return result
    }

    // MARK: - Mac versions

    /// Games in Steam for Mac's library (installed or downloading), as Mac versions.
    static func scanMac(root: URL = MacSteam.root) -> [Game] {
        guard FileManager.default.fileExists(atPath: root.appendingPathComponent("steamapps").path) else { return [] }
        let bottle = Bottle(name: MacSteam.bottle.name, url: root)
        let usage = readUsage(steamRoot: root)
        let catalog = Dictionary((SteamCatalog.ownedGames(steamRoot: root) + SteamCatalog.unownedGames(steamRoot: root)).map { ($0.appID, $0) },
                                 uniquingKeysWith: { first, _ in first })
        var found: [(game: Game, manifest: URL)] = []
        var seen = Set<Int>()
        for steamapps in libraryFolders(steamRoot: root, bottle: bottle) {
            for manifest in manifests(in: steamapps) {
                guard var game = readManifest(manifest, steamapps: steamapps, bottle: bottle,
                                              steamRoot: root, steamExe: "", usage: usage, measureStaging: false),
                      seen.insert(game.appID).inserted
                else { continue }
                game.platform = .mac
                if case .downloading = game.install, let fraction = MacSteamProgress.fraction(appID: game.appID, steamRoot: root) {
                    game.install = .downloading(fraction)
                }
                if let app = catalog[game.appID] { game.adoptCatalogFacts(app) }
                game.macNative = true
                found.append((game, manifest))
            }
        }
        return markRefused(found, steamRoot: root, beside: root)
    }

    // MARK: - Downloads Steam won't fetch

    /// Requested downloads (Engine.requestDownload) Steam won't fetch become store entries
    /// (`downloadRefused`) instead of sitting at "Preparing download …" for good.
    private static func markRefused(_ found: [(game: Game, manifest: URL)], steamRoot: URL, beside other: URL) -> [Game] {
        let waiting = found.filter { $0.game.install == .downloading(nil) }
        guard !waiting.isEmpty else { return found.map(\.game) }
        let signedIn = Engine.signedIn(steamRoot: steamRoot)
        let busy = found.contains { if case .downloading(.some) = $0.game.install { return true } else { return false } }
        return found.map { game, manifest in
            guard game.install == .downloading(nil) else { return game }
            let modified = (try? manifest.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? Date()
            let lastOwner = VDF.parse(contentsOf: manifest)?["appstate"]?["lastowner"]?.string
            guard downloadRefused(lastOwner: lastOwner, unchangedFor: Date().timeIntervalSince(modified),
                                  owned: SteamCatalog.owns(game.appID, steamRoot: steamRoot, beside: other),
                                  signedIn: signedIn, otherDownloadRunning: busy)
            else { return game }
            var refused = game
            refused.install = .inStore
            refused.downloadRefused = true
            return refused
        }
    }

    /// Steam has a download request but won't act on it: the account doesn't own the game. Known
    /// from the licence list (`owned`); without one, from Steam rewriting the manifest with no owner
    /// ("LastOwner" "0") while it's signed in and busy with no other download. Either way only once
    /// the manifest has sat unchanged for a minute: a demo Steam is still adding the free licence
    /// for gets that long. An owner Steam has written settles it the other way.
    static func downloadRefused(lastOwner: String?, unchangedFor: TimeInterval, owned: Bool?,
                                signedIn: Bool, otherDownloadRunning: Bool) -> Bool {
        guard unchangedFor >= 60 else { return false }
        if let lastOwner, lastOwner != "0" { return false }
        if let owned { return !owned }
        return lastOwner == "0" && signedIn && !otherDownloadRunning
    }

    /// One entry per game: the Windows scan's, switched to the Mac version where VersionChoice
    /// says so, plus Mac versions in Steam for Mac that no scanned Windows Steam knows.
    static func merge(_ windows: [Game], mac: [Game], preferWindows: Set<Int>,
                      choice: (Int) -> GameVersion = { GameOptionsStore.load(.steam($0)).version },
                      macFailed: (Int) -> Bool = MacHealth.failed) -> [Game] {
        let onMac = Dictionary(mac.map { ($0.appID, $0) }, uniquingKeysWith: { first, _ in first })
        var taken = Set<Int>()  // two bottles with the same game: one entry gets the Mac version
        var result: [Game] = []
        for var game in windows {
            let installedMac = onMac[game.appID]
            guard game.install != .inStore, game.macNative || installedMac != nil, !taken.contains(game.appID) else {
                result.append(game)
                continue
            }
            taken.insert(game.appID)
            let facts = VersionChoice.Facts(
                macNative: true, mac64: game.mac64 || installedMac?.mac64 == true, windows: game.windowsBuild,
                macInstalled: installedMac?.isInstalled == true, windowsInstalled: game.isInstalled)
            let (platform, reason) = VersionChoice.decide(facts, choice: choice(game.appID),
                                                          preferWindows: preferWindows.contains(game.appID),
                                                          macFailed: macFailed(game.appID))
            let switchable = reason != .only
            game.switchable = switchable
            game.versionReason = switchable ? reason : nil
            guard platform == .mac else {
                result.append(game)
                continue
            }
            var entry = macEntry(for: game, onMac: installedMac)
            entry.mac64 = facts.mac64
            entry.switchable = switchable
            entry.versionReason = switchable ? reason : nil
            // Seamless: a game that plays through its installed Windows version stays playable
            // that way while its Mac version is fetched; it switches once that is installed.
            if game.isInstalled && !entry.isInstalled && reason != .chosen {
                game.macPending = entry.install
                game.macPendingStopped = entry.downloadPaused || entry.downloadNeedsSpace != nil
                result.append(game)
                continue
            }
            result.append(entry)
        }
        let listed = Set(windows.filter { $0.install != .inStore }.map(\.appID))
        result += mac.filter { !listed.contains($0.appID) }
        return sorted(result)
    }

    /// Marks Windows versions whose anti-cheat stops them on a Mac – unless Steam offers to start
    /// them without it, which Launcher then does (`SteamCatalog.antiCheatOffArguments`).
    static func markAntiCheat(_ games: [Game], blocks: [Int: AntiCheatBlock]) -> [Game] {
        games.map { game in
            var game = game
            guard game.platform == .windows, game.install != .inStore, let block = blocks[game.appID],
                  !block.onlineOnly || game.onlineOnly,
                  SteamCatalog.antiCheatOffArguments(appID: game.appID, steamRoot: game.steamRoot).isEmpty
            else { return game }
            game.antiCheatBlock = block
            return game
        }
    }

    /// The Mac version's entry for a game the Windows scan found: what Steam for Mac has of it
    /// (`onMac`), else not downloaded. It keeps the game's place in the list.
    static func macEntry(for game: Game, onMac: Game? = nil) -> Game {
        var entry: Game
        if let onMac {
            entry = onMac
        } else {
            entry = Game(appID: game.appID, name: game.name, bottle: MacSteam.bottle, steamRoot: MacSteam.root,
                         steamExeWindowsPath: "",
                         installDir: MacSteam.steamapps.appendingPathComponent("common/\(game.installDirName)", isDirectory: true),
                         sizeOnDisk: game.macSize)
            entry.install = game.macPending ?? .notInstalled
            entry.installDirName = game.installDirName
        }
        entry.platform = .mac
        entry.macNative = true
        entry.mac64 = game.mac64 || onMac?.mac64 == true
        entry.macAppleSilicon = game.macAppleSilicon || onMac?.macAppleSilicon == true
        entry.macSize = max(game.macSize, onMac?.macSize ?? 0)
        entry.isVROnly = game.isVROnly
        entry.controller = game.controller != .none ? game.controller : onMac?.controller ?? .none
        entry.lastPlayed = [game.lastPlayed, onMac?.lastPlayed].compactMap { $0 }.max()
        entry.playtimeMinutes = [game.playtimeMinutes, onMac?.playtimeMinutes].compactMap { $0 }.max()
        entry.windowsBuild = game.windowsBuild
        entry.demoOf = game.demoOf
        entry.demoNeedsLicense = game.demoNeedsLicense
        entry.switchable = game.switchable
        entry.versionReason = game.versionReason
        entry.listID = game.id
        entry.macPending = nil
        if game.isInstalled && game.bottle.isBuiltIn {
            entry.windowsLeftover = game.sizeOnDisk
            entry.windowsLeftoverDir = game.installDir
        }
        return entry
    }

    // MARK: - Manifests

    private static func manifests(in steamapps: URL) -> [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(at: steamapps, includingPropertiesForKeys: listFileKeys)) ?? []
        return files.filter { $0.lastPathComponent.hasPrefix("appmanifest_") && $0.pathExtension == "acf" && isListFile($0) }
    }

    /// The most a store's own small file in a library has: Steam's manifests, GOG's info files and an Epic
    /// launcher's notes come to a few KB.
    static let listFileLimit = 1 << 20
    static let listFileKeys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey]

    /// Whether `file` is such a file as it lies there: a file of its own – not a link, which leads wherever its
    /// writer liked, nor a pipe or a device, which are read without end – and no larger than `limit`. Read whole
    /// into memory otherwise, at every look at a drive and every scan (a library on a drive someone else prepared).
    static func isListFile(_ file: URL, limit: Int = listFileLimit) -> Bool {
        guard let values = try? file.resourceValues(forKeys: Set(listFileKeys)) else { return false }
        return values.isRegularFile == true && (values.fileSize ?? 0) <= limit
    }

    /// Whether a manifest's "installdir" names a folder in steamapps/common: one name, not a path. A library on
    /// a drive is in Steam's list once the drive is plugged in (DriveTakeover), whoever wrote its manifests, and
    /// "../../…" there would make a folder outside the library the game's own: where a start writes its settings
    /// and DXVK's DLLs, and what "Move to …" takes along. Steam itself names one folder, always.
    static func staysInLibrary(_ installDir: String) -> Bool {
        let name = installDir.trimmingCharacters(in: .whitespaces)
        return name != "." && name != ".." && !name.contains("/") && !name.contains("\\")
    }

    /// `measureStaging`: the files a download has unpacked so far say how far it is – not with
    /// Steam for Mac, which reserves the whole game up front.
    private static func readManifest(
        _ url: URL, steamapps: URL, bottle: Bottle,
        steamRoot: URL, steamExe: String, usage: [Int: Usage], measureStaging: Bool = true, quick: Bool = false
    ) -> Game? {
        guard let state = VDF.parse(contentsOf: url)?["appstate"],
              let appID = state["appid"]?.string.flatMap({ Int($0) }),
              !ignoredAppIDs.contains(appID),
              let name = state["name"]?.string, !name.isEmpty,
              let installDirName = state["installdir"]?.string, staysInLibrary(installDirName)
        else { return nil }

        // StateFlags bit 4 = fully installed; anything else is a download in progress.
        let flags = state["stateflags"]?.string.flatMap { Int($0) } ?? 4
        let toDownload = state["bytestodownload"]?.string.flatMap { Double($0) } ?? 0
        let downloaded = state["bytesdownloaded"]?.string.flatMap { Double($0) } ?? 0
        let toStage = state["bytestostage"]?.string.flatMap { Double($0) } ?? 0
        let install: InstallState
        var unpacked: Int64?
        if flags & 4 != 0 {
            install = .installed
        } else if toDownload > 0 || toStage > 0 {
            // Steam writes BytesDownloaded only when a download pauses or ends: its log says how far it is, and without that
            // what it has unpacked.
            let logged = measureStaging ? SteamLogProgress.look(appID: appID, steamRoot: steamRoot) : nil
            let known = logged?.fraction ?? (logged == .stopped && toDownload > 0 && downloaded > 0 ? min(downloaded / toDownload, 0.99) : nil)
            // The room it still needs goes by the files (SpaceCheck.remaining), so a full scan measures them all the same.
            let staged = known != nil && quick ? 0 : max(state["bytesstaged"]?.string.flatMap { Double($0) } ?? 0,
                                                         toStage > 0 && measureStaging ? Double(stagedSoFar(appID, in: steamapps)) : 0)
            if measureStaging, staged > 0, toStage > toDownload { unpacked = staged.clampedBytes }
            install = .downloading(known ?? UpdateState(flags: flags, toDownload: toDownload, downloaded: downloaded,
                                                        toStage: toStage, staged: staged).fraction ?? 0)
        } else {
            install = .downloading(nil)
        }

        let lower = name.lowercased()
        if lower.contains("redistributable") || lower.hasPrefix("steam linux runtime") || lower.hasPrefix("proton ") {
            return nil
        }

        var game = Game(
            appID: appID,
            name: name,
            bottle: bottle,
            steamRoot: steamRoot,
            steamExeWindowsPath: steamExe,
            installDir: steamapps.appendingPathComponent("common/\(installDirName)", isDirectory: true),
            sizeOnDisk: install == .installed
                ? state["sizeondisk"]?.string.flatMap { Int64($0) } ?? 0
                : toDownload.clampedBytes,
            lastPlayed: played(usage[appID], installed: install == .installed,
                               installedAt: state["lastupdated"]?.string.flatMap { Double($0) }
                                   .flatMap { $0 > 0 ? Date(timeIntervalSince1970: $0) : nil }),
            playtimeMinutes: usage[appID]?.playtimeMinutes
        )
        game.install = install
        game.unpacked = unpacked
        game.installDirName = installDirName
        if install != .installed, toStage > toDownload { game.installedSize = toStage.clampedBytes }
        if install == .installed {
            game.pendingUpdate = UpdateState(flags: flags, toDownload: toDownload, downloaded: downloaded,
                                             targetBuild: state["targetbuildid"]?.string, build: state["buildid"]?.string).pending
            if game.pendingUpdate != nil, toDownload > 0 { game.updateSize = toDownload.clampedBytes }
        }
        game.downloadPaused = flags & 512 != 0
        // UpdateResult 12: Steam's "not enough disk space".
        if flags & 4 == 0, state["updateresult"]?.string == "12" {
            game.downloadNeedsSpace = max(toDownload, toStage).clampedBytes
        }
        return game
    }

    /// Whether a game's update is running now, from its manifest (while Nightforge waits for Steam
    /// to start a game, which updates it first) – how far too, by what it has unpacked so far, as
    /// for a first download: Steam writes BytesDownloaded only at the end, and "Update & Play" stood
    /// at 0 % for all of OxyRail's 5.8 GB (31.10.). Not for Steam for Mac, which reserves it all.
    static func updateState(of game: Game) -> UpdateState? {
        let steamapps = steamapps(of: game)
        let manifest = steamapps.appendingPathComponent("appmanifest_\(game.appID).acf")
        guard let state = VDF.parse(contentsOf: manifest)?["appstate"] else { return nil }
        var update = UpdateState(flags: state["stateflags"]?.string.flatMap { Int($0) } ?? 4,
                                 toDownload: state["bytestodownload"]?.string.flatMap { Double($0) } ?? 0,
                                 downloaded: state["bytesdownloaded"]?.string.flatMap { Double($0) } ?? 0,
                                 targetBuild: state["targetbuildid"]?.string, build: state["buildid"]?.string,
                                 toStage: state["bytestostage"]?.string.flatMap { Double($0) } ?? 0,
                                 staged: state["bytesstaged"]?.string.flatMap { Double($0) } ?? 0)
        if update.isRunning, update.toStage > 0, game.platform != .mac {
            update.staged = max(update.staged, Double(stagedSoFar(game.appID, in: steamapps)))
            update.logged = SteamLogProgress.look(appID: game.appID, steamRoot: game.steamRoot)
        }
        return update
    }

    /// What a download or an update has unpacked so far: Steam stages it in
    /// steamapps/downloading/<appid> and moves it into the game's folder at the end ("starting
    /// commit from …\downloading\3907790" in content_log). It sets the files to their full size up
    /// front ("preallocated 476 files (6799 MB)"), which Wine on the Mac leaves sparse – macOS has
    /// no posix_fallocate – so the space they take is what's written.
    static func stagedSoFar(_ appID: Int, in steamapps: URL) -> Int64 {
        StagingSizes.size(of: stagingFolder(appID, in: steamapps))
    }

    static func stagingFolder(_ appID: Int, in steamapps: URL) -> URL {
        steamapps.appendingPathComponent("downloading/\(appID)", isDirectory: true)
    }

    /// The steamapps folder a Steam game's manifest is in: its own folder's, two up.
    static func steamapps(of game: Game) -> URL {
        game.installDir.deletingLastPathComponent().deletingLastPathComponent()
    }

    /// When the progress of a Steam download on the Windows side was measured (`StagingSizes`):
    /// the time its speed goes by. Nil when it isn't measured that way, or not lately.
    static func stagingMeasured(_ game: Game, now: Date = Date()) -> Date? {
        guard game.provider == .steam, game.platform != .mac,
              let at = StagingSizes.measuredAt(stagingFolder(game.appID, in: steamapps(of: game))),
              now.timeIntervalSince(at) < 2 * StagingSizes.interval
        else { return nil }
        return at
    }

    /// What Steam's log said of a download on the Windows side at the last look (SteamLogProgress), nothing read for it.
    static func logged(_ game: Game, now: Date = Date()) -> SteamLogProgress.Phase? {
        guard game.provider == .steam, game.platform != .mac else { return nil }
        return SteamLogProgress.last(appID: game.appID, steamRoot: game.steamRoot, now: now)
    }

    /// A Steam download's progress from its own manifest: the downloads' look every few seconds
    /// (LibraryModel.lookAtDownloads), instead of every library read again. Nil when it's gone.
    static func downloadLook(_ game: Game) -> Game? {
        let steamapps = steamapps(of: game)
        let mac = game.platform == .mac
        guard var fresh = readManifest(steamapps.appendingPathComponent("appmanifest_\(game.appID).acf"), steamapps: steamapps,
                                       bottle: game.bottle, steamRoot: game.steamRoot, steamExe: game.steamExeWindowsPath,
                                       usage: [:], measureStaging: !mac, quick: true)
        else { return nil }
        if mac, case .downloading = fresh.install, let fraction = MacSteamProgress.fraction(appID: game.appID, steamRoot: game.steamRoot) {
            fresh.install = .downloading(fraction)
        }
        return fresh
    }

    /// A downloads' look at `old` with what its manifest says now (`fresh`): the new progress while
    /// it's still downloading the same; nil – a full scan – once anything else changed: done, gone,
    /// its size worked out, out of room, paused or going on (the full scan decides whether the Mac may sleep).
    static func takeLook(_ old: Game, fresh: Game?) -> Game? {
        guard let fresh, case .downloading = old.install, case .downloading = fresh.install,
              fresh.sizeOnDisk == old.sizeOnDisk, fresh.downloadNeedsSpace == old.downloadNeedsSpace,
              fresh.downloadPaused == old.downloadPaused
        else { return nil }
        var game = old
        game.install = fresh.install
        return game
    }

    /// What a folder's files take on disk. An APFS clone (the held engine is one of the engine,
    /// `ComponentStore.cloneFolder`) shares its blocks with its original until one of them changes;
    /// until then both carry the same content identifier, and the blocks count once. A clone that was
    /// changed counts in full, so the size can come out a little high, never low.
    static func folderSize(_ url: URL) -> Int64 {
        let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .isRegularFileKey, .mayShareFileContentKey, .fileContentIdentifierKey]
        guard let files = FileManager.default.enumerator(at: url, includingPropertiesForKeys: Array(keys)) else { return 0 }
        var total: Int64 = 0
        var shared: Set<Int64> = []
        for case let file as URL in files {
            guard let values = try? file.resourceValues(forKeys: keys), values.isRegularFile == true else { continue }
            if values.mayShareFileContent == true, let content = values.fileContentIdentifier, !shared.insert(content).inserted { continue }
            total += Int64(values.totalFileAllocatedSize ?? 0)
        }
        return total
    }

    // MARK: - Libraries on drives that aren't connected

    /// Games in libraries whose drive isn't plugged in, by app ID, with the drive's name. Steam
    /// keeps each library's games in libraryfolders.vdf even while its folder is gone.
    static func missingDrives(steamRoot: URL, bottle: Bottle) -> [Int: String] {
        let vdfURL = steamRoot.appendingPathComponent("steamapps/libraryfolders.vdf")
        guard let folders = VDF.parse(contentsOf: vdfURL)?["libraryfolders"]?.object else { return [:] }
        var missing: [Int: String] = [:]
        for (_, entry) in folders {
            guard let path = entry["path"]?.string, let drive = missingVolume(forLibrary: path, in: bottle),
                  let apps = entry["apps"]?.object
            else { continue }
            for key in apps.keys {
                if let appID = Int(key) { missing[appID] = drive }
            }
        }
        return missing
    }

    /// The name of the drive a library is on when that drive isn't mounted: "/Volumes/T7/…" with
    /// no /Volumes/T7, as a Mac path, through Z: or through a drive letter Wine linked to it.
    static func missingVolume(forLibrary path: String, in bottle: Bottle, volumes: URL = URL(fileURLWithPath: "/Volumes")) -> String? {
        var mac: String?
        if path.hasPrefix("/") {
            mac = path
        } else {
            let parts = path.split(whereSeparator: { $0 == "\\" || $0 == "/" }).map(String.init)
            guard let drive = parts.first?.lowercased(), drive.count == 2, drive.hasSuffix(":") else { return nil }
            let link = bottle.url.appendingPathComponent("dosdevices/\(drive)").path
            guard let target = try? FileManager.default.destinationOfSymbolicLink(atPath: link) else { return nil }
            mac = ([target.hasPrefix("/") ? target : "/" + target] + parts.dropFirst()).joined(separator: "/")
        }
        let components = (mac ?? "").split(separator: "/").map(String.init)
        guard components.count >= 2, components[0] == "Volumes" else { return nil }
        let volume = volumes.appendingPathComponent(components[1], isDirectory: true)
        return FileManager.default.fileExists(atPath: volume.path) ? nil : components[1]
    }

    /// Owned games not on this Mac that are installed on a drive that's unplugged.
    static func markMissingDrives(_ games: [Game], drives: [Int: String]) -> [Game] {
        guard !drives.isEmpty else { return games }
        return games.map { game in
            var game = game
            if game.install == .notInstalled { game.missingDrive = drives[game.appID] }
            return game
        }
    }

    // MARK: - Extra library folders (e.g. D:\SteamLibrary)

    static func libraryFolders(steamRoot: URL, bottle: Bottle) -> [URL] {
        var urls = [steamRoot.appendingPathComponent("steamapps", isDirectory: true)]

        let vdfURL = steamRoot.appendingPathComponent("steamapps/libraryfolders.vdf")
        if let folders = VDF.parse(contentsOf: vdfURL)?["libraryfolders"]?.object {
            for (_, entry) in folders {
                // New format: "0" { "path" "C:\\..." }   Old format: "1" "D:\\SteamLibrary"
                // Steam for Mac writes Mac paths.
                guard let path = entry["path"]?.string ?? entry.string,
                      let folder = path.hasPrefix("/") ? URL(fileURLWithPath: path, isDirectory: true)
                                                       : macPath(forWindowsPath: path, in: bottle)
                else { continue }
                urls.append(folder.appendingPathComponent("steamapps", isDirectory: true))
            }
        }

        var seen = Set<String>()
        return urls.filter { seen.insert($0.resolvingSymlinksInPath().standardizedFileURL.path.lowercased()).inserted }
    }

    static func macPath(forWindowsPath path: String, in bottle: Bottle) -> URL? {
        let parts = path.split(whereSeparator: { $0 == "\\" || $0 == "/" }).map(String.init)
        guard let drive = parts.first?.lowercased(), drive.count == 2, drive.hasSuffix(":") else { return nil }

        var url = bottle.url.appendingPathComponent("dosdevices/\(drive)").resolvingSymlinksInPath()
        if !FileManager.default.fileExists(atPath: url.path) {
            guard drive == "c:" else { return nil }
            url = bottle.url.appendingPathComponent("drive_c", isDirectory: true)
        }
        for component in parts.dropFirst() {
            url.appendPathComponent(component)
        }
        return url
    }

    // MARK: - Last played / playtime from localconfig.vdf

    struct Usage {
        var lastPlayed: Date?
        var playtimeMinutes: Int?
    }

    /// Steam's LastPlayed, unless it's only when Steam installed the game: adding one sets it to
    /// that moment, while it still downloads (the Wukong benchmark through "Add for free" on 1.11.
    /// showed "Last played just now" and went into Continue Playing). Without any playtime, one from
    /// before the download ended (`installedAt`, the manifest's LastUpdated), or with nothing
    /// installed, isn't a game played. A short game after it comes later and counts.
    static func played(_ usage: Usage?, installed: Bool, installedAt: Date?) -> Date? {
        guard let lastPlayed = usage?.lastPlayed else { return nil }
        if (usage?.playtimeMinutes ?? 0) > 0 { return lastPlayed }
        guard installed, let installedAt else { return installed ? lastPlayed : nil }
        return lastPlayed > installedAt ? lastPlayed : nil
    }

    private static func readUsage(steamRoot: URL) -> [Int: Usage] {
        var out: [Int: Usage] = [:]
        let userdata = steamRoot.appendingPathComponent("userdata", isDirectory: true)
        guard let users = try? FileManager.default.contentsOfDirectory(at: userdata, includingPropertiesForKeys: nil) else {
            return out
        }

        for user in users {
            let config = user.appendingPathComponent("config/localconfig.vdf")
            guard let apps = VDF.parse(contentsOf: config)?["userlocalconfigstore"]?["software"]?["valve"]?["steam"]?["apps"]?.object
            else { continue }

            for (key, value) in apps {
                guard let appID = Int(key) else { continue }
                let lastPlayed = value["lastplayed"]?.string
                    .flatMap { Double($0) }
                    .flatMap { $0 > 0 ? Date(timeIntervalSince1970: $0) : nil }
                let playtime = value["playtime"]?.string.flatMap { Int($0) }

                // Several Steam accounts in one bottle: keep the most recent.
                if let existing = out[appID]?.lastPlayed, let new = lastPlayed, existing > new { continue }
                out[appID] = Usage(lastPlayed: lastPlayed, playtimeMinutes: playtime)
            }
        }
        return out
    }
}

/// What a game's manifest says about updates (Steam's StateFlags: 2 update required, 4 fully
/// installed, 256 update running, 1024 update started, 1048576 downloading, 2097152 staging,
/// 4194304 committing).
struct UpdateState: Equatable {
    let flags: Int
    let toDownload: Double
    let downloaded: Double
    var targetBuild: String?
    var build: String?
    /// What it unpacks into the game in all – more than it downloads, with what it reuses of the
    /// game and patches – and how much of that is there (`LibraryScanner.stagedSoFar`).
    var toStage: Double = 0
    var staged: Double = 0
    /// What Steam's log says of it: how fast it goes. How far is the unpacked share, a small download can rebuild much of a game.
    var logged: SteamLogProgress.Phase?

    /// An update waits: Steam flags it, or the build it's heading for isn't the one installed.
    var isPending: Bool {
        if flags & 2 != 0 { return true }
        guard let targetBuild, let build, targetBuild != "0", !targetBuild.isEmpty else { return false }
        return targetBuild != build
    }

    /// What's left to download for it; 0 while Steam hasn't worked the size out.
    var pending: Int64? {
        isPending ? (toDownload - downloaded).clampedBytes : nil
    }

    /// Steam is downloading or applying it right now.
    var isRunning: Bool { flags & (256 | 1024 | 1_048_576 | 2_097_152 | 4_194_304) != 0 }

    /// How far it is, by the download's bytes or the unpacked ones, whichever is further along.
    var fraction: Double? {
        // "nan" and "inf" are numbers to Double(_:), and a damaged manifest's NaN would stop the percentage on the card.
        let shares = [toDownload > 0 ? downloaded / toDownload : nil, toStage > 0 ? staged / toStage : nil].compactMap { $0 }.filter { !$0.isNaN }
        return shares.max().map { min(max($0, 0), 0.99) }
    }

}

/// "Update & Play" as the Play button follows it, a look a second: how far it is – never back,
/// though the unpacked files leave their folder as Steam moves them into the game at the end – and
/// how fast, as a download's: in the bytes it downloads, as Steam counts its speed.
struct UpdateProgress {
    private(set) var fraction: Double?
    private var rate = DownloadRate()
    private var total: Double = 0

    mutating func add(_ update: UpdateState, at date: Date = Date()) {
        guard let now = update.fraction else { return }
        let fraction = max(self.fraction ?? 0, now)
        self.fraction = fraction
        total = update.toDownload > 0 ? update.toDownload : update.toStage
        switch update.logged {
        case .fetching(let done, _, let speed)?: rate.report(bytes: Double(done), speed: speed, at: date)
        case .applying?: rate.report(bytes: total, speed: nil, at: date)
        case .stopped?, nil: rate.add(bytes: fraction * total, at: date)
        }
    }

    /// "12.4 MB/s · 4 min left", once a few looks show it.
    var speed: String? { total > 0 ? rate.label(total: total) : nil }
}

/// What downloads have unpacked so far (`LibraryScanner.stagedSoFar`), measured at most every
/// `interval`: walking a download's thousands of files at each look – every 3 s in the downloads,
/// every second during Update & Play – cost more than its progress is worth (the UI power budget).
/// A measurement keeps its time, which the speed goes by (`LibraryScanner.stagingMeasured`): taken
/// as the time of each look, a figure up to 15 s old made the speed jump up and down.
enum StagingSizes {
    static let interval: TimeInterval = 15
    private static let measured = LockedValue<[String: (bytes: Int64, at: Date)]>([:])

    static func size(of folder: URL, now: Date = Date(), measure: (URL) -> Int64 = LibraryScanner.folderSize) -> Int64 {
        if let last = measured.withLock({ $0[folder.path] }), now >= last.at, now.timeIntervalSince(last.at) < interval {
            return last.bytes
        }
        let bytes = measure(folder)
        measured.withLock { $0[folder.path] = (bytes, now) }
        return bytes
    }

    static func measuredAt(_ folder: URL) -> Date? {
        measured.withLock { $0[folder.path]?.at }
    }

    /// The next look measures again (a test changing a folder's files right after a look).
    static func forget() {
        measured.withLock { $0.removeAll() }
    }
}

extension Double {
    /// A byte count from a manifest as a whole number: 0 up to `Game.largestSize`. `Int64(_:)` traps past Int64,
    /// and on nan and inf (Double("inf") parses), so one damaged file would crash every scan.
    var clampedBytes: Int64 {
        guard isFinite, self > 0 else { return 0 }
        return self >= Double(Game.largestSize) ? Game.largestSize : Int64(self)
    }
}
