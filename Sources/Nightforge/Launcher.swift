import Foundation

enum AfterLaunch: String, CaseIterable, Identifiable {
    case quit, hide, stay

    var id: String { rawValue }

    var label: String {
        switch self {
        case .quit: return L10n.t("Quit")
        case .hide: return L10n.t("Hide")
        case .stay: return L10n.t("Keep open")
        }
    }
}

enum Prefs {
    enum Keys {
        static let bottlesRoot = "bottlesRoot"
        static let runnerPath = "runnerPath"
        static let afterLaunch = "afterLaunch"
        static let performanceHUD = "performanceHUD"
        static let gameMode = "gameMode"
        static let geforceNowExplained = "geforceNowExplained"
        static let padGlyphs = "padGlyphs"
        /// The player pressed Set Up for the short press of the PS or Xbox button (HomeButtonSetup).
        static let homeButtonAsked = "homeButtonAsked"
        static let parkPointer = "parkPointerOverGames"
        static let keepAwakeMinutes = "keepAwakeMinutes"
        static let padHaptics = "padHaptics"
        static let padPointer = "padPointer"
        static let pointerSpeed = "pointerSpeed"
        /// How many game starts showed the overlay's tip on the loading screen (LaunchTip).
        static let launchTipShown = "launchTipShown"
        static let notifyDownloads = "notifyDownloads"
        static let reduceMotion = "reduceMotion"
        static let largerText = "largerText"
        static let saveBattery = "saveBattery"
        /// The small tour after the first start (TourState): owed, done, or never asked.
        static let tour = "tour.state"
        static let backgroundUpdates = "backgroundUpdates"
    }

    /// Epic's and GOG's games updated while Nightforge is open (BackgroundUpdates). Off until the player turns it on.
    static var backgroundUpdates: Bool {
        UserDefaults.standard.bool(forKey: Keys.backgroundUpdates)
    }

    /// On battery, games are capped at 30 FPS to last longer. Off by default: the player chooses it.
    static var saveBattery: Bool {
        UserDefaults.standard.bool(forKey: Keys.saveBattery)
    }

    /// "Reduce motion": "on" or "off" once changed in Settings, else whatever macOS says.
    static func reduceMotion(system: Bool, stored: String) -> Bool {
        switch stored {
        case "on": return true
        case "off": return false
        default: return system
        }
    }

    /// A macOS notification when a download finishes while Nightforge isn't in front. On by default.
    static var notifyDownloads: Bool {
        UserDefaults.standard.object(forKey: Keys.notifyDownloads) as? Bool ?? true
    }

    /// The pad as the Mac's pointer where a mouse is needed (PadPointer). On by default.
    static var padPointer: Bool {
        UserDefaults.standard.object(forKey: Keys.padPointer) as? Bool ?? true
    }

    /// The pointer's pace under the pad, a step of PointerSpeed. 0, Nightforge's own, unless the player moved it.
    static var pointerSpeed: Int { PointerSpeed.clamped(UserDefaults.standard.integer(forKey: Keys.pointerSpeed)) }

    /// The pad's motors answering in Nightforge (PadHapticRules). On by default.
    static var padHaptics: Bool {
        UserDefaults.standard.object(forKey: Keys.padHaptics) as? Bool ?? true
    }

    /// How long after the last input Nightforge keeps the Mac awake, plugged in. 0, the default: never (IdleAwake).
    static var keepAwakeMinutes: Int { IdleAwake.minutes(stored: UserDefaults.standard.integer(forKey: Keys.keepAwakeMinutes)) }

    /// The pointer moved out of a game's picture while the pad is used (PointerParking). On by default;
    /// `defaults write io.github.lordhayne.nightforge parkPointerOverGames -bool false` turns it off,
    /// for a game that scrolls when the pointer is at the screen's edge.
    static var parkPointer: Bool {
        UserDefaults.standard.object(forKey: Keys.parkPointer) as? Bool ?? true
    }

    /// Button labels in hints: the connected controller's own, or always Xbox's or PlayStation's.
    static var padGlyphs: PadSymbols.Style {
        PadSymbols.Style(rawValue: UserDefaults.standard.string(forKey: Keys.padGlyphs) ?? "") ?? .automatic
    }

    /// macOS Game Mode for games run by Nightforge's own Steam (see Engine.installGameBundle).
    /// On by default; the switch is there for the rare game whose sound crackles with it.
    static var gameMode: Bool {
        UserDefaults.standard.object(forKey: Keys.gameMode) as? Bool ?? true
    }

    /// FPS display in games run by Nightforge's own Steam (Metal HUD for DXMT, DXVK's for DXVK).
    static var performanceHUD: Bool {
        UserDefaults.standard.bool(forKey: Keys.performanceHUD)
    }

    static var bottlesRoot: URL {
        let stored = UserDefaults.standard.string(forKey: Keys.bottlesRoot) ?? ""
        let path = stored.isEmpty ? LibraryScanner.defaultBottlesRoot().path : (stored as NSString).expandingTildeInPath
        return URL(fileURLWithPath: path, isDirectory: true)
    }

    /// Empty setting = find CrossOver automatically.
    static var runnerPath: String {
        let stored = UserDefaults.standard.string(forKey: Keys.runnerPath) ?? ""
        return stored.isEmpty ? Launcher.detectRunner() : (stored as NSString).expandingTildeInPath
    }

    static var afterLaunch: AfterLaunch {
        // Hidden – behind the game, which no longer hides the app (LibraryModel.stepBack), the same
        // as kept open – Nightforge is back the moment the game ends; quitting frees a little
        // memory and comes back too, a few seconds later.
        if GameTest.active { return .stay }  // the game test starts the next game from it
        return AfterLaunch(rawValue: UserDefaults.standard.string(forKey: Keys.afterLaunch) ?? "") ?? .hide
    }
}

/// Which translation layer runs a game's Direct3D 10/11.
enum GraphicsLayer: String, Codable, CaseIterable, Identifiable {
    /// Nightforge's default (see Engine.defaultGraphics).
    case automatic
    /// DXMT: Direct3D straight to Metal.
    case dxmt
    /// DXVK: Direct3D → Vulkan → MoltenVK → Metal. Under winecx its Direct3D 9 goes to KosmicKrisp
    /// instead, where it gets a device (Engine.vulkanDriver).
    case dxvk
    /// Wine's own Direct3D 9 on OpenGL, for older games DXVK can't run.
    case wined3d
    /// Apple's D3DMetal (Game Porting Toolkit): Direct3D 10–12 to Metal, the way DirectX 12 runs.
    case d3dmetal

