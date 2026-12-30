import CryptoKit
import Foundation

/// When a save goes to GOG's or Epic's cloud and when one comes from there. gogdl and legendary go by times alone, and
/// both lose saves that way (docs/AUDIT-0.4-DATEIEN.md, tests/CloudSyncTest/probe.sh shows it with the programs
/// themselves): gogdl deletes in the cloud whatever this Mac doesn't have, legendary puts a new game's first ten minutes
/// on top of forty hours. So Nightforge decides, and they only carry.
///
/// The rule: Nightforge notes what this Mac and the cloud last had in common (`CloudSaveRecord`) – by content here, by the
/// store's own mark there, never by a clock. A save replaces another only where the other is the one noted, so the newer
/// one came out of it. Changed on both sides, or nothing noted and the two differ: nothing moves, the cloud stays as it is
/// and this Mac's saves are copied to Backups. And a save missing on one side is never a reason to delete it on the other.
struct CloudSaveRecord: Codable, Equatable {
    /// Where the saves are, for a start without a network, when the store can't say.
    var folder = ""
    /// The saves both had: the name (`SaveFolder.key`) and the SHA-256 of what was in it.
    var here: [String: String] = [:]
    /// The cloud's files then: GOG's by name with GOG's hash; Epic's states by their name alone.
    var there: [String: String] = [:]
    /// The names in the folder when a round last began or ended.
    var left: Set<String> = []
    /// What was in cloud files that differ from this Mac's, by the store's hash: fetched once to compare, not at every start.
    var seen: [String: String] = [:]
    /// Both sides were compared once by this rule: what 0.4.0 noted before says nothing any more.
    var compared = false
    /// What this Mac last sent, noted before it goes: it may arrive without a word coming back. Epic: and the state's name.
    var sent: [String: String] = [:]
    var sentAs: String?

    /// Before a round, network or not. What went away since the last one, no game took away: the folder was removed with its
    /// game, the Windows environment is a new one. A save of that name from now on didn't come out of the cloud's, and the
    /// cloud's comes back. An empty folder, or one with none of them left, has nothing in common with the cloud at all.
    /// `whole`: the cloud keeps states, not files (Epic); a single name that went says nothing there.
    mutating func beforeRound(_ names: Set<String>, whole: Bool = false) {
        let lost = left.subtracting(names)
        if names.isEmpty || !lost.isEmpty && lost == left {
            forget()
        } else if !whole {
            for name in lost { (here[name], there[name], sent[name]) = (nil, nil, nil) }
        }
        left = names
    }

    /// Nothing in common any more.
    mutating func forget() {
        here = [:]
        there = [:]
        sent = [:]
        sentAs = nil
    }

    /// Which files go where. `take`: new or changed in the cloud. `give`: new or changed here.
    struct Plan: Equatable {
        var take: Set<String> = []
        var give: Set<String> = []
        /// Why neither moves: the files that stand against each other.
        var conflict: Set<String> = []
    }

    /// A file changed on both sides is a conflict; so is one replaced here beside another replaced there, as a game's files
    /// belong together. Files only one side has stand in nobody's way: they go across, and nothing goes for them.
    func plan(here local: [String: String], there cloud: [String: String]) -> Plan {
        let take = Set(cloud.filter { there[$0.key] != $0.value }.keys), give = Set(local.filter { here[$0.key] != $0.value }.keys)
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
    var games: [String: CloudSaveRecord] = [:]

    mutating func belong(to name: String) {
        let mark = SHA256.hash(data: Data(name.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
        guard account != mark else { return }
        if account != nil { games = [:] }
        account = mark
    }

    /// Games removed with the folder their saves were in: the next one there begins anew.
    mutating func forgetSaves(in folder: URL) {
        let base = folder.standardizedFileURL.path + "/"
        for (key, record) in games where (record.folder + "/").hasPrefix(base) { games[key]?.forget() }
    }
}

extension CloudSaveRecord {
    /// What a start does first, network or not: an unfinished fetch is taken back, and the names in the folder are noted.
    /// `whole`: the fetch changes the folder as a whole (Epic), so what isn't in the copy came with it.
    func beforeStart(undo: URL, filter: SaveFilter = SaveFilter(), whole: Bool) -> CloudSaveRecord {
        let place = URL(fileURLWithPath: folder, isDirectory: true)
        var before = false
        if SaveUndo.isOpen(at: undo) {
            before = SaveUndo.takeBack(place, at: undo, came: whole ? CloudSaveBackup.files(in: place, filter: filter)?.map(\.path) ?? [] : [])
        }
        guard let files = CloudSaveBackup.files(in: place, filter: filter) else { return self }
        var record = self
        // The whole folder is as it was before the fetch: the names noted since were half a state's.
        if whole, before { record.left = Set(files.map { SaveFolder.key($0.path) }) }
        record.beforeRound(Set(files.map { SaveFolder.key($0.path) }), whole: whole)
        return record
    }

    /// After a round, network or not: what isn't there now, the game took away itself.
    func afterRound(filter: SaveFilter = SaveFilter()) -> CloudSaveRecord {
        guard let files = CloudSaveBackup.files(in: URL(fileURLWithPath: folder, isDirectory: true), filter: filter) else { return self }
        var record = self
        record.left = Set(files.map { SaveFolder.key($0.path) })
        return record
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

    /// nil where nothing can be said of it: more than saves take, a save that can't be read, two that differ in case alone.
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

/// The syncs that run: one at a time for a game, and whoever wants to quit can wait for them.
@MainActor
final class SaveSyncs {
    static let shared = SaveSyncs()
    private var running: [String: Task<CloudSaves.State, Never>] = [:]

    var isBusy: Bool { !running.isEmpty }

    /// nil when the game's sync before this one still ran after `patience`: a start doesn't wait for a hanging upload, and
    /// two at once would each decide by half the picture.
    func run(_ game: String, patience: TimeInterval = 60, _ work: @escaping @MainActor () async -> CloudSaves.State) async -> CloudSaves.State? {
        let limit = Date(timeIntervalSinceNow: patience)
        while let earlier = running[game] {
            guard await withDeadline(max(limit.timeIntervalSinceNow, 0), { await earlier.value }) != nil else { return nil }
        }
        let task = Task { await work() }
        running[game] = task
        defer { running[game] = nil }
        return await task.value
    }

    /// Until none runs, at most `limit` seconds.
    func finish(within limit: TimeInterval) async {
        let end = Date(timeIntervalSinceNow: limit)
        while let next = running.values.first, end.timeIntervalSinceNow > 0 {
            _ = await withDeadline(end.timeIntervalSinceNow) { await next.value }
            await Task.yield()
        }
    }
}
