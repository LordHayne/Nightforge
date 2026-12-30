import Foundation

/// Shader caches nobody needs any more go by themselves (docs/TODO.md, „Die Säulen“, B): no button, no question, one line
/// in the log each. 3.5 GB of a D3DMetal nothing started on any more lay on the development Mac on 30.12.2026, and the
/// caches of games removed weeks before. "Clear shaders" in Settings stays as it is.
///
/// The rule, here and nowhere else:
///
/// **A D3DMetal version's cache** goes once no start can land on that version (`versionsInUse`) and nothing in it was
/// written for `unusedDays`. A start lands on the version in the engine, on the standard one, on the session's, on that of
/// an engine kept to go back to (EngineRollback), and on an imported D3DMetal 4 as long as a game may use it. The import
/// alone isn't use: it can lie there for years. D3DMetal writes its lists at every start, so the files' dates say when the
/// version was last played on. A week, because whoever goes back to an older Nightforge or toolkit does it on the next
/// evenings or the next weekend; later than that it costs one longer start per game.
///
/// **A removed game's caches** go a day after it was first found gone: a game taken off and loaded again, moved in Steam's
/// own window or in the middle of an update is back by then. Gone means all of this, looked at anew each time: its store
/// lists it as not installed, the store's own files on this Mac say so too, the place it was last seen in can be read, and
/// there is no program of it there. A drive that isn't plugged in, a library that can't be read, a store that's signed out:
/// not gone. Its caches are found by the names of its programs, which Nightforge noted while the game was there (`Owner`),
/// and a name that any other game on this Mac has too stays. Where a game's names can't be told, no name goes.
///
/// What can't go for one game: DXMT's translations, Mesa's cache and what Metal keeps under the loader's bundle ID are one
/// store for all games. Steam's own `shadercache/<app ID>` goes with the game (Engine.removeGameFiles, or Steam).
///
/// Only in the app (`Places.app`), only while the Mac is free (`Standing`), only below the folders Nightforge made or
/// "Clear shaders" empties, never through a link, and only folders found there – a name is compared, never made into a path.
enum ShaderTidy {
    /// Days without a write before a D3DMetal version's cache goes.
    static let unusedDays = 7.0
    /// Days a game has to be gone before its caches go.
    static let goneDays = 1.0
    /// A folder on its way out: renamed first, so that a start meanwhile finds no cache rather than half of one.
    static let goingPrefix = ".nightforge-going-"
    /// Programs that are Steam's, not a game's, wherever they lie (seen in D3DMetal's cache folder, 30.12.2026).
    static let steamsOwn: Set<String> = ["steam.exe", "steamwebhelper.exe", "steamwebhelper_real.exe", "steamsysinfo.exe"]

    struct Places {
        /// `<DARWIN_USER_CACHE_DIR>`, with D3DMetal's caches per version and DXMT's per program.
        var userCache: URL
        var dxvk: URL
        /// Which programs belong to which game (`Owner`), by the game's key.
        var book: URL
        var steamRoot: URL
        var bottle: Bottle
        /// What legendary and Nightforge (for GOG) list as installed.
        var epicInstalled: URL
        var gogInstalled: URL
        var volumes = URL(fileURLWithPath: "/Volumes", isDirectory: true)

        /// The Mac's own, only in the app: a test never gets them.
        @MainActor static var app: Places? {
            guard let userCache = D3DMetalCaches.appUserCache else { return nil }
            return Places(userCache: userCache, dxvk: Engine.dxvkStateCache,
                          book: Engine.supportDir.appendingPathComponent("shader-owners.json"),
                          steamRoot: Engine.steamRoot, bottle: Engine.bottle,
                          epicInstalled: Legendary.configDir.appendingPathComponent("installed.json"), gogInstalled: GOGStore.installedFile)
        }
    }

    // MARK: - D3DMetal's versions

