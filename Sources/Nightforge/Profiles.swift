import Foundation

/// Fixes for one game from profiles/profiles.json, built nightly from umu-protonfixes plus
/// Nightforge's own Mac profiles (scripts/build-profiles.py). Applied silently at launch.
struct GameProfile: Decodable, Equatable {
    var name: String?
    /// Where it comes from: "mac" (Nightforge's own, tested on Macs), "umu", "anticheat", or a
    /// mix like "umu+mac".
    var source: String?
    /// What testing found, for Nightforge's own profiles ("Tested 2026-10-26 on M5: …").
    var note: String?
    /// Graphics layer for games left on "Automatic".
    var graphics: GraphicsLayer?
    /// Tested on a Mac: `source` names "mac" (profiles/mac.json, alone or over umu's or AreWeAntiCheatYet's,
    /// scripts/build-profiles.py). Its layer decides a game's first start, over what the game learned on this Mac;
    /// one from anywhere else ranks below that and above reports and the files (LaunchHealth.attempts).
    var testedOnMac: Bool { source?.split(separator: "+").contains("mac") == true }
    /// Appended to the game's command line.
    var arguments: [String]?

    /// The arguments for a start on `layer`. A profile that names a layer was tested with its arguments on that
    /// layer: on another way – the ladder moving on, or the player's pick – they stay out. It Takes Two's -dx12
    /// went along with DXMT's and DXVK's -dx11 ("-dx12 -dx11"), and the game took DirectX 12 there (10.11.2026).
    func arguments(on layer: GraphicsLayer) -> [String] {
        guard let arguments else { return [] }
        guard let graphics, graphics != .automatic else { return arguments }
        return graphics == layer ? arguments : []
    }

    /// Whether the profile changes how the game starts – its layer, arguments, DLLs, registry, runtimes, files.
    /// A start it shaped proves the profile, not the way for other games of the sort (StartEvidence.speaksForItsWay).
    var shapesStart: Bool {
        graphics != nil || arguments != nil || !(dllOverrides ?? [:]).isEmpty || !(registry ?? []).isEmpty
            || !(winetricks ?? []).isEmpty || windowsVersion != nil || avx == false || !(fileEdits ?? []).isEmpty
            || !(iniSettings ?? []).isEmpty
    }

    /// DLL → load order as Wine writes it ("native,builtin", "" = disabled), for the game's programs.
    var dllOverrides: [String: String]?
    var registry: [RegistryEntry]?
    /// Windows version the game's programs see ("win7", …); the rest of the prefix keeps its own.
    var windowsVersion: String?
    /// winetricks verbs installed into the prefix before the first start.
    var winetricks: [String]?
    /// false: MetalFX upscaling misbehaves in this game, so "Automatic" leaves it off.
    var metalFX: Bool?
    /// Frame limit "Automatic" uses for this game instead of the display-based one.
    var frameLimit: Int?
    /// Vulkan games: samplers per shader stage reported to the game. MoltenVK says 16, which
    /// stops some games at start; Metal's argument buffers hold more.
    var vulkanSamplers: Int?
    /// The game's Windows version runs better than its Mac one (old OpenGL ports, say), so
    /// "Automatic" keeps to Windows even though Steam has a 64-bit Mac version.
    var preferWindows: Bool?
    /// Save folders for games Steam Cloud doesn't know the folders of (SaveTransfer).
    var saves: [SaveRule]?
    /// Anti-cheat that stops the game's Windows version on a Mac ("BattlEye", …), from
    /// AreWeAntiCheatYet; an empty list (a Mac profile) means it runs after all.
    var antiCheat: [String]?
    /// Anti-cheat that only stops online play on a Mac (Easy Anti-Cheat, BattlEye: Proton runs them
    /// through their Linux module): it blocks games that have nothing else.
    var antiCheatOnline: [String]?
    /// true: the game runs on a Mac and brings a cheat protection of its own, so no tool attaches to its
    /// process – the game test takes no `sample` of it (GameTest.handsOff). The player's account is at stake
    /// (the user, 14.11.2026). Overwatch.
    var ownAntiCheat: Bool?
    /// Its game id on GeForce Now, NVIDIA's cloud gaming, where such a game can be streamed instead.
    var geforceNow: String?
    /// Why the game doesn't start on a Mac yet, in plain English (the German is in Strings.swift);
    /// Nightforge is working on it. Unlike anti-cheat it doesn't rule the game out for good, so
    /// loading and starting it stay possible, only not as the big button.
    var notYet: String?
    /// false: the game crashes when Rosetta advertises AVX/AVX2, so it starts without.
    var avx: Bool?
    /// Changes to the game's own settings files before it starts, for settings that crash it on a
    /// Mac: in `path` (relative to the game folder) `find` becomes `replace`.
    var fileEdits: [FileEdit]?
    /// Values for the game's own .ini files, set before every start (Unreal deletes a user
    /// Engine.ini it didn't write itself when it quits).
    var iniSettings: [IniSetting]?
    /// true: the game sees the screen's full Retina resolution instead of half of it. Wine sets that
    /// for a whole session, so Steam starts afresh when it changes from one game to the next.
    var retina: Bool?
    /// true: the game's DLSS was seen working on D3DMetal, through MetalFX (D3DM_ENABLE_METALFX), so with
    /// MetalFX on it gets Retina mode as well (GameOptions.retina). A game's DLSS library alone isn't
    /// enough: Control greys DLSS out on D3DMetal ("requires an NVIDIA RTX GPU", 3.11.2026), and at
    /// the full Retina resolution without it ran below 20 FPS.
    var dlss: Bool?
    /// Where the game keeps the resolution it starts in, so it's fitted to the screen it plays on
    /// (GameResolution), as Unity's and Unreal's are without a profile.
    var resolution: SavedResolution?
    /// The program to start instead of the store's, relative to the game folder (GameProgram):
    /// Epic's and GOG's games, which Nightforge starts itself. Steam picks its own.
    var executable: String?
    /// Wine's and CrossOver's own switches the game starts with ({"WINE_SIMULATE_WRITECOPY": "1"}),
    /// only those GameEnvironment allows; anything else in the list is dropped.
    var environment: [String: String]?
    /// false: Unity's configuration window before the game asks something that matters here, so
    /// Nightforge leaves "Play!" to the player (UnityDialog).
    var skipUnityDialog: Bool?
    /// true: the game hangs at its start without CX_APPLEGPTK_LIBD3DSHARED_PATH (Engine.environment),
    /// whatever it draws with. That names Apple's libd3dshared.dylib, which comes with D3DMetal, so
    /// without D3DMetal set up its start asks first (D3DMetalSupply.needed). Overwatch, 7.11.
    var needsRosettaLibrary: Bool?
    /// Where in the game its full screen is set to a borderless window, by language ({"de": …, "en": …}): said on the
    /// curtain when its own full screen hides its picture (LibraryModel.fullScreenWords). Overwatch, 15.11.2026 – about
    /// every second start in exclusive full screen. It changes nothing about the game or its files.
    var fullscreenHint: [String: String]?

