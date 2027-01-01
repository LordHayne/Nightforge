import Foundation

/// The save folders of a GOG game and their places in GOG's cloud, brought into step by the rule of `CloudSaveRecord`.
/// gogdl 1.4.0 carries; what it would do by itself (saves.py) is kept out of its hands:
/// - It never gets the game's folder. An empty cloud gets whatever is in the folder it is given, whatever else it was told, and
///   GOG's answer "nothing there" (404) is an empty cloud to it. To look, it is given an empty folder and a name nothing in the
///   cloud has: it lists everything, and there is nothing it could move. To fetch, an empty folder.
/// - An upload goes from a folder made for it: the saves that go up, and every other file in the cloud, older than the last
///   sync. gogdl deletes in the cloud what the folder doesn't have, and after a wrong "nothing there" it sends all it has.
struct GOGCloudSync: Sendable {
    /// One of the game's save folders.
    struct Folder: Sendable {
        let location: GOGSaves.Location
        var record: CloudSaveRecord
        /// The saves from before a fetch, until it is done.
        let undo: URL
        /// When 0.4.0 and before last synced the folder (gogdl's own time), for the first look by the new rule.
        var before: Double?
        /// The game was just loaded with this folder and not started since: a save written in these times came with it.
        var loaded: [ClosedRange<Date>] = []
        /// Its copies in Backups (`CloudSaveBackup.copies`), for the first look by the new rule.
        var copies: [URL] = []
    }

    let id: String
    let system: String
    let game: String
    let turn: SaveTurn
    /// Copies this Mac's saves to Backups, all of the game's folders together, or what is in these. False when they aren't there now.
    let backUp: @Sendable ([URL]?) async -> Bool
    /// gogdl with these arguments; nil when it didn't run.
    let run: @Sendable ([String]) async -> Legendary.Output?
    let note: @Sendable (String) -> Void
    /// Keeps a folder's record, each time there's something new to know: whatever happens next, that much is certain.
    let keep: @Sendable (CloudSaveRecord, GOGSaves.Location) async -> Void

    /// A place nothing in the cloud lies at.
    static let nowhere = "nightforge-only-looks"
    /// So long GOG has to say that nothing is there any more, where there was something, before it is believed.
    static let emptied: TimeInterval = 86_400

    /// A save folder on its way through a sync.
    private struct Side {
        let folder: Folder
        var record: CloudSaveRecord
        let local: SaveFolder
        var cloud = GOGSaves.Cloud()
        var plan = CloudSaveRecord.Plan()
        /// Where the cloud's files come to, and whether they are there.
        let fetched: URL
        var has = false
        /// What 0.4.0 left here came out of the cloud's and goes over it.
        var follows = false
        var location: GOGSaves.Location { folder.location }
    }

    /// The saves that go up, as copied: the game may write on meanwhile.
    private struct Given {
        let folder: URL
        let hashes: [String: String]
    }

