import Foundation

/// An Epic game's saves and their states in Epic's cloud, brought into step by the rule of `CloudSaveRecord`. Epic keeps
/// whole states, one manifest each; legendary 0.21.1 goes by the newest one and by the time of the newest file in the save
/// folder. That makes ten minutes in a new folder newer than everything in the cloud, and where the saves lie in the
/// game's own folder a file of the game that was just downloaded. So Nightforge decides by the list of states and by what
/// is in the saves; legendary fetches a state or sends one, when it is told to.
///
/// It does so in a folder of Nightforge's: it empties a save folder before it knows whether the new saves come, and it says
/// it is done also when Epic turned a part of a state down. What it fetched is put in place once it is whole, and a state is
/// with Epic once it came back whole.
struct EpicCloudSync: Sendable {
    let app: String
    let folder: URL
    /// Which files of the folder are saves.
    let filter: SaveFilter
    let game: String
    /// The saves from before a fetch, until it is done.
    let undo: URL
    /// The game was just loaded with this folder and not started since: a save written in these times came with it.
    var loaded: [ClosedRange<Date>] = []
    /// Its copies in Backups (`CloudSaveBackup.copies`), for the first look by the new rule.
    var copies: [URL] = []
    let turn: SaveTurn
    /// Copies this Mac's saves to Backups, or those in another folder. False when they aren't there now.
    let backUp: @Sendable (URL?) async -> Bool
    /// legendary with these arguments, and with a folder it takes for the game's save folder; nil when it didn't run.
    let run: @Sendable ([String], URL?) async -> Legendary.Output?
    let note: @Sendable (String) -> Void
    /// Keeps the record, each time there's something new to know.
    let keep: @Sendable (CloudSaveRecord) async -> Void

    /// So long Epic's list has to be empty, where there was something, before it is believed; and so long a state has to be
    /// broken: another computer may still be sending it.
    static let emptied: TimeInterval = 86_400, broken: TimeInterval = 600

    /// What came of a fetch.
    private enum Fetched {
        case whole(SaveFolder, name: String)
        /// Epic doesn't have all of it: nobody can fetch this state.
        case broken(name: String?)
        case failed
    }

