import Foundation

/// The shaders translated for this Mac: Steam's caches in each Windows library (Vulkan pipelines),
/// DXMT's, DXVK's state caches and KosmicKrisp's own, and the Metal caches macOS keeps for games under
/// Wine (D3DMetal, MoltenVK, KosmicKrisp). All of it rebuilds itself – the next start of each game just
/// takes longer. What nobody needs any more goes by itself (ShaderTidy); "Clear shaders" takes all of it.
///
/// Where each engine keeps them, and what may take them (30.11.2026):
/// - D3DMetal: `<DARWIN_USER_CACHE_DIR>/d3dm/<exe>/shaders.cache`, Metal's own cache inside; one folder per
///   D3DMetal version (D3DMetalCaches). D3DMetal clears it itself when its version.bin differs, and that
///   holds the macOS version too ("air64-apple-macosx27.2.1"): after a macOS update every game builds again.
/// - DXMT: its translations in `Engine.shaderCache` (`DXMT_SHADER_CACHE_PATH`, one file per Metal version),
///   Metal's compiled code in `<DARWIN_USER_CACHE_DIR>/dxmt/<exe>/com.apple.metal`. `limitTranslations`
///   clears the file above 4 GB.
/// - DXVK-macOS 1.10.3: its state cache in `Engine.dxvkStateCache` (`DXVK_STATE_CACHE_PATH`); DXVK 3.x keeps
///   none. MoltenVK keeps nothing on disk; Metal caches what it compiles under the loader's bundle ID
///   (`bundleIDs`) – Game Mode on or off is another folder.
/// - KosmicKrisp: `Engine.mesaShaderCache`, once Mesa keeps one (scripts/kosmickrisp/proposed/0003).
/// - WineD3D: nothing of its own; Apple's OpenGL caches under the loader's bundle ID, as MoltenVK.
/// The `<DARWIN_USER_CACHE_DIR>` (/var/folders/…/C) outlasts a restart: d3dm of 21.11. was there after the one on 22.11.2026.
enum ShaderCaches {
    /// Processes whose Metal caches are the games': the Game Mode bundle and Wine's loaders.
    static let bundleIDs = ["io.github.lordhayne.nightforge.game", "org.winehq.wine", "com.codeweavers.CrossOver.wineloader"]
    static let metalFolders = ["com.apple.metal", "com.apple.metalfe", "com.apple.gpuarchiver"]

    /// The Mac's per-user cache folder (`getconf DARWIN_USER_CACHE_DIR`), where Metal keeps its caches.
    static var darwinUserCache: URL? {
        var buffer = [CChar](repeating: 0, count: Int(PATH_MAX))
        guard confstr(_CS_DARWIN_USER_CACHE_DIR, &buffer, buffer.count) > 0 else { return nil }
        return URL(fileURLWithPath: String(cString: buffer), isDirectory: true)
    }

    /// The setting that turns early translation off; there's no switch in the app:
    /// `defaults write io.github.lordhayne.nightforge dxmtEarlyShaders -bool false`.
    static let earlyTranslationKey = "dxmtEarlyShaders"

    /// Programs DXMT doesn't translate early for though no anti-cheat is on record for them. Overwatch:
    /// a change to the graphics layer can look suspicious to it and the player's account is at stake.
    static let noEarlyTranslation: Set<String> = ["overwatch.exe"]

    /// Whether anything says the game has anti-cheat; such a game doesn't translate early (the user,
    /// 8.11.2026: no risk). Its profile, even with an empty list ("it runs after all", but there is
    /// anti-cheat), what the stores' lists say, and for a game without a profile its own folder.
    static func hasAntiCheat(profile: GameProfile?, block: AntiCheatBlock?, installDir: URL) -> Bool {
        profile?.antiCheat != nil || profile?.antiCheatOnline != nil || block != nil
            || GameAnalysis.hasAntiCheatFiles(in: installDir)
    }

