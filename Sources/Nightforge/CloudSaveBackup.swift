import Foundation

/// Before a store's own cloud sync fetches saves (legendary for Epic, gogdl for GOG), what lies in the game's save
/// folder is copied to Nightforge's Backups folder. Both tools go by time alone and take this Mac's saves away before
/// the cloud's are in place (docs/AUDIT-0.4-DATEIEN.md, findings 2 and 3): a session played here that never went up
/// is gone once another machine's newer save arrives. Nobody sees the copy being made and nobody is asked; it is
/// where a lost save can be found again.
///
/// One folder per backup, beside the ones a switch between a game's versions leaves (`SaveTransfer.backupFolder`):
/// `Backups/<Game>-<Store>-cloud-saves-<yyyy-MM-dd-HHmmss>/<save folder>/…`. Only when none of the game's backups holds
/// the same saves already; the last three are kept, and up to twenty as long as they take little room.
enum CloudSaveBackup {
    /// A save folder to copy; `name` is its folder in the backup.
    struct Source: Equatable, Sendable {
        let name: String
        let folder: URL
        /// Which of its files are saves, where the folder holds more than those (the game's own folder).
        var filter = SaveFilter()
        /// The cloud's saves, fetched to be copied: their times come from the fetch, so what is in them tells them apart.
        var isCloud = false

        static func cloud(_ folder: URL) -> Source { Source(name: "Cloud", folder: folder, isCloud: true) }
    }

    /// A save, by what tells a changed one from the one in the last backup.
    struct File: Equatable, Sendable {
        let path: String  // below its save folder
        let size: Int64
        let modified: Date
    }

    enum Outcome: Equatable, Sendable {
        case saved(URL)
        /// No saves there.
        case nothing
        /// A backup holds these saves already.
        case unchanged
        /// More than saves take: too much to copy before every start.
        case tooLarge
        case noRoom
        case failed(String)

        /// Every save there was is in Backups.
        var isKept: Bool {
            switch self {
            case .saved, .unchanged, .nothing: return true
            case .tooLarge, .noRoom, .failed: return false
            }
        }
    }

    static let marker = "-cloud-saves-"
    static let kept = 3
    /// More stay as long as they are no more than this and take no more than `largest`, all of them together: an update, a round
    /// without a network and a folder made anew each leave one, and the only copy of a lost round lies below them.
    static let mostKept = 20
    /// Beyond this a save folder isn't copied: it would hold the start up and fill the disk three times over.
    static let largest: Int64 = 1 << 30
    static let mostFiles = 10_000
    /// What stays free on the disk whatever is copied. The same before an update and before the fetch after it: with room for the one
    /// alone, the game would start with the file the update brought.
    static let reserve: Int64 = 100 << 20

    // MARK: - Names

    /// A game's name as part of a folder's name: letters and digits, so never a hyphen – the hyphens in a backup's
    /// name are Nightforge's own, and no other game's name can end where this one's backups begin.
    static func safe(_ name: String, fallback: String) -> String {
        let words = name.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.joined(separator: " ")
        return words.isEmpty ? fallback : String(words.prefix(80))
    }

    /// What every backup of this game from this store begins with; the time follows.
    static func prefix(game: String, store: String) -> String {
        safe(game, fallback: "Game") + "-" + safe(store, fallback: "Store") + marker
    }

    static func stamp(_ date: Date) -> String { clock(.current).string(from: date) }

