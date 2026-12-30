import Foundation

/// One save folder of a GOG game and its place in GOG's cloud, brought into step by the rule of `CloudSaveRecord`.
/// gogdl 1.4.0 carries; what it would do by itself (saves.py) is kept out of its hands:
/// - It is never let near the game's folder with a choice of its own. To look, it gets the folder with a last sync in the
///   far future: nothing counts as changed, so it lists and moves nothing. Only two cases it settles before it looks at any
///   time, and both lose nothing: an empty cloud gets this Mac's saves, an empty folder the cloud's. For the second it is
///   handed an empty folder of Nightforge's, so half a download never lies where the game reads.
/// - An upload goes from a folder made for it: the saves that go up, and for every other file in the cloud an empty one of
///   its name that is older than the last sync. gogdl deletes in the cloud what the folder doesn't have, and it has all.
struct GOGCloudSync: Sendable {
    let id: String
    let system: String
    let location: GOGSaves.Location
    let game: String
    /// When 0.4.0 and before last synced the folder (gogdl's own time), for the first look by the new rule.
    var before: Double?
    /// The saves from before a fetch, until it is done.
    let undo: URL
    /// Copies this Mac's saves to Backups, all of the game's folders together.
    let backUp: @Sendable () async -> Void
    /// gogdl with these arguments; nil when it didn't run.
    let run: @Sendable ([String]) async -> Legendary.Output?
    let note: @Sendable (String) -> Void
    /// Keeps the record, each time there's something new to know: whatever happens next, that much is certain.
    let keep: @Sendable (CloudSaveRecord) async -> Void

    /// Later than any save: nothing has changed since.
    static let never = "99999999999"

    func sync(_ noted: CloudSaveRecord, upload: Bool) async -> CloudSaves.State {
        var record = noted
        record.folder = location.folder.path
        if SaveUndo.isOpen(at: undo) {
            // The start couldn't take an unfinished fetch back. After a round that would undo the round – and each file is
            // whole, the old one or the cloud's: their content says which.
            guard upload else { return .failed }
            ExactCopy.tidy(location.folder)
            SaveUndo.end(at: undo)
        }
        guard let local = GOGSaves.folder(location.folder) else {
            note("GOG's saves of \(game) (\(location.name)): not synced, the folder can't be read or holds more than saves take")
            return .failed
        }
        record.left = local.names
        // The look itself sends them if the cloud is empty.
        if record.there.isEmpty, record.sent.isEmpty { record.sent = local.hashes }
        await keep(record)

        let work = FileManager.default.temporaryDirectory.appendingPathComponent("nightforge-gog-saves-\(UUID().uuidString)", isDirectory: true)
        let fetched = work.appendingPathComponent("fetched", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: work) }
        guard (try? FileManager.default.createDirectory(at: fetched, withIntermediateDirectories: true)) != nil,
              var cloud = await look(local.saves.isEmpty ? fetched : location.folder) else { return .failed }
        var has = local.saves.isEmpty && !cloud.files.isEmpty  // `fetched` has the cloud's files

        // gogdl has just sent everything there is, as the cloud was empty: what is there now, its content says.
        if cloud.wasEmpty, !local.saves.isEmpty {
            guard let after = await look(fetched, last: "0") else { return .failed }
            cloud = after
            has = true
        }

        // What the cloud has that isn't known: its content is looked at once. The same on both sides needs no decision.
        let new = cloud.files.filter { record.there[$0.key] != $0.value.hash }
        func fetch() async -> Bool {
            // Another list than before: somebody plays elsewhere right now, the next look decides.
            if !has { has = await look(fetched, last: "0")?.files == cloud.files }
            // gogdl says of a file it didn't get only that in its log, and ends as if all were well.
            return has && cloud.files.keys.allSatisfy { FileManager.default.fileExists(atPath: fetched.appendingPathComponent(cloud.files[$0]!.name).path) }
        }
        if new.values.contains(where: { record.seen[$0.hash] == nil }) {
            guard await fetch(), let theirs = GOGSaves.folder(fetched, empty: true) else {
                note("GOG's saves of \(game) (\(location.name)): not all of them came, so none are taken")
                return .failed
            }
            record.seen = cloud.files.reduce(into: [:]) { seen, file in seen[file.value.hash] = theirs.saves[file.key]?.hash }
        }
        for (name, file) in new {
            if let sent = record.sent[name], record.seen[file.hash] == sent { record.agree(name, sent, file.hash) }
            guard let save = local.saves[name] else { continue }
            if record.seen[file.hash] == save.hash {
                record.agree(name, save.hash, file.hash)
            } else if !record.compared, let before, save.modified.timeIntervalSince1970 <= before, file.modified > before {
                record.here[name] = save.hash  // as gogdl left it at its last sync, and changed in the cloud since
            }
        }
        record.compared = true
        await keep(record)