    var id: String { rawValue }

    var label: String { self == .automatic ? L10n.t("Automatic") : name }

    /// The label in English, whatever the app's language: a report is read on GitHub.
    var name: String {
        switch self {
        case .automatic: return "Automatic"
        case .dxmt: return "DXMT (Metal)"
        case .dxvk: return "DXVK (Vulkan)"
        case .wined3d: return "WineD3D (OpenGL)"
        case .d3dmetal: return "D3DMetal (Metal)"
        }
    }

    /// For "Automatic (DXMT)".
    var shortLabel: String {
        switch self {
        case .automatic: return L10n.t("Automatic")
        case .dxmt: return "DXMT"
        case .dxvk: return "DXVK"
        case .wined3d: return "WineD3D"
        case .d3dmetal: return "D3DMetal"
        }
    }

    /// DXMT upscales with MetalFX itself; DXVK and games drawing with Vulkan get it from
    /// Nightforge's Vulkan layer; D3DMetal hands a game's DLSS to MetalFX. WineD3D draws through
    /// OpenGL, which MetalFX can't reach.
    var upscales: Bool { self != .wined3d }
}

/// Automatic is Nightforge's own rule (MetalFXRule); on and off override it for one game.
enum Choice: String, Codable, CaseIterable {
    case automatic, on, off
}

/// A game's graphics in one choice. Automatic is what the profile says and Nightforge learns; the
/// next three fix the frame limit and MetalFX (decided 27.10.); Custom is what the expert options say.
enum GraphicsPreset: String, Codable, CaseIterable, Identifiable {
    case automatic
    /// Fixed: MetalFX and an even share of the display's rate (60 FPS on 120 Hz).
    case balanced
    /// MetalFX without a frame limit.
    case fastest
    /// The safest layer first (LaunchHealth.ladder), no MetalFX, 60 FPS.
    case compatible
    case custom

    var id: String { rawValue }

    /// The two stellungen of the first level (menu rebuild 0.4, ENTWURF-MENUES variant 1); Custom comes
    /// from changing an expert option. Balanced is gone: `GameOptionsStore.migrateBalanced` turns a saved one
    /// into Automatic or Custom, and it decodes (and resolves) as before should one slip through.
    static let choices: [GraphicsPreset] = [.automatic, .fastest]

    /// Behind "Advanced" in the options, and for "doesn't start?" and "Welcome back".
    static let advancedChoices: [GraphicsPreset] = [.compatible]

    /// What "Most compatible" holds a game to.
    static let compatibleLimit = 60

    var label: String {
        switch self {
        case .automatic: return MenuNames.stellungA
        case .balanced: return L10n.t("Balanced")
        case .fastest: return MenuNames.stellungB
        case .compatible: return MenuNames.verträglich
        case .custom: return L10n.t("Custom")
        }
    }

    var help: String {
        switch self {
        case .automatic: return L10n.t("Fits graphics and frame rate to the game and your display.")
        case .balanced: return L10n.t("MetalFX sharpness where the game can use it, and an even frame rate that fits your display (60 FPS on a 120 Hz screen).")
        case .fastest: return L10n.t("The highest frame rate, without a limit. For shooters and fast games.")
        case .compatible: return L10n.t("The safest graphics, but slower: no MetalFX, 60 FPS. For games that crash or show a black screen.")
        case .custom: return L10n.t("Custom: your own choice under “Advanced”.")
        }
    }
}

struct GameOptions: Codable, Equatable {
    /// The graphics in one choice. `graphics`, `frameLimit` and `upscaling` count for Custom; with
    /// any other preset they stay automatic and the preset decides (`resolved`).
    var preset = GraphicsPreset.automatic
    var metalHUD = false
    var extraArgs = ""
    var graphics = GraphicsLayer.automatic
    /// Frames per second the game is held to: nil = automatic, 0 = no limit.
    var frameLimit: Int?
    /// MetalFX spatial upscaling of the game's picture (DXMT, DXVK and Vulkan).
    var upscaling = Choice.automatic
    /// HDR for games that draw through Vulkan (themselves or via DXVK); off, since under Wine it
    /// mostly looks washed out (wrapper/nightforge-vulkan-layer.c).
    var hdr = false
    /// Mac or Windows version, for games Steam has both of (VersionChoice).
    var version = GameVersion.automatic
    /// The program to start instead of the store's, relative to the game folder; "" = automatic
    /// (GameProgram). Epic's and GOG's games only: Steam picks its own.
    var program = ""
    /// D3DMetal 4 for this game, where the player imported it (D3DMetalVersions): automatic is what its profile says
    /// (`GameProfile.d3dmetal4`), on and off the player's own word. Not part of any preset.
    var d3dMetal4 = Choice.automatic

    static let frameLimits = [0, 30, 40, 60, 120]

    init() {}

    private enum CodingKeys: String, CodingKey {
        case preset, metalHUD, extraArgs, graphics, fps, metalFX, hdr, version, program, d3dMetal4
        // 0.1.4 stored these; their defaults (0, false) meant "untouched", so they read as automatic.
        case frameLimit, upscaling
    }