    /// The D3DMetal versions a start can still land on; nil when one is there that doesn't say which it is, or the engine
    /// isn't found – then no version goes. `beside`: the imported D3DMetal 4, where a game may use it.
    static func versionsInUse(engine: URL?, rollback: EngineRollback, standard: String?, session: String?, beside: String?,
                              userCache: URL) -> Set<String>? {
        let fm = FileManager.default
        guard let engine else { return nil }
        var engines = [engine]
        var versions = [standard, session, beside].compactMap { $0 }
        for held in rollback.history().held { versions += [held.build.version(of: Engine.d3dMetalID)].compactMap { $0 } }
        // The copies themselves too: a history that was lost names none of them.
        if kind(of: rollback.heldRoot) != .missing {
            guard let copies = try? fm.contentsOfDirectory(at: rollback.heldRoot, includingPropertiesForKeys: nil) else { return nil }
            for copy in copies {
                engines += ((try? fm.contentsOfDirectory(at: copy, includingPropertiesForKeys: nil)) ?? []).compactMap(Engine.wineBinary(in:))
            }
        }
        for engine in engines where Engine.isD3DMetalDeployed(wine: engine) {
            guard let version = Engine.deployedD3DMetalVersion(wine: engine) else { return nil }
            versions.append(version)
        }
        // Where D3DMetal writes now.
        if D3DMetalCaches.isOwnLink(userCache: userCache),
           let target = try? fm.destinationOfSymbolicLink(atPath: userCache.appendingPathComponent(D3DMetalCaches.linkName).path) {
            versions.append(String(target.dropFirst(D3DMetalCaches.storeName.count + 1)))
        }
        // "apple-3.0" is the label of an imported 3.0; its cache folder is "3.0".
        return Set(versions.map { $0.hasPrefix("apple-") ? String($0.dropFirst("apple-".count)) : $0 })
    }

    /// D3DMetal's cache folders, one per version, as `D3DMetalCaches.select` makes them; anything else there isn't ours to judge.
    private static func versionFolders(_ userCache: URL) -> [URL] {
        folders(in: userCache.appendingPathComponent(D3DMetalCaches.storeName, isDirectory: true)).filter {
            let name = $0.lastPathComponent
            return D3DMetalSupply.isPlainVersion(name) && D3DMetalVersions.major(name) > 0
        }
    }

    private static func unusedVersions(_ userCache: URL, inUse: Set<String>?, now: Date) -> [Step] {
        guard let inUse else { return [] }
        let kept = Set(inUse.compactMap(D3DMetalCaches.folderName).map { $0.lowercased() })
        return versionFolders(userCache).compactMap { folder in
            let version = folder.lastPathComponent
            guard !kept.contains(version.lowercased()), let written = lastWritten(in: folder),
                  now.timeIntervalSince(written) >= unusedDays * 86_400 else { return nil }
            let days = Int(now.timeIntervalSince(written) / 86_400)
            return Step(what: "D3DMetal \(version)'s", why: "nothing starts on that version any more, last used \(days) days ago",
                        items: [folder], version: version)
        }
    }

