// Checks which old shader caches go by themselves (ShaderTidy) and that everything in doubt stays: tests/ShaderTidyTest/run.sh
// Every folder is the test's own; the Mac's real caches are never looked at.
import Foundation

@main
@MainActor
struct ShaderTidyTest {
    static var failures = 0
    static let fm = FileManager.default
    static let day: TimeInterval = 86_400

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func write(_ url: URL, _ data: Data = Data(repeating: 7, count: 4096), at date: Date? = nil) {
        try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url)
        if let date { try? fm.setAttributes([.modificationDate: date], ofItemAtPath: url.path) }
    }

    static func exists(_ url: URL) -> Bool { ShaderTidy.kind(of: url) != .missing }
    static func rights(_ mode: Int, _ url: URL) { try? fm.setAttributes([.posixPermissions: mode], ofItemAtPath: url.path) }

    /// A Mac of its own: caches, a Steam with a library inside and one beside it, Epic's and GOG's lists.
    @MainActor
    final class World {
        let root: URL
        var places: ShaderTidy.Places
        let defaults: UserDefaults
        var games: [ShaderTidy.Seen] = []
        var log: [String] = []
        var now = Date(timeIntervalSince1970: 1_798_600_000)
        var inUse: Set<String>? = ["3.0"]
        /// Steam's libraries: path, and the apps its list names there (nil: the list says nothing of them).
        var libraries: [(path: String, apps: [Int]?)] = [] { didSet { writeLibraries() } }

        var userCache: URL { places.userCache }
        var library: URL { root.appendingPathComponent("Disk/Nightforge Games", isDirectory: true) }
        var epicGames: URL { root.appendingPathComponent("Disk/Epic Games", isDirectory: true) }

        init(_ name: String, in base: URL) {
            root = base.appendingPathComponent(name, isDirectory: true)
            let prefix = root.appendingPathComponent("Prefix", isDirectory: true)
            places = ShaderTidy.Places(userCache: root.appendingPathComponent("C", isDirectory: true),
                                       dxvk: root.appendingPathComponent("Caches/dxvk", isDirectory: true),
                                       book: root.appendingPathComponent("Support/shader-owners.json"),
                                       steamRoot: prefix.appendingPathComponent("drive_c/Steam", isDirectory: true),
                                       bottle: Bottle(name: "test", url: prefix, isBuiltIn: true),
                                       epicInstalled: root.appendingPathComponent("Support/epic.json"),
                                       gogInstalled: root.appendingPathComponent("Support/gog.json"),
                                       volumes: root.appendingPathComponent("Volumes", isDirectory: true))
            defaults = TestDefaults.suite(name)
            for folder in [places.userCache.appendingPathComponent("nightforge-d3dm/3.0"), places.userCache.appendingPathComponent("dxmt"), places.dxvk,
                           places.steamRoot.appendingPathComponent("steamapps/common"), library.appendingPathComponent("steamapps/common"),
                           epicGames, places.volumes] {
                try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
            }
            write(places.epicInstalled, Data("{}".utf8))
            write(places.gogInstalled, Data("{}".utf8))
            libraries = [(places.steamRoot.path, []), (library.path, [])]
            writeLibraries()
        }

        func writeLibraries() {
            let entries = libraries.enumerated().map { index, library in
                "\"\(index)\"\n{\n\"path\" \"\(library.path)\"\n"
                    + (library.apps.map { "\"apps\"\n{\n" + $0.map { "\"\($0)\" \"1\"\n" }.joined() + "}\n" } ?? "") + "}\n"
            }
            write(places.steamRoot.appendingPathComponent("steamapps/libraryfolders.vdf"), Data("\"libraryfolders\"\n{\n\(entries.joined())}\n".utf8))
        }

        func d3dm(_ version: String, _ program: String) -> URL { userCache.appendingPathComponent("nightforge-d3dm/\(version)/\(program)", isDirectory: true) }
        func dxmt(_ program: String) -> URL { userCache.appendingPathComponent("dxmt/\(program)", isDirectory: true) }

        /// What the engines keep for a program: D3DMetal's in `versions`, DXMT's, DXVK's.
        @discardableResult
        func caches(_ program: String, versions: [String] = ["3.0"]) -> [URL] {
            for version in versions { write(d3dm(version, program).appendingPathComponent("shaders.cache/GPU/stage_cache.bin"), at: now) }
            write(dxmt(program).appendingPathComponent("com.apple.metal/1/functions.data"))
            let state = places.dxvk.appendingPathComponent(program.dropLast(4) + ".dxvk-cache")
            write(state)
            return versions.map { d3dm($0, program) } + [dxmt(program), state]
        }

        /// Puts a Steam game into the library beside Steam's own, with this program.
        func install(_ appID: Int, _ name: String, _ program: String) {
            write(library.appendingPathComponent("steamapps/appmanifest_\(appID).acf"))
            write(library.appendingPathComponent("steamapps/common/\(name)/Binaries/Win64/\(program)"))
            set(appID, name, .here)
        }

        func set(_ appID: Int, _ name: String, _ place: ShaderTidy.Seen.Place, own: Bool = true, started: Bool = true) {
            games.removeAll { $0.id == .steam(appID) }
            games.append(.init(id: .steam(appID), name: name, folder: folder(name), place: place, own: own, started: started))
        }

        func folder(_ name: String) -> URL { library.appendingPathComponent("steamapps/common/\(name)", isDirectory: true) }

        func uninstall(_ appID: Int, _ name: String) {
            try? fm.removeItem(at: library.appendingPathComponent("steamapps/appmanifest_\(appID).acf"))
            try? fm.removeItem(at: folder(name))
            set(appID, name, .absent)
        }

        @discardableResult
        func round(after days: Double = 0, launchPrograms: @escaping (Int) -> [String] = { _ in [] }, stop: () -> Bool = { false }) -> Bool {
            now += days * day
            return ShaderTidy.round(games, places: places, versionsInUse: inUse, now: now, defaults: defaults,
                                    launchPrograms: launchPrograms, log: { log.append($0) }, stop: stop)
        }

        var book: [String: ShaderTidy.Owner] { ShaderTidy.book(at: places.book) }
        /// Every cache folder that's left, by its path below the caches.
        var going: [URL] {
            (fm.enumerator(at: root, includingPropertiesForKeys: nil)?.allObjects as? [URL] ?? []).filter { $0.lastPathComponent.hasPrefix(ShaderTidy.goingPrefix) }
        }
    }

    static func main() async {
        TestDefaults.useWorkFolder()
        let base = fm.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent("shader-tidy-\(UUID().uuidString)", isDirectory: true)
        check(ShaderTidy.Places.app == nil, "a test never gets the Mac's real caches")

        versions(base)
        versionsInUse(base)
        links(base)
        rights(base)
        interrupted(base)
        removedGame(base)
        sameProgram(base)
        drives(base)
        unreadable(base)
        updatesAndMoves(base)
        otherStores(base)
        names(base)
        beforeTheBook(base)
        seen(base)
        standing()
        await watch()

        rights(0o755, base)
        try? fm.removeItem(at: base)
        print(failures == 0 ? "✓ ShaderTidy" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }

    // MARK: - D3DMetal's versions

    static func versions(_ base: URL) {
        let world = World("versions", in: base)
        let old = world.now - 8 * day
        write(world.d3dm("4.0b3", "GoWR.exe").appendingPathComponent("shaders.cache/GPU/stage_cache.bin"), Data(count: 3 << 20), at: old)
        write(world.d3dm("3.0", "GoWR.exe").appendingPathComponent("shaders.cache/GPU/stage_cache.bin"), at: old)
        world.defaults.set(["d3dmetal|d3dmetal@4.0b3"], forKey: "shaders.steam.1")
        world.defaults.set(["d3dmetal|d3dmetal@4.0b3", "d3dmetal|d3dmetal@3.0", "dxmt|dxmt@0.80"], forKey: "shaders.steam.2")

        world.inUse = nil
        world.round()
        check(exists(world.d3dm("4.0b3", "GoWR.exe")), "which versions are in use can't be told: all stay")
        world.inUse = ["3.0", "4.0B3"]
        world.round()
        check(exists(world.d3dm("4.0b3", "GoWR.exe")), "a version a start can land on stays, however old")

        world.inUse = ["3.0"]
        let fresh = world.d3dm("4.0b3", "steam.exe").appendingPathComponent("shaders.cache/32024/libraries.list")
        write(fresh, at: world.now - 6.9 * day)
        world.round()
        check(exists(world.d3dm("4.0b3", "GoWR.exe")) && world.log.isEmpty, "one file written within the week keeps the version")
        world.round(after: 0.2)
        check(!exists(world.userCache.appendingPathComponent("nightforge-d3dm/4.0b3")), "a week without a write: it goes")
        check(exists(world.d3dm("3.0", "GoWR.exe")), "the one in use stays, its files as old")
        check(world.log.count == 1 && world.log[0].contains("D3DMetal 4.0b3's went, 3 MB") && world.log[0].contains("last used 7 days ago"),
              "one line, with size and reason: \(world.log)")
        check(world.going.isEmpty, "nothing half gone is left")
        check(LaunchPhase.seenSignatures(.steam(1), defaults: world.defaults) == [LaunchPhase.startedOnce],
              "its next start on 4.0b3 builds again, and the game still counts as played")
        check(LaunchPhase.isFirstStart(.steam(1), signature: "d3dmetal|d3dmetal@4.0b3", defaults: world.defaults), "… and the curtain says so")
        check(LaunchPhase.seenSignatures(.steam(2), defaults: world.defaults) == ["d3dmetal|d3dmetal@3.0", "dxmt|dxmt@0.80"], "the other caches' starts stay")
        world.round(after: 30)
        check(world.log.count == 1, "nothing left to do: no further line")

        // An empty version folder (`select` makes one before the first game writes) goes by its own date.
        let empty = world.userCache.appendingPathComponent("nightforge-d3dm/4.0b2", isDirectory: true)
        try? fm.createDirectory(at: empty, withIntermediateDirectories: true)
        try? fm.setAttributes([.modificationDate: world.now], ofItemAtPath: empty.path)
        world.round(after: 6)
        check(exists(empty), "a new one stays for a week too")
        world.round(after: 2)
        check(!exists(empty) && world.log.count == 1, "then it goes, without a line about 0 MB")
    }

    /// An engine with this D3DMetal in it (nil: its framework doesn't say which).
    static func engine(_ dir: URL, d3dMetal: String?) -> URL {
        let wine = dir.appendingPathComponent("Libraries/Wine/bin/wine")
        write(wine)
        rights(0o755, wine)
        let lib = dir.appendingPathComponent("Libraries/Wine/lib", isDirectory: true)
        write(lib.appendingPathComponent("external/libd3dshared.dylib"))
        let unix = lib.appendingPathComponent("wine/\(WineFolders.unix)", isDirectory: true)
        try? fm.createDirectory(at: unix, withIntermediateDirectories: true)
        try? fm.createSymbolicLink(atPath: unix.appendingPathComponent("d3d12.so").path, withDestinationPath: "../../external/libd3dshared.dylib")
        let info = d3dMetal.map { ["CFBundleShortVersionString": $0] } ?? [:]
        let plist = try? PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
        write(lib.appendingPathComponent("external/D3DMetal.framework/Resources/Info.plist"), plist ?? Data())
        return wine
    }

    static func versionsInUse(_ base: URL) {
        let root = base.appendingPathComponent("in-use", isDirectory: true)
        let cache = root.appendingPathComponent("C", isDirectory: true)
        let rollback = EngineRollback(root: root.appendingPathComponent("Components", isDirectory: true))
        func inUse(_ engine: URL?, standard: String? = nil, session: String? = nil, beside: String? = nil) -> Set<String>? {
            ShaderTidy.versionsInUse(engine: engine, rollback: rollback, standard: standard, session: session, beside: beside, userCache: cache)
        }
        let wine = engine(root.appendingPathComponent("Components/winecx/4.7.3"), d3dMetal: "3.0")
        check(inUse(nil) == nil, "no engine found: nothing is known")
        check(inUse(wine) == ["3.0"], "the one in the engine: \(inUse(wine) ?? [])")
        check(inUse(wine, standard: "apple-3.1", session: "4.0b2", beside: "4.0b3") == ["3.0", "3.1", "4.0b2", "4.0b3"],
              "the standard one that goes in next, the session's, the import a game may use")
        check(inUse(engine(root.appendingPathComponent("odd"), d3dMetal: nil), standard: "3.0") == nil, "one that doesn't say its version: nothing is known")

        D3DMetalCaches.select(version: "4.0b1", userCache: cache)
        check(inUse(wine) == ["3.0", "4.0b1"], "where d3dm leads, D3DMetal writes")

        // An engine kept to go back to: by the history, and by the copy when the history is gone.
        let held = rollback.heldRoot.appendingPathComponent("winecx-old", isDirectory: true)
        _ = engine(held.appendingPathComponent("winecx"), d3dMetal: "4.0b3")
        check(inUse(wine) == ["3.0", "4.0b1", "4.0b3"], "the version of an engine kept to go back to stays, without a history too")
        try? fm.removeItem(at: held)
        check(inUse(wine) == ["3.0", "4.0b1"], "the copy gone, there's no way back")
        _ = engine(held.appendingPathComponent("winecx"), d3dMetal: nil)
        check(inUse(wine) == nil, "a kept engine that doesn't say its version: nothing is known")
        rights(0o000, rollback.heldRoot)
        check(inUse(wine) == nil, "the kept engines can't be read: nothing is known")
        rights(0o755, rollback.heldRoot)
    }

    // MARK: - What must not be touched

    static func links(_ base: URL) {
        let world = World("links", in: base)
        let outside = world.root.appendingPathComponent("Documents", isDirectory: true)
        let thesis = outside.appendingPathComponent("GoWR.exe/thesis.txt")
        let long = world.now - 100 * day
        write(thesis, at: long)
        func link(_ place: URL, to target: URL) {
            try? fm.createDirectory(at: place.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? fm.createSymbolicLink(atPath: place.path, withDestinationPath: target.path)
            // As old as what it leads to: only being a link keeps it.
            let time = timeval(tv_sec: Int(long.timeIntervalSince1970), tv_usec: 0)
            _ = [time, time].withUnsafeBufferPointer { lutimes(place.path, $0.baseAddress) }
        }
        let store = world.userCache.appendingPathComponent("nightforge-d3dm", isDirectory: true)
        link(store.appendingPathComponent("4.0b1"), to: outside)
        // Names nobody but `select` gives, and folders that aren't versions.
        for name in ["backup", "4.0 b3", ".4.0b3", "..4"] { write(store.appendingPathComponent(name + "/a.bin"), at: long) }
        write(store.appendingPathComponent("4.0b2"), at: long)  // a file
        world.round()
        check(exists(store.appendingPathComponent("4.0b1")) && exists(thesis), "a version that's a link to elsewhere stays, and what it leads to")
        check(["backup", "4.0 b3", ".4.0b3", "..4", "4.0b2"].allSatisfy { exists(store.appendingPathComponent($0)) }, "what isn't a version's folder stays")

        // A link inside a cache goes as a link.
        write(store.appendingPathComponent("4.0b3/GoWR.exe/a.bin"), at: long)
        link(store.appendingPathComponent("4.0b3/GoWR.exe/elsewhere"), to: outside)
        try? fm.setAttributes([.modificationDate: long], ofItemAtPath: store.appendingPathComponent("4.0b3/GoWR.exe").path)
        world.round(after: 10)
        check(!exists(store.appendingPathComponent("4.0b3")), "the version goes, with the link in it")
        check(exists(thesis), "what the link leads to stays")

        // A removed game's: its folder in the cache a link, and the whole of DXMT's folder one.
        world.install(1, "Game", "GoWR.exe")
        world.round()
        world.uninstall(1, "Game")
        link(world.d3dm("3.0", "GoWR.exe"), to: outside.appendingPathComponent("GoWR.exe"))
        try? fm.removeItem(at: world.userCache.appendingPathComponent("dxmt"))
        link(world.userCache.appendingPathComponent("dxmt"), to: outside)
        world.round()
        world.round(after: 2)
        check(exists(thesis) && exists(world.d3dm("3.0", "GoWR.exe")), "a program's folder that's a link stays, nothing behind it goes")

        // All of D3DMetal's store a link.
        try? fm.removeItem(at: store)
        write(outside.appendingPathComponent("4.0b3/a.bin"), at: long)
        link(store, to: outside)
        world.round(after: 10)
        check(exists(outside.appendingPathComponent("4.0b3/a.bin")), "a store that's a link isn't looked into")
    }

    static func rights(_ base: URL) {
        let world = World("rights", in: base)
        let store = world.userCache.appendingPathComponent("nightforge-d3dm", isDirectory: true)
        let file = store.appendingPathComponent("4.0b3/GoWR.exe/GPU/stage_cache.bin")
        write(file, at: world.now - 10 * day)
        rights(0o000, file.deletingLastPathComponent())
        check(world.round() && exists(file.deletingLastPathComponent()), "part of it can't be read: whether it was used isn't known, it stays")
        rights(0o755, file.deletingLastPathComponent())
        rights(0o555, store)
        check(world.round() && exists(file) && world.log.isEmpty, "no right to take it away: it stays whole, and nothing claims otherwise")
        rights(0o755, store)

        // The files in it can't be deleted: it's out of the way at once, and goes once that's possible.
        rights(0o555, file.deletingLastPathComponent())
        check(world.round() && !exists(store.appendingPathComponent("4.0b3")) && world.going.contains { exists($0) }, "set aside, not deleted")
        for folder in world.going { rights(0o755, folder.appendingPathComponent("GoWR.exe/GPU")) }
        world.round(after: 1)
        check(world.going.isEmpty, "the next round takes the rest")
    }

    static func interrupted(_ base: URL) {
        let world = World("interrupted", in: base)
        let store = world.userCache.appendingPathComponent("nightforge-d3dm", isDirectory: true)
        for index in 0..<4 { write(store.appendingPathComponent("4.0b3/GoWR.exe/GPU/\(index).bin"), Data(count: 1 << 20), at: world.now - 10 * day) }
        // A start comes while the second file goes.
        var asked = 0
        let finished = world.round(stop: { asked += 1; return asked > 4 })
        let left = world.going.first.map { (try? fm.contentsOfDirectory(atPath: $0.appendingPathComponent("GoWR.exe/GPU").path)) ?? [] } ?? []
        check(!finished, "a round that was cut short says so")
        check(!left.isEmpty && left.count < 4, "it stops between two files: \(left.count) left")
        check(!exists(store.appendingPathComponent("4.0b3")), "no D3DMetal finds half a cache under the version's name")
        check(world.log.count == 1 && world.log[0].contains("the rest follows"), "the log says it: \(world.log)")

        // Nightforge could have ended there: the next round starts from what lies on the disk.
        check(world.round(stop: { true }) == false && !world.going.isEmpty, "stopped from the start: nothing happens")
        check(world.round() && world.going.isEmpty, "the rest goes in the next round")
        check(world.log.last?.contains("the rest of the last round went") == true, "and is said: \(world.log)")

        // The same with a removed game's: the book keeps it until all of its caches are gone.
        world.install(1, "Game", "Game.exe")
        let caches = world.caches("Game.exe", versions: ["3.0", "3.1"])
        world.inUse = ["3.0", "3.1"]
        world.round()
        world.uninstall(1, "Game")
        world.round()
        asked = 0
        world.round(after: 1, stop: { asked += 1; return asked > 4 })
        check(caches.contains { !exists($0) } && caches.contains { exists($0) } && world.book["steam.1"] != nil, "cut short between two of its caches: still in the book")
        world.round()
        check(!caches.contains { exists($0) } && world.book["steam.1"] == nil && world.going.isEmpty, "then the others, and the game leaves the book")
    }

    // MARK: - Removed games

    static func removedGame(_ base: URL) {
        let world = World("removed", in: base)
        world.inUse = ["3.0", "4.0b3"]
        world.install(1, "Game", "Game-Win64-Shipping.exe")
        world.install(2, "Other", "Other.exe")
        let caches = world.caches("Game-Win64-Shipping.exe", versions: ["3.0", "4.0b3"])
        let others = world.caches("Other.exe") + world.caches("way-check.exe")
        let translations = world.root.appendingPathComponent("Caches/dxmt/shaders_320.db")
        write(translations)
        world.defaults.set(["d3dmetal|d3dmetal@3.0", "dxmt|dxmt@0.80"], forKey: "shaders.steam.1")
        world.defaults.set(["d3dmetal|d3dmetal@3.0"], forKey: "shaders.steam.2")
        world.round()
        check(world.book["steam.1"]?.programs == ["Game-Win64-Shipping.exe"] && world.book["steam.1"]?.goneSince == nil, "its programs are noted while it's there")
        check(caches.allSatisfy(exists), "a game that's there keeps its caches")

        world.uninstall(1, "Game")
        write(world.folder("Game").appendingPathComponent("Saved/settings.ini"))  // what a game wrote beside itself
        world.round()
        check(world.book["steam.1"]?.goneSince == world.now && caches.allSatisfy(exists), "first found gone: noted, nothing goes yet")
        world.round(after: 0.9)
        check(caches.allSatisfy(exists), "within the day nothing goes")
        world.round(after: 0.1)
        check(!caches.contains(where: exists), "after a day: D3DMetal's of every version, DXMT's and DXVK's")
        check(others.allSatisfy(exists) && exists(translations), "other programs' stay, one no game is known for too, and what all games share")
        check(world.log.count == 1 && world.log[0].contains("Game's went") && world.log[0].contains("isn't on this Mac any more"), "one line: \(world.log)")
        check(world.book["steam.1"] == nil && world.book["steam.2"] != nil, "the game leaves the book")
        check(LaunchPhase.seenSignatures(.steam(1), defaults: world.defaults) == [LaunchPhase.startedOnce], "back again it builds anew, and still counts as played")
        check(LaunchPhase.seenSignatures(.steam(2), defaults: world.defaults) == ["d3dmetal|d3dmetal@3.0"], "the other one's starts stay")

        // Taken off and loaded again within the day.
        world.install(1, "Game", "Game-Win64-Shipping.exe")
        let again = world.caches("Game-Win64-Shipping.exe")
        world.round()
        world.uninstall(1, "Game")
        world.round()
        world.install(1, "Game", "Game-Win64-Shipping.exe")
        world.round(after: 0.5)
        world.uninstall(1, "Game")
        world.round(after: 0.4)
        world.round(after: 0.5)
        check(again.allSatisfy(exists), "back in between: the day counts from the last time it was found gone")

        // The store says it isn't installed, the program is still there.
        write(world.folder("Game").appendingPathComponent("Game-Win64-Shipping.exe"))
        world.round(after: 5)
        check(again.allSatisfy(exists) && world.book["steam.1"]?.goneSince == nil, "a program of it still in its folder: not gone")
    }

    static func sameProgram(_ base: URL) {
        let world = World("same", in: base)
        world.install(1, "One", "Launcher.exe")
        world.install(2, "Two", "launcher.EXE")
        let shared = world.caches("Launcher.exe")
        world.round()
        world.uninstall(1, "One")
        world.round()
        world.round(after: 3)
        check(shared.allSatisfy(exists), "another game has a program of that name: it stays")
        world.uninstall(2, "Two")
        world.round()
        world.round(after: 0.5)
        check(shared.allSatisfy(exists), "the other one gone since today: not yet")
        world.round(after: 0.5)
        check(!shared.contains(where: exists), "none left: it goes")

        // One in a CrossOver bottle of the player's: not Nightforge's to note, but it has the name.
        let theirs = world.root.appendingPathComponent("Bottles/Theirs", isDirectory: true)
        world.install(3, "Three", "Three.exe")
        let three = world.caches("Three.exe")
        world.round()
        write(theirs.appendingPathComponent("bin/three.exe"))
        world.games.append(.init(id: .steam(4), name: "Theirs", folder: theirs, place: .here, own: false))
        world.uninstall(3, "Three")
        world.round()
        world.round(after: 2)
        check(three.allSatisfy(exists) && world.book["steam.4"] == nil, "a game in the player's own bottle keeps it, and isn't in the book")
        world.games.append(.init(id: .steam(3), name: "Three", folder: theirs, place: .here, own: false))
        world.games.removeAll { $0.id == .steam(4) }
        world.round(after: 2)
        check(three.allSatisfy(exists), "the same game still in a bottle isn't gone")

        // Steam's own programs.
        world.install(5, "Five", "steam.exe")
        let steam = world.caches("steam.exe")
        world.round()
        world.uninstall(5, "Five")
        world.round()
        world.round(after: 2)
        check(steam.allSatisfy(exists), "a game that brought a steam.exe doesn't take Steam's along")
    }

    static func drives(_ base: URL) {
        let world = World("drives", in: base)
        world.install(1, "Game", "Game.exe")
        world.install(2, "Other", "Other.exe")
        let caches = world.caches("Game.exe")
        let others = world.caches("Other.exe")
        world.round()

        // The drive is pulled: Steam's list still names the game there.
        let away = world.root.appendingPathComponent("Away", isDirectory: true)
        try? fm.moveItem(at: world.root.appendingPathComponent("Disk"), to: away)
        world.libraries = [(world.places.steamRoot.path, []), ("/Volumes/T7/Nightforge Games", [1])]
        world.set(1, "Game", .away)
        world.set(2, "Other", .away)
        world.round()
        world.round(after: 60)
        check(caches.allSatisfy(exists) && world.book["steam.1"]?.goneSince == nil, "on a drive that isn't plugged in: not gone, however long")

        // Even if the library called it not installed for a moment.
        world.set(1, "Game", .absent)
        world.round()
        world.round(after: 60)
        check(caches.allSatisfy(exists), "the place it was last in isn't there: nobody can tell")
        try? fm.createDirectory(at: world.library.appendingPathComponent("steamapps/common"), withIntermediateDirectories: true)
        world.round()
        world.round(after: 60)
        check(caches.allSatisfy(exists), "gone from where it was, but Steam's list names it on the drive that's away")
        world.libraries = [(world.places.steamRoot.path, []), ("/Volumes/T7/Nightforge Games", nil)]
        world.round()
        world.round(after: 60)
        check(caches.allSatisfy(exists), "a list that says nothing of the drive's games: nobody can tell")
        world.libraries = [(world.places.steamRoot.path, []), ("/Volumes/T7/Nightforge Games", [2])]
        world.round()
        world.round(after: 1)
        check(!caches.contains(where: exists) && others.allSatisfy(exists), "neither there nor on the drive's list: gone; the drive's game keeps its own")

        // A game on the drive that was never seen: any name could be its.
        world.install(3, "Three", "Three.exe")
        let three = world.caches("Three.exe")
        world.round()
        world.uninstall(3, "Three")
        world.set(9, "Never seen", .away)
        world.round()
        world.round(after: 2)
        check(three.allSatisfy(exists), "a game on the drive whose programs were never seen: no name goes")
        write(world.folder("Never seen").appendingPathComponent("Nine.exe"))
        world.set(9, "Never seen", .here)
        world.round()
        check(!three.contains(where: exists), "plugged in once, its names are known")
    }

    static func unreadable(_ base: URL) {
        let world = World("unreadable", in: base)
        world.install(1, "Game", "Game.exe")
        let caches = world.caches("Game.exe")
        world.round()
        world.uninstall(1, "Game")
        let second = world.root.appendingPathComponent("Second/steamapps", isDirectory: true)
        try? fm.createDirectory(at: second.appendingPathComponent("common"), withIntermediateDirectories: true)
        world.libraries.append((second.deletingLastPathComponent().path, []))
        func stays(_ why: String) {
            world.round()
            world.round(after: 5)
            check(caches.allSatisfy(exists) && world.book["steam.1"]?.goneSince == nil, why)
        }
        rights(0o000, second)
        stays("another library can't be read: Steam may have moved it there")
        rights(0o755, second)
        rights(0o000, world.library.appendingPathComponent("steamapps/common"))
        stays("the folder it was in can't be read")
        rights(0o755, world.library.appendingPathComponent("steamapps/common"))
        write(second.appendingPathComponent("appmanifest_1.acf"))
        stays("another library has its manifest")
        try? fm.removeItem(at: second.appendingPathComponent("appmanifest_1.acf"))
        write(second.appendingPathComponent("common/Game/Game.exe"))
        stays("another library has its files, without a manifest yet")
        try? fm.removeItem(at: second.appendingPathComponent("common/Game"))
        let list = world.places.steamRoot.appendingPathComponent("steamapps/libraryfolders.vdf")
        write(list, Data("\"libraryfol".utf8))
        stays("Steam's list is cut off")
        // Cut off anywhere, the library with the game may be the part that is missing.
        write(second.appendingPathComponent("appmanifest_1.acf"))
        world.writeLibraries()
        let whole = (try? Data(contentsOf: list)) ?? Data()
        let ends = whole.indices.filter { whole[$0] == UInt8(ascii: "\n") || whole[$0] == UInt8(ascii: "}") }
        for end in ends {
            write(list, whole.prefix(upTo: end))
            world.round()
            world.round(after: 5)
        }
        check(ends.count > 10 && caches.allSatisfy(exists), "Steam's list is cut off before the library the game moved to")
        try? fm.removeItem(at: second.appendingPathComponent("appmanifest_1.acf"))
        try? fm.removeItem(at: list)
        stays("Steam's list isn't there")

        // An installed game whose folder can't be read keeps the names it had.
        world.writeLibraries()
        world.install(2, "Other", "game.exe")
        world.round()
        rights(0o000, world.folder("Other"))
        stays("its name belongs to a game that can't be read now")
        rights(0o755, world.folder("Other"))
        world.uninstall(2, "Other")
        world.install(3, "Locked", "Locked.exe")
        rights(0o000, world.folder("Locked"))
        world.round()
        world.round(after: 2)
        check(caches.allSatisfy(exists), "an installed game that could never be read: no name goes")
        rights(0o755, world.folder("Locked"))
        world.round()
        check(!caches.contains(where: exists), "all of it readable: gone")
    }

    static func updatesAndMoves(_ base: URL) {
        let world = World("moves", in: base)
        world.install(1, "Game", "Game.exe")
        let caches = world.caches("Game.exe")
        world.round()

        // An update of Steam's: its state isn't "installed", and the program may be gone for a moment.
        try? fm.removeItem(at: world.folder("Game").appendingPathComponent("Binaries"))
        world.set(1, "Game", .away)
        world.round(after: 3)
        world.set(1, "Game", .here)
        world.round(after: 3)
        check(caches.allSatisfy(exists) && world.book["steam.1"]?.programs == ["Game.exe"], "while it updates it's there, and its names stay noted")

        // The files being moved about: the manifest is away, what comes down lies in downloading.
        world.uninstall(1, "Game")
        write(world.library.appendingPathComponent("steamapps/downloading/1/Game.exe"))
        world.round()
        world.round(after: 3)
        check(caches.allSatisfy(exists), "something of it is still being loaded: not gone")
        try? fm.removeItem(at: world.library.appendingPathComponent("steamapps/downloading/1"))

        // Moved to the other library: there under its new place.
        let moved = world.places.steamRoot.appendingPathComponent("steamapps/common/Game", isDirectory: true)
        write(moved.appendingPathComponent("NewName.exe"))
        write(world.places.steamRoot.appendingPathComponent("steamapps/appmanifest_1.acf"))
        world.games = [.init(id: .steam(1), name: "Game", folder: moved, place: .here)]
        world.round(after: 3)
        check(world.book["steam.1"]?.folder == moved.path && world.book["steam.1"]?.programs == ["Game.exe", "NewName.exe"],
              "moved and updated: the new place, the old name kept beside the new one")

        // Only its Mac version left: the game is still the player's.
        try? fm.removeItem(at: moved)
        try? fm.removeItem(at: world.places.steamRoot.appendingPathComponent("steamapps/appmanifest_1.acf"))
        world.games = [.init(id: .steam(1), name: "Game", folder: world.root.appendingPathComponent("Game.app"), place: .mac)]
        world.round()
        world.round(after: 30)
        check(caches.allSatisfy(exists), "its Mac version is here: nothing goes")
    }

    static func otherStores(_ base: URL) {
        let world = World("stores", in: base)
        func game(_ id: GameID, _ place: ShaderTidy.Seen.Place) -> ShaderTidy.Seen {
            .init(id: id, name: id.id, folder: world.epicGames.appendingPathComponent(id.id), place: place)
        }
        for (id, list, listed) in [(GameID.epic("Crow"), world.places.epicInstalled, #"{"Crow":{"title":"x"}}"#),
                                   (GameID.gog("42"), world.places.gogInstalled, #"{"42":{"id":"42"}}"#)] {
            let program = id.id + ".exe"
            write(world.epicGames.appendingPathComponent("\(id.id)/\(program)"))
            write(list, Data(listed.utf8))
            world.games = [game(id, .here)]
            let caches = world.caches(program)
            world.round()
            try? fm.removeItem(at: world.epicGames.appendingPathComponent(id.id))
            world.games = [game(id, .absent)]
            func stays(_ why: String) {
                world.round()
                world.round(after: 2)
                check(caches.allSatisfy(exists), "\(id): \(why)")
            }
            stays("its store's list still names it")
            write(list, Data("{\"cut".utf8))
            stays("the list is cut off")
            try? fm.removeItem(at: list)
            stays("the list isn't there")
            write(list, Data("{}".utf8))
            world.round()
            world.games = []
            stays("signed out: the library doesn't list it at all")
            world.games = [game(id, .absent)]
            world.round()
            check(caches.allSatisfy(exists), "\(id): the day begins again after that")
            world.round(after: 1)
            check(!caches.contains(where: exists), "\(id): off the list and off the disk: gone")
        }
        let id = GameID.battlenet("wow")
        write(world.epicGames.appendingPathComponent("wow/Wow.exe"))
        world.games = [game(id, .here)]
        let caches = world.caches("Wow.exe")
        world.round()
        try? fm.removeItem(at: world.epicGames.appendingPathComponent("wow"))
        world.games = [game(id, .absent)]
        world.round()
        world.round(after: 9)
        check(caches.allSatisfy(exists), "Battle.net doesn't say what went: it stays")
    }

    /// Names from a book somebody damaged, or a store's list: compared, never made into a path.
    static func names(_ base: URL) {
        for name in ["GoWR.exe", "Oxygen Train.EXE", "Ünïcode.exe", "a..b.exe"] { check(ShaderTidy.isProgram(name), "\(name) is a program") }
        for name in ["", ".exe", "  .exe", "..", "../x.exe", "a/b.exe", "a\\b.exe", "C:x.exe", ".hidden.exe", "x.dll", "x.exe\n", "a\u{0}.exe",
                     String(repeating: "x", count: 300) + ".exe"] {
            check(!ShaderTidy.isProgram(name), "\(name.debugDescription.prefix(40)) isn't one")
        }
        let world = World("names", in: base)
        let precious = world.root.appendingPathComponent("C/precious.exe/a.bin")
        write(precious)
        let everything = world.caches("Other.exe")
        world.set(1, "Game", .absent)
        let broken = ShaderTidy.Owner(name: "Game", programs: ["../precious.exe", "../../precious.exe", "", ".", "..", "/", "*.exe", "*", "x.exe/../../../precious.exe"],
                                      folder: world.folder("Game").path, goneSince: world.now - 5 * day)
        ShaderTidy.save(["steam.1": broken], to: world.places.book)
        world.round()
        check(exists(precious) && everything.allSatisfy(exists) && world.log.isEmpty, "names that are paths reach nothing")
        ShaderTidy.save(["steam.1": .init(name: "Game", programs: ["Other.exe"], folder: "", goneSince: world.now - 5 * day)], to: world.places.book)
        // No path at all would be the folder the program runs in: an empty one here, as if the game were gone from it.
        let empty = world.root.appendingPathComponent("Empty/Folder", isDirectory: true), before = fm.currentDirectoryPath
        try? fm.createDirectory(at: empty, withIntermediateDirectories: true)
        check(fm.changeCurrentDirectoryPath(empty.path), "the test stands in an empty folder")
        world.round()
        _ = fm.changeCurrentDirectoryPath(before)
        check(everything.allSatisfy(exists), "a place that isn't one says nothing")
        ShaderTidy.save(["nonsense": .init(name: "", programs: ["Other.exe"], folder: "/", goneSince: world.now - 5 * day)], to: world.places.book)
        world.round()
        check(everything.allSatisfy(exists), "nor does a game that's none")
        write(world.places.book, Data("[1, 2".utf8))
        world.install(2, "Two", "Two.exe")
        world.round()
        check(everything.allSatisfy(exists) && world.book.keys.sorted() == ["steam.2"], "a damaged book: nothing goes, and it's written anew")
    }

    /// Games removed before Nightforge kept the book: Steam still knows what they start with.
    static func beforeTheBook(_ base: URL) {
        let world = World("before", in: base)
        let caches = world.caches("GTFO.exe")
        world.caches("Never.exe")
        world.set(1, "GTFO", .absent)
        world.set(2, "Never started", .absent, started: false)
        world.set(3, "Nothing cached", .absent)
        world.games.append(.init(id: .epic("Old"), name: "Old", folder: world.epicGames.appendingPathComponent("Old"), place: .absent, started: true))
        let programs = { [1: ["GTFO.exe", "../GTFO.exe"], 2: ["Never.exe"], 3: ["Nothing.exe"]][$0] ?? [] }
        world.round(launchPrograms: programs)
        check(world.book.keys.sorted() == ["steam.1"] && caches.allSatisfy(exists), "noted as gone from now on: \(world.book.keys)")
        world.round(after: 1, launchPrograms: programs)
        check(!caches.contains(where: exists), "a day later its caches go")
        check(exists(world.dxmt("Never.exe")), "a game Nightforge never started has none here, whatever the name says")
        world.round(after: 1, launchPrograms: programs)
        check(world.book.isEmpty && world.log.count == 1, "and that was that")
    }

    // MARK: - The library's word, and when

    static func seen(_ base: URL) {
        func game(_ install: InstallState, _ platform: Platform = .windows, drive: String? = nil, leftover: Bool = false, own: Bool = true) -> ShaderTidy.Seen {
            var game = Game(gameID: .steam(1), name: "Game", bottle: Bottle(name: "b", url: base, isBuiltIn: own), steamRoot: base, steamExeWindowsPath: "",
                            installDir: base.appendingPathComponent("Game"), sizeOnDisk: 1)
            (game.install, game.platform, game.missingDrive) = (install, platform, drive)
            if leftover { (game.windowsLeftover, game.windowsLeftoverDir) = (1, base.appendingPathComponent("Left")) }
            return ShaderTidy.Seen(game, started: false)
        }
        check(game(.installed).place == .here && game(.installed).own && !game(.installed, own: false).own, "installed")
        check(game(.notInstalled).place == .absent, "not installed")
        check(game(.notInstalled, drive: "T7").place == .away && game(.notInstalled, .mac, drive: "T7").place == .away, "on a drive that isn't plugged in")
        check(game(.downloading(0.5)).place == .away && game(.downloading(nil)).place == .away, "loading, or updating")
        check(game(.installed, .mac).place == .mac && game(.downloading(nil), .mac).place == .mac, "its Mac version")
        let leftover = game(.installed, .mac, leftover: true, own: false)
        check(leftover.place == .here && leftover.own && leftover.folder.lastPathComponent == "Left", "the Windows version it left behind")
        check(game(.notInstalled, .mac).place == .absent, "neither version")
    }

    static func standing() {
        typealias Standing = ShaderTidy.Standing
        check(Standing().isFree, "nothing under way: free")
        check(!Standing(libraryKnown: false).isFree, "not before the library is known")
        check(!Standing(gameOrStart: true).isFree, "never beside a game or its start")
        check(!Standing(loading: true).isFree, "never beside a download")
        check(!Standing(changing: true).isFree, "never while a game moves or goes")
    }

    static func watch() async {
        let watch = ShaderTidyWatch()
        var now = Date(timeIntervalSince1970: 1_798_600_000)
        var rounds = 0
        var complete = true
        var stop: (@Sendable () -> Bool)?
        func look(free: Bool = true, after seconds: TimeInterval = 0) async {
            now += seconds
            watch.look(free: free, now: now) { asks in
                rounds += 1
                stop = asks
                return complete
            }
            await watch.round?.value
        }
        await look()
        await look(after: 59)
        check(rounds == 0, "not before a calm minute")
        await look(free: false, after: 1)
        await look(after: 1)
        await look(after: 59)
        check(rounds == 0, "a game in between: the minute begins again")
        await look(after: 1)
        check(rounds == 1 && stop?() == false, "after it: one round")
        await look(after: 3600)
        check(rounds == 1, "not again within the six hours")
        complete = false
        await look(after: 6 * 3600)
        check(rounds == 2, "then the next")
        watch.stepAside()
        check(stop?() == true, "a start stops it between two files")
        complete = true
        await look(after: 1)
        check(rounds == 2, "it goes on only after another calm minute")
        await look(after: 60)
        check(rounds == 3 && stop?() == false, "… and then at once, as it wasn't through")
        await look(after: 60)
        check(rounds == 3, "through now")
    }
}
