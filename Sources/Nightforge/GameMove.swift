import Foundation

/// How far a copy has got, read by the downloads panel every half second and written by the copy
/// as it goes; `cancel` stops it at the next piece.
final class CopyProgress: @unchecked Sendable {
    private let lock = NSLock()
    private var _done: Int64 = 0
    private var _current: Int64 = 0
    private var _cancelled = false
    /// What the whole move copies.
    var total: Int64 = 0

    var copied: Int64 {
        lock.lock()
        defer { lock.unlock() }
        return _done + _current
    }

    var fraction: Double? { total > 0 ? min(Double(copied) / Double(total), 1) : nil }

    var cancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return _cancelled
    }

    func cancel() {
        lock.lock()
        _cancelled = true
        lock.unlock()
    }

    fileprivate func file(copied bytes: Int64) {
        lock.lock()
        _current = bytes
        lock.unlock()
    }

    fileprivate func fileDone(_ bytes: Int64) {
        lock.lock()
        _done += bytes
        _current = 0
        lock.unlock()
    }
}

/// Copies a game's folder to another drive with everything it needs – permissions, links, extended
/// attributes – and checks the copy against the original.
enum FolderCopy {
    /// What a folder holds: its files' and links' own sizes (not the blocks they take), the measure
    /// the copy reports in.
    static func size(of folder: URL) -> Int64 {
        guard let items = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey],
                                                         options: [], errorHandler: nil) else { return 0 }
        var total: Int64 = 0
        for case let item as URL in items {
            var info = stat()
            guard lstat(item.path, &info) == 0, info.st_mode & S_IFMT != S_IFDIR else { continue }
            total += Int64(info.st_size)
        }
        return total
    }

    /// Copies `source` to `destination`, which mustn't exist yet. Links stay links.
    static func copy(_ source: URL, to destination: URL, progress: CopyProgress) throws {
        guard !FileManager.default.fileExists(atPath: destination.path) else {
            throw DriveError.alreadyThere(destination.lastPathComponent)
        }
        let state = copyfile_state_alloc()
        defer { copyfile_state_free(state) }
        let callback: copyfile_callback_t = { what, stage, state, source, _, context in
            guard let context else { return COPYFILE_CONTINUE }
            let progress = Unmanaged<CopyProgress>.fromOpaque(context).takeUnretainedValue()
            if progress.cancelled { return COPYFILE_QUIT }
            if what == COPYFILE_COPY_DATA && stage == COPYFILE_PROGRESS {
                var copied: off_t = 0
                copyfile_state_get(state, UInt32(COPYFILE_STATE_COPIED), &copied)
                progress.file(copied: Int64(copied))
            } else if what == COPYFILE_RECURSE_FILE && stage == COPYFILE_FINISH {
                var info = stat()
                progress.fileDone(source.map { lstat($0, &info) == 0 ? Int64(info.st_size) : 0 } ?? 0)
            } else if stage == COPYFILE_ERR {
                return COPYFILE_QUIT
            }
            return COPYFILE_CONTINUE
        }
        copyfile_state_set(state, UInt32(COPYFILE_STATE_STATUS_CB), unsafeBitCast(callback, to: UnsafeRawPointer.self))
        copyfile_state_set(state, UInt32(COPYFILE_STATE_STATUS_CTX), Unmanaged.passUnretained(progress).toOpaque())
        let flags = copyfile_flags_t(COPYFILE_ALL | COPYFILE_RECURSIVE | COPYFILE_NOFOLLOW)
        guard copyfile(source.path, destination.path, state, flags) == 0 else {
            let code = errno
            if progress.cancelled { throw DriveError.cancelled }
            throw DriveError.copyFailed(reason(code))
        }
        if progress.cancelled { throw DriveError.cancelled }
    }

    /// Why a copy stopped, in the player's words for what usually happens on the way to a drive.
    static func reason(_ code: Int32) -> String {
        switch code {
        case ENOSPC: return L10n.t("The drive is full.")
        case EFBIG: return L10n.t("A file is too big for the drive's format.")
        case EIO, ENXIO, ENODEV: return L10n.t("The drive was unplugged or can't be read.")
        case EACCES, EPERM, EROFS: return L10n.t("Nightforge isn't allowed to write there.")
        default: return String(cString: strerror(code))
        }
    }

    /// The first thing in `source` that `copy` lacks or has differently: each file there with the
    /// same size and the same bytes (`sameContents`), each link pointing the same way, each folder a
    /// folder. Extra files a drive keeps beside them (exFAT's "._" files) don't count. nil when the
    /// copy is whole – the originals are deleted after it, so looking right isn't enough. `cancelled`
    /// is asked before each file; it throws DriveError.cancelled then.
    static func difference(_ source: URL, _ copy: URL, cancelled: () -> Bool = { false }) throws -> String? {
        let fm = FileManager.default
        guard let items = fm.enumerator(atPath: source.path) else { return source.lastPathComponent }
        for case let relative as String in items {
            if cancelled() { throw DriveError.cancelled }
            var original = stat(), copied = stat()
            let from = source.appendingPathComponent(relative).path, to = copy.appendingPathComponent(relative).path
            guard lstat(from, &original) == 0 else { continue }  // gone meanwhile: nothing to compare
            guard lstat(to, &copied) == 0, original.st_mode & S_IFMT == copied.st_mode & S_IFMT else { return relative }
            switch original.st_mode & S_IFMT {
            case S_IFREG:
                if original.st_size != copied.st_size || !sameContents(from, to, size: Int64(original.st_size)) { return relative }
            case S_IFLNK:
                if (try? fm.destinationOfSymbolicLink(atPath: from)) != (try? fm.destinationOfSymbolicLink(atPath: to)) { return relative }
            default:
                break
            }
        }
        return nil
    }

    /// Files up to this size are compared byte for byte; of a bigger one, pieces (`sameContents`).
    static let comparedWhole: Int64 = 64 << 20

    /// Whether two files of `size` bytes hold the same bytes: all of them up to `comparedWhole`; of a
    /// bigger file the first and the last MiB and six spread between. A copy cut off or garbled on its
    /// way shows there, while reading a game's 20 GB archives twice more would add many minutes to a move.
    static func sameContents(_ a: String, _ b: String, size: Int64) -> Bool {
        let piece = 1 << 20
        let x = open(a, O_RDONLY), y = open(b, O_RDONLY)
        defer {
            if x >= 0 { close(x) }
            if y >= 0 { close(y) }
        }
        guard x >= 0, y >= 0 else { return false }
        let offsets = size <= comparedWhole ? Array(stride(from: Int64(0), to: size, by: piece))
                                            : (0..<8).map { (size - Int64(piece)) * Int64($0) / 7 }
        var first = [UInt8](repeating: 0, count: piece), second = [UInt8](repeating: 0, count: piece)
        for offset in offsets {
            let length = Int(min(Int64(piece), size - offset))
            guard read(x, into: &first, length, at: offset), read(y, into: &second, length, at: offset),
                  memcmp(first, second, length) == 0 else { return false }
        }
        return true
    }

    /// `length` bytes from `offset`, however many reads that takes; false when the file ends or fails before.
    private static func read(_ descriptor: Int32, into buffer: inout [UInt8], _ length: Int, at offset: Int64) -> Bool {
        var done = 0
        while done < length {
            let count = buffer.withUnsafeMutableBytes { bytes in
                pread(descriptor, bytes.baseAddress! + done, length - done, off_t(offset) + off_t(done))
            }
            guard count > 0 else { return false }
            done += count
        }
        return true
    }
}