    /// Whether DXMT translates a game's shaders as soon as the game creates them, so that the first
    /// round waits less (`d3d11.prepareShaders`, engine/patches/dxmt-0.80-prepare-shaders.patch).
    /// A d3d11.dll from before that patch stores the unknown line in dxmt.conf and never asks for it.
    static func translatesEarly(programs: [URL], antiCheat: Bool, defaults: UserDefaults = .standard) -> Bool {
        !antiCheat && (defaults.object(forKey: earlyTranslationKey) as? Bool ?? true)
            && !programs.contains { noEarlyTranslation.contains($0.lastPathComponent.lowercased()) }
    }

    /// The test switch for DXMT releasing its parsed shaders (`d3d11.releaseShaderIR`,
    /// engine/patches/dxmt-0.80-release-shader-ir.patch). Unset: only the programs in `releasesIR`;
    /// `-bool true`: every game (to try it on one without anti-cheat first); `-bool false`: none.
    static let releaseIRKey = "dxmtReleaseShaderIR"

    /// Programs DXMT drops its parsed shaders for once they're translated. Overwatch creates tens of
    /// thousands, and keeping them all grew its memory to many gigabytes and made the killcams stutter.
    /// Nothing is hooked or written beside the game: the IR just isn't kept in memory.
    static let releasesIR: Set<String> = ["overwatch.exe"]

    /// Whether dxmt.conf asks DXMT to release the shader IR. A d3d11.dll from before the patch never
    /// asks for the line.
    static func releasesShaderIR(programs: [URL], defaults: UserDefaults = .standard) -> Bool {
        if let forced = defaults.object(forKey: releaseIRKey) as? Bool { return forced }
        return programs.contains { releasesIR.contains($0.lastPathComponent.lowercased()) }
    }

    /// Above this the file all games share goes before the next start. Translating early writes every
    /// shader a game creates: Recall's file reached about 1 GB after one short session of Overwatch.
    static let translationLimit: Int64 = 4 * 1024 * 1024 * 1024

    /// Removes DXMT's translations when they've outgrown `limit`, and returns the bytes that went.
    /// A game still running keeps writing to its open file, which is simply gone when it ends.
    @discardableResult
    static func limitTranslations(in folder: URL = Engine.shaderCache, limit: Int64 = translationLimit,
                                  defaults: UserDefaults = .standard) -> Int64 {
        let fm = FileManager.default
        let files = ((try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.lastPathComponent.hasPrefix("shaders_") }
        let bytes = files.reduce(Int64(0)) { $0 + ((try? fm.attributesOfItem(atPath: $1.path))?[.size] as? Int64 ?? 0) }
        guard bytes > limit else { return 0 }
        for file in files { try? fm.removeItem(at: file) }
        LaunchPhase.forgetStarts(layer: .dxmt, defaults: defaults)  // the other layers' caches stay
        return bytes
    }

    /// `limitTranslations` before a game starts, with a line in the game log when it cleared the file.
    static func limitTranslationsBeforeStart() {
        let freed = limitTranslations()
        if freed > 0 { GameLog.note("DXMT's translated shaders had reached \(freed / (1024 * 1024)) MB and were cleared") }
    }

    /// Folders whose contents can go; only the ones there.
    static func folders(steamapps: [URL],
                        dxmt: URL = Engine.shaderCache,
                        mesa: URL = Engine.mesaShaderCache,
                        dxvk: URL = Engine.dxvkStateCache,
                        userCache: URL? = darwinUserCache) -> [URL] {
        var folders = steamapps.map { $0.appendingPathComponent("shadercache", isDirectory: true) } + [dxmt, mesa, dxvk]
        if let userCache {
            for id in bundleIDs {
                folders += metalFolders.map { userCache.appendingPathComponent("\(id)/\($0)", isDirectory: true) }
            }
            // DXMT points Metal's cache to a folder per program, dxmt/<exe>/com.apple.metal
            // (Overwatch's held 25 MB on 7.11.); without it "Clear shaders" left those behind.
            folders.append(userCache.appendingPathComponent("dxmt", isDirectory: true))
            // D3DMetal's own, one folder per version (D3DMetalCaches); emptied, the next start makes its folder again.
            folders.append(userCache.appendingPathComponent(D3DMetalCaches.storeName, isDirectory: true))
        }
        return folders.filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    static func size(_ folders: [URL]) -> Int64 {
        folders.reduce(0) { $0 + LibraryScanner.folderSize($1) }
    }

    /// Empties the folders (they stay, for whoever writes there next) and returns the bytes freed.
    @discardableResult
    static func clear(_ folders: [URL], defaults: UserDefaults = .standard) -> Int64 {
        let fm = FileManager.default
        var freed: Int64 = 0
        for folder in folders {
            for item in (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] {
                let bytes = LibraryScanner.folderSize(item) + fileSize(item)
                if (try? fm.removeItem(at: item)) != nil { freed += bytes }
            }
        }
        forgetPreparedGames(defaults)
        return freed
    }

    /// The next start of each game says again that it prepares shaders (1.1).
    private static func forgetPreparedGames(_ defaults: UserDefaults) {
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("shaders.") {
            defaults.removeObject(forKey: key)
        }
    }

    /// A plain file's size (folderSize counts what's inside folders).
    private static func fileSize(_ url: URL) -> Int64 {
        guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .totalFileAllocatedSizeKey]),
              values.isRegularFile == true else { return 0 }
        return Int64(values.totalFileAllocatedSize ?? 0)
    }
}