    /// `again`: a state came to Epic between its list and the fetch, so what was fetched isn't in the list. From the start then:
    /// only a list that has the state that was fetched has all there was before it.
    func sync(_ noted: CloudSaveRecord, _ round: SaveRound, again: Bool = false) async -> CloudSaves.State {
        // The fetch before this round was cut off and couldn't be taken back: half a state is nothing to send.
        guard !SaveUndo.isOpen(at: undo) else { return .failed }
        guard let local = SaveFolder.read(folder, filter: filter) else {
            note("Epic's saves of \(game): not synced, the folder can't be read or holds more than saves take")
            return SaveFolder.isTooLarge(folder, filter: filter) ? .tooLarge : .failed
        }
        var record = noted
        (record.folder, record.made, record.left) = (CloudSaveRecords.path(folder), SaveFolder.made(folder), local.names)
        if round == .start { record.open = true }
        await keep(record)
        guard let states = await look() else { return .failed }
        let work = FileManager.default.temporaryDirectory.appendingPathComponent("nightforge-epic-saves-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: work) }
        if states.isEmpty, !record.there.isEmpty {
            if !record.seenOf.isEmpty { (record.seen, record.seenOf, record.doubtful) = ([:], [], nil) }  // the doubt was about a state
            let believed = record.believes(after: Self.emptied)
            if believed { record.forget() }
            await keep(record)
            guard believed else {
                note("Epic's saves of \(game): the cloud says it is empty, and it wasn't – nothing moves for now")
                return .failed
            }
        }

        var new = states.subtracting(record.there.keys), theirs: SaveFolder?, newest: String?
        let staged = work.appendingPathComponent("fetched", isDirectory: true)
        // What is in the newest state is looked at once. The same on both sides needs no decision.
        if !new.isEmpty, record.seen.isEmpty || record.seenOf != states {
            switch await fetch(to: staged) {
            case .whole(let saves, let name):
                guard states.contains(name) else { return again ? .failed : await sync(record, round, again: true) }
                (theirs, newest, record.seen, record.seenOf, record.doubtful) = (saves, name, saves.hashes, states, nil)
            case .broken(let name):
                if record.seenOf != states { (record.seen, record.seenOf, record.doubtful) = ([:], states, nil) }
                // The state before it isn't to be had either: only a save that came out of that one goes on top of both.
                let earlier = states.subtracting([name ?? ""])
                if record.there.isEmpty, !record.compared, let last = EpicSaves.last(earlier), EpicSaves.isOne(local, folder, of: states.subtracting(earlier).union([last])) {
                    record.there = EpicSaves.known(earlier)
                }
                let ours = states.count == 1 || states.subtracting(record.there.keys).count == 1
                let believed = record.believes(after: Self.broken) && ours
                if believed { record.there = EpicSaves.known(states) }  // nothing in it to replace
                await keep(record)
                guard believed else {
                    note("Epic's saves of \(game): the newest state in the cloud isn't whole")
                    return .failed
                }
                new = []
            case .failed:
                note("Epic's saves of \(game): they didn't all come, this Mac's stay")
                return .failed
            }
        } else if new.isEmpty, !states.isEmpty {
            record.doubtful = nil
        }
        if !new.isEmpty {
            // The same as here, or what this Mac sent before and never heard of again.
            if record.seen == local.hashes || !record.sent.isEmpty && record.seen == record.sent {
                (record.here, record.there) = (record.seen, EpicSaves.known(states))
                new = []
            } else if !record.sent.isEmpty, let name = record.sentAs, new.remove(name) != nil {
                // It did arrive, and it was played elsewhere since.
                (record.here, record.there[name]) = (record.sent, "")
            }
        }
        (record.sent, record.sentAs) = ([:], nil)

        // Empty now, and there was something in it, here or in a state this Mac doesn't have yet: a game that crashed while it saved leaves that.
        let theirsNow = new.isEmpty ? [:] : record.seen
        let emptied = Set(local.saves.filter { $0.value.size == 0 && (record.here[$0.key] ?? theirsNow[$0.key]).map { $0 != EpicSaves.empty } == true }.keys)
        let changed = Set(local.saves.filter { record.here[$0.key] != $0.value.hash && theirsNow[$0.key] != $0.value.hash }.keys)
        let came = changed.allSatisfy { record.here[$0] == nil && loaded.contains(local.saves[$0]!.modified) }  // with the game, nobody played it
        let mine = !(came || changed.isSubset(of: emptied))
        if !emptied.isEmpty { record.hollow = true }
        if !new.isEmpty, mine, !local.saves.isEmpty {
            // Both, or nothing noted yet. For saves from before this rule their time speaks: legendary gives the files it
            // fetches the time in the state's name, so saves nobody touched since are that state. And 0.4.0 copied the folder to
            // Backups before every start: where a copy holds the cloud's newest state, this Mac's saves came out of that one.
            if !record.compared, let theirs, let newest {
                if EpicSaves.isOne(local, folder, of: states.subtracting([newest])) {
                    guard round == .start else { return .failed }  // the next start fetches it
                    return await take(theirs, states, over: local, staged, &record) ?? .failed
                } else if !changed.contains(where: { loaded.contains(local.saves[$0]!.modified) }),
                          copies.contains(where: { SaveFolder.read($0, filter: filter)?.held(theirs.hashes) == true }) {
                    guard await backUp(staged) else {
                        note("Epic's saves of \(game): not uploaded, the cloud's couldn't be copied to Backups")
                        return .failed
                    }
                    (record.here, record.there, new) = (theirs.hashes, EpicSaves.known(states), [])
                }
            }
            guard new.isEmpty else {
                record.compared = true
                await keep(record)
                _ = await backUp(nil)
                note("Epic's saves of \(game): changed here and in the cloud – nothing moves, both stay")
                return .conflict
            }
        }
        record.compared = true
        await keep(record)
        if round == .start, !new.isEmpty || !changed.isEmpty && !mine && !states.isEmpty {
            guard let taken = await take(theirs, states, over: local, staged, &record) else { return again ? .failed : await sync(record, round, again: true) }
            return taken
        }

        guard mine || came else {
            note("Epic's saves of \(game): what changed is empty now, so it isn't uploaded")
            return .failed  // the next start brings back what was in it
        }
        guard new.isEmpty, mine else {
            guard round != .start else { return .synced }
            record.open = false
            await keep(record)
            return local.saves.isEmpty ? .nothing : .synced
        }
        if round == .missed, turn.isHurried { return .failed }
        if record.hollow, !states.isEmpty {
            guard case .whole = await fetch(to: staged), await backUp(staged) else { return .failed }
        }
        guard let given = copy(local, to: work.appendingPathComponent("given", isDirectory: true), after: states), turn.goesUp() else { return .failed }
        if round == .start { turn.settle(.syncing) }  // a round nobody saw the end of, or an upload that didn't come through
        // Nothing noted and nothing there: once more before a state goes on top of others.
        if states.isEmpty { guard await look()?.isEmpty == true else { return .failed } }
        return await give(given, beside: states, round, in: work, &record)
    }

    /// Epic's list of the states it has; nil when it can't be had: then nothing may move.
    private func look() async -> Set<String>? {
        guard let result = await run(["list-saves", app], nil), result.status == 0 else { return nil }
        return EpicSaves.states(inList: result.text)
    }

    /// The newest state – by when it came to Epic – into an empty folder.
    private func fetch(to staged: URL) async -> Fetched {
        guard (try? FileManager.default.createDirectory(at: staged, withIntermediateDirectories: true)) != nil,
              let result = await run(EpicSaves.sync(app, "--skip-upload", "--force-download"), staged) else { return .failed }
        if EpicSaves.isBroken(status: result.status, log: result.log) { return .broken(name: EpicSaves.fetched(inLog: result.log)) }
        guard EpicSaves.arrived(status: result.status, log: result.log), let name = EpicSaves.fetched(inLog: result.log),
              let saves = SaveFolder.read(staged, filter: filter), !saves.saves.isEmpty else { return .failed }
        return .whole(saves, name: name)
    }

    /// The cloud's newest state in the place of this Mac's saves, whole or not at all. nil: it came after `states` were listed.
    private func take(_ known: SaveFolder?, _ states: Set<String>, over local: SaveFolder, _ staged: URL, _ record: inout CloudSaveRecord) async -> CloudSaves.State? {
        var theirs = known
        if theirs == nil {
            guard case .whole(let saves, let name) = await fetch(to: staged) else {
                note("Epic's saves of \(game): they didn't all come, this Mac's stay")
                return .failed
            }
            guard states.contains(name) else { return nil }
            theirs = saves
        }
        guard let theirs, await backUp(nil) else {
            note("Epic's saves of \(game): not fetched, this Mac's couldn't be copied to Backups")
            return .failed
        }
        // Beside the saves a state may hold files Epic's lists leave out: they come where there is none.
        let place = folder.resolvingSymlinksInPath(), folders = SaveFolder.folders(of: local.paths)
        guard let came = CloudSaveBackup.files(in: staged) else {
            note("Epic's saves of \(game): what came can't be read, this Mac's stay")
            return .failed
        }
        let files = came.compactMap { file -> (from: String, to: String)? in
            let to = local.saves[SaveFolder.key(file.path)]?.path ?? SaveFolder.spelled(file.path, as: folders)
            return local.takes(to, in: place) ? (file.path, to) : nil
        }
        let done = turn.place { () -> Bool in
            guard SaveFolder.read(folder, filter: filter)?.hashes == local.hashes else { return false }  // written to since
            do {
                try SaveUndo.begin(local, in: place, at: undo)
                for file in files { try ExactCopy.put(staged.appendingPathComponent(file.from), at: file.to, in: place) }
                for save in local.saves.values where theirs.saves[SaveFolder.key(save.path)] == nil { try FileManager.default.removeItem(at: place.appendingPathComponent(save.path)) }
            } catch {
                note("Epic's saves of \(game): couldn't be put in place (\(error.localizedDescription)), the ones from before are put back")
                if SaveUndo.isOpen(at: undo) { SaveUndo.takeBack(place, at: undo, came: files.map(\.to)) }
                return false
            }
            SaveUndo.end(at: undo)
            return true
        }
        guard done == true else {
            if done == nil { note("Epic's saves of \(game): they came after the game had started, so this Mac's stay") }
            return .failed
        }
        (record.here, record.there, record.left) = (theirs.hashes, EpicSaves.known(states), theirs.names)
        (record.made, record.compared, record.hollow) = (SaveFolder.made(folder), true, false)
        await keep(record)
        return .synced
    }

    /// The saves alone, as copied: the game may write on meanwhile. legendary names a state by its newest file.
    private func copy(_ local: SaveFolder, to given: URL, after states: Set<String>) -> URL? {
        do {
            for save in local.saves.values { try ExactCopy.put(folder.appendingPathComponent(save.path), at: save.path, in: given) }
            // Decided for what was looked at: written to since – by the game, by an update – it is looked at anew next time.
            guard SaveFolder.read(given, filter: filter)?.hashes == local.hashes else {
                note("Epic's saves of \(game): not uploaded, they changed meanwhile")
                turn.noteChanged()
                return nil
            }
            try EpicSaves.date(given, after: states)
            return given
        } catch {
            note("Epic's saves of \(game): not uploaded (\(error.localizedDescription))")
            return nil
        }
    }

    private func give(_ given: URL, beside before: Set<String>, _ round: SaveRound, in work: URL, _ record: inout CloudSaveRecord) async -> CloudSaves.State {
        guard let saves = SaveFolder.read(given, filter: filter), !saves.saves.isEmpty else { return .failed }
        record.sent = saves.hashes
        var states = before
        for attempt in 1...2 {
            record.sentAs = EpicSaves.newest(in: given).map { EpicSaves.name(of: EpicSaves.stated($0)) }
            await keep(record)
            // This state came out of the newest one, whatever the clock says.
            let result = await run(EpicSaves.sync(app, "--skip-download", "--force-upload"), given)
            guard let after = await look() else { return .failed }
            let new = after.subtracting(states)
            guard !new.isEmpty else {
                note("Epic's saves of \(game): not uploaded (code \(result?.status ?? -1))")
                return .failed
            }
            switch await fetch(to: work.appendingPathComponent("back \(attempt)", isDirectory: true)) {
            case .whole(let theirs, let name):
                if theirs.hashes == saves.hashes {
                    (record.here, record.there) = (saves.hashes, EpicSaves.known(after))
                    (record.sent, record.sentAs, record.compared, record.hollow) = ([:], nil, true, false)
                    (record.seen, record.seenOf) = (saves.hashes, after)
                    if round != .start { record.open = false }
                    await keep(record)
                    if new == [name] { return .synced }
                }
                // Whichever of the two is the newest there, it didn't come out of the other. Each computer has its own.
                (record.sent, record.sentAs) = ([:], nil)
                await keep(record)
                _ = await backUp(nil)
                note("Epic's saves of \(game): another computer sent some at the same time")
                return .conflict
            case .broken where new.count == 1:
                // This Mac's own, with a part missing. A whole one goes on top of it, now or with the next round.
                note("Epic's saves of \(game): Epic didn't take all of it")
                states = after
                record.there = EpicSaves.known(after)
                await keep(record)
                guard attempt == 1, (try? EpicSaves.date(given, after: states)) != nil else { return .failed }
            case .broken, .failed:
                return .failed
            }
        }
        return .failed
    }
}

/// Epic's save states as legendary 0.21.1 names and lists them.
enum EpicSaves {
    /// "Save games:", a line for the game and one " + 2026.12.30-15.50.56.manifest" for each state. nil without the heading:
    /// legendary didn't get as far as the list.
    static func states(inList text: String) -> Set<String>? {
        let lines = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
        guard lines.contains("Save games:") else { return nil }
        return Set(lines.filter { $0.hasPrefix("+ ") && $0.hasSuffix(".manifest") }.map { String($0.dropFirst(2)) })
    }