    private static func clock(_ zone: TimeZone) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = zone
        formatter.dateFormat = "yyyy-MM-dd-HHmmss"
        return formatter
    }

    /// The next backup's name: its second, or the one after the newest backup's where it wouldn't come after that – two in one
    /// second, a clock that was ahead, the hour that comes twice in autumn. The oldest go by their names.
    static func next(_ prefix: String, after last: String?, now: Date) -> String {
        let name = prefix + stamp(now), even = clock(.gmt)  // no hour in it goes missing or comes twice
        guard let last, name <= last, let time = even.date(from: String(last.dropFirst(prefix.count))) else { return name }
        return prefix + even.string(from: time.addingTimeInterval(1))
    }

    /// "2026-12-24-190301": nothing else counts as the time in a backup's name.
    static func isStamp(_ text: String) -> Bool {
        let characters = Array(text)
        guard characters.count == 17 else { return false }
        return characters.enumerated().allSatisfy { index, character in
            [4, 7, 10].contains(index) ? character == "-" : character.isASCII && character.isNumber
        }
    }

    /// This game's backups among `names`, oldest first: the game's prefix and a time, nothing more. A switch's backup
    /// ("<Game>-saves-…"), another game's and a folder somebody named themselves are none.
    static func own(_ names: [String], prefix: String) -> [String] {
        names.filter { $0.hasPrefix(prefix) && isStamp(String($0.dropFirst(prefix.count))) }.sorted()
    }

    /// The backups that go: all but the last `kept`, the `needed` ones, and as many of the others as there is room for, the newest first.
    static func outdated(_ own: [(name: String, parts: [String])], size: (String) -> Int64) -> [String] {
        let names = own.map(\.name).sorted()
        var stay = Set(needed(own)).union(names.suffix(kept)), total = stay.reduce(0) { $0 + size($1) }
        for name in names.reversed() where !stay.contains(name) && stay.count < mostKept {
            let more = size(name)
            guard total + more <= largest else { continue }
            total += more
            stay.insert(name)
        }
        return names.filter { !stay.contains($0) }
    }

    /// The backups that hold a save folder's newest copy, however old they are: three rounds on, a folder that has grown too large
    /// for a copy, or that a sync emptied, would have lost its last one to backups of the game's other folders alone.
    static func needed(_ own: [(name: String, parts: [String])]) -> [String] {
        var seen: Set<String> = []
        return own.sorted { $0.name > $1.name }.filter { backup in
            let parts = Set(backup.parts.map { $0.lowercased() })
            defer { seen.formUnion(parts) }
            return !parts.isSubset(of: seen)
        }.map(\.name)
    }

    /// A folder nobody's saves fill alone: the whole disk, the home folder or one above it. Listing it would ask for
    /// the player's documents and pictures.
    static func isTooWide(_ folder: URL, home: URL = FileManager.default.homeDirectoryForCurrentUser) -> Bool {
        let path = folder.resolvingSymlinksInPath().standardizedFileURL.path
        return path == "/" || holds(folder, home)
    }

    /// Whether `inner` is `folder` or lies in it, links resolved, also where one of them isn't there yet. Or by its path alone: over
    /// a link in the game's folder an update writes to the saves, wherever they are.
    static func holds(_ folder: URL, _ inner: URL) -> Bool {
        Engine.isInside(inner.appendingPathComponent("-"), folder) || names(folder, inner)
    }

    static func names(_ folder: URL, _ inner: URL) -> Bool { (inner.standardizedFileURL.path + "/").hasPrefix(folder.standardizedFileURL.path + "/") }

    // MARK: - Files

    /// The files below `folder` – links are neither followed nor counted: what's behind one isn't in the save folder,
    /// and a sync that removes a link leaves it alone. nil when there's more than saves take, and where a folder is there but can't
    /// be listed (`unlisted` is called then): taken for empty, the cloud's saves would go over the ones in it. Only what `filter` keeps counts.
    static func files(in folder: URL, filter: SaveFilter = SaveFilter(), largest: Int64 = CloudSaveBackup.largest, most: Int = mostFiles,
                      unlisted: () -> Void = {}) -> [File]? {
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isDirectoryKey, .isSymbolicLinkKey, .fileSizeKey, .contentModificationDateKey]
        var found: [File] = []
        var size: Int64 = 0
        // The save folder itself may be reached over a link (a Windows user's folder): it is where the sync works.
        var waiting: [(folder: URL, below: String)] = [(folder.resolvingSymlinksInPath(), "")]
        while let next = waiting.popLast() {
            var info = stat()
            guard let entries = try? fm.contentsOfDirectory(at: next.folder, includingPropertiesForKeys: Array(keys)) else {
                if stat(next.folder.path, &info) == 0 ? info.st_mode & S_IFMT == S_IFDIR : errno != ENOENT && errno != ENOTDIR {
                    unlisted()
                    return nil
                }
                continue
            }
            for entry in entries {
                guard let values = try? entry.resourceValues(forKeys: keys) else {
                    // Gone since, or a name and nothing more: a folder may be listed whose files can't be looked at.
                    guard lstat(entry.path, &info) == 0 || errno != ENOENT && errno != ENOTDIR else { continue }
                    unlisted()
                    return nil
                }
                guard values.isSymbolicLink != true else { continue }
                let path = next.below + entry.lastPathComponent
                if values.isDirectory == true {
                    waiting.append((entry, path + "/"))
                } else if values.isRegularFile == true, entry.lastPathComponent != ".DS_Store", filter.keeps(path) {
                    size += Int64(values.fileSize ?? 0)
                    found.append(File(path: path, size: Int64(values.fileSize ?? 0), modified: values.contentModificationDate ?? .distantPast))
                    if size > largest || found.count > most { return nil }
                }
            }
        }
        return found.sorted { $0.path < $1.path }
    }

    /// The same saves: by name, size and time of change. A copy keeps its original's time.
    static func same(_ a: [File], _ b: [File]) -> Bool {
        guard a.count == b.count else { return false }
        let others = Dictionary(b.map { ($0.path, $0) }, uniquingKeysWith: { first, _ in first })
        return a.allSatisfy { file in
            guard let other = others[file.path] else { return false }
            return other.size == file.size && abs(other.modified.timeIntervalSince(file.modified)) < 1
        }
    }

    /// Whether a backup holds just these saves.
    private static func holds(_ backup: URL, _ parts: [Part]) -> Bool {
        guard Set(folders(in: backup).map { $0.lowercased() }) == Set(parts.map { $0.name.lowercased() }) else { return false }
        return parts.allSatisfy { part in
            let copy = backup.appendingPathComponent(part.name, isDirectory: true)
            guard let files = files(in: copy, most: part.files.count) else { return false }
            guard part.isCloud else { return same(files, part.files) }
            return files.count == part.files.count && zip(files, part.files).allSatisfy {
                $0.path == $1.path && $0.size == $1.size
                    && FileManager.default.contentsEqual(atPath: copy.appendingPathComponent($0.path).path, andPath: part.folder.appendingPathComponent($1.path).path)
            }
        }
    }

    // MARK: - The backup

    /// A save folder under its name in the backup.
    private struct Part {
        let name: String
        let folder: URL
        let files: [File]
        let isCloud: Bool
    }

    /// One at a time: two at once – before an update, and for the sync it waits for no more – would clear away each other's half copy.
    private static let alone = NSLock()

    /// Copies the saves in `sources` to a new folder in `backups` and takes away this game's backups that are `outdated`.
    /// Changes nothing in a save folder and never throws: whatever comes of it, the sync goes on as before. Never on the main
    /// thread, which would wait for another one's copy.
    static func run(_ sources: [Source], game: String, store: String, backups: URL, now: Date = Date(),
                    largest: Int64 = CloudSaveBackup.largest, most: Int = mostFiles, reserve: Int64 = CloudSaveBackup.reserve,
                    home: URL = FileManager.default.homeDirectoryForCurrentUser,
                    free: (URL) -> Int64 = { ExternalDrive.free(at: $0) }) -> Outcome {
        alone.lock()
        defer { alone.unlock() }
        let fm = FileManager.default
        // Each save folder under a name of its own in the backup.
        var parts: [Part] = []
        var total: Int64 = 0
        var left: [String] = []  // too much to copy; the game's other save folders are copied all the same
        for source in sources {
            // A save folder the backups themselves lie in would be copied into itself, more each time.
            guard !isTooWide(source.folder, home: home), !holds(source.folder, backups),
                  let found = files(in: source.folder, filter: source.filter, largest: largest - total, most: most - parts.reduce(0) { $0 + $1.files.count })
            else {
                left.append(source.name)
                continue
            }
            guard !found.isEmpty else { continue }
            total += found.reduce(0) { $0 + $1.size }
            var name = safe(source.name, fallback: "Saves")
            var count = 1
            while parts.contains(where: { $0.name.lowercased() == name.lowercased() }) {
                count += 1
                name = safe(source.name, fallback: "Saves") + " \(count)"
            }
            parts.append(Part(name: name, folder: source.folder.resolvingSymlinksInPath(), files: found, isCloud: source.isCloud))
        }
        guard !parts.isEmpty else { return left.isEmpty ? .nothing : .tooLarge }

        let start = prefix(game: game, store: store)
        let before = own(folders(in: backups), prefix: start)
        let name = next(start, after: before.last, now: now)
        let place = backups.appendingPathComponent(name, isDirectory: true)
        if let same = before.last(where: { holds(backups.appendingPathComponent($0, isDirectory: true), parts) }) {
            // An older one is the newest from now on, as a second copy would be: the oldest go first.
            if same != before.last, (try? fm.moveItem(at: backups.appendingPathComponent(same, isDirectory: true), to: place)) != nil {
                try? fm.setAttributes([.creationDate: Date()], ofItemAtPath: place.path)
            }
            return .unchanged
        }
        guard free(backups) >= total + reserve else { return .noRoom }

        // Under a hidden name until it is whole: half a backup never counts as one.
        let staging = backups.appendingPathComponent("." + name, isDirectory: true)
        do {
            try fm.createDirectory(at: backups, withIntermediateDirectories: true)
            for stale in folders(in: backups, hidden: true) where stale.hasPrefix("." + start) && isStamp(String(stale.dropFirst(start.count + 1))) {
                try? fm.removeItem(at: backups.appendingPathComponent(stale, isDirectory: true))  // a backup cut off before
            }
            guard !fm.fileExists(atPath: place.path) else { return .failed("something else has the name \(name)") }
            for part in parts {
                let folder = staging.appendingPathComponent(part.name, isDirectory: true)
                for file in part.files {
                    let destination = folder.appendingPathComponent(file.path)
                    try fm.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try fm.copyItem(at: part.folder.appendingPathComponent(file.path), to: destination)  // a clone on the Mac's own disk
                }
            }
            try fm.moveItem(at: staging, to: place)
        } catch {
            try? fm.removeItem(at: staging)
            return .failed(error.localizedDescription)
        }
        func copy(_ name: String) -> URL { backups.appendingPathComponent(name, isDirectory: true) }
        for old in outdated((before + [name]).map { ($0, folders(in: copy($0))) }, size: { (files(in: copy($0), largest: .max, most: .max) ?? []).reduce(0) { $0 + $1.size } }) {
            try? fm.removeItem(at: copy(old))
        }
        if !left.isEmpty { GameLog.note("\(game): no copy of \(left.joined(separator: ", ")), it can't be read or holds more than saves take") }
        return .saved(place)
    }

    /// The folders in `folder` by name – real ones, no links.
    static func folders(in folder: URL, hidden: Bool = false) -> [String] {
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isSymbolicLinkKey]
        return ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys))) ?? [])
            .filter { entry in
                guard let values = try? entry.resourceValues(forKeys: keys) else { return false }
                return values.isDirectory == true && values.isSymbolicLink != true && entry.lastPathComponent.hasPrefix(".") == hidden
            }
            .map(\.lastPathComponent)
    }

    /// What the log says about a backup; nil where there's nothing to say.
    static func line(_ outcome: Outcome, game: String, store: String) -> String? {
        switch outcome {
        case .saved(let folder):
            return "\(game): the saves on this Mac are copied to Backups/\(folder.lastPathComponent) before \(store)'s cloud sync"
        case .nothing, .unchanged:
            return nil
        case .tooLarge:
            return "\(game): no copy of the saves before \(store)'s cloud sync – the save folder can't be read or holds more than saves take"
        case .noRoom:
            return "\(game): no copy of the saves before \(store)'s cloud sync – the disk is nearly full"
        case .failed(let reason):
            return "\(game): no copy of the saves before \(store)'s cloud sync – \(reason)"
        }
    }

    /// Before a sync that may fetch, off the main thread. False when the saves aren't there now: nothing may replace them then.
    @discardableResult
    static func beforeFetch(_ sources: [Source], game: String, store: String,
                            backups: URL = Engine.supportDir.appendingPathComponent("Backups", isDirectory: true),
                            free: @escaping @Sendable (URL) -> Int64 = { ExternalDrive.free(at: $0) }) async -> Bool {
        guard !sources.isEmpty else { return true }
        let outcome = await Task.detached(priority: .userInitiated) {
            run(sources, game: game, store: store, backups: backups, free: free)
        }.value
        if let text = line(outcome, game: game, store: store) { GameLog.note(text) }
        return outcome.isKept
    }
}