/// Moves a game's folders to a library on another drive: copy, check, then tell its store where the
/// game is now (`commit`), and only then delete the original. Whatever fails before the store
/// knows leaves the original as it was and takes the copy away again.
enum GameMover {
    /// One folder to move. An optional one (Steam's workshop items, the shader cache) may be missing.
    struct Part {
        let from: URL
        let to: URL
        var optional = false
    }

    /// The copy goes under a hidden name next to its place and is renamed once it's checked: an
    /// unfinished copy never looks like a game.
    static func staging(_ url: URL) -> URL {
        url.deletingLastPathComponent().appendingPathComponent(stagingPrefix + url.lastPathComponent, isDirectory: true)
    }

    private static let stagingPrefix = ".nightforge-moving-"

    /// Where moves put their copies on a drive, or (nil) on the Mac.
    static func places(on drive: URL?) -> [URL] {
        let steam = drive.map { [DriveLibrary.windowsSteam(on: $0), DriveLibrary.macSteam(on: $0)].map { $0.appendingPathComponent("steamapps", isDirectory: true) } }
            ?? [Engine.steamRoot.appendingPathComponent("steamapps", isDirectory: true), MacSteam.steamapps]
        let stores = drive.map { [DriveLibrary.epic(on: $0), DriveLibrary.gog(on: $0)] }
            ?? [Legendary.gamesDir, GOGDL.gamesDir(for: .windows), GOGDL.gamesDir(for: .mac)]
        return steam.flatMap { library in ["common", "workshop/content", "shadercache"].map { library.appendingPathComponent($0, isDirectory: true) } } + stores
    }