        let plan = record.plan(here: local.hashes, there: cloud.files.mapValues(\.hash))
        if !plan.conflict.isEmpty {
            await backUp()
            note("GOG's saves of \(game) (\(location.name)): changed here and in the cloud – nothing moves, both stay")
            return .conflict
        }
        if !upload {
            guard !plan.take.isEmpty else { return .synced }
            guard await fetch() else { return .failed }
            return await take(plan.take, of: cloud, from: fetched, over: local, &record)
        }
        guard !local.saves.isEmpty else { return .nothing }
        guard !plan.give.isEmpty else { return .synced }
        return await give(plan.give, of: local, to: cloud, in: work, &record)
    }

    /// Asks gogdl what is in the cloud. With an empty `folder` it fetches everything into it.
    private func look(_ folder: URL, last: String = GOGCloudSync.never) async -> GOGSaves.Cloud? {
        let result = await run(arguments(folder, last: last, "--skip-upload"))
        guard let result, result.status == 0 else { return nil }
        return GOGSaves.cloud(inLog: result.log, location: location.name)
    }

    private func arguments(_ folder: URL, last: String, _ direction: String) -> [String] {
        ["save-sync", folder.path, id, "--os", system, "--ts", last, "--name", location.name, direction, "--debug"]
    }

    private func take(_ names: Set<String>, of cloud: GOGSaves.Cloud, from fetched: URL, over local: SaveFolder,
                      _ record: inout CloudSaveRecord) async -> CloudSaves.State {
        await backUp()
        let folder = location.folder.resolvingSymlinksInPath()
        // Something of that name that is no save – a link, a folder, a file behind a link: not Nightforge's to replace.
        let files = names.filter { name in
            guard local.saves[name] == nil else { return true }
            let target = folder.appendingPathComponent(cloud.files[name]!.name)
            guard let there = try? FileManager.default.attributesOfItem(atPath: target.path) else { return Engine.isInside(target, folder) }
            return there[.type] as? FileAttributeType == .typeRegular && there[.size] as? Int == 0 && Engine.isInside(target, folder)
        }
        do {
            try SaveUndo.begin(SaveFolder(saves: local.saves.filter { files.contains($0.key) }), in: folder, at: undo)
            for name in files {
                try ExactCopy.put(fetched.appendingPathComponent(cloud.files[name]!.name), at: local.saves[name]?.path ?? cloud.files[name]!.name, in: folder)
            }
        } catch {
            note("GOG's saves of \(game) (\(location.name)): couldn't be put in place (\(error.localizedDescription)), the ones from before stay")
            if SaveUndo.isOpen(at: undo) { SaveUndo.takeBack(folder, at: undo, came: files.map { cloud.files[$0]!.name }) }
            return .failed
        }
        for name in files { if let hash = record.seen[cloud.files[name]!.hash] { record.agree(name, hash, cloud.files[name]!.hash) } }
        record.left.formUnion(files)
        SaveUndo.end(at: undo)
        await keep(record)
        return .synced
    }

    private func give(_ names: Set<String>, of local: SaveFolder, to cloud: GOGSaves.Cloud, in work: URL,
                      _ record: inout CloudSaveRecord) async -> CloudSaves.State {
        let folder = work.appendingPathComponent("given", isDirectory: true)
        // The newest time in the cloud, by GOG's clock and not this Mac's: a file that comes there from now on is later, and
        // gogdl then sees both sides changed and moves nothing.
        let last = cloud.newest.rounded(.down) + 1
        do {
            for name in names {
                let save = local.saves[name]!
                try ExactCopy.put(location.folder.appendingPathComponent(save.path), at: cloud.files[name]?.name ?? save.path, in: folder,
                                  modified: max(save.modified, Date(timeIntervalSince1970: last + 1)))
            }
            let given = ExactCopy.names(in: folder)
            for name in cloud.all where !given.contains(Array(name.utf8)) { try ExactCopy.name(name, in: folder, modified: Date(timeIntervalSince1970: 1)) }
        } catch {
            note("GOG's saves of \(game) (\(location.name)): not uploaded (\(error.localizedDescription))")
            return .failed
        }
        // The lock on it all: a name of the cloud's that isn't there byte for byte would be deleted.
        guard ExactCopy.names(in: folder).isSuperset(of: cloud.all.map { Array($0.utf8) }) else {
            note("GOG's saves of \(game) (\(location.name)): not uploaded, a file in the cloud has a name this disk can't keep")
            return .failed
        }
        record.sent = local.hashes.filter { names.contains($0.key) }
        await keep(record)
        _ = await run(arguments(folder, last: String(Int(last)), "--skip-download"))
        // gogdl ends with code 0 also when GOG turned a file down, and another computer may have been faster: only what GOG
        // has now, fetched once more, says what arrived.
        let back = work.appendingPathComponent("back", isDirectory: true)
        guard (try? FileManager.default.createDirectory(at: back, withIntermediateDirectories: true)) != nil,
              let after = await look(back, last: "0"), let theirs = GOGSaves.folder(back) else { return .failed }
        let arrived = names.filter { theirs.saves[$0]?.hash == local.saves[$0]!.hash && after.files[$0] != nil }
        for name in arrived {
            record.agree(name, local.saves[name]!.hash, after.files[name]!.hash)
            record.seen[after.files[name]!.hash] = local.saves[name]!.hash
        }
        await keep(record)
        guard arrived == names else {
            note("GOG's saves of \(game) (\(location.name)): \(names.count - arrived.count) of \(names.count) files didn't arrive")
            return .failed
        }
        return .synced
    }
}