    // Options saved before a field existed decode with that field's default.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        metalHUD = try c.decodeIfPresent(Bool.self, forKey: .metalHUD) ?? false
        extraArgs = try c.decodeIfPresent(String.self, forKey: .extraArgs) ?? ""
        graphics = try c.decodeIfPresent(GraphicsLayer.self, forKey: .graphics) ?? .automatic
        let legacyLimit = try c.decodeIfPresent(Int.self, forKey: .frameLimit) ?? 0
        frameLimit = try c.decodeIfPresent(Int.self, forKey: .fps) ?? (legacyLimit > 0 ? legacyLimit : nil)
        let legacyUpscaling = try c.decodeIfPresent(Bool.self, forKey: .upscaling) ?? false
        upscaling = try c.decodeIfPresent(Choice.self, forKey: .metalFX) ?? (legacyUpscaling ? .on : .automatic)
        hdr = try c.decodeIfPresent(Bool.self, forKey: .hdr) ?? false
        version = (try? c.decodeIfPresent(GameVersion.self, forKey: .version)) ?? .automatic
        program = (try? c.decodeIfPresent(String.self, forKey: .program)) ?? ""
        d3dMetal4 = (try? c.decodeIfPresent(Choice.self, forKey: .d3dMetal4)) ?? .automatic
        // Before the presets (and a preset from a newer Nightforge): expert options set by hand are Custom.
        preset = (try? c.decodeIfPresent(GraphicsPreset.self, forKey: .preset))
            ?? (graphics == .automatic && frameLimit == nil && upscaling == .automatic ? .automatic : .custom)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(preset, forKey: .preset)
        try c.encode(metalHUD, forKey: .metalHUD)
        try c.encode(extraArgs, forKey: .extraArgs)
        try c.encode(graphics, forKey: .graphics)
        try c.encodeIfPresent(frameLimit, forKey: .fps)
        try c.encode(upscaling, forKey: .metalFX)
        if hdr { try c.encode(hdr, forKey: .hdr) }
        if version != .automatic { try c.encode(version, forKey: .version) }
        if !program.isEmpty { try c.encode(program, forKey: .program) }
        if d3dMetal4 != .automatic { try c.encode(d3dMetal4, forKey: .d3dMetal4) }
    }

    /// What the player newly decided by hand, compared with the options `before`: self-healing then forgets what it learned about it.
    func overrides(_ before: GameOptions) -> (layer: Bool, version: Bool) {
        (graphics != .automatic && graphics != before.graphics, version != before.version)
    }

    /// Whether this game may run on an imported D3DMetal 4: the player's word, else its profile's.
    func allowsD3DMetal4(profile: GameProfile?) -> Bool {
        switch d3dMetal4 {
        case .on: return true
        case .off: return false
        case .automatic: return profile?.d3dmetal4 == true
        }
    }

    /// The frame limit actually used: the game's own choice, or by itself half the
    /// display's refresh rate on fast displays (60 on 120 Hz) and the refresh rate on 60 Hz ones,
    /// so every frame lasts the same number of screen refreshes.
    /// A game profile (profiles/profiles.json) can set its own automatic limit.
    func effectiveFrameLimit(displayRefreshRate: Int, profile: GameProfile? = nil) -> Int {
        if let frameLimit { return Self.fitting(frameLimit, refreshRate: displayRefreshRate, ceiling: profile?.frameLimit) }
        return profile?.frameLimit ?? Self.standardFrameLimit(displayRefreshRate, lowPower: Hardware.current.lowPower)
    }

    /// Half the refresh rate on fast displays (60 on 120 Hz), the refresh rate on 60 Hz ones – the
    /// fixed limit of "Balanced", whatever the power mode.
    static func evenLimit(_ refreshRate: Int) -> Int {
        standardFrameLimit(refreshRate, lowPower: false)
    }

    /// The options a start goes by: Automatic and Custom as stored, the other presets with their
    /// frame limit and MetalFX fixed – so FramePacing doesn't learn against them. Their layer stays
    /// automatic: LaunchHealth tries the ways in the preset's order. A game whose profile rules
    /// MetalFX out goes without (WineD3D can't upscale anyway); a profile's frame limit stands for Balanced.
    func resolved(refreshRate: Int, profile: GameProfile?) -> GameOptions {
        var options = self
        let forbids = profile?.metalFX == false
        let metalFX: Choice = MetalFXRule.balanced(profileForbids: forbids) ? .on : .off
        switch preset {
        case .automatic, .custom:
            return self
        case .balanced:
            options.upscaling = metalFX
            options.frameLimit = profile?.frameLimit ?? Self.evenLimit(refreshRate)
        case .fastest:
            // MetalFX only where it brings frame rate: not on a screen without Retina pixels (MetalFXRule).
            options.upscaling = MetalFXRule.fastest(profileForbids: forbids, retina: Hardware.current.retina) ? .on : .off
            options.frameLimit = 0
        case .compatible:
            options.upscaling = .off
            options.frameLimit = GraphicsPreset.compatibleLimit
        }
        options.graphics = .automatic
        return options
    }

    /// Picks a preset; the expert options go back to automatic, as they count for Custom only.
    mutating func choose(_ preset: GraphicsPreset) {
        self.preset = preset
        graphics = .automatic
        frameLimit = nil
        upscaling = .automatic
    }

    /// Automatic without a profile: an even share of the refresh rate. In Low Power Mode,
    /// with CPU and GPU held back, one share lower (40 instead of 60 on 120 Hz), so frames stay even.
    /// Rounded up: 82 at 165 Hz asks for a hair more than two refreshes a frame, and a screen can only give three – 55 FPS.
    static func standardFrameLimit(_ refreshRate: Int, lowPower: Bool) -> Int {
        guard refreshRate > 0 else { return 0 }
        let rate = wholeRate(refreshRate), refreshes = (rate >= 100 ? 2 : 1) + (lowPower ? 1 : 0)
        return (rate + refreshes - 1) / refreshes
    }

    /// A fixed 60 on a screen it doesn't divide: the next even share above it, 75 at 75 Hz, 100 at 100, 72 at 144 and 83 at
    /// 165. As 60 it would come out as 37.5, 50, 48 and 55 there. Settings go on saying 60. `ceiling`: a limit the game's own
    /// profile sets, which some games need to run right; 60 isn't raised past it.
    static func fitting(_ limit: Int, refreshRate: Int, ceiling: Int? = nil) -> Int {
        let rate = wholeRate(refreshRate)
        guard limit == 60, rate > 60, rate % 60 != 0 else { return limit }
        let share = (rate + rate / 60 - 1) / (rate / 60)
        if let ceiling, ceiling > 0, share > ceiling { return limit }
        return share
    }

    /// The refresh rate a screen means, should macOS ever count 59.94 Hz as 59 (not seen here, a precaution): a limit of 59
    /// on such a screen holds each frame for a second refresh, 30 FPS.
    static func wholeRate(_ refreshRate: Int) -> Int {
        [60, 75, 100, 120, 144, 165, 240].contains(refreshRate + 1) ? refreshRate + 1 : refreshRate
    }

    /// Wine's Retina mode for a start: what the game's profile says, and otherwise on for a game whose DLSS
    /// works on D3DMetal (its profile's `dlss`, and DLSS beside the game) when its MetalFX is on, on a
    /// Retina screen: the game then offers the screen's full
    /// resolution, and its DLSS, which D3DMetal hands to MetalFX, draws below that and scales up. A game
    /// whose DLSS doesn't come up there would draw every pixel of the Retina screen, at a fraction of
    /// its frame rate (Control: under 20 FPS, 3.11.2026), so a DLSS library alone isn't enough.
    func retina(profile: GameProfile?, layer: GraphicsLayer, analysis: GameAnalysis?) -> Bool {
        if let retina = profile?.retina { return retina }
        return layer == .d3dmetal && profile?.dlss == true && analysis?.usesDLSS == true
            && effectiveUpscaling(profile: profile) && Hardware.current.retina
    }

    /// A game profile can rule MetalFX out for games it doesn't suit. Automatic upscales only on a
    /// Retina screen: on a screen without (an external monitor, many TV modes) the upscaled frame
    /// would only be scaled down again, GPU time spent for nothing.
    func effectiveUpscaling(profile: GameProfile? = nil) -> Bool {
        switch upscaling {
        case .on: return true
        case .off: return false
        case .automatic: return MetalFXRule.automatic(profileForbids: profile?.metalFX == false, retina: Hardware.current.retina)
        }
    }
}

