import CryptoKit
import Foundation

/// When a save goes to GOG's or Epic's cloud and when one comes from there. gogdl and legendary go by times alone, and
/// both lose saves that way (docs/AUDIT-0.4-DATEIEN.md, tests/CloudSyncTest/probe.sh shows it with the programs
/// themselves): gogdl deletes in the cloud whatever this Mac doesn't have, legendary puts a new game's first ten minutes
/// on top of forty hours. So Nightforge decides, and they only carry – never in the game's own folder.
///
/// The rule: Nightforge notes what a save folder and the cloud last had in common (`CloudSaveRecord`) – by content here, by
/// the store's own mark there, never by a clock. A save replaces another only where the other is the one noted, so the newer
/// one came out of it. Changed on both sides, or nothing noted and the two differ: nothing moves, the cloud stays as it is
/// and this Mac's saves are copied to Backups. And a save missing on one side is never a reason to delete it on the other.
struct CloudSaveRecord: Codable, Equatable {
    /// Where the saves are (`CloudSaveRecords.path`). All of this is about that folder and no other.
    var folder = ""
    /// Since when it is there: one made anew in its place – the game removed and loaded again, a new Windows environment – is another.
    var made: Double?
    /// The saves both had: the name (`SaveFolder.key`) and the SHA-256 of what was in it.
    var here: [String: String] = [:]
    /// The cloud's files then: GOG's by name with GOG's hash; Epic's states by their name alone.
    var there: [String: String] = [:]
    /// The names in the folder when a round last began or ended.
    var left: Set<String> = []
    /// What the cloud has that differs from this Mac's: fetched once to compare, not at every start. GOG's files by GOG's hash;
    /// Epic's newest state by name, and the list it was the newest of.
    var seen: [String: String] = [:]
    var seenOf: Set<String> = []
    /// Both sides were compared once by this rule: what 0.4.0 noted before says nothing any more.
    var compared = false
    /// What this Mac last sent, noted before it goes: it may arrive without a word coming back.
    var sent: [String: String] = [:]
    /// Epic: the state that is.
    var sentAs: String?
    /// Since when the store says something that is hard to believe: nothing there where there was something, half a state.
    var doubtful: Date?
    /// A round began, and it isn't known that all of it is in the cloud.
    var open = false
    /// Epic: a game that crashed while it saved left one empty, and what was in it is in the cloud alone.
    var hollow = false
    /// GOG: the folder was made anew while a round was open. Taken for the game's own work, and it may have been the player's: the
    /// old one deleted by hand, and begun again. So the cloud's goes to Backups before a save of this folder replaces one there.
    /// Optional, for notes from before there was this.
    var anew: Bool?
    /// The save folder's place below the game's, where a link on the way leads out of it (`folder` is where the link ends).
    var link: String?

    /// Before a round, network or not, and for one whose end nobody saw. What went away since the last one, no game took away:
    /// a save of that name from now on didn't come out of the cloud's, and the cloud's comes back. An empty folder, or another
    /// one in its place, has nothing in common with the cloud at all.
    /// `whole`: the cloud keeps states, not files (Epic); a single name that went says nothing there.
    /// `loaded`: while which times downloads and updates wrote to the game's folder. A folder made anew while a round is open
    /// and not then is the game's own work: some write their saves beside the old ones and change the folders over.
    mutating func beforeRound(_ names: Set<String>, made now: Double?, whole: Bool = false, loaded: [ClosedRange<Date>] = []) {
        let own = open && now.map { loaded.contains(Date(timeIntervalSince1970: $0)) } != true
        if names.isEmpty || made != now && !own {
            forget()
        } else if !whole {
            if made != now { anew = true }
            for name in left.subtracting(names) { forget(name) }
        }
        (left, made) = (names, now)
    }

    /// Nothing in common any more.
    mutating func forget() { (here, there, sent, sentAs, hollow, anew) = ([:], [:], [:], nil, false, nil) }
    private mutating func forget(_ name: String) { (here[name], there[name], sent[name]) = (nil, nil, nil) }

    /// Whether something is to be believed that the store has been saying since `doubtful`: noted now, if it's the first time.
    mutating func believes(after wait: TimeInterval, now: Date = Date()) -> Bool {
        guard let since = doubtful else {
            doubtful = now
            return false
        }
        return now.timeIntervalSince(since) >= wait
    }

    /// Which files go where. `take`: new or changed in the cloud. `give`: new or changed here.
    struct Plan: Equatable {
        var take: Set<String> = []
        var give: Set<String> = []
        /// Why neither moves: the files that stand against each other.
        var conflict: Set<String> = []
    }