    /// The hint in the player's language, else the English one.
    func fullscreenHint(german: Bool) -> String? {
        guard let fullscreenHint else { return nil }
        return (german ? fullscreenHint["de"] : nil) ?? fullscreenHint["en"]
    }

    /// false: the game runs without msync. Wine's whole session has it or doesn't, so Steam starts
    /// afresh when it changes from one game to the next. Everything else keeps it (Engine.msyncWanted).
    var msync: Bool?

    /// true: D3DMetal 4 may run this game, where the player imported it from Apple's toolkit themselves
    /// (D3DMetalVersions): Nightforge never hands out a beta. Without an import it starts on 3.0 as every game does.
    /// Its Metal 4 backend goes off for one game with "D3DM_MTL4": "0" in `environment`.
    var d3dmetal4: Bool?

    /// {"root": "WinAppDataLocal", "path": "2K Games/Mafia II/Saves/videoconfig.cfg",
    ///  "fields": {"width": 2, "height": 3, "fullscreen": 4}} – a line of values separated by spaces,
    /// counted from 0; or for an .ini file {"section": "Video", "keys": {"width": "ResX", …}}.
    struct SavedResolution: Decodable, Equatable {
        /// A Windows root as in `saves`; nil, the game folder.
        var root: String?
        let path: String
        var fields: Fields?
        var section: String?
        var keys: Keys?
        /// The full-screen value's settings that mean "on"; "1" when not given. Without a
        /// full-screen value the game counts as full screen.
        var fullscreenOn: [String]?

        struct Fields: Decodable, Equatable {
            let width: Int
            let height: Int
            var fullscreen: Int?
        }

        struct Keys: Decodable, Equatable {
            let width: String
            let height: String
            var fullscreen: String?
        }
    }

    struct FileEdit: Decodable, Equatable {
        let path: String
        let find: String
        let replace: String
        /// Where `path` starts: a Windows root as in `saves` ("WinAppDataLocal", …); nil, the game folder.
        var root: String?
        /// A starting value: applied a single time, so what the player picks in the game afterwards stays.
        var once: Bool?
    }