    func sync(_ folders: [Folder], _ round: SaveRound) async -> CloudSaves.State {
        let work = FileManager.default.temporaryDirectory.appendingPathComponent("nightforge-gog-saves-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: work) }
        var sides: [Side] = []
        for (number, folder) in folders.enumerated() {
            if SaveUndo.isOpen(at: folder.undo) {
                // The start couldn't take an unfinished fetch back. After a round that would undo the round – and each file is
                // whole, the old one or the cloud's: their content says which.
                guard round != .start else { return .failed }
                ExactCopy.tidy(folder.location.folder)
                SaveUndo.end(at: folder.undo)
            }
            guard let local = GOGSaves.folder(folder.location.folder) else {
                note("GOG's saves of \(game) (\(folder.location.name)): not synced, the folder can't be read or holds more than saves take")
                return SaveFolder.isTooLarge(folder.location.folder) ? .tooLarge : .failed
            }
            var record = folder.record
            (record.folder, record.made, record.left) = (CloudSaveRecords.path(folder.location.folder), SaveFolder.made(folder.location.folder), local.names)
            if round == .start { record.open = true }
            sides.append(Side(folder: folder, record: record, local: local, fetched: work.appendingPathComponent("fetched \(number)", isDirectory: true)))
        }
        // They are copied together, too.
        let saves = sides.flatMap(\.local.saves.values)
        guard saves.count <= CloudSaveBackup.mostFiles, saves.reduce(0, { $0 + $1.size }) <= CloudSaveBackup.largest else { return .tooLarge }
        await keep(sides)
        guard let log = await look(in: work) else { return .failed }
        for index in sides.indices {
            guard let cloud = GOGSaves.cloud(inLog: log, location: sides[index].location.name) else { return .failed }
            sides[index].cloud = cloud
        }

        let nothing = sides.allSatisfy(\.cloud.isNothing), known = sides.contains { !$0.record.there.isEmpty }
        if nothing, known {
            // GOG says "nothing there" when something went wrong as well.
            let believed = sides.indices.filter { sides[$0].record.believes(after: Self.emptied) }
            var really = believed.count == sides.count
            if really { really = await isNothing(sides, in: work) }  // twice in a row before a note goes
            guard really else {
                await keep(sides)
                note("GOG's saves of \(game): the cloud says it is empty, and it wasn't – nothing moves for now")
                return .failed
            }
            for index in sides.indices { sides[index].record.forget() }
        } else {
            for index in sides.indices { sides[index].record.doubtful = nil }
        }

        for index in sides.indices {
            guard await compare(&sides[index]) else {
                await keep(sides.filter { !$0.follows })  // that one goes up only once the cloud's is in Backups
                return .failed
            }
        }
        guard await backUpCloud(of: sides.indices.filter { sides[$0].follows }, &sides) else { return .failed }
        await keep(sides)

        // A game's files belong together, whichever folder they are in.
        func all(_ files: (Side) -> [String: String]) -> [String: String] {
            sides.enumerated().reduce(into: [:]) { all, side in for (name, hash) in files(side.element) { all["\(side.offset)/" + name] = hash } }
        }
        var both = CloudSaveRecord()
        (both.here, both.there) = (all(\.record.here), all(\.record.there))
        let plan = both.plan(here: all(\.local.hashes), there: all { $0.cloud.files.mapValues(\.hash) })
        if !plan.conflict.isEmpty {
            _ = await backUp(nil)
            note("GOG's saves of \(game): changed here and in the cloud – nothing moves, both stay")
            return .conflict
        }
        for index in sides.indices {
            func own(_ names: Set<String>) -> Set<String> { Set(names.filter { $0.hasPrefix("\(index)/") }.map { String($0.dropFirst("\(index)/".count)) }) }
            sides[index].plan = CloudSaveRecord.Plan(take: own(plan.take), give: own(plan.give))
        }

        if round == .start, !plan.take.isEmpty {
            guard await take(&sides) else { return .failed }
        }
        // Made anew, and all the cloud has is in it: the game's own work. Else that is forgotten only once the cloud's is in Backups, however
        // many rounds later a save replaces one there.
        for index in sides.indices where sides[index].plan.give.isDisjoint(with: sides[index].cloud.files.keys) && sides[index].local.names.isSuperset(of: sides[index].cloud.files.keys) {
            sides[index].record.anew = nil
        }
        if plan.give.isEmpty {
            guard round != .start else { return .synced }
            for index in sides.indices { sides[index].record.open = false }
            await keep(sides)
            return saves.isEmpty ? .nothing : .synced
        }
        if round == .missed, turn.isHurried { return .failed }
        let begun = sides.indices.filter { sides[$0].record.anew == true && !sides[$0].plan.give.isDisjoint(with: sides[$0].cloud.files.keys) }
        guard await backUpCloud(of: begun, &sides) else { return .failed }
        for index in begun { sides[index].record.anew = nil }
        // Before a start: a round nobody saw the end of, or an upload that didn't come through. It goes up beside the game.
        var given: [Int: Given] = [:]
        for index in sides.indices where !sides[index].plan.give.isEmpty {
            guard let copied = await copy(&sides[index], to: work.appendingPathComponent("given \(index)", isDirectory: true)) else { return .failed }
            given[index] = copied
        }
        guard turn.goesUp() else { return .failed }
        if round == .start { turn.settle(.syncing) }
        // Nothing noted and an empty cloud: once more before anything goes there. gogdl looks itself, too, before it sends.
        if nothing, !known {
            guard await isNothing(sides, in: work) else { return .failed }
        }
        for (index, saves) in given.sorted(by: { $0.key < $1.key }) {
            guard await give(saves, of: &sides[index], in: work.appendingPathComponent("back \(index)", isDirectory: true)) else { return .failed }
        }
        if round != .start {
            for index in sides.indices { sides[index].record.open = false }
            await keep(sides)
        }
        return .synced
    }

    private func keep(_ sides: [Side]) async { for side in sides { await keep(side.record, side.location) } }

    /// gogdl's log with all there is in the game's cloud. Nothing can move with this, whatever GOG answers.
    private func look(in work: URL) async -> String? {
        let empty = work.appendingPathComponent("empty \(UUID().uuidString)", isDirectory: true)
        guard (try? FileManager.default.createDirectory(at: empty, withIntermediateDirectories: true)) != nil else { return nil }
        return await save(empty, Self.nowhere, last: "99999999999", "--skip-upload")
    }

    /// Whether GOG says so once more.
    private func isNothing(_ sides: [Side], in work: URL) async -> Bool {
        guard let log = await look(in: work) else { return false }
        return sides.allSatisfy { GOGSaves.cloud(inLog: log, location: $0.location.name)?.isNothing == true }
    }

    /// Everything the cloud has for a save folder, into an empty one. False when it isn't what was listed, or not all of it.
    private func fetch(_ side: inout Side) async -> Bool {
        if side.has { return true }
        guard (try? FileManager.default.createDirectory(at: side.fetched, withIntermediateDirectories: true)) != nil,
              let log = await save(side.fetched, side.location.name, last: "0", "--skip-upload"), GOGSaves.cloud(inLog: log, location: side.location.name)?.files == side.cloud.files else { return false }
        // gogdl says of a file it didn't get only that in its log, and ends as if all were well.
        let fetched = side.fetched
        side.has = side.cloud.files.values.allSatisfy { FileManager.default.fileExists(atPath: fetched.appendingPathComponent($0.name).path) }
        return side.has
    }

    /// The cloud's saves of these folders to Backups, before this Mac's replace them. False when they didn't get there: nothing goes up then.
    private func backUpCloud(of chosen: [Int], _ sides: inout [Side]) async -> Bool {
        guard !chosen.isEmpty else { return true }
        var kept = true
        for index in chosen where kept { kept = await fetch(&sides[index]) }
        if kept { kept = await backUp(chosen.map { sides[$0].fetched }) }
        if !kept { note("GOG's saves of \(game): not uploaded, the cloud's couldn't be copied to Backups") }
        return kept
    }

    private func save(_ folder: URL, _ name: String, last: String, _ direction: String) async -> String? {
        let result = await run(["save-sync", folder.path, id, "--os", system, "--ts", last, "--name", name, direction, "--debug"])
        return result?.status == 0 ? result?.log : nil
    }

    /// What the cloud has that isn't known: its content is looked at once. The same on both sides needs no decision.
    private func compare(_ side: inout Side) async -> Bool {
        let new = side.cloud.files.filter { side.record.there[$0.key] != $0.value.hash }, seen = side.record.seen
        if new.values.contains(where: { seen[$0.hash] == nil }) {
            guard await fetch(&side), let theirs = GOGSaves.folder(side.fetched, empty: true) else {
                note("GOG's saves of \(game) (\(side.location.name)): not all of them came, so none are taken")
                return false
            }
            side.record.seen = side.cloud.files.reduce(into: [:]) { seen, file in seen[file.value.hash] = theirs.saves[file.key]?.hash }
        }
        var here: Bool?  // whether 0.4.0 had all of the cloud's in this folder before a start: looked for once, where it matters
        for (name, file) in new {
            let content = side.record.seen[file.hash]
            if let sent = side.record.sent[name], content == sent { side.record.agree(name, sent, file.hash) }
            guard let save = side.local.saves[name] else { continue }
            if content == save.hash {
                side.record.agree(name, save.hash, file.hash)
            } else if !side.record.compared, let before = side.folder.before, save.modified.timeIntervalSince1970 <= before, file.modified > before {
                side.record.here[name] = save.hash  // as gogdl left it at its last sync, and changed in the cloud since
            } else if side.record.here[name] == nil, side.folder.loaded.contains(save.modified) {
                side.record.here[name] = save.hash  // came with the game, nobody played it
            } else if !side.record.compared, let content {
                here = here ?? (side.has && hadAll(side))
                if here == true {
                    side.record.agree(name, content, file.hash)
                    side.follows = true
                }
            }
        }
        // Whether what was sent arrived is known now; a file may well have that content again some day.
        (side.record.sent, side.record.compared) = ([:], true)
        return true
    }

    /// 0.4.0 copied the folder to Backups before every start, and noted nothing else. Where such a copy holds all the cloud has now,
    /// this Mac's saves came out of those: nobody played elsewhere, the last upload just didn't arrive.
    private func hadAll(_ side: Side) -> Bool {
        guard let theirs = GOGSaves.folder(side.fetched, empty: true)?.hashes else { return false }
        return side.folder.copies.contains { SaveFolder.read($0)?.held(theirs) == true }
    }

    /// The cloud's files into the game's folders, all or none.
    private func take(_ sides: inout [Side]) async -> Bool {
        for index in sides.indices where !sides[index].plan.take.isEmpty {
            guard await fetch(&sides[index]) else { return false }
        }
        guard await backUp(nil) else {
            note("GOG's saves of \(game): not fetched, this Mac's couldn't be copied to Backups")
            return false
        }
        // Where each goes; what isn't Nightforge's to replace stays.
        let places = sides.map { side -> [(name: String, from: String, to: String)] in
            let folders = SaveFolder.folders(of: side.local.paths)
            return side.plan.take.compactMap { name in
                let from = side.cloud.files[name]!.name, to = side.local.saves[name]?.path ?? SaveFolder.spelled(from, as: folders)
                return side.local.takes(to, in: side.location.folder.resolvingSymlinksInPath()) ? (name, from, to) : nil
            }
        }
        let done = turn.place { [sides] () -> Bool in
            let all = zip(sides, places).filter { !$1.isEmpty }
            // Something wrote there since it was looked at.
            guard all.allSatisfy({ GOGSaves.folder($0.0.location.folder)?.hashes == $0.0.local.hashes }) else { return false }
            do {
                for (side, files) in all {
                    try SaveUndo.begin(SaveFolder(saves: side.local.saves.filter { save in files.contains { $0.name == save.key } }), in: side.location.folder.resolvingSymlinksInPath(), at: side.folder.undo)
                }
                for (side, files) in all {
                    for file in files { try ExactCopy.put(side.fetched.appendingPathComponent(file.from), at: file.to, in: side.location.folder.resolvingSymlinksInPath()) }
                }
            } catch {
                note("GOG's saves of \(game): couldn't be put in place (\(error.localizedDescription)), the ones from before stay")
                for (side, files) in all where SaveUndo.isOpen(at: side.folder.undo) { SaveUndo.takeBack(side.location.folder.resolvingSymlinksInPath(), at: side.folder.undo, came: files.map(\.to)) }
                return false
            }
            for (side, _) in all { SaveUndo.end(at: side.folder.undo) }
            return true
        }
        guard done == true else {
            if done == nil { note("GOG's saves of \(game): they came after the game had started, so this Mac's stay") }
            return false
        }
        for index in sides.indices {
            for file in places[index] {
                let mark = sides[index].cloud.files[file.name]!.hash
                if let content = sides[index].record.seen[mark] { sides[index].record.agree(file.name, content, mark) }
            }
            sides[index].record.left.formUnion(places[index].map(\.name))
            sides[index].record.made = SaveFolder.made(sides[index].location.folder)
        }
        await keep(sides)
        return true
    }

    /// The folder an upload goes from.
    private func copy(_ side: inout Side, to folder: URL) async -> Given? {
        let local = side.local, cloud = side.cloud, record = side.record, folders = SaveFolder.folders(of: cloud.all)
        // The cloud's other files: this Mac's where they are the same, else fetched – the game took one away, or it isn't here yet.
        let others = cloud.files.filter { !side.plan.give.contains($0.key) }
        let same = others.filter { name, file in local.saves[name].map { $0.hash == record.here[name] && file.hash == record.there[name] } == true }
        if same.count < others.count {
            guard await fetch(&side) else {
                note("GOG's saves of \(game) (\(side.location.name)): not uploaded, the cloud's couldn't be fetched")
                return nil
            }
        }
        let old = Date(timeIntervalSince1970: cloud.newest.rounded(.down) - 1)
        do {
            for (name, file) in others {
                let from = same[name] == nil ? side.fetched.appendingPathComponent(file.name) : side.location.folder.appendingPathComponent(local.saves[name]!.path)
                try ExactCopy.put(from, at: file.name, in: folder, modified: same[name].map { _ in min(local.saves[name]!.modified, old) } ?? old)
            }
            for name in side.plan.give {
                let save = local.saves[name]!
                try ExactCopy.put(side.location.folder.appendingPathComponent(save.path), at: cloud.files[name]?.name ?? SaveFolder.spelled(save.path, as: folders), in: folder,
                                  modified: max(save.modified, Date(timeIntervalSince1970: cloud.newest.rounded(.down) + 1)))
            }
            let give = side.plan.give, given = GOGSaves.folder(folder).map { SaveFolder(saves: $0.saves.filter { give.contains($0.key) }) }
            // What is left has no place in this folder: another one's, which begins alike, or the Finder's.
            let names = ExactCopy.names(in: folder)
            for name in cloud.all where !names.contains(Array(name.utf8)) { try ExactCopy.name(name, in: folder, modified: Date(timeIntervalSince1970: 1)) }
            // The lock on it all: a name of the cloud's that isn't there byte for byte would be deleted.
            guard ExactCopy.names(in: folder).isSuperset(of: cloud.all.map { Array($0.utf8) }) else {
                note("GOG's saves of \(game) (\(side.location.name)): not uploaded, a file in the cloud has a name this disk can't keep")
                return nil
            }
            // Decided for what was looked at: written to since – by the game, by an update – it is looked at anew next time.
            guard let given, given.hashes == local.hashes.filter({ give.contains($0.key) }) else {
                note("GOG's saves of \(game) (\(side.location.name)): not uploaded, they changed meanwhile")
                turn.noteChanged()
                return nil
            }
            return Given(folder: folder, hashes: given.hashes)
        } catch {
            note("GOG's saves of \(game) (\(side.location.name)): not uploaded (\(error.localizedDescription))")
            return nil
        }
    }

    private func give(_ given: Given, of side: inout Side, in back: URL) async -> Bool {
        side.record.sent = given.hashes
        await keep([side])
        // The newest time in the cloud, by GOG's clock and not this Mac's: a file that came there since the look is later, and
        // gogdl then sees both sides changed and moves nothing. The same where the cloud wasn't empty after all.
        _ = await save(given.folder, side.location.name, last: side.cloud.newest == 0 ? "0" : String(format: "%.7f", side.cloud.newest + 0.000_000_5), "--skip-download")
        // gogdl ends with code 0 also when GOG turned a file down, and another computer may have been faster: only what GOG
        // has now, fetched once more, says what arrived.
        guard (try? FileManager.default.createDirectory(at: back, withIntermediateDirectories: true)) != nil,
              let log = await save(back, side.location.name, last: "0", "--skip-upload"), let after = GOGSaves.cloud(inLog: log, location: side.location.name),
              let theirs = GOGSaves.folder(back) else { return false }
        let arrived = given.hashes.filter { theirs.saves[$0.key]?.hash == $0.value && after.files[$0.key] != nil }
        for (name, content) in arrived {
            side.record.agree(name, content, after.files[name]!.hash)
            side.record.seen[after.files[name]!.hash] = content
            side.record.sent[name] = nil  // the others may have arrived all the same: the next look tells
        }
        await keep([side])
        guard arrived.count == given.hashes.count else {
            note("GOG's saves of \(game) (\(side.location.name)): \(given.hashes.count - arrived.count) of \(given.hashes.count) files didn't arrive")
            return false
        }
        return true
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
        /// GOG has nothing at all for the game – or says so.
        var isNothing = false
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

    /// What gogdl's log says of the cloud (`--debug`; 1.4.0, saves.py: "Files: [{'name': …}]", and nothing but "Nothing to do"
    /// or "No files in cloud, uploading" for an empty one). nil where it doesn't say it: then nothing may move.
    static func cloud(inLog log: String, location: String) -> Cloud? {
        let lines = log.split(whereSeparator: \.isNewline).filter { $0.contains("[SAVES]") }
        func says(_ words: String) -> Bool { lines.contains { $0.hasSuffix(words) } }
        var cloud = Cloud()
        guard let line = lines.first(where: { $0.contains("DEBUG: Files: ") }), let start = line.range(of: "DEBUG: Files: ") else {
            guard !lines.contains(where: { $0.contains("Files in cloud") }), says("No files in cloud, uploading") || says("Nothing to do") else { return nil }
            cloud.isNothing = true
            return cloud
        }
        guard let list = PythonLiteral.parse(String(line[start.upperBound...])) as? [Any] else { return nil }
        cloud.isNothing = list.isEmpty
        for item in list {
            guard let item = item as? [String: Any], let full = item["name"] as? String, let hash = item["hash"] as? String,
                  let modified = (item["last_modified"] as? String).flatMap(time) else { return nil }
            guard full.hasPrefix(location) else { continue }  // another save folder's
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
        // Rounded once, as Python does: gogdl compares this very number.
        let millionths = text.range(of: #"\.\d+"#, options: .regularExpression).flatMap { Double("0" + text[$0]) }.map { ($0 * 1e6).rounded() } ?? 0
        let reader = DateFormatter()
        reader.locale = Locale(identifier: "en_US_POSIX")
        for format in ["yyyy-MM-dd'T'HH:mm:ssXXXXX", "yyyy-MM-dd'T'HH:mm:ss"] {
            reader.dateFormat = format
            if let date = reader.date(from: whole) { return (date.timeIntervalSince1970 * 1e6 + millionths) / 1e6 }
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