    /// A file changed on both sides is a conflict; so is one replaced here beside another replaced there, as a game's files
    /// belong together. Files only one side has stand in nobody's way: they go across, and nothing goes for them. One the cloud
    /// had and doesn't have any more goes up again: nobody knows why it went, and it would be on this Mac alone.
    func plan(here local: [String: String], there cloud: [String: String]) -> Plan {
        let take = Set(cloud.filter { there[$0.key] != $0.value }.keys), give = Set(local.filter { here[$0.key] != $0.value || cloud[$0.key] == nil }.keys)
        let both = take.intersection(give), replacedHere = take.intersection(local.keys), replacedThere = give.intersection(cloud.keys)
        if !both.isEmpty { return Plan(conflict: both) }
        if !replacedHere.isEmpty, !replacedThere.isEmpty { return Plan(conflict: replacedHere.union(replacedThere)) }
        return Plan(take: take, give: give)
    }
}

/// The records of one store, with the account they are about: another account's cloud has nothing in common with this Mac.
struct CloudSaveRecords: Codable, Equatable {
    /// Not its name: a mark that tells one from another.
    var account: String?
    /// By game – and at GOG the save folder's name – and the folder (`key`): the Mac version and the Windows version of a game
    /// share a cloud but not a folder, and what one of them had in common with it says nothing about the other's saves.
    var games: [String: CloudSaveRecord] = [:]
    /// Which games keep saves with the store, once it was asked – each version by itself (`GOGStore.hasCloudSaves`).
    var cloud: [String: Bool] = [:]
    /// When a download or an update began, and while which time the last one came, until the game is started: what it brings along
    /// was written then (gogdl and legendary leave a file the time they wrote it at).
    var loading: [String: Date] = [:]
    var loaded: [String: ClosedRange<Date>] = [:]
    /// The ones before that, each by itself: between two the game may have been played past Nightforge. Optional, for notes from before there was this.
    var earlier: [String: [ClosedRange<Date>]]?
    /// By game and folder: the saves of a round that wasn't in the cloud when an update began. Where one isn't there any more
    /// afterwards, the round is in Backups alone. Optional, for notes from before there was this.
    var unsent: [String: [String: [String: String]]]?