    /// {"root": "WinAppDataLocal", "path": "Voyage/Saved/Config/Windows/Engine.ini",
    ///  "section": "SystemSettings", "values": {"r.Nanite": "0"}}
    /// "root": "GameInstall" is the game's own folder. With "once": true the values are starting values
    /// (StartingValues): written a single time, before the game's first start with Nightforge, and never over what
    /// a player chose. Nightforge up to 0.3.7 doesn't know "once" and sets such an entry at every start – except in
    /// the game's folder, which it passes over: so "once" goes with "GameInstall" only (scripts/build-profiles.py).
    struct IniSetting: Decodable, Equatable {
        let root: String
        let path: String
        let section: String
        let values: [String: String]
        var once: Bool?
        /// What the game itself writes for some of the keys. A file that is there already gets the starting values
        /// only while each of these still stands; without this list such a file is never touched.
        var untouched: [String: String]?
        /// The Mac the starting values are meant for. A smaller one keeps what the game picks – unless the profile has a step
        /// for it: several `once` entries for one file and section are steps, the largest Mac first, and the first that fits
        /// is the one (StartingValues.step(among:)). Nightforge 0.4.0 looks at the first one only.
        var mac: MacNeeds?
        /// true: nobody has measured these values on such a Mac; they are worked out from a larger one's. Said in the log.
        var estimated: Bool?
        /// Not before the first start but after a session that was too slow (SlowPlay), and then a single time as well:
        /// what the profile knows to help. Needs `untouched`: only values the player never changed are replaced. Several for
        /// one file are steps: each starts from what the one before wrote, and only another slow session brings the next.
        var whenSlow: Bool?

        /// Each one that is named has to be met; one the Mac doesn't tell counts as not met.
        struct MacNeeds: Decodable, Equatable {
            /// Apple's generation: 5 for M5, M5 Pro and M5 Max.
            var chip: Int?
            var gpuCores: Int?
            var memoryGB: Int?
            /// The most pixels the screen may have as the game sees it (1920×1080: 2073600). A level holds at the
            /// size it was measured at and at smaller ones; a larger screen keeps what the game picks.
            var maxScreenPixels: Int?
        }
    }

    struct RegistryEntry: Decodable, Equatable {
        let key: String
        let name: String?
        let type: String?
        let value: String?
    }

    private enum CodingKeys: String, CodingKey {
        case source, note
        case name, graphics, arguments, dllOverrides, registry, windowsVersion, winetricks, metalFX, frameLimit
        case vulkanSamplers, preferWindows, saves, antiCheat, antiCheatOnline, geforceNow, notYet, avx, fileEdits
        case iniSettings, retina, dlss, resolution, executable, environment, skipUnityDialog, msync
        case needsRosettaLibrary, ownAntiCheat, fullscreenHint, d3dmetal4
    }

    /// {"root": "WinAppDataRoaming", "path": "7DaysToDie/Saves", "pattern": "*", "recursive": true, "mac": "MacAppSupport"}
    private struct SaveFolder: Decodable {
        let root: String
        let path: String
        var pattern: String?
        var recursive: Bool?
        let mac: String
        var macPath: String?
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try? container.decodeIfPresent(String.self, forKey: .name)
        source = try? container.decodeIfPresent(String.self, forKey: .source)
        note = try? container.decodeIfPresent(String.self, forKey: .note)
        // An unknown layer from a newer list just means "no preference" here.
        graphics = (try? container.decodeIfPresent(String.self, forKey: .graphics)).flatMap { $0.flatMap(GraphicsLayer.init(rawValue:)) }
        arguments = (try? container.decodeIfPresent([String].self, forKey: .arguments)).flatMap(GameProfile.allowedArguments)
        dllOverrides = (try? container.decodeIfPresent([String: String].self, forKey: .dllOverrides)).flatMap(GameProfile.allowedOverrides)
        registry = try? container.decodeIfPresent([RegistryEntry].self, forKey: .registry)
        windowsVersion = try? container.decodeIfPresent(String.self, forKey: .windowsVersion)
        winetricks = try? container.decodeIfPresent([String].self, forKey: .winetricks)
        metalFX = try? container.decodeIfPresent(Bool.self, forKey: .metalFX)
        // Within what a game can use: a frame limit from 0 (none, as in GameOptions) to 240, samplers
        // from 1 to 128 (the Vulkan layer reads the number unsigned: a negative one would be billions).
        // Below that it's no preference.
        frameLimit = (try? container.decodeIfPresent(Int.self, forKey: .frameLimit)).flatMap { $0 < 0 ? nil : min($0, 240) }
        vulkanSamplers = (try? container.decodeIfPresent(Int.self, forKey: .vulkanSamplers)).flatMap { $0 < 1 ? nil : min($0, 128) }
        preferWindows = try? container.decodeIfPresent(Bool.self, forKey: .preferWindows)
        saves = (try? container.decodeIfPresent([SaveFolder].self, forKey: .saves))?.map {
            SaveRule(root: $0.root, path: $0.path, pattern: $0.pattern ?? "*", recursive: $0.recursive ?? true,
                     macRoot: $0.mac, macAddPath: $0.macPath ?? "")
        }
        antiCheat = try? container.decodeIfPresent([String].self, forKey: .antiCheat)
        antiCheatOnline = try? container.decodeIfPresent([String].self, forKey: .antiCheatOnline)
        ownAntiCheat = try? container.decodeIfPresent(Bool.self, forKey: .ownAntiCheat)
        fullscreenHint = try? container.decodeIfPresent([String: String].self, forKey: .fullscreenHint)
        geforceNow = try? container.decodeIfPresent(String.self, forKey: .geforceNow)
        // An empty reason is none.
        notYet = (try? container.decodeIfPresent(String.self, forKey: .notYet)).flatMap { $0.isEmpty ? nil : $0 }
        avx = try? container.decodeIfPresent(Bool.self, forKey: .avx)
        fileEdits = try? container.decodeIfPresent([FileEdit].self, forKey: .fileEdits)
        iniSettings = try? container.decodeIfPresent([IniSetting].self, forKey: .iniSettings)
        retina = try? container.decodeIfPresent(Bool.self, forKey: .retina)
        dlss = try? container.decodeIfPresent(Bool.self, forKey: .dlss)
        resolution = try? container.decodeIfPresent(SavedResolution.self, forKey: .resolution)
        executable = (try? container.decodeIfPresent(String.self, forKey: .executable)).flatMap { $0.isEmpty ? nil : $0 }
        environment = (try? container.decodeIfPresent([String: String].self, forKey: .environment))
            .map { GameEnvironment.sanitized($0) }.flatMap { $0.isEmpty ? nil : $0 }
        skipUnityDialog = try? container.decodeIfPresent(Bool.self, forKey: .skipUnityDialog)
        needsRosettaLibrary = try? container.decodeIfPresent(Bool.self, forKey: .needsRosettaLibrary)
        msync = try? container.decodeIfPresent(Bool.self, forKey: .msync)
        d3dmetal4 = try? container.decodeIfPresent(Bool.self, forKey: .d3dmetal4)
    }