    /// When a file in `folder` was last written; without one, when the folder was. nil when part of it can't be read.
    static func lastWritten(in folder: URL) -> Date? {
        func written(_ url: URL) -> Date? { (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate }
        var newest: Date?
        var known = true
        let whole = walk(folder) { file in
            guard let date = written(file) else { return known = false }
            newest = max(newest ?? date, date)
        }
        return whole && known ? newest ?? written(folder) : nil
    }

    // MARK: - Removed games

    /// What Nightforge keeps of a Windows game to know its caches by once it's gone.
    struct Owner: Codable, Equatable {
        var name: String
        /// Every program seen in its folder, by file name; an update that renames one leaves the old name in.
        var programs: [String]
        /// Where it was last seen.
        var folder: String
        /// The first look that found it gone; nil while it's there, or nobody can tell.
        var goneSince: Date?
    }

    /// A game as the library has it now.
    struct Seen: Equatable {
        enum Place: Equatable {
            /// Its Windows version is on the Mac.
            case here
            /// It's the player's, but its files can't be gone by: on a drive that isn't plugged in, or still loading.
            case away
            /// Only its Mac version is here.
            case mac
            /// Its store says it isn't installed.
            case absent
        }

        var id: GameID
        var name: String
        var folder: URL
        var place: Place
        /// In Nightforge's own Windows environment: only those games' caches are Nightforge's to take away.
        var own = true
        /// Nightforge has started it before.
        var started = false
    }

    static func book(at file: URL) -> [String: Owner] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? Data(contentsOf: file)).flatMap { try? decoder.decode([String: Owner].self, from: $0) } ?? [:]
    }

    static func save(_ book: [String: Owner], to file: URL) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? encoder.encode(book).write(to: file, options: .atomic)
    }

    /// Goes through the library: notes what's there, and says whose caches go now. `launchPrograms`: the programs Steam
    /// starts a game with, for one removed before Nightforge kept the book.
    private static func removedGames(_ games: [Seen], book: inout [String: Owner], places: Places, now: Date,
                                     launchPrograms: (Int) -> [String]) -> [Step] {
        /// Names that belong to a game on this Mac; nil once a game's can't be told.
        var taken: Set<String>? = steamsOwn
        func take(_ programs: [String]?) {
            guard let programs else { return taken = nil }
            taken?.formUnion(programs.map { $0.lowercased() })
        }
        // A game can be there twice (Nightforge's Steam and a bottle of the player's): one copy on the Mac is enough.
        for (id, copies) in Dictionary(grouping: games, by: \.id) {
            let key = id.key
            for copy in copies {
                switch copy.place {
                case .here:
                    let found = programs(in: copy.folder)
                    if copy.own, !found.names.isEmpty || found.whole {
                        book[key] = Owner(name: copy.name, programs: Set(found.names).union(book[key]?.programs ?? []).sorted(), folder: copy.folder.path)
                    }
                    take(found.whole ? found.names : book[key]?.programs)
                case .away: take(book[key]?.programs)
                // Known to have no Windows programs here, should its drive be gone at the next look.
                case .mac: if book[key] == nil { book[key] = Owner(name: copy.name, programs: [], folder: copy.folder.path) }
                case .absent: break
                }
            }
            guard copies.allSatisfy({ $0.place == .absent }), let game = copies.first else {
                book[key]?.goneSince = nil
                continue
            }
            if book[key] == nil, game.started, let appID = id.steamAppID {
                let programs = Set(launchPrograms(appID).filter(isProgram)).sorted()
                if !programCaches(programs, places: places).isEmpty { book[key] = Owner(name: game.name, programs: programs, folder: game.folder.path) }
            }
            guard let owner = book[key] else { continue }
            book[key]?.goneSince = isGone(id, owner, places: places) ? owner.goneSince ?? now : nil
        }
        // One the library doesn't list at all (its store signed out): nobody says it's gone.
        let listed = Set(games.map(\.id.key))
        for key in book.keys where !listed.contains(key) { book[key]?.goneSince = nil }

        let due = book.filter { $0.value.goneSince.map { now.timeIntervalSince($0) >= goneDays * 86_400 } ?? false }
        for (key, owner) in book where due[key] == nil { take(owner.programs) }
        guard let taken else { return [] }
        return due.sorted { $0.key < $1.key }.map { key, owner in
            let names = owner.programs.filter { isProgram($0) && !taken.contains($0.lowercased()) }
            return Step(what: owner.name + "'s", why: "the game isn't on this Mac any more", items: programCaches(names, places: places), game: key)
        }
    }

    /// Whether everything says that the game is gone: the place it was last in, and its store's own files.
    static func isGone(_ id: GameID, _ owner: Owner, places: Places) -> Bool {
        let folder = URL(fileURLWithPath: owner.folder, isDirectory: true)
        guard owner.folder.hasPrefix("/"), holdsNoProgram(folder) else { return false }
        switch id.provider {
        case .steam: return id.steamAppID.map { !steamMayHold($0, folder: folder.lastPathComponent, places: places) } ?? false
        case .epic: return lists(places.epicInstalled, id.id) == false
        case .gog: return lists(places.gogInstalled, id.id) == false
        case .battlenet: return false  // its client only says what's there, never what went
        }
    }

    /// Whether a store's list of installed games names the game; nil when it can't be read.
    private static func lists(_ file: URL, _ id: String) -> Bool? {
        guard let data = try? Data(contentsOf: file), let list = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return list[id] != nil
    }

    /// Whether the game may still be in one of Steam's libraries: true unless each of them says otherwise just now. One on
    /// a drive that isn't plugged in is asked by Steam's list of its games, any other by its own folder.
    private static func steamMayHold(_ appID: Int, folder: String, places: Places) -> Bool {
        let list = places.steamRoot.appendingPathComponent("steamapps/libraryfolders.vdf")
        // Whole or not at all: cut off, `parse` gives the libraries before the cut, and the game may be in one after it.
        guard let text = (try? Data(contentsOf: list)).map({ String(decoding: $0, as: UTF8.self) }), VDF.nodes(text) != nil else { return true }
        let entries = (VDF.parse(text)?["libraryfolders"]?.object ?? [:]).filter { Int($0.key) != nil }
        guard !entries.isEmpty else { return true }
        return entries.values.contains { entry in
            guard let path = entry["path"]?.string ?? entry.string else { return true }
            if LibraryScanner.missingVolume(forLibrary: path, in: places.bottle, volumes: places.volumes) != nil {
                return entry["apps"]?.object.map { $0[String(appID)] != nil } ?? true
            }
            guard let library = path.hasPrefix("/") ? URL(fileURLWithPath: path, isDirectory: true)
                                                    : LibraryScanner.macPath(forWindowsPath: path, in: places.bottle) else { return true }
            let steamapps = library.appendingPathComponent("steamapps", isDirectory: true)
            guard let files = try? FileManager.default.contentsOfDirectory(atPath: steamapps.path) else { return true }
            return files.contains { $0.lowercased() == "appmanifest_\(appID).acf" }
                || kind(of: steamapps.appendingPathComponent("downloading/\(appID)")) != .missing
                || !holdsNoProgram(steamapps.appendingPathComponent("common/\(folder)", isDirectory: true))
        }
    }

    /// The game's folder is gone from a place that can be read, or has no program in it any more (what a game wrote beside
    /// itself outlasts it).
    private static func holdsNoProgram(_ folder: URL) -> Bool {
        guard (try? FileManager.default.contentsOfDirectory(atPath: folder.deletingLastPathComponent().path)) != nil else { return false }
        switch kind(of: folder) {
        case .missing: return true
        case .folder:
            let found = programs(in: folder)
            return found.whole && found.names.isEmpty
        case .file, .link, .unknown: return false
        }
    }

    /// The programs in a game's folder, by name, and whether all of it could be read.
    static func programs(in folder: URL) -> (names: [String], whole: Bool) {
        var names = Set<String>()
        // The player may have put the game elsewhere and left a link: its programs are the game's all the same.
        let whole = walk(folder.resolvingSymlinksInPath()) { file in
            if isProgram(file.lastPathComponent) { names.insert(file.lastPathComponent) }
        }
        return (names.sorted(), whole)
    }

    /// The plain file name of a Windows program.
    static func isProgram(_ name: String) -> Bool {
        name.lowercased().hasSuffix(".exe") && !name.dropLast(4).allSatisfy(\.isWhitespace) && !name.hasPrefix(".") && name.utf8.count <= 255
            && !name.unicodeScalars.contains { "/\\:".unicodeScalars.contains($0) || CharacterSet.controlCharacters.contains($0) }
    }

    /// What the engines keep under these programs' names: D3DMetal in each version's folder, DXMT's compiled code, DXVK's
    /// state cache. Only what lies there, found by looking.
    private static func programCaches(_ programs: [String], places: Places) -> [URL] {
        let names = Set(programs.map { $0.lowercased() })
        guard !names.isEmpty else { return [] }
        let perProgram = versionFolders(places.userCache) + [places.userCache.appendingPathComponent("dxmt", isDirectory: true)]
        let stateCaches = Set(names.map { String($0.dropLast(4)) + ".dxvk-cache" })
        return perProgram.flatMap { folders(in: $0) }.filter { names.contains($0.lastPathComponent.lowercased()) }
            + contents(of: places.dxvk).filter { kind(of: $0) == .file && stateCaches.contains($0.lastPathComponent.lowercased()) }
    }

    // MARK: - A round

    /// One thing that goes, and why, as the log says it.
    struct Step: Equatable {
        var what: String
        var why: String
        var items: [URL]
        /// The D3DMetal version whose cache this is …
        var version: String?
        /// … or the key of the removed game.
        var game: String?
    }

    /// What would go now. Only reads; `book` comes back as it should be kept.
    static func plan(_ games: [Seen], book: inout [String: Owner], places: Places, versionsInUse: Set<String>?, now: Date = Date(),
                     launchPrograms: (Int) -> [String] = { _ in [] }) -> [Step] {
        unusedVersions(places.userCache, inUse: versionsInUse, now: now)
            + removedGames(games, book: &book, places: places, now: now, launchPrograms: launchPrograms)
    }

    /// A round: what an earlier one had to leave, then what goes now. False when `stop` cut it short: the rest is for the next.
    @discardableResult
    static func round(_ games: [Seen], places: Places, versionsInUse: Set<String>?, now: Date = Date(), defaults: UserDefaults = .standard,
                      launchPrograms: (Int) -> [String] = { _ in [] }, log: (String) -> Void = GameLog.note,
                      stop: () -> Bool = { false }) -> Bool {
        let rest = leftovers(places).reduce(Int64(0)) { $0 + empty($1, stop: stop) }
        if rest > 0 { log("Shader caches: the rest of the last round went, \(megabytes(rest)) MB") }
        guard !stop() else { return false }
        let before = book(at: places.book)
        var book = before
        defer { if book != before { save(book, to: places.book) } }
        for step in plan(games, book: &book, places: places, versionsInUse: versionsInUse, now: now, launchPrograms: launchPrograms) {
            var freed: Int64 = 0, went = false
            for item in step.items {
                guard !stop() else { break }
                if let bytes = remove(item, stop: stop) { (freed, went) = (freed + bytes, true) }
            }
            // Forgotten also when it was cut short: what was renamed by then isn't a cache any more.
            if went, let version = step.version { LaunchPhase.forgetStarts(d3dMetal: version, defaults: defaults) }
            if went, let game = step.game { LaunchPhase.forgetStarts(of: game, defaults: defaults) }
            if freed > 0 {
                log("Shader caches: \(step.what) went, \(megabytes(freed)) MB – \(step.why)" + (stop() ? "; stopped there, the rest follows" : ""))
            }
            guard !stop() else { return false }
            // Done with the game – unless something of it couldn't be taken: the next round tries again.
            if let game = step.game, step.items.allSatisfy({ kind(of: $0) == .missing }) { book[game] = nil }
        }
        return true
    }

    private static func megabytes(_ bytes: Int64) -> Int64 { max(1, (bytes + 512 * 1024) / (1024 * 1024)) }

    /// Takes a cache away: renamed first, then file by file, so that `stop` never waits for more than one. What it gave
    /// free; nil: it's still there, whole.
    static func remove(_ item: URL, stop: () -> Bool = { false }) -> Int64? {
        guard [.folder, .file].contains(kind(of: item)) else { return nil }
        let going = item.deletingLastPathComponent().appendingPathComponent(goingPrefix + UUID().uuidString)
        guard rename(item.path, going.path) == 0 else { return nil }  // no right to it
        return empty(going, stop: stop)
    }

    /// Deletes what `remove` renamed, links as links.
    private static func empty(_ going: URL, stop: () -> Bool) -> Int64 {
        var files: [URL] = []
        if kind(of: going) == .folder { _ = walk(going) { files.append($0) } } else { files = [going] }
        var freed: Int64 = 0
        for file in files {
            guard !stop() else { return freed }
            let values = try? file.resourceValues(forKeys: [.isRegularFileKey, .totalFileAllocatedSizeKey])
            if unlink(file.path) == 0, values?.isRegularFile == true { freed += Int64(values?.totalFileAllocatedSize ?? 0) }
        }
        if kind(of: going) == .folder { try? FileManager.default.removeItem(at: going) }  // the empty folders
        return freed
    }

    /// What a round that was cut short, or an app that ended in it, left behind.
    private static func leftovers(_ places: Places) -> [URL] {
        let store = places.userCache.appendingPathComponent(D3DMetalCaches.storeName, isDirectory: true)
        return ([store] + versionFolders(places.userCache) + [places.userCache.appendingPathComponent("dxmt", isDirectory: true), places.dxvk])
            .flatMap(contents(of:)).filter { $0.lastPathComponent.hasPrefix(goingPrefix) && [.folder, .file].contains(kind(of: $0)) }
    }

    // MARK: - Looking, without following links

    enum Kind { case missing, folder, file, link, unknown }

    /// What lies at `url` itself; `unknown` where that can't be told (no right to look).
    static func kind(of url: URL) -> Kind {
        var info = stat()
        guard lstat(url.path, &info) == 0 else { return errno == ENOENT || errno == ENOTDIR ? .missing : .unknown }
        switch info.st_mode & S_IFMT {
        case S_IFDIR: return .folder
        case S_IFREG: return .file
        case S_IFLNK: return .link
        default: return .unknown
        }
    }

    /// What lies in a real folder; nothing for a link to one, or one that can't be read.
    private static func contents(of folder: URL) -> [URL] {
        guard kind(of: folder) == .folder else { return [] }
        return (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
    }

    private static func folders(in folder: URL) -> [URL] {
        contents(of: folder).filter { !$0.lastPathComponent.hasPrefix(".") && kind(of: $0) == .folder }
    }

    /// Hands over everything below `folder` that isn't a folder, links as they are; false when part of it can't be read.
    private static func walk(_ folder: URL, visit: (URL) -> Void) -> Bool {
        guard (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) != nil else { return false }
        var whole = true
        let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.isDirectoryKey]) { _, _ in
            whole = false
            return true
        }
        while let file = files?.nextObject() as? URL {
            if (try? file.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory != true { visit(file) }
        }
        return whole
    }
}