    static func known(_ states: Set<String>) -> [String: String] {
        Dictionary(uniqueKeysWithValues: states.map { ($0, "") })
    }

    private static func names() -> DateFormatter {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.timeZone = TimeZone(identifier: "UTC")
        format.dateFormat = "yyyy.MM.dd-HH.mm.ss'.manifest'"
        return format
    }

    static func name(of time: Date) -> String { names().string(from: Date(timeIntervalSince1970: time.timeIntervalSince1970.rounded(.down))) }
    static func time(of name: String) -> Date? { names().date(from: name) }

    /// The last one by its name.
    static func last(_ states: Set<String>) -> String? { states.filter { time(of: $0) != nil }.max() }

    /// The time legendary gives a state whose newest file is of `date`: it reads that by the clock on the wall then and takes
    /// today's distance to UTC, an hour off for a save from the other half of the year.
    static func stated(_ date: Date, zone: TimeZone = .current, now: Date = Date()) -> Date {
        date.addingTimeInterval(Double(zone.secondsFromGMT(for: date) - zone.secondsFromGMT(for: now)))
    }

    /// Dates the newest of the saves in `folder`, a copy, so that the state comes after all there are.
    static func date(_ folder: URL, after states: Set<String>) throws {
        guard let last = last(states).flatMap(time), let saves = SaveFolder.read(folder), let newest = saves.saves.values.max(by: { $0.modified < $1.modified }),
              stated(newest.modified).timeIntervalSince(last) <= 60 else { return }
        // Not the same for two Macs that both do this on top of one state: the name would be, too. And within two minutes: legendary
        // alone, on another computer, goes by that name, and a round played there has to be later.
        var date = last.addingTimeInterval(61 + Double(saves.hashes.sorted { $0.key < $1.key }.map(\.value).joined().utf8.reduce(UInt64(5381)) { $0 &* 33 &+ UInt64($1) } % 59))
        while stated(date).timeIntervalSince(last) <= 60 { date += 3600 }
        try ExactCopy.stamp(folder.appendingPathComponent(newest.path).path, date)
    }