    /// The copies of the move going on, by path: `clearLeftovers` passes them over. Their date doesn't say it: a copy that
    /// is whole has its original's dates, and with them a day of creation long before the move began.
    static let underWay = LockedValue<Set<String>>([])

    /// Takes away copies a move left unfinished (Nightforge quit, the power went): gigabytes nobody sees, until now for
    /// good unless the same game moved to the same place again. The original is still whole then – it goes only after its
    /// copy has its own name. Only copies begun before `before`, and never the one of a move going on (`underWay`).
    /// Returns the games' folders.
    @discardableResult
    static func clearLeftovers(in places: [URL], before: Date) -> [String] {
        let fm = FileManager.default
        return places.flatMap { place in
            ((try? fm.contentsOfDirectory(at: place, includingPropertiesForKeys: [.creationDateKey, .isDirectoryKey, .isSymbolicLinkKey])) ?? [])
                .filter { $0.lastPathComponent.hasPrefix(stagingPrefix) }
                .filter { copy in !underWay.withLock { $0.contains(copy.standardizedFileURL.path) } }
                .compactMap { copy in
                    let values = try? copy.resourceValues(forKeys: [.creationDateKey, .isDirectoryKey, .isSymbolicLinkKey])
                    guard values?.isDirectory == true, values?.isSymbolicLink != true, let begun = values?.creationDate, begun < before,
                          (try? fm.removeItem(at: copy)) != nil else { return nil }
                    return String(copy.lastPathComponent.dropFirst(stagingPrefix.count))
                }
        }
    }

    /// What the move copies, before it starts (for the space check and the progress).
    static func size(_ parts: [Part]) -> Int64 {
        parts.reduce(0) { $0 + (FileManager.default.fileExists(atPath: $1.from.path) ? FolderCopy.size(of: $1.from) : 0) }
    }