// MARK: - When

extension ShaderTidy {
    /// How things stand for a round. Anything a player waits for, or that moves games about, comes first.
    struct Standing {
        var libraryKnown = true
        var gameOrStart = false
        var loading = false
        /// A game moves, goes, or is being set up; D3DMetal is being chosen.
        var changing = false

        var isFree: Bool { libraryKnown && !gameOrStart && !loading && !changing }
    }
}

/// Holds the rounds: one once the Mac has been free for a minute (as PrepareQueue), then every six hours while Nightforge is open.
@MainActor
final class ShaderTidyWatch {
    static let calm: TimeInterval = 60
    static let every: TimeInterval = 6 * 60 * 60

    private var freeSince: Date?
    private var lastRound: Date?
    private(set) var round: Task<Void, Never>?
    /// Asked by the round between two files, off the main thread.
    private let stopped = LockedValue(false)

    /// One look, from the loop that watches the running games. `begin` gets the question whether to stop, and says whether
    /// the round came to its end; one that didn't goes on at the next chance.
    func look(free: Bool, now: Date = Date(), begin: @escaping @MainActor (@escaping @Sendable () -> Bool) async -> Bool) {
        guard free else { return stepAside() }
        let since = freeSince ?? now
        freeSince = since
        guard round == nil, now.timeIntervalSince(since) >= Self.calm, lastRound.map({ now.timeIntervalSince($0) >= Self.every }) ?? true else { return }
        stopped.withLock { $0 = false }
        round = Task { [stopped] in
            if await begin({ stopped.withLock { $0 } }) { lastRound = now } else { freeSince = nil }
            round = nil
        }
    }