enum GameOptionsStore {
    /// Set once the saved "Balanced" choices have been turned into the two stellungen (0.4).
    static let migrationKey = "menuMigration04.done"
    /// How many games the migration touched, for the one-time hint; cleared once shown.
    static let migrationNoticeKey = "menuMigration04.notice"
    /// The untouched saved value, kept under this prefix + the game's key, so nothing is lost.
    static let backupPrefix = "options.legacy04."
    /// The switch "Optimise the picture automatically" (until 0.3.x "Sharp & smooth"), which turned MetalFX and the frame
    /// limit of every Automatic game on or off. Gone with 0.4: Automatic always does both, and one game's options can say
    /// otherwise (Thomas, 24.12.2026). Read once more by the two migrations, then removed.
    static let switchKey = "sharpAndSmooth"

    /// "Balanced" is no choice any more. Where it gave the same result as Automatic (Sharp & smooth on,
    /// a Retina screen) it becomes Automatic; otherwise Custom with what it did: MetalFX on and the even
    /// frame rate (left to the profile and the display while Sharp & smooth is on, fixed while it is off).
    static func migrated(_ options: GameOptions, sharpAndSmooth: Bool, retina: Bool, refreshRate: Int,
                         metalFXAllowed: Bool = true, profileLimit: Int? = nil) -> GameOptions {
        guard options.preset == .balanced else { return options }
        var result = options
        if sharpAndSmooth && retina {
            result.choose(.automatic)
        } else {
            result.preset = .custom
            result.graphics = .automatic
            // A profile that rules MetalFX out held for Balanced too; Automatic is off here and follows the profile.
            result.upscaling = metalFXAllowed ? .on : .automatic
            // Balanced held the profile's own limit, if it had one, before the even one.
            result.frameLimit = sharpAndSmooth ? nil : (profileLimit ?? GameOptions.evenLimit(refreshRate))
        }
        return result
    }

    /// Runs once per Mac, before the library shows: every saved game option set is read, a "Balanced" one
    /// converted (the old value kept under `backupPrefix`), everything else left as it is. Returns how many
    /// games were converted.
    @discardableResult
    static func migrateBalanced(defaults: UserDefaults = .standard, sharpAndSmooth: Bool? = nil,
                                retina: Bool = Hardware.current.retina, refreshRate: Int = 60,
                                facts: () -> (withoutMetalFX: Set<String>, frameLimits: [String: Int]) = { ([], [:]) }) -> Int {
        guard !defaults.bool(forKey: migrationKey) else { return 0 }
        let sharpAndSmooth = sharpAndSmooth ?? (defaults.object(forKey: switchKey) as? Bool ?? true)
        var converted = 0
        let (ruledOut, limits) = facts()  // asked only when there's something to migrate
        for (name, value) in defaults.dictionaryRepresentation() where name.hasPrefix("options.") && !name.hasPrefix(backupPrefix) {
            guard let data = value as? Data, let old = try? JSONDecoder().decode(GameOptions.self, from: data),
                  old.preset == .balanced else { continue }
            let gameKey = String(name.dropFirst("options.".count))
            let new = migrated(old, sharpAndSmooth: sharpAndSmooth, retina: retina, refreshRate: refreshRate,
                               metalFXAllowed: !ruledOut.contains(gameKey), profileLimit: limits[gameKey])
            guard let encoded = try? JSONEncoder().encode(new) else { continue }
            defaults.set(data, forKey: backupPrefix + name.dropFirst("options.".count))
            defaults.set(encoded, forKey: name)
            converted += 1
        }
        defaults.set(true, forKey: migrationKey)
        if converted > 0 { defaults.set(converted, forKey: migrationNoticeKey) }
        return converted
    }

    /// What the removed switch, turned off, gave a game: no MetalFX and no frame limit, wherever they were left to Automatic.
    /// Fastest and Most compatible never went by it.
    static func withSwitchOff(_ options: GameOptions) -> GameOptions {
        guard options.preset == .automatic || options.preset == .custom else { return options }
        var result = options
        result.preset = .custom
        if result.upscaling == .automatic { result.upscaling = .off }
        if result.frameLimit == nil { result.frameLimit = 0 }
        return result
    }

    /// Runs with the first scan that found games. A player who had turned the switch off keeps what it did for the games
    /// they have: each installed one, and each with options of its own, says so itself from now on. A game installed later
    /// starts with Automatic. Returns how many games were changed; nothing at all once the switch is gone.
    @discardableResult
    static func retireSwitch(defaults: UserDefaults = .standard, installed: () -> [GameID]) -> Int {
        guard let stored = defaults.object(forKey: switchKey) else { return 0 }
        guard stored as? Bool == false else {
            defaults.removeObject(forKey: switchKey)
            return 0
        }
        let games = installed()
        guard !games.isEmpty else { return 0 }  // a drive that isn't there yet: the next scan
        let saved = defaults.dictionaryRepresentation().keys.filter { $0.hasPrefix("options.") && !$0.hasPrefix(backupPrefix) }
        var converted = 0
        for name in Set(saved).union(games.map(key)) {
            var old = GameOptions()
            let data = defaults.data(forKey: name)
            if defaults.object(forKey: name) != nil {
                // Something there that can't be read stays as it is.
                guard let data, let read = try? JSONDecoder().decode(GameOptions.self, from: data) else { continue }
                old = read
            }
            let new = withSwitchOff(old)
            guard new != old, let encoded = try? JSONEncoder().encode(new) else { continue }
            let backup = backupPrefix + name.dropFirst("options.".count)
            if let data, defaults.object(forKey: backup) == nil { defaults.set(data, forKey: backup) }
            defaults.set(encoded, forKey: name)
            converted += 1
        }
        defaults.removeObject(forKey: switchKey)
        if converted > 0 { defaults.set(converted, forKey: migrationNoticeKey) }
        return converted
    }

    /// The migration's one-time hint: the sentence to show while it is due, then never again.
    static func takeMigrationNotice(defaults: UserDefaults = .standard) -> String? {
        guard defaults.integer(forKey: migrationNoticeKey) > 0 else { return nil }
        defaults.removeObject(forKey: migrationNoticeKey)
        return L10n.t("Your settings were moved to the new graphics choice.")
    }