/// D3DMetal's shader cache, kept per D3DMetal version (Wukong, 29.11.2026). D3DMetal 3.0 and 4.0b3 both keep
/// it in `<DARWIN_USER_CACHE_DIR>/d3dm/<exe>/shaders.cache` and check a version.bin there: a start with the
/// other version finds it doesn't match and clears the whole cache ("Cache version file contents mismatch",
/// "Clearing shader cache"), so each change of version cost Wukong's 245 MB. The path is fixed – only the
/// program's name could change it (D3DM_EXE_OVERRIDE), and D3DMetal picks its fixes per game by that name –
/// so `d3dm` becomes a link to a folder of the version in the engine, `nightforge-d3dm/<version>`.
enum D3DMetalCaches {
    static let linkName = "d3dm"
    static let storeName = "nightforge-d3dm"

    /// The Mac's cache folder, only in the app: a test that installs a D3DMetal or starts a game leaves the real one alone.
    static var appUserCache: URL? { CompleteRemoval.isTheApp ? ShaderCaches.darwinUserCache : nil }

    /// The folder name for a version as `D3DMetalSupply.version(ofFramework:)` reads it ("3.0", "4.0b3").
    static func folderName(_ version: String) -> String? {
        let name = version.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: #"[^A-Za-z0-9._-]"#, with: "_", options: .regularExpression)
        return name.isEmpty || name.allSatisfy({ $0 == "." }) ? nil : name
    }

    /// What D3DMetal lays out in a new cache before there is a shader in it (EpicWebHelper's, 5.12.2026).
    static let emptyCacheFile = 65_536

    /// What D3DMetal keeps for a game: nothing, shaders it takes, or shaders of another macOS, which it throws away.
    enum Kept: Equatable { case none, usable, otherMacOS }