    /// Whether these saves are one of the states, untouched, by their time alone: 0.4.0 noted nothing. The time was the newest
    /// file's in the whole folder, a save or not, and may be an hour off (`stated`).
    static func isOne(_ local: SaveFolder, _ folder: URL, of states: Set<String>) -> Bool {
        let times = [local.newest, newest(in: folder)].compactMap { $0?.timeIntervalSince1970.rounded(.down) }
        return states.compactMap { time(of: $0)?.timeIntervalSince1970 }.contains { state in times.contains { [0, 3600].contains(abs($0 - state)) } }
    }

    /// The time legendary goes by: the newest file's in the whole folder, saves or not.
    static func newest(in folder: URL) -> Date? {
        let files = FileManager.default.enumerator(at: folder.resolvingSymlinksInPath(), includingPropertiesForKeys: [.contentModificationDateKey, .isDirectoryKey])
        var newest: Date?
        while let file = files?.nextObject() as? URL {
            guard let values = try? file.resourceValues(forKeys: [.contentModificationDateKey, .isDirectoryKey]), values.isDirectory != true else { continue }
            newest = [newest, values.contentModificationDate].compactMap { $0 }.max()
        }
        return newest
    }

    /// The SHA-256 of nothing.
    static let empty = "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"

    static func sync(_ app: String, _ directions: String...) -> [String] { ["sync-saves", app, "-y", "--accept-path"] + directions }