    private static func key(_ game: GameID) -> String { "options.\(game.key)" }

    static func load(_ game: GameID) -> GameOptions {
        guard let data = UserDefaults.standard.data(forKey: key(game)),
              let options = try? JSONDecoder().decode(GameOptions.self, from: data)
        else { return GameOptions() }
        return options
    }

    static func save(_ options: GameOptions, for game: GameID) {
        if options == GameOptions() {
            UserDefaults.standard.removeObject(forKey: key(game))
        } else if let data = try? JSONEncoder().encode(options) {
            UserDefaults.standard.set(data, forKey: key(game))
        }
    }

    /// A preset picked outside the options sheet (after a failed start, in "Welcome back").
    static func choose(_ preset: GraphicsPreset, for game: GameID) {
        var options = load(game)
        options.choose(preset)
        save(options, for: game)
    }
}

enum LaunchError: LocalizedError {
    case runnerMissing(String)

    var errorDescription: String? {
        switch self {
        case .runnerMissing(let path):
            return L10n.t("Wine was not found at %@. Install CrossOver or enter the path to your Wine in Settings.", path)
        }
    }
}

/// Follows Steam's console log after a launch request so Nightforge knows whether the game really
/// started, or whether Steam is waiting on a question (licence, first-time setup) in its own window.
/// Steam writes Windows line ends, and "\r\n" is one Character in Swift: lines are split with
/// `isNewline`, never on "\n".
struct LaunchWatcher {
    enum Event {
        case needsConfirmation
        /// Its licence: a question for the player from the first moment, no routine step (SteamLicence).
        case licence
        /// Steam got its answer (or never needed one – it logs routine steps the same way).
        case continued
        case running
        case cancelled
        case failed
    }

    private let log: URL
    private let appID: Int
    private var offset: UInt64
    /// Steam logged the "-applaunch" request, i.e. it's alive and took it.
    private(set) var steamReceivedLaunch = false
    /// steam:// commands Steam turned away because it hadn't finished starting ("not allowed yet").
    private(set) var rejectedCommands = 0
    /// Steam was already waiting on a question for this game before the launch (e.g. an earlier
    /// attempt); the new request just queues behind it.
    private var openQuestion = false
    /// Steam asked this game's licence, in this start or as the question it was still waiting on.
    private(set) var licenceAsked = false
    /// It has moved on from the licence since: the Windows Steam doesn't, after a yes (SteamLicence).
    private(set) var wentOnAfterLicence = false
    /// Steam says so itself: "continues with user response" to the licence. Steam for Mac does.
    private(set) var licenceContinued = false
    /// The step Steam waits on the player for, by Steam's name ("ShowGameArgs", "ShowEula"), from its last
    /// "waiting for user response to …" (SteamQuestion.kind gives it a heading on the curtain).
    private(set) var questionTask: String?
    /// Steam is on the game's install script: the game's own installers, which log nothing here and may
    /// ask the player things (GTA V: Rockstar's launcher, its terms and folder).
    private(set) var runningInstallScript = false

    /// Remembers where the log ends now, so only lines written after the launch count.
    init(steamRoot: URL, appID: Int) {
        log = steamRoot.appendingPathComponent("logs/console_log.txt")
        self.appID = appID
        offset = (try? FileManager.default.attributesOfItem(atPath: log.path)[.size] as? UInt64) ?? 0

        if let handle = try? FileHandle(forReadingFrom: log) {
            try? handle.seek(toOffset: offset > 65_536 ? offset - 65_536 : 0)
            let tail = String(decoding: (try? handle.readToEnd()) ?? Data(), as: UTF8.self)
            try? handle.close()
            let last = tail.split(whereSeparator: \.isNewline).last { $0.contains("GameAction [AppID \(appID),") }
            openQuestion = last?.contains("waiting for user response") ?? false
            if openQuestion, let last { questionTask = SteamQuestion.task(in: last) }
            // Not told apart in `poll`: the Windows Steam leaves this line last after a yes as well.
            licenceAsked = openQuestion && last?.contains("to ShowEula") == true
        }
    }

    /// Newest relevant event since the last call, if any.
    mutating func poll() -> Event? {
        if openQuestion {
            openQuestion = false
            return .needsConfirmation
        }
        guard let handle = try? FileHandle(forReadingFrom: log) else { return nil }
        defer { try? handle.close() }
        let size = (try? handle.seekToEnd()) ?? 0
        if size < offset { offset = 0 }  // Steam started a fresh log
        try? handle.seek(toOffset: offset)
        let read = (try? handle.readToEnd()) ?? Data()
        // Whole lines only: the rest of one being written is read again at the next look.
        guard let lastLine = read.lastIndex(of: 0x0A) else { return nil }
        let data = read[read.startIndex...lastLine]
        offset += UInt64(data.count)

        var event: Event?
        for line in String(decoding: data, as: UTF8.self).split(whereSeparator: \.isNewline) {
            if SteamCommands.isLaunch(line, appID: appID) { steamReceivedLaunch = true }
            if line.contains("ExecuteSteamURL"), line.contains("not allowed yet") {
                rejectedCommands += 1
            }
            guard mentionsApp(line) else { continue }
            if line.contains("GameAction") { steamReceivedLaunch = true }
            if line.contains("GameAction"), line.contains("changed task to") {
                runningInstallScript = line.contains("changed task to RunningInstallScript")
            }
            if licenceAsked, !wentOnAfterLicence, !Self.asksLicence(line), line.contains("GameAction"), line.contains("LaunchApp") {
                wentOnAfterLicence = true
                if event == nil { event = .continued }
            }
            if line.contains("continues with user response \"ShowEula\"") { licenceContinued = true }
            if line.contains("Game process added") || line.contains("changed task to Completed") {
                event = .running
            } else if Self.asksLicence(line) {
                licenceAsked = true
                wentOnAfterLicence = false
                event = .licence
            } else if line.contains("waiting for user response") {
                questionTask = SteamQuestion.task(in: line) ?? questionTask
                event = .needsConfirmation
            } else if line.contains("continues with user response") {
                event = .continued
            } else if line.contains("GameAction"), line.localizedCaseInsensitiveContains("cancel") {
                event = .cancelled
            } else if line.contains("GameAction"), line.localizedCaseInsensitiveContains("failed") {
                event = .failed
            }
        }
        return event
    }

    /// "LaunchApp changed task to ShowEula", and the line after it, "waiting for user response to ShowEula".
    static func asksLicence(_ line: Substring) -> Bool {
        line.contains("changed task to ShowEula") || line.contains("waiting for user response to ShowEula")
    }

