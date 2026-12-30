import Foundation

/// An Epic game's saves and their states in Epic's cloud, brought into step by the rule of `CloudSaveRecord`. Epic keeps
/// whole states, one manifest each; legendary 0.21.1 goes by the newest one and by the time of the newest file in the save
/// folder. That makes ten minutes in a new folder newer than everything in the cloud, and where the saves lie in the
/// game's own folder a file of the game that was just downloaded. So Nightforge decides by the list of states and by what
/// is in the saves; legendary fetches a state or sends one, when it is told to.
struct EpicCloudSync: Sendable {
    let app: String
    let folder: URL
    /// Which files of the folder are saves.
    let filter: SaveFilter
    let game: String
    /// The saves from before a fetch, until it is done.
    let undo: URL
    /// Where the saves are since the game was moved: legendary has to be told (EpicInstall.movedSaveFolder).
    var moved: URL?
    /// Copies this Mac's saves to Backups.
    let backUp: @Sendable () async -> Void
    /// legendary with these arguments; nil when it didn't run.
    let run: @Sendable ([String]) async -> Legendary.Output?
    let note: @Sendable (String) -> Void
    /// Keeps the record, each time there's something new to know.
    let keep: @Sendable (CloudSaveRecord) async -> Void

    func sync(_ noted: CloudSaveRecord, upload: Bool) async -> CloudSaves.State {
        // The fetch before this round was cut off and couldn't be taken back: half a state is nothing to send.
        guard !SaveUndo.isOpen(at: undo) else { return .failed }
        var record = noted
        record.folder = folder.path
        guard let local = SaveFolder.read(folder, filter: filter) else {
            note("Epic's saves of \(game): not synced, the folder can't be read or holds more than saves take")
            return .failed
        }
        record.left = local.names
        await keep(record)
        guard let states = await look() else { return .failed }
        // It arrived, and the word that it did got lost. Beside another computer's new state nobody can say which came first.
        if let name = record.sentAs, states.filter({ record.there[$0] == nil }) == [name] {
            record.here = record.sent
            record.there[name] = ""
            record.sentAs = nil
        }

        let newThere = states.contains { record.there[$0] == nil }
        let newHere = local.saves.contains { record.here[$0.key] != $0.value.hash }
        if newThere, !local.saves.isEmpty, newHere {
            // Both, or nothing noted yet. For saves from before this rule their time speaks: a state's name is the time of its
            // newest file, and legendary gives the files it fetches that time, so saves nobody touched since are that state.
            switch record.compared ? nil : local.newest.map(EpicSaves.name) {
            case let name? where name == states.max():
                record.here = local.hashes
                record.there = EpicSaves.known(states)
                record.compared = true
                await keep(record)
                return .synced
            case let name? where states.contains(name) && !upload:
                return await take(states, over: local, &record)
            default:
                await backUp()
                note("Epic's saves of \(game): changed here and in the cloud – nothing moves, both stay")
                return .conflict
            }
        }
        if !upload { return newThere ? await take(states, over: local, &record) : .synced }
        guard !local.saves.isEmpty else { return .nothing }
        return newHere ? await give(local, beside: states, &record) : .synced
    }

    /// Epic's list of the states it has; nil when it can't be had: then nothing may move.
    private func look() async -> Set<String>? {
        guard let result = await run(["list-saves", app]), result.status == 0 else { return nil }
        return EpicSaves.states(inList: result.text)
    }

    private func take(_ states: Set<String>, over local: SaveFolder, _ record: inout CloudSaveRecord) async -> CloudSaves.State {
        await backUp()
        do {
            try SaveUndo.begin(local, in: folder, at: undo)
        } catch {
            note("Epic's saves of \(game): not fetched, this Mac's couldn't be set aside (\(error.localizedDescription))")
            return .failed
        }
        // legendary empties the folder before it knows whether the new saves come.
        let result = await run(EpicStore.syncArguments(app, "--skip-upload", "--force-download", moved: moved))
        guard let result, EpicSaves.arrived(status: result.status, log: result.log),
              let now = SaveFolder.read(folder, filter: filter), !now.saves.isEmpty else {
            note("Epic's saves of \(game): they didn't all come, the ones from before are put back")
            SaveUndo.takeBack(folder, at: undo, came: SaveFolder.read(folder, filter: filter)?.paths ?? [])
            return .failed
        }
        record.here = now.hashes
        record.there = EpicSaves.known(states)
        record.left = now.names
        record.compared = true
        SaveUndo.end(at: undo)
        await keep(record)
        return .synced
    }

    private func give(_ local: SaveFolder, beside states: Set<String>, _ record: inout CloudSaveRecord) async -> CloudSaves.State {
        // legendary sends only what is a minute newer than the newest state, by this Mac's clock – which may be wrong, or the
        // round was short. This state came out of that one, so it is the newer one whatever the clock says.
        var time = EpicSaves.newest(in: folder)
        if let last = states.max().flatMap(EpicSaves.time), time.timeIntervalSince(last) <= 60, let save = local.saves.values.max(by: { $0.modified < $1.modified }) {
            // Not the same for two Macs that both do this on top of one state: the name would be, too.
            time = last.addingTimeInterval(61 + Double(local.hashes.sorted { $0.key < $1.key }.map(\.value).joined().utf8.reduce(UInt64(5381)) { $0 &* 33 &+ UInt64($1) } % 3600))
            guard (try? ExactCopy.stamp(folder.appendingPathComponent(save.path).path, time)) != nil else { return .failed }
        }
        let sent = EpicSaves.name(of: time)
        record.sent = local.hashes
        record.sentAs = sent
        await keep(record)
        let result = await run(EpicStore.syncArguments(app, "--skip-download", moved: moved))
        // legendary says it is done also when Epic turned the state down: only Epic's own list says that it is there.
        guard Legendary.saveUpload(status: result?.status ?? -1, log: result?.log ?? "") == .uploaded, let after = await look(), after.contains(sent) else {
            note("Epic's saves of \(game): not uploaded (code \(result?.status ?? -1))")
            return .failed
        }
        guard after.subtracting(states) == [sent] else {
            await backUp()
            note("Epic's saves of \(game): another computer sent some at the same time – both states are there, nothing more moves")
            return .conflict
        }
        record.here = local.hashes
        record.there = EpicSaves.known(states.union([sent]))
        record.sentAs = nil
        record.compared = true
        await keep(record)
        return .synced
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

    /// The time legendary goes by: the newest file's in the whole folder, saves or not.
    static func newest(in folder: URL) -> Date {
        let files = FileManager.default.enumerator(at: folder.resolvingSymlinksInPath(), includingPropertiesForKeys: [.contentModificationDateKey, .isDirectoryKey])
        var newest = Date.distantPast
        while let file = files?.nextObject() as? URL {
            guard let values = try? file.resourceValues(forKeys: [.contentModificationDateKey, .isDirectoryKey]), values.isDirectory != true else { continue }
            newest = max(newest, values.contentModificationDate ?? .distantPast)
        }
        return newest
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
}