extension CloudSaveRecord {
    /// The same save on both sides.
    mutating func agree(_ name: String, _ content: String, _ mark: String) {
        here[name] = content
        there[name] = mark
    }
}

extension GOGSaves {
    struct CloudFile: Equatable, Sendable {
        /// Below the save folder, spelled as GOG has it.
        let name: String
        let hash: String
        /// When it came to GOG.
        let modified: Double
    }

    /// GOG's cloud as gogdl lists it, for one save folder of a game.
    struct Cloud: Equatable, Sendable {
        var files: [String: CloudFile] = [:]
        /// Every name gogdl holds against the folder it is given, and would delete if it isn't there.
        var all: [String] = []
        var newest: Double = 0
        /// It had nothing for this folder: gogdl then sends what is in the folder, whatever it was told.
        var wasEmpty = false
    }

    /// The hash GOG's list gives a file that was taken away.
    static let gone = "aadd86936a80ee8a369579c3926f1b3c"

    /// The saves in a folder. An empty file is none: a game cut off while it saved leaves one, and it would replace the good
    /// one in the cloud. `empty`: they count, for what came from the cloud.
    static func folder(_ url: URL, empty: Bool = false) -> SaveFolder? {
        guard var found = SaveFolder.read(url) else { return nil }
        if !empty { found.saves = found.saves.filter { $0.value.size > 0 } }
        return found
    }

    /// What gogdl's log says of the cloud (`--debug`; 1.4.0, saves.py: "Files: [{'name': …}]", and nothing but "No files in
    /// cloud, uploading" or "Nothing to do" for an empty one). nil where it doesn't say it: then nothing may move.
    static func cloud(inLog log: String, location: String) -> Cloud? {
        let lines = log.split(whereSeparator: \.isNewline).filter { $0.contains("[SAVES]") }
        func says(_ words: String) -> Bool { lines.contains { $0.hasSuffix(words) } }
        var cloud = Cloud()
        guard let line = lines.first(where: { $0.contains("DEBUG: Files: ") }), let start = line.range(of: "DEBUG: Files: ") else {
            guard !lines.contains(where: { $0.contains("Files in cloud") }), says("No files in cloud, uploading") || says("Nothing to do") else { return nil }
            cloud.wasEmpty = true
            return cloud
        }
        guard let list = PythonLiteral.parse(String(line[start.upperBound...])) as? [Any] else { return nil }
        cloud.wasEmpty = true
        for item in list {
            guard let item = item as? [String: Any], let full = item["name"] as? String, let hash = item["hash"] as? String,
                  let modified = (item["last_modified"] as? String).flatMap(time) else { return nil }
            guard full.hasPrefix(location) else { continue }  // another save folder's
            cloud.wasEmpty = false
            guard hash != gone else { continue }
            cloud.newest = max(cloud.newest, modified)
            // gogdl takes "<location>/" out where it first finds it, also in "<location>2/…", which is another folder's.
            var name = full
            if let own = name.range(of: location + "/", options: .literal) { name.removeSubrange(own) }
            guard !name.isEmpty, !name.hasPrefix("/"), !name.split(separator: "/").contains("..") else { return nil }
            cloud.all.append(name)
            guard full.hasPrefix(location + "/"), !name.hasSuffix(".DS_Store") else { continue }
            guard cloud.files.updateValue(CloudFile(name: name, hash: hash, modified: modified), forKey: SaveFolder.key(name)) == nil else { return nil }
        }
        return cloud
    }