    /// "AppID 10" must not match "AppID 1000": the ID has to end there.
    private func mentionsApp(_ line: Substring) -> Bool {
        var rest = line[...]
        while let range = rest.range(of: "AppID \(appID)") {
            let next = rest[range.upperBound...].first
            if next == nil || !next!.isNumber { return true }
            rest = rest[range.upperBound...]
        }
        return false
    }
}

/// Whether the running Steam still takes commands. A "-applaunch" client hands its command to it
/// and ends, and Steam logs "ExecCommandLine" in the same second: on 31.10.2026 the client ran
/// 16:36:10.854–11.077 (the helper's start and end in macOS's log) and console_log has
/// "[16:36:11] ExecCommandLine: … -applaunch 3907790", the same at 16:36:58 and 16:39:11. From
/// about 16:46 that signed-in Steam took none: the clients at 16:52:32, 16:52:44, 17:21:24 and
/// 17:21:37 ended as quickly (so how long the client runs tells nothing), but nothing reached
/// console_log after 16:46:43 – while configstore_log and appinfo_log were still written until
/// 17:09, so quiet logs are no sign either. A request that arrives while Steam is still starting
/// can get lost (LibraryModel resends it); this is for a Steam that was done starting.
enum SteamCommands {
    /// Far more than the second it takes.
    static let answerWithin: TimeInterval = 15

    /// Steam was running, signed in and done starting when the command went out, and hasn't
    /// logged it `sentAgo` seconds later.
    static func hung(steamWasReady: Bool, received: Bool, sentAgo: TimeInterval) -> Bool {
        steamWasReady && !received && sentAgo >= answerWithin
    }

    /// "ExecCommandLine: ""C:\…\steam.exe" … -silent -applaunch 3907790"" – Steam took a start of `appID`;
    /// "… -silent steam://launch/252950/Option1"" for one of the game's own launch options (SteamProgram).
    static func isLaunch(_ line: Substring, appID: Int) -> Bool {
        line.contains("ExecCommandLine") && (line.hasSuffix("-applaunch \(appID)\"") || line.contains("-applaunch \(appID) ")
                                             || line.contains("steam://launch/\(appID)/"))
    }
}

/// Starts a game through the Windows Steam client in its bottle – one process call, nothing kept running.
enum Launcher {
    static let crossOverCandidates = [
        "/Applications/CrossOver.app/Contents/SharedSupport/CrossOver/bin/wine",
        NSHomeDirectory() + "/Applications/CrossOver.app/Contents/SharedSupport/CrossOver/bin/wine",
    ]

    static func detectRunner() -> String {
        crossOverCandidates.first { FileManager.default.isExecutableFile(atPath: $0) } ?? crossOverCandidates[0]
    }