    /// The state a fetch brought: `Downloading "Fox/manifests/2026.12.30-15.50.56.manifest"...`
    static func fetched(inLog log: String) -> String? {
        guard let line = log.split(whereSeparator: \.isNewline).last(where: { $0.contains("Downloading \"") && $0.contains(".manifest\"") }),
              let start = line.range(of: "/manifests/"), let end = line.range(of: "\"", range: start.upperBound..<line.endIndex) else { return nil }
        return String(line[start.upperBound..<end.lowerBound])
    }

    /// Epic's own list lacks a part of the state, or there is nothing in it. A part that just didn't come is another matter.
    static func isBroken(status: Int32, log: String) -> Bool {
        status == 0 && ["not in file list", "Manifest is empty"].contains { log.contains($0) } && !log.contains("Download failed")
    }

    /// Whether a fetch brought the whole state. legendary ends with code 0 also when parts of it are missing.
    static func arrived(status: Int32, log: String) -> Bool {
        status == 0 && log.contains("Successfully completed savegame download.")
            && !["Download failed", "Manifest is empty", "may be incomplete", "No chunks were available", "may be corrupted"].contains { log.contains($0) }
    }

    /// Epic's lists for a game, from the metadata legendary keeps of it.
    static func filter(fromMetadata json: Data) -> SaveFilter {
        let game = try? JSONSerialization.jsonObject(with: json) as? [String: Any]
        let attributes = (game?["metadata"] as? [String: Any])?["customAttributes"] as? [String: Any]
        func list(_ name: String) -> [String] {
            ((attributes?[name] as? [String: Any])?["value"] as? String)?.components(separatedBy: ",") ?? []
        }
        return SaveFilter(include: list("CloudIncludeList"), exclude: list("CloudExcludeList"))
    }

    static func filter(of app: String, in folder: URL = Legendary.configDir) -> SaveFilter {
        (try? Data(contentsOf: folder.appendingPathComponent("metadata/\(app).json"))).map(filter(fromMetadata:)) ?? SaveFilter()
    }

    /// The save folder in the game's own ("{InstallDir}/Saved"), worked out as legendary does (0.21.1, core.py: get_save_path) for a
    /// game whose folder it hasn't noted yet: that comes with the first sync. nil when the saves are elsewhere, or there is no cloud.
    static func folder(fromMetadata json: Data, in game: URL, account: String?) -> URL? {
        let object = try? JSONSerialization.jsonObject(with: json) as? [String: Any]
        let attributes = (object?["metadata"] as? [String: Any])?["customAttributes"] as? [String: Any]
        let parts = ((attributes?["CloudSaveFolder"] as? [String: Any])?["value"] as? String)?.split(whereSeparator: { "/\\".contains($0) }).map(String.init) ?? []
        guard parts.first?.lowercased() == "{installdir}" else { return nil }
        let below = parts.dropFirst().map { $0.lowercased() == "{epicid}" ? account ?? $0 : $0 }
        let folder = below.reduce(game) { $0.appendingPathComponent($1, isDirectory: true) }.standardizedFileURL
        // legendary doesn't sync one with a variable it can't fill in. The game's own path may have such a sign in it.
        return below.contains { $0.contains("{") || $0.contains("%") } || !CloudSaveBackup.holds(game, folder) ? nil : folder
    }
}