    // MARK: What a list may ask for at a start
    // DLL overrides and arguments go from a stranger's repository to every player's game start, so
    // only plain ones count, as scripts/build-profiles.py lets them through (Audit M1): a list signed
    // without its CI meets the same rules here.

    /// Load orders as Wine writes them (build-profiles.py, OVERRIDE_ORDERS).
    static let overrideOrders: Set<String> = ["", "native", "builtin", "native,builtin", "builtin,native"]
    /// Wine's own core, which no game's override may touch (CORE_DLLS).
    static let coreDLLs: Set<String> = ["ntdll", "kernel32", "kernelbase", "user32", "gdi32", "win32u", "advapi32", "sechost",
                                        "ucrtbase", "msvcrt", "ole32", "combase", "rpcrt4", "winemac.drv", "wow64", "wow64win", "wow64cpu"]
    static let maxDLLOverrides = 32
    static let maxArguments = 16

    /// A DLL by its bare name, lowercase ("*" in front: wherever it loads from, as Wine writes it),
    /// with one of the orders above, never Wine's core (dll_override_allowed).
    static func isAllowedOverride(_ name: String, order: String) -> Bool {
        let bare = name.hasPrefix("*") ? String(name.dropFirst()) : name
        func plain(_ c: Unicode.Scalar) -> Bool { ("a"..."z").contains(c) || ("0"..."9").contains(c) || c == "_" }
        guard let first = bare.unicodeScalars.first, plain(first), bare.unicodeScalars.count <= 64,
              bare.unicodeScalars.allSatisfy({ plain($0) || $0 == "." || $0 == "-" }), !bare.contains(".."),
              overrideOrders.contains(order)
        else { return false }
        return !coreDLLs.contains(bare.hasSuffix(".dll") ? String(bare.dropLast(4)) : bare)
    }

    /// An option ("-dx11", "+r_renderAPI", "/dx11", "-vomstyle=layer") or its value ("1", "glide_fix.conf"):
    /// no space, quote or control character, no drive, no home, no path from the root, also behind an
    /// "="; a relative path may go one folder up, where a game in a bin folder keeps its data
    /// ("--bundle-dir ../bundle") (argument_allowed).
    static func isAllowedArgument(_ argument: String) -> Bool {
        guard (1...64).contains(argument.unicodeScalars.count), argument.unicodeScalars.allSatisfy({
            ("a"..."z").contains($0) || ("A"..."Z").contains($0) || ("0"..."9").contains($0) || "_.=+/-".unicodeScalars.contains($0)
        }) else { return false }
        for value in argument.split(separator: "=", omittingEmptySubsequences: false) {
            let parts = value.split(separator: "/", omittingEmptySubsequences: false)
            if value.hasPrefix("//") || value.hasPrefix("/") && parts.count > 2 || parts.dropFirst().contains("..") { return false }
        }
        return true
    }