    /// `frameLimit`: what the game is held to (FramePacing.automaticLimit or the player's choice).
    /// `recipe`: what the start is made of (StartRecipe) – its arguments go to the game, its DLL overrides
    /// and Windows version into the prefix. The client it starts: it ends once it has handed the command
    /// to the running Steam, or is that Steam when none ran.
    @discardableResult
    static func launch(_ game: Game, runnerPath: String, options: GameOptions, profile: GameProfile? = nil,
                       frameLimit: Int = 0, recipe: StartRecipe) throws -> DetachedProcess {
        guard FileManager.default.isExecutableFile(atPath: runnerPath) else {
            throw LaunchError.runnerMissing(runnerPath)
        }

        let runner = URL(fileURLWithPath: runnerPath)
        // If Steam isn't running yet, this call starts it, so it needs the same game settings.
        var environment = game.bottle.isBuiltIn
            ? Engine.environment(wine: runner).merging(Engine.steamEnvironment) { _, new in new }
            : CleanEnvironment.inherited
        var arguments: [String] = []
        // This start begins Steam: judged by SteamStartCheck once it really started (review B5).
        var startsSteam = false
        var steamRan: Bool? = true, steamBegins: Engine.SteamBegan?

        if game.bottle.isBuiltIn {
            environment["WINEDLLOVERRIDES"] = Engine.steamDLLOverrides
            environment["WINEDEBUG"] = Engine.wineDebug
            Engine.installWebHelperWrapper()
        } else if runnerPath.contains("CrossOver.app") {
            arguments += ["--bottle", game.bottle.name]
        } else {
            // Plain Wine / Whisky / GPTK: the bottle is the prefix
            environment["WINEPREFIX"] = game.bottle.url.path
        }
        // The program GameProgram picks, as Steam reaches it: its own launch option or the LaunchOptions.
        let layer = options.graphics == .automatic ? (profile?.graphics ?? Engine.defaultGraphics) : options.graphics
        let route = game.bottle.isBuiltIn ? SteamProgram.route(game, layer: layer, options: options, profile: profile) : .standard
        // The launch option the player chose before the start (SteamLaunchChoice), where Nightforge doesn't pick the program.
        let chosen: SteamLaunchChoice.Way? = {
            guard game.bottle.isBuiltIn, route == .standard else { return nil }
            let entries = SteamCatalog.launchEntries(appID: game.appID, steamRoot: game.steamRoot)
            let steered = SteamLaunchChoice.steered(entries, program: options.program, profileExecutable: profile?.executable,
                                                    profileArguments: profile?.arguments ?? [])
            return SteamLaunchChoice.wayForStart(entries, steered: steered,
                                                 remembered: SteamLaunchChoice.remembered(appID: game.appID, steam: .windows))
        }()
        if game.bottle.isBuiltIn {
            ShaderCaches.limitTranslationsBeforeStart()
            D3DMetalCaches.select(version: Engine.deployedD3DMetalVersion(wine: runner))
            Engine.writeGameConfigs(installDir: game.installDir,
                                    frameLimit: frameLimit,
                                    upscaling: options.effectiveUpscaling(profile: profile),
                                    antiCheat: ShaderCaches.hasAntiCheat(profile: profile, block: game.antiCheatBlock, installDir: game.installDir),
                                    vulkanSamplers: profile?.vulkanSamplers, hdr: options.hdr)
            Engine.applyFileEdits(profile?.fileEdits ?? [], installDir: game.installDir, game: game.gameID.key)
            let lighter = Engine.applyIniSettings(
                profile?.iniSettings ?? [], installDir: game.installDir, game: game.gameID.key, name: game.name,
                playedBefore: !LaunchPhase.seenSignatures(game.gameID).isEmpty, slow: SlowPlay.wasSlow(game.gameID), frameLimit: frameLimit,
                screenPixels: GameResolution.mainScreen(retina: Engine.retinaModeForStart).map { $0.width * $0.height })
            if lighter { SlowPlay.answered(game.gameID) }
            // Before regedit: it would join what's left of a session with msync the other way.
            if Engine.steamRunningKnown == false { Engine.applyMsyncMode(runner) }
            Engine.applyGameSettings(options.graphics, profile: profile, installDir: game.installDir, wine: runner, recipe: recipe)
            GameResolution.fit(game, profile: profile, arguments: recipe.arguments + splitArguments(options.extraArgs),
                               retina: Engine.retinaModeForStart, wine: runner)
            // The game's Wine switches come with Steam's environment (Engine.prepareLaunchEnvironment).
            let switches = Engine.launchEnvironment.filter { GameEnvironment.allowed[$0.key] != nil && !$0.value.isEmpty }
            if !switches.isEmpty { GameLog.note("\(game.name) starts with \(GameEnvironment.describe(switches)) through Steam") }
            if Engine.launchEnvironment["CX_LIBVULKAN"]?.isEmpty == false {
                GameLog.note("\(game.name) draws Direct3D 9 on DXVK through the Vulkan loader (engine test, through Steam)")
            }
            SteamProgram.prepare(game, route: route)
            // This call starts Steam when it isn't running: in the Retina mode the game wants, with
            // the Guide button left to Nightforge (SteamGuideButton) and the game's LaunchOptions.
            // Only for a Steam that is known not to run: its files are written here, and Wine's session may end.
            steamRan = Engine.steamRunningKnown
            if steamRan == false {
                Engine.applyRetinaMode(runner)
                steamBegins = Engine.steamBeginsNow()
                SteamGuideButton.turnOff(steamRoot: Engine.steamRoot)
                SteamProgram.apply(steamRoot: Engine.steamRoot)
                SteamLibraries.spellOut(steamRoot: Engine.steamRoot)
                startsSteam = true
            }
        }
        // CrossOver bottles: the game inherits this process's environment. Nightforge's own
        // games get the HUD from the background Steam instead (Prefs.performanceHUD).
        if options.metalHUD && !game.bottle.isBuiltIn {
            environment["MTL_HUD_ENABLED"] = "1"
        }

        arguments += [game.steamExeWindowsPath]
        if game.bottle.isBuiltIn { arguments += Engine.steamArguments }
        var gameArguments: [String] = []
        if game.bottle.isBuiltIn {
            gameArguments += SteamCatalog.antiCheatOffArguments(appID: game.appID, steamRoot: game.steamRoot)
            gameArguments += recipe.arguments  // the profile's for this layer, the way's, the switch past its launcher window
        }
        gameArguments += splitArguments(options.extraArgs)
        // The chosen option by its type would drop these: then Steam's first, as without a choice (SteamLaunchChoice.keepsArguments).
        let kept = SteamLaunchChoice.keepsArguments(chosen, arguments: gameArguments)
        if let dropped = kept.dropped {
            GameLog.note("\(game.name): the launch option the player chose, \(dropped), would start without this start's arguments"
                         + " (\(gameArguments.joined(separator: " "))) – it starts Steam's first, as without a choice")
        }
        let name = { (path: String) in (path.replacingOccurrences(of: "\\", with: "/") as NSString).lastPathComponent }
        let standard = { name(SteamCatalog.launchExecutable(appID: game.appID, steamRoot: game.steamRoot) ?? "") }
        switch route {
        case .standard:
            switch kept.way {
            case .type(let type)?:
                // The chosen launch option by its type: Steam starts it without asking, and passes no arguments.
                arguments += ["-silent", SteamProgram.url(appID: game.appID, type: type)]
                GameLog.note("\(game.name) starts the launch option the player chose, \(type)")
                if let programs = SteamLaunchChoice.otherProgram(type: type, in: SteamCatalog.launchEntries(appID: game.appID, steamRoot: game.steamRoot)) {
                    GameLog.note("\(game.name): the chosen option starts \(programs.chosen), not Steam's first \(programs.first);"
                                 + " the graphics way \(layer.rawValue) was picked for \(programs.first)")
                }
            case .firstWith(let extra)?:
                // The same program as Steam's first option, with the chosen one's arguments after the first's.
                arguments += ["-silent", "-applaunch", String(game.appID)] + extra + gameArguments
                GameLog.note("\(game.name) starts the launch option the player chose: \(standard()) \(extra.joined(separator: " "))")
            case .first?, nil:
                arguments += ["-silent", "-applaunch", String(game.appID)] + gameArguments
            }
        case .option(let type, let executable):
            arguments += ["-silent", SteamProgram.url(appID: game.appID, type: type)]
            GameLog.note("\(game.name) starts Steam's launch option \(type) (\(name(executable))) instead of \(standard())"
                         + (gameArguments.isEmpty ? "" : ", without \(gameArguments.joined(separator: " ")): Steam passes none to it"))
        case .program(let program):
            arguments += ["-silent", "-applaunch", String(game.appID)] + gameArguments
            GameLog.note("\(game.name) starts \(name(program)) on \(layer.rawValue) instead of \(standard()) (LaunchOptions)")
        }

        let program = game.bottle.isBuiltIn ? Engine.loader(for: runner) : runner
        if program != runner { environment["WINELOADER"] = program.path }
        // A CrossOver bottle is CrossOver's Wine, not Nightforge's: no sandbox there.
        let process = try WineSandbox.process(program, arguments, sandboxed: game.bottle.isBuiltIn)
        process.environment = environment
        // A start that begins Steam starts it as Engine.startSteam would (SteamQoS, test switch).
        if startsSteam {
            process.qualityOfService = SteamQoS.forSteam(switchedOn: SteamQoS.switchedOn())
            if process.qualityOfService != nil { GameLog.note("Steam starts as user-initiated work (test switch)") }
        }
        process.standardInput = FileHandle.nullDevice
        // When Steam isn't running yet, this becomes the Steam its games inherit output from.
        let log = game.bottle.isBuiltIn ? GameLog.handleForSteam() : nil
        process.standardOutput = log ?? FileHandle.nullDevice
        process.standardError = log ?? FileHandle.nullDevice
        try RosettaSupport.run(process)
        if startsSteam { Engine.lastSteamStart = (runner, Date()) }
        if let steamBegins { Engine.noteSteamBegan(steamBegins) } else if steamRan == nil { Engine.forgetSteamBegan() }
        // Unity's configuration window, should the game show it (only for Nightforge's own Steam).
        UnityDialog.start(for: game, profile: profile, wine: runner)
        return process
    }

