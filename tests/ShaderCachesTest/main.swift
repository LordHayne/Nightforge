// Checks which shader caches are cleared and that nothing else goes: tests/ShaderCachesTest/run.sh
import Foundation

@main
struct ShaderCachesTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func write(_ url: URL, bytes: Int = 4096) {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data(repeating: 7, count: bytes).write(to: url)
    }

    static func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }

    /// What a start would do with a profile's starting values for a game without a settings file yet, asked as Launcher asks.
    static func startingValues(_ game: GameID, _ defaults: UserDefaults) -> StartingValues.Step {
        StartingValues.step(for: GameProfile.IniSetting(root: "GameInstall", path: "settings.ini", section: "Settings", values: ["PresetQuality": "High"], once: true),
                            file: nil, fileThere: false, done: false, playedBefore: !LaunchPhase.seenSignatures(game, defaults: defaults).isEmpty,
                            mac: StartingValues.Mac(chip: 5, gpuCores: 16, memoryGB: 24), screenPixels: nil, frameLimit: 60)
    }

    /// After "Clear shaders" (30.12.2026): the caches are gone, so the next start builds again and says so. But the games have
    /// been played: up to then the starts were forgotten as well, and starting values could go over the player's own settings.
    static func clearedGamesCountAsPlayed(_ defaults: UserDefaults, clearAgain: () -> Void) {
        let dxmt = "dxmt|dxmt@0.80", d3dMetal = "d3dmetal|d3dmetal@3.0"
        for game in [GameID.steam(550), .steam(570)] {
            let seen = LaunchPhase.seenSignatures(game, defaults: defaults)
            check(seen == [LaunchPhase.startedOnce], "\(game.key): what stays is that it was played: \(seen)")
            check([dxmt, d3dMetal].allSatisfy { LaunchPhase.isFirstStart(game, signature: $0, defaults: defaults) }, "\(game.key): the next start says again that it prepares shaders, on every way")
            check(startingValues(game, defaults) == .leave(.playedBefore), "\(game.key): no starting values over what the player set")
        }
        check(LaunchPhase.seenSignatures(.steam(730), defaults: defaults).isEmpty, "a game never started doesn't count as played")
        if case .write = startingValues(.steam(730), defaults) {} else { check(false, "and still gets its starting values") }

        LaunchPhase.recordStart(.steam(570), signature: d3dMetal, defaults: defaults)
        check(!LaunchPhase.isFirstStart(.steam(570), signature: d3dMetal, defaults: defaults), "once started again its shaders are there")
        check(LaunchPhase.isFirstStart(.steam(570), signature: dxmt, defaults: defaults), "on that way only")
        clearAgain()
        clearAgain()
        check([GameID.steam(550), .steam(570)].allSatisfy { LaunchPhase.seenSignatures($0, defaults: defaults) == [LaunchPhase.startedOnce] }, "clearing again and again changes nothing about it")
    }

    static func main() {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("shader-caches-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let steamapps = root.appendingPathComponent("Steam/steamapps", isDirectory: true)
        let external = root.appendingPathComponent("T7/SteamLibrary/steamapps", isDirectory: true)
        let dxmt = root.appendingPathComponent("Caches/Nightforge/dxmt", isDirectory: true)
        let mesa = root.appendingPathComponent("Caches/Nightforge/mesa", isDirectory: true)
        let dxvk = root.appendingPathComponent("Caches/Nightforge/dxvk", isDirectory: true)
        let userCache = root.appendingPathComponent("C", isDirectory: true)

        // Caches …
        write(steamapps.appendingPathComponent("shadercache/550/DXVK_state_cache/left4dead2.dxvk-cache"))
        write(external.appendingPathComponent("shadercache/1623730/fozpipelinesv6/steamapp_pipeline_cache.foz"))
        write(dxmt.appendingPathComponent("ab/cd.bin"))
        write(mesa.appendingPathComponent("mesa_shader_cache_db/kosmickrisp/index"))
        write(dxvk.appendingPathComponent("left4dead2.dxvk-cache"))
        write(userCache.appendingPathComponent("io.github.lordhayne.nightforge.game/com.apple.metal/16777235_339/functions.data"))
        write(userCache.appendingPathComponent("org.winehq.wine/com.apple.gpuarchiver/archive.bin"))
        write(userCache.appendingPathComponent("dxmt/Overwatch.exe/com.apple.metal/16777235_339/functions.data"))
        // … and what must stay.
        let game = steamapps.appendingPathComponent("common/Left 4 Dead 2/left4dead2.exe")
        let manifest = steamapps.appendingPathComponent("appmanifest_550.acf")
        let appUICache = userCache.appendingPathComponent("io.github.lordhayne.nightforge/com.apple.metal/ui.data")
        let otherApp = userCache.appendingPathComponent("com.apple.Safari/com.apple.metal/x.data")
        for file in [game, manifest, appUICache, otherApp] { write(file) }

        let folders = ShaderCaches.folders(steamapps: [steamapps, external, root.appendingPathComponent("gone/steamapps")],
                                           dxmt: dxmt, mesa: mesa, dxvk: dxvk, userCache: userCache)
        check(folders.count == 8, "the eight cache folders that are there, nothing for a missing library: \(folders.map(\.lastPathComponent))")
        check(ShaderCaches.size(folders) >= 8 * 4096, "their size: \(ShaderCaches.size(folders))")

        let defaults = TestDefaults.suite("shaders")
        // One start as remembered before 15.11.2026, one on two ways; 730 was never started.
        defaults.set("winecx|dxmt", forKey: "shaders.steam.550")
        defaults.set(["dxmt|dxmt@0.80", "d3dmetal|d3dmetal@3.0"], forKey: "shaders.steam.570")
        defaults.set(true, forKey: "library.hidden")
        let freed = ShaderCaches.clear(folders, defaults: defaults)

        check(freed >= 8 * 4096, "freed what was there: \(freed)")
        check(ShaderCaches.size(folders) == 0, "the caches are empty")
        check(folders.allSatisfy(exists), "the folders themselves stay for whoever writes there next")
        check([game, manifest, appUICache, otherApp].allSatisfy(exists), "games, manifests, Nightforge's own UI cache and other apps stay")
        check(defaults.bool(forKey: "library.hidden"), "other settings stay")
        clearedGamesCountAsPlayed(defaults) { ShaderCaches.clear(folders, defaults: defaults) }

        // MARK: Early translation
        let programs = { (names: [String]) in names.map { URL(fileURLWithPath: "/Games/X/\($0)") } }
        let early = TestDefaults.suite("early-translation")
        check(ShaderCaches.translatesEarly(programs: programs(["AbzuGame-Win64-Shipping.exe"]), antiCheat: false, defaults: early), "on without any setting")
        check(ShaderCaches.translatesEarly(programs: [], antiCheat: false, defaults: early), "also when no program was found")
        for name in ["Overwatch.exe", "OVERWATCH.EXE", "overwatch.exe"] {
            check(!ShaderCaches.translatesEarly(programs: programs(["Launcher.exe", name]), antiCheat: false, defaults: early), "off for \(name)")
        }
        check(ShaderCaches.translatesEarly(programs: programs(["NotOverwatch.exe"]), antiCheat: false, defaults: early), "only the program of that name")
        early.set(false, forKey: ShaderCaches.earlyTranslationKey)
        check(!ShaderCaches.translatesEarly(programs: programs(["Game.exe"]), antiCheat: false, defaults: early), "the hidden setting turns it off")
        early.set(true, forKey: ShaderCaches.earlyTranslationKey)
        check(ShaderCaches.translatesEarly(programs: programs(["Game.exe"]), antiCheat: false, defaults: early), "and on again")

        // MARK: Releasing the shader IR
        let ir = TestDefaults.suite("release-ir")
        for name in ["Overwatch.exe", "OVERWATCH.EXE"] {
            check(ShaderCaches.releasesShaderIR(programs: programs(["Launcher.exe", name]), defaults: ir), "on for \(name)")
        }
        check(!ShaderCaches.releasesShaderIR(programs: programs(["Game.exe"]), defaults: ir), "off for other games")
        check(!ShaderCaches.releasesShaderIR(programs: [], defaults: ir), "and when no program was found")
        check(!ShaderCaches.releasesShaderIR(programs: programs(["NotOverwatch.exe"]), defaults: ir), "only the program of that name")
        ir.set(true, forKey: ShaderCaches.releaseIRKey)
        check(ShaderCaches.releasesShaderIR(programs: programs(["OxyRail.exe"]), defaults: ir), "the test switch turns it on for any game")
        ir.set(false, forKey: ShaderCaches.releaseIRKey)
        check(!ShaderCaches.releasesShaderIR(programs: programs(["Overwatch.exe"]), defaults: ir), "and off even for Overwatch")

        // MARK: Anti-cheat
        early.removeObject(forKey: ShaderCaches.earlyTranslationKey)
        check(!ShaderCaches.translatesEarly(programs: programs(["Game.exe"]), antiCheat: true, defaults: early), "off with anti-cheat, even without a setting")
        func profile(_ json: String) -> GameProfile? { try? JSONDecoder().decode(GameProfile.self, from: Data(json.utf8)) }
        let plainGame = root.appendingPathComponent("Games/Plain", isDirectory: true)
        write(plainGame.appendingPathComponent("Game.exe"))
        check(!ShaderCaches.hasAntiCheat(profile: nil, block: nil, installDir: plainGame), "no profile and no anti-cheat files: none")
        check(!ShaderCaches.hasAntiCheat(profile: nil, block: nil, installDir: root.appendingPathComponent("Games/Gone")), "a folder that isn't there: none, no trouble")
        check(profile("{}") != nil && !ShaderCaches.hasAntiCheat(profile: profile("{}"), block: nil, installDir: plainGame), "a profile without the fields: none")
        check(ShaderCaches.hasAntiCheat(profile: profile(#"{"antiCheat":["BattlEye"]}"#), block: nil, installDir: plainGame), "antiCheat in the profile")
        check(ShaderCaches.hasAntiCheat(profile: profile(#"{"antiCheatOnline":["Easy Anti-Cheat"]}"#), block: nil, installDir: plainGame), "antiCheatOnline in the profile")
        check(ShaderCaches.hasAntiCheat(profile: profile(#"{"antiCheat":[]}"#), block: nil, installDir: plainGame), "an empty list still means there is anti-cheat")
        check(ShaderCaches.hasAntiCheat(profile: nil, block: AntiCheatBlock(antiCheat: ["EAC"], geforceNow: nil), installDir: plainGame), "what a store's list says")
        for (folder, marker) in [("Eac", "EasyAntiCheat/settings.json"), ("Be", "bin/BattlEye/BEClient_x64.dll")] {
            let game = root.appendingPathComponent("Games/\(folder)", isDirectory: true)
            write(game.appendingPathComponent(marker))
            check(ShaderCaches.hasAntiCheat(profile: nil, block: nil, installDir: game), "no profile, but \(marker) in the folder")
        }

        // MARK: Upper limit
        let shared = root.appendingPathComponent("limit/dxmt", isDirectory: true)
        let limitDefaults = TestDefaults.suite("translation-limit")
        limitDefaults.set(["dxmt|dxmt@0.80"], forKey: "shaders.steam.550")
        limitDefaults.set(["dxmt|dxmt@0.80", "d3dmetal|d3dmetal@3.0"], forKey: "shaders.steam.570")
        limitDefaults.set(true, forKey: "library.hidden")
        let database = shared.appendingPathComponent("shaders_320.db"), journal = shared.appendingPathComponent("shaders_320.db-wal")
        let lock = shared.appendingPathComponent("shaders_320.db-lock"), other = shared.appendingPathComponent("pipelines/recipe.json")
        write(database, bytes: 600); write(journal, bytes: 300); write(lock, bytes: 0); write(other, bytes: 5000)
        check(ShaderCaches.limitTranslations(in: shared, limit: 1000, defaults: limitDefaults) == 0, "under the limit nothing goes")
        check([database, journal, lock].allSatisfy(exists), "and the files stay")
        check(LaunchPhase.seenSignatures(.steam(550), defaults: limitDefaults) == ["dxmt|dxmt@0.80"], "as does what the app remembers")
        write(journal, bytes: 500)
        check(ShaderCaches.limitTranslations(in: shared, limit: 1000, defaults: limitDefaults) == 1100, "over the limit, journal counted: all of it")
        check(![database, journal, lock].contains(where: exists), "the file, its journal and its lock go together")
        check(exists(other), "anything else in the folder stays")
        check(LaunchPhase.isFirstStart(.steam(550), signature: "dxmt|dxmt@0.80", defaults: limitDefaults), "the next start says again that it prepares shaders")
        check(startingValues(.steam(550), limitDefaults) == .leave(.playedBefore), "and the game still counts as played: \(LaunchPhase.seenSignatures(.steam(550), defaults: limitDefaults))")
        check(LaunchPhase.seenSignatures(.steam(570), defaults: limitDefaults) == ["d3dmetal|d3dmetal@3.0"], "D3DMetal's cache stayed, so does its start")
        check(limitDefaults.bool(forKey: "library.hidden"), "other settings stay")
        check(ShaderCaches.limitTranslations(in: root.appendingPathComponent("nowhere"), limit: 0, defaults: limitDefaults) == 0, "no folder, nothing to do")
        // The real limit, without writing gigabytes: a sparse file.
        write(database, bytes: 0)
        let sparse = try? FileHandle(forWritingTo: database)
        try? sparse?.truncate(atOffset: UInt64(ShaderCaches.translationLimit))
        try? sparse?.close()
        check(ShaderCaches.limitTranslations(in: shared, defaults: limitDefaults) == 0 && exists(database), "exactly 4 GB is still allowed")
        write(journal, bytes: 1)
        check(ShaderCaches.limitTranslations(in: shared, defaults: limitDefaults) == ShaderCaches.translationLimit + 1, "one byte more isn't")

        // MARK: DXVK's state cache, one place for every game (30.11.2026)
        let stateCache = Engine.gameEnvironment["DXVK_STATE_CACHE_PATH"]
        check(stateCache == "Z:" + Engine.dxvkStateCache.path, "Steam and every game get DXVK's place as Windows opens it: \(stateCache ?? "none")")
        check(Engine.dxvkStateCache.path.hasSuffix("/Library/Caches/Nightforge/dxvk"), "in Nightforge's caches, beside DXMT's: \(Engine.dxvkStateCache.path)")
        check(Engine.windowsPath(URL(fileURLWithPath: "/Users/a b/Library/Caches/Nightforge/dxvk")) == "Z:/Users/a b/Library/Caches/Nightforge/dxvk",
              "through Z:, forward slashes, spaces as they are")
        check(ShaderCaches.folders(steamapps: [], dxmt: dxmt, mesa: mesa, dxvk: dxvk, userCache: nil).contains(dxvk), "\"Clear shaders\" reaches it")
        // The places of the engines stay as they are between starts: nothing in them comes from the game or the start.
        check(Engine.gameEnvironment["DXMT_SHADER_CACHE_PATH"] == Engine.shaderCache.path, "DXMT's translations in their one place")

        d3dMetalCachesPerVersion(root.appendingPathComponent("d3dm-cache", isDirectory: true))
        print(failures == 0 ? "✓ ShaderCaches" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }

    /// D3DMetal 3.0 and 4.0b3 clear each other's cache in d3dm (Wukong, 29.11.2026): d3dm follows the version.
    static func d3dMetalCachesPerVersion(_ userCache: URL) {
        let fm = FileManager.default
        let link = userCache.appendingPathComponent("d3dm")
        let wukong = "b1-Win64-Shipping.exe/shaders.cache/MTLGPUFamilyApple10_0/stage_cache.bin"
        func target() -> String? { try? fm.destinationOfSymbolicLink(atPath: link.path) }

        check(!D3DMetalCaches.select(version: "3.0", userCache: nil), "outside the app: no cache folder, nothing done")
        check(!D3DMetalCaches.select(version: nil, userCache: userCache) && !exists(userCache), "no D3DMetal: nothing made")
        check(D3DMetalCaches.appUserCache == nil, "a test never gets the Mac's real cache folder")

        // What D3DMetal 3.0 wrote before Nightforge kept caches per version goes to 3.0.
        write(link.appendingPathComponent(wukong))
        check(D3DMetalCaches.select(version: "4.0b3", previous: "3.0", userCache: userCache), "the plain folder becomes the link")
        check(target() == "nightforge-d3dm/4.0b3", "d3dm leads to 4.0b3's: \(target() ?? "no link")")
        check(exists(userCache.appendingPathComponent("nightforge-d3dm/3.0/" + wukong)), "Wukong's 3.0 cache stays 3.0's")
        check(!exists(link.appendingPathComponent(wukong)), "4.0b3 starts without it, so doesn't clear it")

        // 4.0b3 writes its own, then 3.0 comes back: both stay.
        write(link.appendingPathComponent(wukong), bytes: 8192)
        check(D3DMetalCaches.select(version: "3.0", userCache: userCache) && target() == "nightforge-d3dm/3.0", "back to 3.0")
        check(exists(link.appendingPathComponent(wukong)) && exists(userCache.appendingPathComponent("nightforge-d3dm/4.0b3/" + wukong)),
              "3.0 finds its cache, 4.0b3's waits for it")
        check(D3DMetalCaches.select(version: "3.0", userCache: userCache) && target() == "nightforge-d3dm/3.0", "the same again: as it was")
        let left = (try? fm.contentsOfDirectory(atPath: userCache.path)) ?? []
        check(Set(left) == ["d3dm", "nightforge-d3dm"], "no staged link left behind: \(left)")

        // "Clear shaders" empties the versions; the next start has its folder again.
        let folders = ShaderCaches.folders(steamapps: [], dxmt: userCache.appendingPathComponent("none"),
                                           mesa: userCache.appendingPathComponent("none"),
                                           dxvk: userCache.appendingPathComponent("none"), userCache: userCache)
        check(folders.map(\.lastPathComponent) == ["nightforge-d3dm"], "Clear shaders reaches D3DMetal's caches: \(folders)")
        ShaderCaches.clear(folders, defaults: TestDefaults.suite("d3dm-clear"))
        check(!exists(userCache.appendingPathComponent("nightforge-d3dm/3.0")), "cleared")
        check(D3DMetalCaches.select(version: "3.0", userCache: userCache) && exists(link), "the next start makes 3.0's folder again")

        // A d3dm link of someone else's stays.
        let other = userCache.appendingPathComponent("other", isDirectory: true)
        try? fm.removeItem(at: link)
        try? fm.createDirectory(at: other, withIntermediateDirectories: true)
        try? fm.createSymbolicLink(atPath: link.path, withDestinationPath: other.path)
        check(!D3DMetalCaches.select(version: "4.0b3", userCache: userCache) && target() == other.path, "someone else's link stays")
        check(!D3DMetalCaches.isOwnLink(userCache: userCache), "and isn't taken for Nightforge's")
        check(D3DMetalCaches.folderName("../x") == ".._x" && D3DMetalCaches.folderName("..") == nil && D3DMetalCaches.folderName("4.0b3") == "4.0b3",
              "a version is one folder name")

        // Whether a game's cache is there for the shaders line: this version's, one of its programs, with shaders in it.
        let programs = ["launcher.exe", "b1-Win64-Shipping.exe"]
        func holds(_ version: String?, _ programs: [String]) -> Bool {
            D3DMetalCaches.kept(version: version, programs: programs, macOS: .init(majorVersion: 27, minorVersion: 3, patchVersion: 0),
                                userCache: userCache) == .usable
        }
        let stages = userCache.appendingPathComponent("nightforge-d3dm/3.0/" + wukong)
        write(stages, bytes: D3DMetalCaches.emptyCacheFile)
        check(!holds("3.0", programs), "the size D3DMetal lays a new cache out in is no shader yet")
        write(stages, bytes: D3DMetalCaches.emptyCacheFile + 1)
        check(holds("3.0", programs), "Wukong's cache is there")
        check(!holds("4.0b3", ["other.exe"]) && !holds("3.0", ["other.exe"]) && !holds("3.0", []), "not another program's")
        check(!holds("5.0", programs) && !holds(nil, programs), "not another version's, none without a version")
        check(D3DMetalCaches.kept(version: "3.0", programs: programs, userCache: nil) == .none, "none outside the app")

        // After a macOS update D3DMetal throws the cache away; its version.bin says which macOS it was built on.
        func kept(_ programs: [String], minor: Int = 3) -> D3DMetalCaches.Kept {
            D3DMetalCaches.kept(version: "3.0", programs: programs, macOS: .init(majorVersion: 27, minorVersion: minor, patchVersion: 0), userCache: userCache)
        }
        func names(_ macOS: String, _ stages: URL) {
            var bytes = Data([0x03, 0, 0, 0, 0x18])
            bytes.append(Data("air64-apple-macosx\(macOS)".utf8))
            bytes.append(Data([0, 0x31]))
            try? bytes.write(to: stages.deletingLastPathComponent().appendingPathComponent("version.bin"))
        }
        names("27.3.0", stages)
        check(kept(programs) == .usable, "built on this macOS")
        check(kept(programs, minor: 4) == .otherMacOS, "after the update to 27.4")
        names("27.2.1", stages)
        check(kept(programs) == .otherMacOS, "built on 27.2.1, this is 27.3")
        let launcher = userCache.appendingPathComponent("nightforge-d3dm/3.0/" + wukong.replacingOccurrences(of: "b1-Win64-Shipping.exe", with: "launcher.exe"))
        write(launcher, bytes: D3DMetalCaches.emptyCacheFile + 1)
        names("27.3.0", launcher)
        check(launcher != stages && kept(programs) == .usable, "one that is usable is enough")
        write(launcher, bytes: D3DMetalCaches.emptyCacheFile)
        check(kept(programs) == .otherMacOS, "an empty one isn't")
        check(D3DMetalCaches.macOSNamed(in: Data("air64-apple-macosx27.3".utf8)) == [27, 3, 0], "a version without its last number")
        check(D3DMetalCaches.macOSNamed(in: Data([1, 2, 3])) == nil && D3DMetalCaches.macOSNamed(in: Data("macosx".utf8)) == nil, "a file that names none")
    }
}