    /// The overrides that pass; none at all from a list with more than the build ever makes.
    static func allowedOverrides(_ overrides: [String: String]) -> [String: String]? {
        let allowed = overrides.filter { isAllowedOverride($0.key, order: $0.value) }
        return allowed.isEmpty || allowed.count > maxDLLOverrides ? nil : allowed
    }

    /// The arguments, all of them or none: an option without its value would start the game wrongly.
    static func allowedArguments(_ arguments: [String]) -> [String]? {
        arguments.count <= maxArguments && arguments.allSatisfy(isAllowedArgument) ? arguments : nil
    }
}

/// A game that doesn't start on a Mac because its anti-cheat needs Windows itself: Wine can't
/// run it, and getting around it would get the player banned.
struct AntiCheatBlock: Hashable {
    let antiCheat: [String]
    /// Its GeForce Now game id, when it can be streamed there instead.
    let geforceNow: String?
    /// The anti-cheat only stops online play, so this blocks only games that are online only.
    var onlineOnly = false
    /// Not for good: why it doesn't start on a Mac yet (`GameProfile.notYet`; `antiCheat` is empty then).
    /// Downloading and starting stay possible, GeForce Now is what the big button offers.
    var notYet: String?
    /// Epic sells the game but another launcher (Ubisoft Connect, EA app) runs it: Nightforge can't start that
    /// (`OtherLauncher`; `antiCheat` is empty then).
    var otherLauncher: OtherLauncher?
    /// From the game's own files, for a game no list knows (AntiCheatWay.fileBlock): a list's word takes its place.
    var fromFiles = false

    /// GeForce Now's deep link to the game's page, where it can be played
    /// (NVIDIA GeForce NOW SDK, doc/GfnSdk-Deep-Linking.md).
    var geforceNowURL: URL? {
        guard let geforceNow else { return nil }
        var link = URLComponents(string: "https://play.geforcenow.com/games")
        link?.queryItems = [
            URLQueryItem(name: "game-id", value: geforceNow),
            URLQueryItem(name: "utm_source", value: "nightforge"),
            URLQueryItem(name: "utm_campaign", value: "library"),
        ]
        return link?.url
    }
}

private struct ProfileDocument: Decodable {
    let formatVersion: Int
    let games: [String: Lenient]
    /// What others ran games with on a Mac, by Steam app ID (Highball's database). A report, not a profile.
    var reported: [String: ReportedWay]?
    /// Every game AreWeAntiCheatYet lists, whatever it says (Steam app IDs, "epic.<namespace>"); from 0.4 on.
    var antiCheatListed: [String]?

    struct ReportedWay: Decodable {
        let graphics: String
    }

    /// One odd entry shouldn't cost every other game its profile.
    struct Lenient: Decodable {
        let profile: GameProfile?
        init(from decoder: Decoder) throws { profile = try? GameProfile(from: decoder) }
    }
}