    /// Whether D3DMetal `version` already keeps shaders for one of a game's `programs`:
    /// `nightforge-d3dm/<version>/<exe>/shaders.cache/<GPU>/stage_cache.bin`, beyond its empty size. The version.bin beside it
    /// names the macOS they were built on ("air64-apple-macosx27.2.1"); after an update the next start builds them all again,
    /// and up to 24.12.2026 the loading screen said nothing about that. One usable cache is enough: a launcher's may be older.
    static func kept(version: String?, programs: [String], macOS: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion,
                     userCache: URL? = appUserCache) -> Kept {
        guard let userCache, let name = version.flatMap(folderName) else { return .none }
        let fm = FileManager.default
        let store = userCache.appendingPathComponent(storeName, isDirectory: true).appendingPathComponent(name, isDirectory: true)
        var found = Kept.none
        for program in programs {
            let cache = store.appendingPathComponent(program, isDirectory: true).appendingPathComponent("shaders.cache", isDirectory: true)
            for gpu in (try? fm.contentsOfDirectory(atPath: cache.path)) ?? [] {
                let folder = cache.appendingPathComponent(gpu)
                let stages = folder.appendingPathComponent("stage_cache.bin").path
                guard ((try? fm.attributesOfItem(atPath: stages))?[.size] as? Int ?? 0) > emptyCacheFile else { continue }
                let built = (try? Data(contentsOf: folder.appendingPathComponent("version.bin"))).flatMap(macOSNamed)
                if built.map({ $0 == [macOS.majorVersion, macOS.minorVersion, macOS.patchVersion] }) ?? true { return .usable }
                found = .otherMacOS
            }
        }
        return found
    }

    /// The macOS a version.bin names, "…macosx27.2.1" as [27, 2, 1]; nil where it names none.
    static func macOSNamed(in versionFile: Data) -> [Int]? {
        guard let mark = versionFile.range(of: Data("macosx".utf8)) else { return nil }
        let digits = versionFile[mark.upperBound...].prefix(16).prefix { (0x30...0x39).contains($0) || $0 == 0x2E }
        let parts = String(decoding: digits, as: UTF8.self).split(separator: ".").compactMap { Int($0) }
        return parts.isEmpty ? nil : (parts + [0, 0]).prefix(3).map { $0 }
    }

    /// Whether `d3dm` is the link this makes (into `nightforge-d3dm`).
    static func isOwnLink(userCache: URL) -> Bool {
        let link = userCache.appendingPathComponent(linkName).path
        guard let target = try? FileManager.default.destinationOfSymbolicLink(atPath: link) else { return false }
        return target.hasPrefix(storeName + "/")
    }

    /// Points `d3dm` at the cache of `version`, the D3DMetal the engine has. What D3DMetal kept in a plain
    /// `d3dm` folder so far goes to `previous` (the version that wrote it; `version` when it's not known).
    /// A link of someone else's stays as it is. Nothing happens for no version. Cheap when the link is right:
    /// one readlink, and the folder made again when "Clear shaders" took it. True when `d3dm` is ours and points there.
    @discardableResult
    static func select(version: String?, previous: String? = nil, userCache: URL? = appUserCache) -> Bool {
        guard let userCache, let name = version.flatMap(folderName) else { return false }
        let fm = FileManager.default
        let link = userCache.appendingPathComponent(linkName, isDirectory: false)
        let store = userCache.appendingPathComponent(storeName, isDirectory: true)
        let wanted = storeName + "/" + name
        try? fm.createDirectory(at: store.appendingPathComponent(name, isDirectory: true), withIntermediateDirectories: true)
        if let current = try? fm.destinationOfSymbolicLink(atPath: link.path) {
            if current == wanted { return true }
            guard current.hasPrefix(storeName + "/") else { return false }
        } else if fm.fileExists(atPath: link.path) {
            // The caches of before: to the version that wrote them, over an older copy of that version's.
            let owner = store.appendingPathComponent(previous.flatMap(folderName) ?? name, isDirectory: true)
            try? fm.removeItem(at: owner)
            guard (try? fm.moveItem(at: link, to: owner)) != nil else { return false }
            try? fm.createDirectory(at: store.appendingPathComponent(name, isDirectory: true), withIntermediateDirectories: true)
        }
        // A new link beside it, renamed over the old one: there's always a d3dm for a process that looks.
        let staged = userCache.appendingPathComponent(".\(linkName)-\(UUID().uuidString)")
        guard (try? fm.createSymbolicLink(atPath: staged.path, withDestinationPath: wanted)) != nil else { return false }
        guard rename(staged.path, link.path) == 0 else {
            try? fm.removeItem(at: staged)
            return false
        }
        return true
    }
}