    /// Moves the parts; `commit` makes the move known (or throws, undoing its own steps). Returns
    /// the originals that couldn't be deleted afterwards – the game is in its new place by then.
    static func move(_ parts: [Part], progress: CopyProgress, commit: () async throws -> Void) async throws -> [URL] {
        let fm = FileManager.default
        let parts = try parts.filter { part in
            if fm.fileExists(atPath: part.from.path) { return true }
            if part.optional { return false }
            throw DriveError.gone(part.from.lastPathComponent)
        }
        for part in parts {
            if let existing = try? fm.contentsOfDirectory(atPath: part.to.path) {
                guard existing.isEmpty else { throw DriveError.alreadyThere(part.to.lastPathComponent) }
                try fm.removeItem(at: part.to)  // an empty folder left behind: nothing to lose
            } else if fm.fileExists(atPath: part.to.path) {
                throw DriveError.alreadyThere(part.to.lastPathComponent)
            }
        }
        progress.total = await Task.detached(priority: .userInitiated) { size(parts) }.value

        let copies = Set(parts.map { staging($0.to).standardizedFileURL.path })
        underWay.withLock { $0.formUnion(copies) }
        defer { underWay.withLock { $0.subtract(copies) } }
        var placed: [URL] = []
        func undo() {
            for part in parts { try? fm.removeItem(at: staging(part.to)) }
            for url in placed { try? fm.removeItem(at: url) }
        }
        do {
            try await Task.detached(priority: .userInitiated) {
                let fm = FileManager.default
                for part in parts {
                    try fm.createDirectory(at: part.to.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try? fm.removeItem(at: staging(part.to))  // left by a move that was cut off
                    try FolderCopy.copy(part.from, to: staging(part.to), progress: progress)
                }
                for part in parts {
                    if let differs = try FolderCopy.difference(part.from, staging(part.to), cancelled: { progress.cancelled }) {
                        throw DriveError.copyDiffers(differs)
                    }
                }
            }.value
            try stillThere(parts)
            for part in parts {
                try fm.moveItem(at: staging(part.to), to: part.to)
                placed.append(part.to)
            }
            try await commit()
        } catch {
            undo()
            throw error
        }
        return await Task.detached(priority: .utility) {
            parts.compactMap { remove(original: $0.from) }
        }.value
    }

    /// Before the store hears of the copy: the originals are all still there. One that went meanwhile (its drive was
    /// pulled out) wasn't compared to its end – the check passes over what's gone – and the store would hold a game
    /// nobody checked, while the real one comes back with its drive.
    static func stillThere(_ parts: [Part]) throws {
        for part in parts where !FileManager.default.fileExists(atPath: part.from.path) { throw DriveError.gone(part.from.lastPathComponent) }
    }

    /// Takes away an original whose copy its store knows now; returns it when it couldn't be deleted. It gets an
    /// unfinished copy's hidden name first, in one step: deleting a game takes a while, and cut off in the middle
    /// (Nightforge quit, the power went) a folder of many gigabytes stayed half deleted under the game's own name –
    /// shown and cleared by nobody, and in the way of a move back ("There's already a folder …"). Under the hidden
    /// name the next start takes the rest away (`clearLeftovers`). Only where that looks (`places`: the Mac's and
    /// the drive's own folders): an original elsewhere – a library the player made themselves – goes as before.
    static func remove(original: URL, places: [URL]? = nil) -> URL? {
        let fm = FileManager.default
        let parent = original.deletingLastPathComponent().standardizedFileURL.path
        let cleared = places ?? Self.places(on: nil) + (DriveLibrary.drive(of: original).map { Self.places(on: $0) } ?? [])
        var going = original
        if cleared.contains(where: { $0.standardizedFileURL.path == parent }) {
            let hidden = staging(original)
            try? fm.removeItem(at: hidden)  // a copy left by a move the other way, long over
            if (try? fm.moveItem(at: original, to: hidden)) != nil { going = hidden }
        }
        try? fm.removeItem(at: going)
        return fm.fileExists(atPath: going.path) ? going : nil
    }

    // MARK: - Steam

    /// What belongs to a Steam game in its library (`steamapps`): its folder, its workshop items
    /// and its shader cache.
    static func steamParts(appID: Int, installDirName: String, from source: URL, to destination: URL) -> [Part] {
        [Part(from: source.appendingPathComponent("common/\(installDirName)", isDirectory: true),
              to: destination.appendingPathComponent("common/\(installDirName)", isDirectory: true)),
         Part(from: source.appendingPathComponent("workshop/content/\(appID)", isDirectory: true),
              to: destination.appendingPathComponent("workshop/content/\(appID)", isDirectory: true), optional: true),
         Part(from: source.appendingPathComponent("shadercache/\(appID)", isDirectory: true),
              to: destination.appendingPathComponent("shadercache/\(appID)", isDirectory: true), optional: true)]
    }

    /// Moves a Steam game from one library of a Steam to another (`steamapps` folders), with that
    /// Steam stopped: the files, then its manifest, and the list of libraries says where it is.
    /// `steamRunning` is asked once more before the manifest moves – a Steam that started meanwhile
    /// would write its own list over the change, so the move is undone instead.
    static func moveSteamGame(appID: Int, installDirName: String, from source: URL, to destination: URL,
                              steamRoot: URL, bottle: Bottle, progress: CopyProgress,
                              steamRunning: @escaping () -> Bool) async throws -> [URL] {
        let fm = FileManager.default
        let manifests = ["appmanifest_\(appID).acf", "workshop/appworkshop_\(appID).acf"]
        let size = (VDF.parse(contentsOf: source.appendingPathComponent(manifests[0]))?["appstate"]?["sizeondisk"]?.string)
            .flatMap { Int64($0) } ?? 0
        guard fm.fileExists(atPath: source.appendingPathComponent(manifests[0]).path) else { throw DriveError.gone(manifests[0]) }
        guard !fm.fileExists(atPath: destination.appendingPathComponent(manifests[0]).path) else {
            throw DriveError.alreadyThere(manifests[0])
        }
        return try await move(steamParts(appID: appID, installDirName: installDirName, from: source, to: destination), progress: progress) {
            guard !steamRunning() else { throw DriveError.steamStarted }
            // Without its manifest the copy would be a folder no Steam knows.
            guard fm.fileExists(atPath: source.appendingPathComponent(manifests[0]).path) else { throw DriveError.gone(manifests[0]) }
            let lists = SteamLibraries.snapshot(steamRoot: steamRoot)
            var written: [URL] = []
            do {
                for name in manifests where fm.fileExists(atPath: source.appendingPathComponent(name).path) {
                    let target = destination.appendingPathComponent(name)
                    try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try fm.copyItem(at: source.appendingPathComponent(name), to: target)
                    written.append(target)
                }
                try SteamLibraries.record(appID: appID, size: size, inLibrary: destination.deletingLastPathComponent(),
                                          steamRoot: steamRoot, bottle: bottle)
                for name in manifests where fm.fileExists(atPath: source.appendingPathComponent(name).path) {
                    try fm.removeItem(at: source.appendingPathComponent(name))
                }
            } catch {
                for name in manifests where !fm.fileExists(atPath: source.appendingPathComponent(name).path) {
                    try? fm.copyItem(at: destination.appendingPathComponent(name), to: source.appendingPathComponent(name))
                }
                for file in written { try? fm.removeItem(at: file) }
                SteamLibraries.restore(lists)
                throw error
            }
        }
    }

    // MARK: - Epic

    /// legendary's entries (the game and its add-ons) installed in `folder`.
    static func epicEntries(inFolder folder: URL, installedJSON: Data) -> [String] {
        guard let items = try? JSONSerialization.jsonObject(with: installedJSON) as? [String: [String: Any]] else { return [] }
        let path = folder.standardizedFileURL.path
        return items.compactMap { appName, item in
            (item["install_path"] as? String).map { URL(fileURLWithPath: $0).standardizedFileURL.path } == path ? appName : nil
        }
        .sorted()
    }

    /// Moves an Epic game's folder into `base` (another "Epic Games" folder); legendary then notes
    /// the new place of the game and its add-ons (`legendary move --skip-move`, as legendary itself
    /// can't move across drives). `note` runs legendary with those arguments.
    static func moveEpicGame(folder: URL, to base: URL, installedJSON: Data, progress: CopyProgress,
                             note: @escaping ([String]) async throws -> Void) async throws -> [URL] {
        let entries = epicEntries(inFolder: folder, installedJSON: installedJSON)
        guard !entries.isEmpty else { throw DriveError.gone(folder.lastPathComponent) }
        let oldBase = folder.deletingLastPathComponent()
        let part = Part(from: folder, to: base.appendingPathComponent(folder.lastPathComponent, isDirectory: true))
        return try await move([part], progress: progress) {
            var noted: [String] = []
            do {
                for appName in entries {
                    try await note(["move", appName, base.path, "--skip-move"])
                    noted.append(appName)
                }
            } catch {
                for appName in noted { try? await note(["move", appName, oldBase.path, "--skip-move"]) }
                throw error
            }
        }
    }
}