/// Keeps the profile list current: the online copy (`NightforgeProfilesURL`) once per app run,
/// else the last one fetched, else the copy bundled with the app. The bundled copy wins over the
/// other two when it was built later ("generated"): a local build or an update can bring profiles
/// the online list doesn't have yet. The online copy counts only with the maintainer's signature
/// (`Signature`) and is kept with it; a cached copy without one is passed over.
actor ProfileStore {
    static let shared = ProfileStore()
    static let supportedFormat = 1

    private let remoteURL: URL?
    private var cachedURL: URL { Engine.supportDir.appendingPathComponent("profiles.json") }
    private let bundledURL: URL?
    private let keys: [String]
    private var profiles: [Int: GameProfile]?
    /// Epic games' entries ("epic.<namespace>" in the list), by catalog namespace.
    private var epicProfiles: [String: GameProfile] = [:]
    /// GOG games' entries ("gog.<product ID>" in the list), by product ID.
    private var gogProfiles: [String: GameProfile] = [:]
    /// The layer others ran a game with on a Mac, by Steam app ID.
    private var reported: [Int: SourceHint] = [:]
    /// The way rules the list brings (`wayRules`, profiles/way-rules.json); nil for a list from before them.
    private var listedWayRules: WayRules?
    /// The games AreWeAntiCheatYet lists (`antiCheatListed`); nil for a list from before the index.
    private var antiCheatListed: Set<String>?
    private let appWayRules: WayRules?
    /// The file detection rules the list brings (`fileDetection`); nil for a list from before them or one that can't be read.
    private var listedFileDetection: FileDetection?
    private let appFileDetection: FileDetection?
    private var refreshed = false

    /// `bundledURL`: the copy that comes with the app, `remoteURL` the online one, `keys` the public
    /// keys its signature must come from; a test hands in its own.
    /// `appWayRules`: the way rules the app brings (Contents/Resources/way-rules.json).
    init(bundledURL: URL? = Bundle.main.url(forResource: "profiles", withExtension: "json"),
         remoteURL: URL? = (Bundle.main.object(forInfoDictionaryKey: "NightforgeProfilesURL") as? String)
             .flatMap { $0.isEmpty ? nil : URL(string: $0) },
         keys: [String] = SigningKeys.trusted, appWayRules: WayRules? = WayRules.inApp,
         appFileDetection: FileDetection? = FileDetection.inApp) {
        self.bundledURL = bundledURL
        self.remoteURL = remoteURL
        self.keys = keys
        self.appWayRules = appWayRules
        self.appFileDetection = appFileDetection
    }

    /// The anti-cheat and launcher rules in use: the newer of the list's and the app's own (FileDetection.pick), else nil.
    func fileDetection() async -> FileDetection? {
        if !refreshed { await refresh() }
        loadLocalIfNeeded()
        return FileDetection.pick(list: listedFileDetection, app: appFileDetection)
    }

    /// The way rules in use (WayRules.pick): the list's or the app's own, whichever changed last, else the built-in ones.
    func wayRules() async -> WayRules {
        if !refreshed { await refresh() }
        loadLocalIfNeeded()
        return WayRules.pick(list: listedWayRules, app: appWayRules)
    }

    func profile(for appID: Int) async -> GameProfile? {
        if !refreshed { await refresh() }
        loadLocalIfNeeded()
        return profiles?[appID]
    }

    /// The profile a game starts with, from any store: Steam's by app ID, GOG's by product ID (the
    /// Steam version's profile, for the GOG versions profiles/mac.json names), Epic's by catalog
    /// namespace ("epic.<namespace>", from the library Nightforge keeps; the entries AreWeAntiCheatYet
    /// brings only say what blocks a game).
    func profile(for game: GameID) async -> GameProfile? {
        if let appID = game.steamAppID { return await profile(for: appID) }
        let epicNamespace = game.provider == .epic ? EpicStore.namespace(of: game.id) : nil
        guard game.provider == .gog || epicNamespace != nil else { return nil }
        if !refreshed { await refresh() }
        loadLocalIfNeeded()
        return epicNamespace.map { epicProfiles[$0] } ?? gogProfiles[game.id]
    }

    /// Whether AreWeAntiCheatYet lists the game at all, by its Steam app ID (an Epic or GOG copy by its Steam twin's) or its
    /// Epic namespace: then the lists know its anti-cheat, and its files block nothing (AntiCheatWay.listsKnow). Nil for a
    /// list from before the index: it can't say.
    func antiCheatListed(steamAppID: Int?, epicNamespace: String?) async -> Bool? {
        if !refreshed { await refresh() }
        loadLocalIfNeeded()
        return antiCheatListed.map { listed in
            steamAppID.map { listed.contains(String($0)) } == true || epicNamespace.map { listed.contains("epic." + $0) } == true
        }
    }

    /// The layer others ran the game with on a Mac (`reported` in the list), by its Steam app ID: an
    /// Epic or GOG copy by the same game on Steam's.
    func reportedWay(steamAppID: Int?) async -> SourceHint? {
        guard let steamAppID else { return nil }
        if !refreshed { await refresh() }
        loadLocalIfNeeded()
        return reported[steamAppID]
    }

    /// All of these from the list at hand, without waiting for the online copy.
    func knownReports() -> [Int: SourceHint] {
        loadLocalIfNeeded()
        return reported
    }

    /// Every game's profile from the list at hand, without waiting for the online copy (like
    /// `preferWindows`): for working out how well games run.
    func knownProfiles() -> [Int: GameProfile] {
        loadLocalIfNeeded()
        return profiles ?? [:]
    }

    /// What the profiles say about the games, from the lists at hand, without waiting: for the one migration
    /// that runs before the library shows. `withoutMetalFX` holds the games (`GameID.key`) whose profile rules
    /// MetalFX out, `frameLimits` the ones with a limit of their own. Steam's, GOG's and Epic's: an Epic
    /// profile goes by a catalog namespace, resolved here through the installed library's games.
    nonisolated func migrationFacts() -> (withoutMetalFX: Set<String>, frameLimits: [String: Int]) {
        let lists = [bundledURL.flatMap { try? Data(contentsOf: $0) },
                     Signature.signedContents(of: Engine.supportDir.appendingPathComponent("profiles.json"), keys: keys)]
        var without: Set<String> = []
        var limits: [String: Int] = [:]
        for data in lists.compactMap({ $0 }) {
            guard let document = try? JSONDecoder().decode(ProfileDocument.self, from: data),
                  document.formatVersion <= Self.supportedFormat else { continue }
            for (key, value) in document.games {
                guard let profile = value.profile else { continue }
                var gameKeys: [String] = []
                if let appID = Int(key) { gameKeys = [GameID.steam(appID).key] }
                if key.hasPrefix("gog.") { gameKeys = [key] }
                if key.hasPrefix("epic.") {
                    gameKeys = EpicStore.appNames(ofNamespace: String(key.dropFirst("epic.".count))).map { GameID.epic($0).key }
                }
                for gameKey in gameKeys {
                    if profile.metalFX == false { without.insert(gameKey) }
                    if let limit = profile.frameLimit { limits[gameKey] = limit }
                }
            }
        }
        return (without, limits)
    }

    /// Games whose profile keeps them on the Windows version, from the list at hand: the library
    /// scan doesn't wait for the online copy, the next scan picks it up.
    func preferWindows() -> Set<Int> {
        loadLocalIfNeeded()
        return Set((profiles ?? [:]).filter { $0.value.preferWindows == true }.keys)
    }

    /// Games whose anti-cheat stops them on a Mac, from the list at hand (like `preferWindows`), and the app's own
    /// (`blockedDespiteVAC`) where the list says nothing of them.
    func antiCheatBlocks() -> [Int: AntiCheatBlock] {
        loadLocalIfNeeded()
        let profiles = profiles ?? [:]
        return Self.withBuiltInBlocks(profiles.compactMapValues(Self.block(of:)), profiles: profiles)
    }

    /// Steam games whose VAC counts as an anti-cheat after all, by app ID: the same set as BLOCKED_DESPITE_VAC in
    /// scripts/build-profiles.py (tests/test_build_profiles.py compares). Counter-Strike 2 starts under Wine, but players
    /// can't join a server (decision of 12.12.2026: marked like the other blocked games). The signed list of 5.12.2026
    /// came before the set and doesn't block it; until a list does, the app does it itself, so the game is one with an
    /// anti-cheat everywhere – its page, NextStart.handsOff, WayRules.locked, StartRecipe.ahead.
    static let blockedDespiteVAC: Set<Int> = [730]

    /// `blocks` with one for every game of `blockedDespiteVAC` the list doesn't block, as the list writes it
    /// ("antiCheat": ["VAC"]) with the profile's GeForce Now id. The list's own word about a game goes first.
    static func withBuiltInBlocks(_ blocks: [Int: AntiCheatBlock], profiles: [Int: GameProfile]) -> [Int: AntiCheatBlock] {
        var blocks = blocks
        for appID in blockedDespiteVAC where blocks[appID] == nil {
            blocks[appID] = AntiCheatBlock(antiCheat: ["VAC"], geforceNow: profiles[appID]?.geforceNow)
        }
        return blocks
    }

    /// Name and GeForce Now id of every profile that has one, from the list at hand (`GeforceNowTitles`).
    func geforceNowTitles() -> [(name: String, geforceNow: String)] {
        loadLocalIfNeeded()
        return (profiles ?? [:]).values.compactMap { profile in
            guard let name = profile.name, let id = profile.geforceNow, !id.isEmpty else { return nil }
            return (name, id)
        }
    }

    /// Epic games whose anti-cheat stops them on a Mac, by catalog namespace (like `antiCheatBlocks`).
    func epicAntiCheatBlocks() -> [String: AntiCheatBlock] {
        loadLocalIfNeeded()
        return epicProfiles.compactMapValues(Self.block(of:))
    }

    /// What stops a game on a Mac, as its profile says. "notYet" is the profile's own word about the
    /// game (a Mac profile, tested), so it comes before what AreWeAntiCheatYet lists.
    static func block(of profile: GameProfile) -> AntiCheatBlock? {
        if let reason = profile.notYet {
            return AntiCheatBlock(antiCheat: [], geforceNow: profile.geforceNow, notYet: reason)
        }
        if let antiCheat = profile.antiCheat, !antiCheat.isEmpty {
            return AntiCheatBlock(antiCheat: antiCheat, geforceNow: profile.geforceNow)
        }
        if let antiCheat = profile.antiCheatOnline, !antiCheat.isEmpty {
            return AntiCheatBlock(antiCheat: antiCheat, geforceNow: profile.geforceNow, onlineOnly: true)
        }
        return nil
    }

    private func loadLocalIfNeeded() {
        guard profiles == nil else { return }
        let cached = Signature.signedContents(of: cachedURL, keys: keys)
        let bundled = bundledURL.flatMap { try? Data(contentsOf: $0) }
        // The newer one first; the other still serves when it can't be read.
        let lists = cached.map { SignedLists.isOlder($0, than: bundled) } == true ? [bundled, cached] : [cached, bundled]
        for data in lists.compactMap({ $0 }) where use(data) { return }
    }

    /// Makes `data` the list at hand; false when it isn't one this Nightforge reads.
    private func use(_ data: Data) -> Bool {
        guard let decoded = decode(data) else { return false }
        profiles = decoded
        epicProfiles = Self.decodeEpic(data)
        gogProfiles = Self.decodeGOG(data)
        reported = Self.decodeReported(data)
        listedWayRules = WayRules.inProfileList(data)
        antiCheatListed = Self.decodeAntiCheatListed(data)
        listedFileDetection = FileDetection.inProfileList(data)
        let rules = FileDetection.pick(list: listedFileDetection, app: appFileDetection)
        GameLog.note(FileDetection.sourceNote(rules, listed: listedFileDetection))
        // The look before a start (GameAnalysis.hasAntiCheatFiles) has no way to ask a store: it takes `FileDetection.current`.
        if self === ProfileStore.shared { FileDetection.setListed(listedFileDetection) }
        return true
    }

    /// Fetches the online list; keeps what's there when offline, when the list isn't signed, when
    /// it's too new for this Nightforge, or when it's older than the bundled one or the one kept.
    func refresh() async {
        refreshed = true
        guard let remoteURL else { return }
        switch await Signature.fetch(remoteURL, keys: keys) {
        case .signed(let data, let signature):
            SignedLists.note(SignedLists.profiles, refused: false)
            // Older than the list kept: an earlier one put back (said in Settings › About). Older than the
            // app's own is just an app newer than main's list.
            let older = SignedLists.isOlder(data, than: Signature.signedContents(of: cachedURL, keys: keys))
            SignedLists.note(SignedLists.profiles, older: older)
            // By the same rule as the kept one (SignedLists.isOlder): an own list from the future doesn't count (review B).
            guard !older, !SignedLists.isOlder(data, than: bundledURL.flatMap { try? Data(contentsOf: $0) }), use(data) else { return }
            try? FileManager.default.createDirectory(at: Engine.supportDir, withIntermediateDirectories: true)
            try? data.write(to: cachedURL, options: .atomic)
            try? signature.write(to: Signature.file(for: cachedURL), options: .atomic)
        case .refused:
            SignedLists.note(SignedLists.profiles, refused: true)
        case .unavailable:
            break
        }
    }

    static func decodeReported(_ data: Data) -> [Int: SourceHint] {
        guard let document = try? JSONDecoder().decode(ProfileDocument.self, from: data),
              document.formatVersion <= supportedFormat
        else { return [:] }
        var ways: [Int: SourceHint] = [:]
        for (key, way) in document.reported ?? [:] {
            guard let appID = Int(key), let layer = GraphicsLayer(rawValue: way.graphics) else { continue }
            ways[appID] = SourceHint(graphics: layer, source: "highball")
        }
        return ways
    }

    /// AreWeAntiCheatYet's games in the list (`antiCheatListed`); nil when the list has no such index.
    static func decodeAntiCheatListed(_ data: Data) -> Set<String>? {
        guard let document = try? JSONDecoder().decode(ProfileDocument.self, from: data),
              document.formatVersion <= supportedFormat
        else { return nil }
        return document.antiCheatListed.map(Set.init)
    }

    /// The entries keyed "epic.<namespace>" (older Nightforge versions skip them: not a number).
    static func decodeEpic(_ data: Data) -> [String: GameProfile] { decodeStore(data, prefix: "epic.") }

    /// The entries keyed "gog.<product ID>", by product ID.
    static func decodeGOG(_ data: Data) -> [String: GameProfile] { decodeStore(data, prefix: "gog.") }

    private static func decodeStore(_ data: Data, prefix: String) -> [String: GameProfile] {
        guard let document = try? JSONDecoder().decode(ProfileDocument.self, from: data),
              document.formatVersion <= supportedFormat
        else { return [:] }
        return Dictionary(uniqueKeysWithValues: document.games.compactMap { key, value in
            guard key.hasPrefix(prefix), let profile = value.profile else { return nil }
            return (String(key.dropFirst(prefix.count)), profile)
        })
    }

    private func decode(_ data: Data) -> [Int: GameProfile]? {
        guard let document = try? JSONDecoder().decode(ProfileDocument.self, from: data),
              document.formatVersion <= Self.supportedFormat
        else { return nil }
        return Dictionary(uniqueKeysWithValues: document.games.compactMap { key, value in
            guard let appID = Int(key), let profile = value.profile else { return nil }
            return (appID, profile)
        })
    }
}