    /// "2026-12-30T15:50:56.123456+00:00" – without a zone the Mac's own, as gogdl reads it.
    static func time(_ text: String) -> Double? {
        let whole = text.replacingOccurrences(of: #"\.\d+"#, with: "", options: .regularExpression)
        let fraction = text.range(of: #"\.\d+"#, options: .regularExpression).flatMap { Double("0" + text[$0]) } ?? 0
        let reader = DateFormatter()
        reader.locale = Locale(identifier: "en_US_POSIX")
        for format in ["yyyy-MM-dd'T'HH:mm:ssXXXXX", "yyyy-MM-dd'T'HH:mm:ss"] {
            reader.dateFormat = format
            if let date = reader.date(from: whole) { return date.timeIntervalSince1970 + fraction }
        }
        return nil
    }
}

/// A list as Python prints it (`repr`): what gogdl writes into its log is that, not JSON. Lists, dictionaries, strings in
/// either quote, numbers, None, True and False.
enum PythonLiteral {
    static func parse(_ text: String) -> Any? {
        var rest = Substring(text)
        let value = read(&rest)
        skip(&rest)
        return rest.isEmpty ? value : nil
    }

    private static func skip(_ rest: inout Substring) { rest = rest.drop { $0 == " " } }

    private static func take(_ sign: Character, _ rest: inout Substring) -> Bool {
        skip(&rest)
        guard rest.first == sign else { return false }
        rest.removeFirst()
        return true
    }

    private static func read(_ rest: inout Substring) -> Any? {
        skip(&rest)
        switch rest.first {
        case "[":
            rest.removeFirst()
            var list: [Any] = []
            while !take("]", &rest) {
                if !list.isEmpty, !take(",", &rest) { return nil }
                guard let value = read(&rest) else { return nil }
                list.append(value)
            }
            return list
        case "{":
            rest.removeFirst()
            var found: [String: Any] = [:]
            while !take("}", &rest) {
                if !found.isEmpty, !take(",", &rest) { return nil }
                guard let key = read(&rest) as? String, take(":", &rest), let value = read(&rest) else { return nil }
                found[key] = value
            }
            return found
        case "'", "\"":
            return string(&rest)
        default:
            let word = rest.prefix { $0.isLetter || $0.isNumber || "+-._".contains($0) }
            guard !word.isEmpty else { return nil }
            rest = rest[word.endIndex...]
            switch word {
            case "None": return NSNull()
            case "True": return true
            case "False": return false
            default: return Double(word)
            }
        }
    }

    private static func string(_ rest: inout Substring) -> String? {
        let quote = rest.removeFirst().unicodeScalars.first!
        // By scalars: a sign that joins the one before it ("e" and an accent) would swallow a quote or a backslash.
        var scalars = String.UnicodeScalarView(), source = rest.unicodeScalars
        while let next = source.popFirst() {
            if next == quote {
                rest = Substring(source)
                return String(scalars)
            }
            guard next == "\\" else {
                scalars.append(next)
                continue
            }
            guard let sign = source.popFirst() else { return nil }
            let digits = ["x": 2, "u": 4, "U": 8][String(sign)]
            if let digits {
                let hex = String(String.UnicodeScalarView(source.prefix(digits)))
                guard hex.count == digits, let code = UInt32(hex, radix: 16), let scalar = UnicodeScalar(code) else { return nil }
                source = source.dropFirst(digits)
                scalars.append(scalar)
            } else {
                scalars.append(["n": "\n", "r": "\r", "t": "\t"][String(sign)] ?? sign)
            }
        }
        return nil
    }
}