    private static func mark(_ text: String) -> String { SHA256.hash(data: Data(text.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined() }

    mutating func belong(to name: String) {
        let mark = Self.mark(name)
        guard account != mark else { return }
        if account != nil { (games, unsent) = ([:], nil) }
        account = mark
    }

    /// A folder with every link on the way followed, also where its end isn't there (any more).
    static func path(_ folder: URL) -> String {
        var there = folder.standardizedFileURL, rest = ""
        while there.pathComponents.count > 1, !FileManager.default.fileExists(atPath: there.path) {
            rest = "/" + there.lastPathComponent + rest
            there.deleteLastPathComponent()
        }
        let real = Engine.realPath(there)
        return (real == "/" && !rest.isEmpty ? "" : real) + rest
    }

    static func key(_ game: String, _ folder: URL) -> String { game + "@" + mark(path(folder)) }

    /// The saves from before a fetch for this record, in the store's folder.
    static func undo(_ key: String, in store: URL) -> URL {
        store.appendingPathComponent("Undo/\(CloudSaveBackup.safe(String(key.prefix { $0 != "@" }), fallback: "Saves")) \(mark(key))", isDirectory: true)
    }

    /// `unsent`: for an update (`saves(of:in:)`).
    mutating func downloadBegins(_ game: String, unsent saves: [String: [String: String]] = [:], now: Date = Date()) {
        if loading[game] == nil {  // else one was cut off, nobody knows when: that one goes on
            if let came = loaded.removeValue(forKey: game) { earlier = (earlier ?? [:]).merging([game: [came]]) { $0 + $1 } }
            loading[game] = now
        }
        for (folder, saves) in saves where isUnsent(game, folder) {
            unsent = unsent ?? [:]
            unsent![game, default: [:]][folder, default: [:]].merge(saves) { first, _ in first }  // an update before this one was first
        }
    }

    /// Nothing says that the last round's saves in this folder are in the cloud.
    private func isUnsent(_ game: String, _ folder: String) -> Bool {
        let noted = games.filter { ($0.key.hasPrefix(game + "/") || $0.key.hasPrefix(game + "@")) && $0.value.folder == folder }
        return noted.isEmpty || noted.contains(where: \.value.open)
    }

    /// The saves in an update's reach that aren't in the cloud yet, without what came with the game.
    func saves(of game: String, in reach: [CloudSaveBackup.Source]) -> [String: [String: String]] {
        reach.reduce(into: [:]) { all, source in
            let folder = Self.path(source.folder), came = times(game)
            guard isUnsent(game, folder), let saves = SaveFolder.read(source.folder, filter: source.filter)?.saves else { return }
            all[folder] = saves.filter { $0.value.size > 0 && !came.contains($0.value.modified) }.mapValues(\.hash)
        }
    }

    /// Whether an update took one of those away: that round can't go up any more, and nobody says it did.
    func isReplaced(_ game: String, filter: SaveFilter = SaveFilter()) -> Bool {
        unsent?[game]?.contains { folder, saves in
            let now = SaveFolder.read(URL(fileURLWithPath: folder, isDirectory: true), filter: filter)?.hashes ?? [:]
            return saves.contains { now[$0.key] != $0.value }
        } == true
    }

    mutating func downloadEnded(_ game: String, now: Date = Date()) {
        if let began = loading.removeValue(forKey: game) { loaded[game] = began...max(began, now) }
    }

    /// A download and the updates since, each by itself. One that was cut off, nobody knows when: until now.
    func times(_ game: String, now: Date = Date()) -> [ClosedRange<Date>] {
        (earlier?[game] ?? []) + [loaded[game], loading[game].map { $0...max($0, now) }].compactMap { $0 }
    }

    /// The game is started: its saves are the player's from now on. True when there was something to forget.
    mutating func starts(_ game: String) -> Bool {
        let (began, came, lay) = (loading.removeValue(forKey: game), loaded.removeValue(forKey: game), unsent?.removeValue(forKey: game))
        earlier?[game] = nil
        return began != nil || came != nil || lay != nil
    }

    /// The times in which files came to `saves` with the game, as long as nobody has started it. None for saves outside its folder.
    func loadedWith(_ game: String, _ folder: URL, _ saves: URL) -> [ClosedRange<Date>] {
        (Self.path(saves) + "/").hasPrefix(Self.path(folder) + "/") || CloudSaveBackup.names(folder, saves) ? times(game) : []
    }
    func loadedWith(_ game: String, _ folder: URL, _ record: CloudSaveRecord) -> [ClosedRange<Date>] { loadedWith(game, folder, record.place(in: folder)) }

    /// The save folders noted of a game that lie in `folder`, under their names at the store. All of them: where the store moved
    /// one, two have the same name.
    func folders(of game: String, in folder: URL) -> [CloudSaveBackup.Source] {
        let linked = games.filter { $1.link != nil && Self.path($1.place(in: folder)) == $1.folder }.map(\.key)
        return Set(keys(in: Self.path(folder)) + linked).filter { $0.hasPrefix(game + "/") }.compactMap { key in
            guard let end = key.lastIndex(of: "@") else { return nil }
            return CloudSaveBackup.Source(name: String(key[..<end].dropFirst(game.count + 1)), folder: URL(fileURLWithPath: games[key]!.folder, isDirectory: true))
        }.sorted { ($0.name, $0.folder.path) < ($1.name, $1.folder.path) }
    }

    /// A round of a game is with the store. The saves of its other version stay as they are until that one is started. `isReplaced`: an
    /// update took a save of it away, and no later sync says that it went up: that stays noted until the game is started.
    mutating func close(_ game: String, isReplaced: Bool) {
        for key in games.keys where key.hasPrefix(game) { games[key]?.open = false }
        if !isReplaced { unsent?[String(game.dropLast())] = nil }
    }

    /// The game was started again while a round's sync still ran: what is open now is the game's new round.
    mutating func reopen(_ keys: Set<String>) { for key in keys { games[key]?.open = true } }

    func open(_ game: String) -> Set<String> { Set(games.filter { $0.key.hasPrefix(game) && $0.value.open }.keys) }

    private func keys(in base: String) -> [String] { games.keys.filter { (games[$0]!.folder + "/").hasPrefix(base + "/") } }

    /// Games removed with the folder their saves were in: the next one there begins anew.
    mutating func forgetSaves(in folder: URL) {
        for key in keys(in: Self.path(folder)) { games[key]?.forget() }
        unsent = unsent?.mapValues { $0.filter { !($0.key + "/").hasPrefix(Self.path(folder) + "/") } }
    }

    /// A game moved with the folder its saves are in, the old one still there: what is noted goes along, an unfinished fetch too.
    mutating func move(from old: URL, to new: URL, store: URL) {
        let from = Self.path(old), to = Self.path(new)
        unsent = unsent?.mapValues { Dictionary($0.map { (($0.key + "/").hasPrefix(from + "/") ? to + $0.key.dropFirst(from.count) : $0.key, $0.value) }) { first, _ in first } }
        for key in keys(in: from) {
            guard var record = games.removeValue(forKey: key), let end = key.lastIndex(of: "@") else { continue }
            let before = URL(fileURLWithPath: record.folder, isDirectory: true), after = URL(fileURLWithPath: to + record.folder.dropFirst(from.count), isDirectory: true)
            if record.made != SaveFolder.made(before) { record.forget() }  // it wasn't the folder noted any more
            (record.folder, record.made) = (Self.path(after), SaveFolder.made(after))
            let moved = Self.key(String(key[..<end]), after), undo = Self.undo(moved, in: store)
            games[moved] = record
            try? FileManager.default.removeItem(at: undo)
            try? FileManager.default.moveItem(at: Self.undo(key, in: store), to: undo)
        }
    }
}

/// When a sync runs: before a game starts (the cloud's newer saves come), after it ended (this Mac's go up), or later for a
/// round whose end Nightforge didn't see – it had quit, the Mac went off.
enum SaveRound { case start, end, missed }

extension CloudSaveRecord {
    /// Where the saves are, by the way through the game's folder where there is one.
    func place(in game: URL) -> URL { link.map { game.appendingPathComponent($0, isDirectory: true) } ?? URL(fileURLWithPath: folder, isDirectory: true) }

    /// Notes that way: `saves` as the store names it.
    func reached(_ saves: URL, in game: URL) -> CloudSaveRecord {
        var record = self
        record.link = CloudSaveBackup.names(game, saves) && !(CloudSaveRecords.path(saves) + "/").hasPrefix(CloudSaveRecords.path(game) + "/")
            ? String(saves.standardizedFileURL.path.dropFirst(game.standardizedFileURL.path.count + 1)) : nil
        return record
    }

    /// Whether the look before a start may take an unfinished fetch back: the game may have been played on what that one left, so the
    /// folder goes to Backups first, as it is. `key`: the record's.
    func mayTakeBack(_ key: String, undo: URL, filter: SaveFilter = SaveFilter(), game: String, store: String, free: @escaping @Sendable (URL) -> Int64) async -> Bool {
        guard SaveUndo.isOpen(at: undo) else { return true }
        let place = URL(fileURLWithPath: folder, isDirectory: true), name = key[..<(key.lastIndex(of: "@") ?? key.endIndex)].split(separator: "/", maxSplits: 1).dropFirst().first
        return await CloudSaveBackup.beforeFetch([.init(name: name.map(String.init) ?? place.lastPathComponent, folder: place, filter: filter)], game: game, store: store, free: free)
    }

    /// What a round does first, network or not: an unfinished fetch is taken back before a start, if it may be (`mayTakeBack`), and the
    /// names in the folder are noted. `whole`: the store keeps states (Epic), so what isn't in the copy came with the fetch. `loaded`: as in `beforeRound`.
    func looked(_ round: SaveRound, undo: URL, takesBack: Bool, filter: SaveFilter = SaveFilter(), whole: Bool, loaded: [ClosedRange<Date>] = []) -> CloudSaveRecord {
        let place = URL(fileURLWithPath: folder, isDirectory: true), drive = folder.split(separator: "/")
        // On a drive that isn't plugged in: nothing went away.
        if drive.count > 1, drive[0] == "Volumes", !FileManager.default.fileExists(atPath: "/Volumes/" + drive[1]) { return self }
        if round == .start, takesBack, SaveUndo.isOpen(at: undo) {
            SaveUndo.takeBack(place, at: undo, came: whole ? CloudSaveBackup.files(in: place, filter: filter)?.map(\.path) ?? [] : [])
        }
        var listed = true
        guard let files = CloudSaveBackup.files(in: place, filter: filter, unlisted: { listed = false }) else {
            guard round == .start, !listed else { return self }
            // Nobody can say whether the saves began anew here. Without that the cloud's aren't this Mac's to replace.
            var record = self
            record.forget()
            record.open = true
            return record
        }
        // GOG's cloud has no empty files: one is what a game that crashed while it saved leaves, and the save is lost here.
        let empty = Set(files.filter { !whole && $0.size == 0 }.map { SaveFolder.key($0.path) }), names = Set(files.map { SaveFolder.key($0.path) }).subtracting(empty)
        var record = self
        if round == .end {
            for name in empty { record.forget(name) }
            (record.left, record.made) = (names, SaveFolder.made(place))  // what isn't there now, the game took away itself
        } else {
            record.beforeRound(names, made: SaveFolder.made(place), whole: whole, loaded: loaded)
        }
        // One a download or an update put over a save: nobody played it, so it has nothing in common with the cloud's, which comes back.
        // After a round, too: an update may have come before it.
        for file in files where loaded.contains(file.modified) {
            let name = SaveFolder.key(file.path), noted = [record.here[name], record.sent[name]].compactMap { $0 }
            guard !noted.isEmpty, let now = try? ComponentStore.sha256(of: place.resolvingSymlinksInPath().appendingPathComponent(file.path)), noted.contains(where: { $0 != now }) else { continue }
            record.forget(name)
            if whole { (record.there, record.sent, record.sentAs) = ([:], [:], nil) }
        }
        if round == .start { record.open = true }
        return record
    }
}

extension [ClosedRange<Date>] {
    func contains(_ date: Date) -> Bool { contains { $0.contains(date) } }
}

extension CloudSaveBackup {
    private static var folder: URL { Engine.supportDir.appendingPathComponent("Backups", isDirectory: true) }

    /// Before an update, which may put a file of its own over a save in the game's folder: the last round may be on this Mac
    /// alone. False when there's no room for the copy. A folder that can't be copied for another reason – it holds more than
    /// saves take – holds no update up: the game would never get one again.
    static func beforeUpdate(_ sources: [Source], game: String, store: String, backups: URL = folder,
                             free: @escaping @Sendable (URL) -> Int64 = { ExternalDrive.free(at: $0) }) async -> Bool {
        guard !sources.isEmpty else { return true }
        let outcome = await Task.detached(priority: .userInitiated) { run(sources, game: game, store: store, backups: backups, free: free) }.value
        if let text = line(outcome, game: game, store: store) { GameLog.note(text) }
        return outcome != .noRoom
    }

    /// The copies of a save folder, by its name in a backup, that were made since all of `since` are there: that folder itself,
    /// and the game as it is installed now – its other version's saves go by the same name.
    static func copies(of name: String, game: String, store: String, since: [URL], backups: URL = folder) -> [URL] {
        let made = since.map { SaveFolder.made($0) ?? .infinity }.max() ?? .infinity
        return own(folders(in: backups), prefix: prefix(game: game, store: store)).map { backups.appendingPathComponent($0, isDirectory: true) }
            .filter { SaveFolder.made($0).map { $0 >= made } == true }.map { $0.appendingPathComponent(safe(name, fallback: "Saves"), isDirectory: true) }
    }
}

/// Which files of a save folder are saves: Epic's include and exclude lists for a game, which matter where the saves lie in
/// the game's own folder. Matched as legendary 0.21.1 does: a folder by its beginning, an ending, or a pattern whose `*`
/// goes through folders too.
struct SaveFilter: Equatable, Sendable {
    var include: [String] = []
    var exclude: [String] = []

    func keeps(_ path: String) -> Bool {
        if !include.isEmpty { return Self.matches(path, include) && !Self.matches(path, exclude) }
        return exclude.isEmpty || !Self.matches(path, exclude)
    }

    private static func matches(_ path: String, _ patterns: [String]) -> Bool {
        patterns.contains { pattern in
            pattern.hasSuffix("/") && path.hasPrefix(pattern) || path.hasSuffix(pattern) || fnmatch(pattern, path, FNM_NOESCAPE) == 0
        }
    }
}

/// A save folder as it is: every save with what is in it.
struct SaveFolder: Equatable, Sendable {
    struct Save: Equatable, Sendable {
        /// Below the folder, spelled as on the disk.
        let path: String
        let size: Int64
        let modified: Date
        let hash: String
    }

    var saves: [String: Save] = [:]

    var names: Set<String> { Set(saves.keys) }
    var hashes: [String: String] { saves.mapValues(\.hash) }
    var paths: [String] { saves.values.map(\.path).sorted() }
    var newest: Date? { saves.values.map(\.modified).max() }

    /// One name for a file however it is spelled: Windows and the Mac's usual disk tell neither case nor the two ways to
    /// write "é" apart.
    static func key(_ path: String) -> String { path.precomposedStringWithCanonicalMapping.lowercased() }

    /// When the folder was made (`CloudSaveRecord.made`).
    static func made(_ folder: URL) -> Double? {
        var info = stat()
        guard stat(folder.path, &info) == 0 else { return nil }
        return Double(info.st_birthtimespec.tv_sec) + Double(info.st_birthtimespec.tv_nsec) / 1e9
    }

    /// How the folders in `paths` are spelled, by their key.
    static func folders(of paths: [String]) -> [String: String] {
        var found: [String: String] = [:]
        for path in paths {
            var folder = path[...]
            while let end = folder.lastIndex(of: "/") {
                folder = folder[..<end]
                guard found.updateValue(String(folder), forKey: key(String(folder))) == nil else { break }  // and so the ones above it
            }
        }
        return found
    }

    /// `path` with its folders as they are spelled there: the disk has one folder for both spellings.
    static func spelled(_ path: String, as folders: [String: String]) -> String {
        var end = path.endIndex
        while let slash = path[..<end].lastIndex(of: "/") {
            if let folder = folders[key(String(path[..<slash]))] { return folder + path[slash...] }
            end = slash
        }
        return path
    }

    /// Whether a save from the cloud may go to `path`: nothing is there, or a save of this folder's, or the empty file a crash left.
    /// A link, a folder, a file behind a link are not Nightforge's to replace.
    func takes(_ path: String, in folder: URL) -> Bool {
        if saves[Self.key(path)] != nil { return true }
        let target = folder.appendingPathComponent(path)
        guard let there = try? FileManager.default.attributesOfItem(atPath: target.path) else { return Engine.isInside(target, folder) }
        return there[.type] as? FileAttributeType == .typeRegular && there[.size] as? Int == 0 && Engine.isInside(target, folder)
    }

    /// More than Nightforge copies to Backups before a fetch, so it isn't synced either.
    static func isTooLarge(_ folder: URL, filter: SaveFilter = SaveFilter()) -> Bool {
        var listed = true
        return CloudSaveBackup.files(in: folder, filter: filter, unlisted: { listed = false }) == nil && listed
    }

    /// Whether all of the cloud's saves were in this folder, as they are: a copy of a folder that 0.4.0 made before a start.
    func held(_ theirs: [String: String]) -> Bool { !theirs.isEmpty && theirs.allSatisfy { saves[$0.key]?.hash == $0.value } }

    /// nil where nothing can be said of it: more than saves take, a save or a folder that can't be read, two that differ in case alone.
    static func read(_ folder: URL, filter: SaveFilter = SaveFilter()) -> SaveFolder? {
        guard let files = CloudSaveBackup.files(in: folder, filter: filter) else { return nil }
        let base = folder.resolvingSymlinksInPath()
        var found = SaveFolder()
        for file in files {
            guard let hash = try? ComponentStore.sha256(of: base.appendingPathComponent(file.path)),
                  found.saves.updateValue(Save(path: file.path, size: file.size, modified: file.modified, hash: hash), forKey: key(file.path)) == nil
            else { return nil }
        }
        return found
    }
}

/// Copies whose names stay as they are, byte for byte. Foundation writes "é" as two signs; gogdl takes that for another file
/// and the one in the cloud for a missing one, which it deletes.
enum ExactCopy {
    static let unfinished = ".nightforge-"

    /// Takes away what a copy that was cut off left in `folder`.
    static func tidy(_ folder: URL) {
        for bytes in names(in: folder) {
            let name = String(decoding: bytes, as: UTF8.self)
            guard let mark = name.range(of: unfinished, options: .backwards), UUID(uuidString: String(name[mark.upperBound...])) != nil else { continue }
            unlink(folder.path + "/" + name)
        }
    }

    /// `from` as `path` below `folder`, in one step: whoever reads it meanwhile sees the old file or the new one.
    static func put(_ from: URL, at path: String, in folder: URL, modified: Date? = nil) throws {
        try makeFolder(of: path, in: folder)
        let target = folder.path + "/" + path, staged = target + unfinished + UUID().uuidString
        defer { unlink(staged) }
        guard copyfile(from.path, staged, nil, copyfile_flags_t(COPYFILE_CLONE)) == 0 else { throw failure() }
        chflags(staged, 0)  // the Finder's "Locked" comes along with a copy and would hold the next one up
        if let modified { try stamp(staged, modified) }
        guard rename(staged, target) == 0 else { throw failure() }
    }

    /// An empty file that only has a name. Never one that is there already under another spelling.
    static func name(_ path: String, in folder: URL, modified: Date) throws {
        try makeFolder(of: path, in: folder)
        let file = open(folder.path + "/" + path, O_CREAT | O_EXCL | O_WRONLY, 0o600)
        guard file >= 0 else { throw failure() }
        close(file)
        try stamp(folder.path + "/" + path, modified)
    }

    static func stamp(_ path: String, _ date: Date) throws {
        let time = timeval(tv_sec: Int(date.timeIntervalSince1970.rounded(.down)), tv_usec: 0)
        guard utimes(path, [time, time]) == 0 else { throw failure() }
    }

    /// The names below `folder` as the disk has them, for whoever compares bytes.
    static func names(in folder: URL) -> Set<[UInt8]> {
        var found: Set<[UInt8]> = [], waiting = [""]
        while let below = waiting.popLast() {
            guard let listing = opendir(folder.path + "/" + below) else { continue }
            defer { closedir(listing) }
            while let entry = readdir(listing) {
                let name = withUnsafePointer(to: &entry.pointee.d_name) { $0.withMemoryRebound(to: CChar.self, capacity: Int(entry.pointee.d_namlen) + 1) { String(cString: $0) } }
                guard name != ".", name != ".." else { continue }
                if entry.pointee.d_type == DT_DIR { waiting.append(below + name + "/") } else { found.insert(Array((below + name).utf8)) }
            }
        }
        return found
    }

    private static func makeFolder(of path: String, in folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var below = folder.path
        for part in path.split(separator: "/").dropLast() {
            below += "/" + part
            guard mkdir(below, 0o755) == 0 || errno == EEXIST else { throw failure() }
        }
    }

    private static func failure() -> Error { POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
}

/// The saves as they were, kept while the cloud's replace them. The copy being there says that it never came to an end –
/// Nightforge quit, the network went, the Mac lost its power – and the next look puts them back.
enum SaveUndo {
    static func begin(_ saves: SaveFolder, in folder: URL, at undo: URL) throws {
        let staging = undo.appendingPathExtension("new")
        for old in [staging, undo.appendingPathExtension("done")] { try? FileManager.default.removeItem(at: old) }
        defer { try? FileManager.default.removeItem(at: staging) }  // half a copy, on a disk that is full now
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
        for path in saves.paths { try ExactCopy.put(folder.appendingPathComponent(path), at: path, in: staging) }
        try FileManager.default.moveItem(at: staging, to: undo)
    }

    static func isOpen(at undo: URL) -> Bool { FileManager.default.fileExists(atPath: undo.path) }

    /// Out of the way in one step: half a copy would be put back as if it were the whole one.
    static func end(at undo: URL) {
        let done = undo.appendingPathExtension("done")
        try? FileManager.default.removeItem(at: done)
        try? FileManager.default.moveItem(at: undo, to: done)
        try? FileManager.default.removeItem(at: done)
    }

    /// Puts the saves back. `came`: files the unfinished change may have brought; the ones that weren't there before go.
    /// False when something couldn't be put back: the copy stays for the next try.
    @discardableResult
    static func takeBack(_ folder: URL, at undo: URL, came: [String]) -> Bool {
        let fm = FileManager.default
        ExactCopy.tidy(folder)
        guard let before = CloudSaveBackup.files(in: undo) else { return false }
        let kept = Set(before.map { SaveFolder.key($0.path) })
        do {
            for file in before where !fm.contentsEqual(atPath: undo.appendingPathComponent(file.path).path, andPath: folder.appendingPathComponent(file.path).path) {
                try ExactCopy.put(undo.appendingPathComponent(file.path), at: file.path, in: folder)
            }
            for path in came where !kept.contains(SaveFolder.key(path)) && fm.fileExists(atPath: folder.appendingPathComponent(path).path) {
                try fm.removeItem(at: folder.appendingPathComponent(path))
            }
        } catch {
            GameLog.note("The saves from before an unfinished fetch couldn't all be put back (\(error.localizedDescription)): the next look tries again")
            return false
        }
        end(at: undo)
        return true
    }
}

/// One sync, as the start of its game sees it. The start waits for the cloud's saves, but not for ever and not for what only
/// goes up; and once the game runs nothing may come into its folder any more: it has read the old save and would write over
/// the new one.
final class SaveTurn: @unchecked Sendable {
    private let lock = NSLock()
    private var closed = false, hurried = false, copied = false, calledOff = false, changed = false
    private var waiting: ((CloudSaves.State) -> Void)?

    init(_ waiting: ((CloudSaves.State) -> Void)? = nil) { self.waiting = waiting }

    /// Puts files in place, and a start that is about to begin waits for that. nil: the game has started, nothing was done.
    func place<T>(_ work: () -> T) -> T? { lock.withLock { closed || calledOff ? nil : work() } }

    func close() { lock.withLock { closed = true } }
    /// The game was started before this one was through.
    var isClosed: Bool { lock.withLock { closed } }

    /// What goes up from here on is a copy, so an update may begin beside it. False: one has begun, and nothing goes up any more.
    func goesUp() -> Bool {
        lock.withLock {
            copied = !calledOff
            return copied
        }
    }

    /// Whether an update may begin beside this one. `now`: whatever it is at. It is called off then: it may have looked at the
    /// update's files, so nothing of it counts. Asked on the main thread, so never waiting for files that are being put in place.
    func makesWay(_ now: Bool) -> Bool {
        guard lock.try() else { return false }
        defer { lock.unlock() }
        if now, !copied { calledOff = true }
        return copied || calledOff
    }
    var isCalledOff: Bool { lock.withLock { calledOff } }

    /// The saves changed between the look and the copy: something still writes there.
    func noteChanged() { lock.withLock { changed = true } }
    func takeChanged() -> Bool {
        lock.withLock {
            defer { changed = false }
            return changed
        }
    }

    /// The game's next sync waits for this one. One for a round nobody saw the end of leaves its upload to that then: a start
    /// lets it go up beside the game.
    func hurry() { lock.withLock { hurried = true } }
    var isHurried: Bool { lock.withLock { hurried } }

    /// The game can start: what follows only goes up.
    func settle(_ state: CloudSaves.State) {
        let tell = lock.withLock { () -> ((CloudSaves.State) -> Void)? in
            closed = true
            defer { waiting = nil }
            return waiting
        }
        tell?(state)
    }
}

/// The syncs that run: one at a time for a game, and whoever wants to quit can wait for them.
@MainActor
final class SaveSyncs {
    static let shared = SaveSyncs()
    /// So long an update waits for a sync, and a round that found its game still writing for the game. (The tests don't.)
    var patience: TimeInterval = 30, settles: TimeInterval = 4
    private var running: [String: (task: Task<Void, Never>, turn: SaveTurn)] = [:]
    /// The games whose files an update changes.
    private var updating: Set<String> = []
    /// Since when an update waited for a sync that didn't end, and when it gave up.
    private var waited: [String: (since: Date, until: Date)] = [:]
    /// Counts each game's starts: a missed round that waited meanwhile isn't its last one any more.
    var starts: [String: Int] = [:]

    var isBusy: Bool { !running.isEmpty }

    /// nil when the game's sync before this one still ran after `patience`: a start doesn't wait for a hanging upload, and
    /// two at once would each decide by half the picture. The game starts then, and that sync puts nothing in place any more.
    /// Nor does one run while an update changes the game's files.
    func run(_ game: String, patience: TimeInterval = 60, _ work: @escaping @MainActor (SaveTurn) async -> CloudSaves.State) async -> CloudSaves.State? {
        // The update before this start has waited for the same sync: that counts.
        let before = waited.removeValue(forKey: game).flatMap { $0.until.timeIntervalSinceNow > -5 ? $0.since : nil }
        let limit = (before ?? Date()).addingTimeInterval(patience)
        while running[game]?.turn.isCalledOff == false || updating.contains(game) {
            guard let earlier = running[game], !earlier.turn.isCalledOff else {
                guard limit.timeIntervalSinceNow > 0, !Task.isCancelled else { return nil }
                try? await Task.sleep(for: .milliseconds(100))
                continue
            }
            earlier.turn.hurry()
            guard await withDeadline(max(limit.timeIntervalSinceNow, 0), { await earlier.task.value }) != nil else {
                await Engine.offMain { earlier.turn.close() }
                return nil
            }
        }
        return await withCheckedContinuation { continuation in
            let turn = SaveTurn { continuation.resume(returning: $0) }
            let task = Task {
                let state = await work(turn)
                if running[game]?.turn === turn { running[game] = nil }
                turn.settle(state)
            }
            running[game] = (task, turn)
        }
    }

    /// An update is about to change the game's files. It waits for the sync that runs, which would take a file of the update's for
    /// a save, until that one has its copy of them, and the next sync waits for `updateEnds`. False when it hadn't after `patience`:
    /// no update now. `isOpen`: the last round isn't in the cloud yet. Then it goes there first (`send`), as the update may put a file
    /// of its own over it. That one holds no update up: after `patience` nothing of it goes up any more.
    func updateBegins(_ game: String, patience: TimeInterval? = nil, isOpen: @MainActor () -> Bool = { false }, send: @escaping @MainActor () async -> Void = {}) async -> Bool {
        let since = Date(), patience = patience ?? self.patience
        var sending = false
        while !Task.isCancelled {
            let late = Date().timeIntervalSince(since) >= patience, sync = running[game]?.turn
            if !updating.contains(game) {
                if sync == nil, !sending, !late, isOpen() {
                    sending = true
                    Task { await send() }
                } else if sync?.makesWay(late && sending) != false {
                    updating.insert(game)
                    return true
                }
            }
            if late {
                waited[game] = (since, Date())
                return false
            }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return false
    }

    func updateEnds(_ game: String) { updating.remove(game) }

    /// The game starts now, whoever let it.
    func gameStarts(_ game: String) {
        starts[game, default: 0] += 1
        running[game]?.turn.close()
    }

    /// Until none runs, at most `limit` seconds.
    func finish(within limit: TimeInterval) async {
        let end = Date(timeIntervalSinceNow: limit)
        while let next = running.values.first, end.timeIntervalSinceNow > 0 {
            _ = await withDeadline(end.timeIntervalSinceNow) { await next.task.value }
            await Task.yield()
        }
    }
}