    /// A game from another store (Epic, GOG), started straight with Nightforge's engine: the game's
    /// settings and graphics layer as for Steam's games, the store's parameters, and its output into
    /// the game log. `recipe`: as for `launch`. `environment`: `Engine.directLaunchEnvironment`; `usesD3D9`:
    /// see `directEnvironment`.
    static func launchDirect(_ game: Game, command: StoreLaunchCommand, runnerPath: String, options: GameOptions,
                             profile: GameProfile?, frameLimit: Int, recipe: StartRecipe,
                             environment gameEnvironment: [String: String], usesD3D9: Bool,
                             switchesByFiles: [String: String] = [:]) throws -> DetachedProcess {
        guard FileManager.default.isExecutableFile(atPath: runnerPath) else {
            throw LaunchError.runnerMissing(runnerPath)
        }
        let runner = URL(fileURLWithPath: runnerPath)
        ShaderCaches.limitTranslationsBeforeStart()
        D3DMetalCaches.select(version: Engine.deployedD3DMetalVersion(wine: runner))
        Engine.writeGameConfigs(installDir: game.installDir, frameLimit: frameLimit,
                                upscaling: options.effectiveUpscaling(profile: profile),
                                antiCheat: ShaderCaches.hasAntiCheat(profile: profile, block: game.antiCheatBlock, installDir: game.installDir),
                                vulkanSamplers: profile?.vulkanSamplers, hdr: options.hdr)
        Engine.applyFileEdits(profile?.fileEdits ?? [], installDir: game.installDir, game: game.gameID.key)
        let lighter = Engine.applyIniSettings(
            profile?.iniSettings ?? [], installDir: game.installDir, game: game.gameID.key, name: game.name,
            playedBefore: !LaunchPhase.seenSignatures(game.gameID).isEmpty, slow: SlowPlay.wasSlow(game.gameID), frameLimit: frameLimit,
            screenPixels: GameResolution.mainScreen(retina: Engine.retinaModeApplied).map { $0.width * $0.height })
        if lighter { SlowPlay.answered(game.gameID) }
        Engine.applyGameSettings(options.graphics, profile: profile, installDir: game.installDir, wine: runner, recipe: recipe)
        // It joins the Wine session that runs, or starts one in the Retina mode the prefix has.
        GameResolution.fit(game, profile: profile, arguments: recipe.arguments + splitArguments(options.extraArgs),
                           retina: Engine.retinaModeApplied, wine: runner)

        let layer = options.graphics == .automatic ? (profile?.graphics ?? Engine.defaultGraphics) : options.graphics
        var environment = directEnvironment(game, layer: layer, usesD3D9: usesD3D9, runner: runner, options: options,
                                            profile: profile, environment: gameEnvironment, switchesByFiles: switchesByFiles)
        environment.merge(command.environment) { _, store in store }
        // The store's program, or the one picked for the game (GameProgram). The store's parameters
        // (Epic's sign-in) go to whichever starts; another program runs in its own folder.
        let program = GameProgram.resolve(store: command.executable, installDir: game.installDir, layer: layer,
                                          chosen: options.program, profile: profile?.executable)
        let otherProgram = program.standardizedFileURL.path != command.executable.standardizedFileURL.path
        if otherProgram {
            GameLog.note("\(game.name) starts \(program.lastPathComponent) on \(layer.rawValue) instead of \(command.executable.lastPathComponent)")
        }
        let loader = Engine.loader(for: runner)
        if loader != runner { environment["WINELOADER"] = loader.path }
        let process = try WineSandbox.process(loader, [Engine.windowsPath(of: program)] + command.arguments + recipe.arguments
            + splitArguments(options.extraArgs))
        process.currentDirectoryURL = otherProgram ? program.deletingLastPathComponent() : command.workingDirectory
        process.environment = environment
        process.standardInput = FileHandle.nullDevice
        let log = GameLog.handleForSteam()
        process.standardOutput = log ?? FileHandle.nullDevice
        process.standardError = log ?? FileHandle.nullDevice
        try RosettaSupport.run(process)
        UnityDialog.start(for: game, profile: profile, wine: runner)
        return process
    }

    /// A direct start's environment before the store's own variables: Nightforge's engine, the game's
    /// switches and, with the engine test on, the Vulkan loader for a Direct3D 9 game on DXVK
    /// (Engine.vulkanLoader). `usesD3D9` is from the start's own look at the game's files
    /// (LibraryModel.insight), so a start doesn't read them a second time.
    static func directEnvironment(_ game: Game, layer: GraphicsLayer, usesD3D9: Bool, runner: URL, options: GameOptions,
                                  profile: GameProfile?, environment gameEnvironment: [String: String],
                                  switchesByFiles: [String: String] = [:]) -> [String: String] {
        var environment = Engine.environment(wine: runner).merging(gameEnvironment) { _, game in game }
        // AVX is the game's to say: off for it, though Nightforge's own Wine starts carry it.
        environment["ROSETTA_ADVERTISE_AVX"] = gameEnvironment["ROSETTA_ADVERTISE_AVX"]
        // Setting up the prefix keeps Wine Mono and Gecko out; a game may need them. The Direct3D
        // choice is in the registry (AppDefaults), which an override here would beat.
        environment["WINEDLLOVERRIDES"] = nil
        let switches = GameEnvironment.wanted(for: game.gameID, profile: profile, byFiles: switchesByFiles)
        if !switches.isEmpty {
            environment.merge(switches) { _, game in game }
            GameLog.note("\(game.name) starts with \(GameEnvironment.describe(switches))")
        }
        let vulkan = Engine.vulkanLoaderEnvironment(layer: layer, d3d9: usesD3D9, wine: runner)
        if !vulkan.isEmpty {
            environment.merge(vulkan) { _, loader in loader }
            GameLog.note("\(game.name) draws Direct3D 9 on DXVK through the Vulkan loader (engine test)")
        }
        // With a closer look's channels when this start carries them (Engine.setCloserLook).
        environment["WINEDEBUG"] = Engine.wineDebug
        if options.metalHUD { environment.merge(HUDSwitch.environment(shown: true)) { _, hud in hud } }
        return environment
    }

    /// Splits `-foo "bar baz" -x` into ["-foo", "bar baz", "-x"].
    static func splitArguments(_ text: String) -> [String] {
        var result: [String] = []
        var current = ""
        var inQuotes = false
        for ch in text {
            if ch == "\"" {
                inQuotes.toggle()
            } else if ch.isWhitespace && !inQuotes {
                if !current.isEmpty { result.append(current); current = "" }
            } else {
                current.append(ch)
            }
        }
        if !current.isEmpty { result.append(current) }
        return result
    }
}