    /// A start, a download, a move: the round ends after the file it's at.
    func stepAside() {
        freeSince = nil
        stopped.withLock { $0 = true }
    }
}

extension LibraryModel {
    /// One look, from the loop that watches the running games. `libraryKnown`: the library has been read.
    func lookAtShaderCaches(libraryKnown: Bool) {
        guard let places = ShaderTidy.Places.app else { return }
        let standing = ShaderTidy.Standing(
            libraryKnown: libraryKnown && SetupModel.isComplete,
            gameOrStart: gameUnderWay || GameBackdrop.isRaised || GameTest.active,
            loading: KeepAwake.isHolding || playerUpdates.isActive || backgroundUpdates.isUpdating || epic.isBusy || gog.isBusy,
            changing: move != nil || uninstallingID != nil || d3dMetalDialog != nil)
        shaderTidy.look(free: standing.isFree) { [weak self] stop in
            guard let self else { return true }
            let games = allGames.map { ShaderTidy.Seen($0, started: !LaunchPhase.seenSignatures($0.gameID).isEmpty) }
            // An imported D3DMetal 4 is in use while a game on this Mac may start on it.
            var fourAllowed = false
            for game in allGames where game.install != .notInstalled || game.missingDrive != nil {
                let profile = await ProfileStore.shared.profile(for: game.gameID)
                if GameOptionsStore.load(game.gameID).allowsD3DMetal4(profile: profile) { fourAllowed = true; break }
            }
            let beside = fourAllowed
            return await Task.detached(priority: .background) {
                // One started past Nightforge, which the library doesn't know: not now either.
                guard Engine.windowsGameRunningKnown == false else { return false }
                let standard = D3DMetalSupply.current(manifest: ComponentStore.localManifest(), componentsRoot: ComponentStore.shared.root)
                let inUse = ShaderTidy.versionsInUse(engine: Engine.installedWineNow(), rollback: .shared, standard: standard?.version,
                                                     session: Engine.launchD3DMetal, beside: beside ? D3DMetalVersions.imported4() : nil,
                                                     userCache: places.userCache)
                return ShaderTidy.round(games, places: places, versionsInUse: inUse, launchPrograms: { ShaderTidy.launchPrograms($0, steamRoot: places.steamRoot) },
                                        stop: stop)
            }.value
        }
    }
}

extension ShaderTidy {
    /// The programs Steam starts a game with, by name.
    static func launchPrograms(_ appID: Int, steamRoot: URL) -> [String] {
        SteamCatalog.launchEntries(appID: appID, steamRoot: steamRoot)
            .compactMap { $0.executable.split(whereSeparator: { $0 == "\\" || $0 == "/" }).last.map(String.init) }
    }
}

extension ShaderTidy.Seen {
    init(_ game: Game, started: Bool) {
        (id, name, self.started) = (game.gameID, game.name, started)
        // The Windows version a game left behind when it moved to its Mac version is still a game on this Mac.
        let leftover = game.platform == .mac ? game.windowsLeftoverDir : nil
        folder = leftover ?? game.installDir
        own = leftover != nil || game.bottle.isBuiltIn
        switch game.install {
        case _ where leftover != nil: place = .here
        case .notInstalled, .inStore: place = game.missingDrive != nil ? .away : .absent
        case .installed: place = game.platform == .mac ? .mac : .here
        case .downloading: place = game.platform == .mac ? .mac : .away
        }
    }
}
