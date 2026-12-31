// The Mac of the cases: a game's save folder, and what Nightforge keeps beside it.
import Foundation

enum Rule { case now, asIn040 }

final class Mac: @unchecked Sendable {
    let world: World
    var rule: Rule
    let home: URL
    /// The save folder of the version that is installed.
    var folder: URL
    /// The game's own folder, made with each download.
    private(set) var game: URL
    /// More save folders of the game, by their names at GOG.
    var more: [(name: String, folder: URL)] = []
    var records = CloudSaveRecords()
    var before: Double?
    /// While which times the game was downloaded and updated, until it is started.
    var loaded: [ClosedRange<Date>] { records.times("1") }
    var said: CloudSaves.State?
    var notes: [String] = []
    /// The arguments the programs got.
    var asked: [[String]] = []
    /// After so many calls none gets through any more.
    var lineGoesAfter: Int?
    /// Only so many notes still reach the disk, then Nightforge is gone, and calls no program any more.
    var keepsLeft: Int? { didSet { if keepsLeft == nil { gone = false } } }
    private(set) var gone = false
    /// Before a program is called, with the number of the call.
    var beforeRun: ((Int) async -> Void)?

    init(_ world: World, _ rule: Rule = .now) {
        (self.world, self.rule) = (world, rule)
        home = FileManager.default.temporaryDirectory.appendingPathComponent("mac-\(UUID().uuidString)", isDirectory: true)
        folder = home.appendingPathComponent("prefix/Saved Games/Probe", isDirectory: true)
        game = home.appendingPathComponent("Games/Probe", isDirectory: true)
        for new in [folder, game] { try? FileManager.default.createDirectory(at: new, withIntermediateDirectories: true) }
    }

    deinit { try? FileManager.default.removeItem(at: home) }

    private var store: URL { home.appendingPathComponent("Store", isDirectory: true) }
    private var key: String { CloudSaveRecords.key("1/saves", folder) }
    var record: CloudSaveRecord {
        get { records.games[key] ?? CloudSaveRecord() }
        set { records.games[key] = newValue }
    }
    var undo: URL { CloudSaveRecords.undo(key, in: store) }
    var backups: URL { home.appendingPathComponent("Backups", isDirectory: true) }

    func write(_ name: String, _ text: String, at time: Double? = nil) { MadeUp.write(Data(text.utf8), name, in: folder, at: time ?? world.now + world.ahead) }
    func remove(_ name: String) { unlink(folder.path + "/" + name) }
    /// The game removed and loaded again, with its saves.
    func wipe() {
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }
    /// The game writes its saves into a new folder and puts that in the old one's place.
    func anew() {
        let files = MadeUp.list(folder)
        wipe()
        for file in files { MadeUp.write(file.data, file.name, in: folder, at: file.time) }
    }
    /// Removed – by Nightforge, or in the Finder – and loaded again with Nightforge: `files` come with the game.
    func load(_ files: [String: String], byHand: Bool) {
        if !byHand { records.forgetSaves(in: folder) }
        wipe()
        try? FileManager.default.setAttributes([.creationDate: Date(timeIntervalSince1970: world.now + world.ahead)], ofItemAtPath: folder.path)  // by the clock of the cases
        download(to: "Games/Probe")
        bring(files)
    }
    /// An update, with saves in the game's folder: a copy of them first (`CloudSaveBackup.beforeUpdate`), then `files` over them.
    func update(_ files: [String: String]) {
        _ = backUp([CloudSaveBackup.Source(name: "saves", folder: folder)])
        bring(files)
    }
    private func bring(_ files: [String: String]) {
        records.downloadBegins("1", now: Date(timeIntervalSince1970: (world.now + world.ahead).rounded(.down)))
        for (name, text) in files { write(name, text) }
        world.pass(5)
        records.downloadEnded("1", now: Date(timeIntervalSince1970: world.now + world.ahead))
    }
    private func download(to place: String) {
        try? FileManager.default.removeItem(at: game)
        game = home.appendingPathComponent(place, isDirectory: true)
        try? FileManager.default.createDirectory(at: game, withIntermediateDirectories: true)
    }
    /// The game and the saves in its folder go to another drive, as DriveMoves does it: a copy, the note, then the old ones go.
    func move() {
        let old = folder, new = home.appendingPathComponent("drive \(UUID().uuidString)/Probe", isDirectory: true)
        try? FileManager.default.createDirectory(at: new.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? FileManager.default.copyItem(at: old, to: new)
        records.move(from: old, to: new, store: store)
        try? FileManager.default.removeItem(at: old)
        folder = new
    }
    /// Another version of the game is installed, whose saves are elsewhere.
    func changeVersion(to name: String) {
        folder = home.appendingPathComponent("\(name)/Probe", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        download(to: "Games/\(name)")
    }

    static func saves(in folder: URL) -> [String: String] { Dictionary(uniqueKeysWithValues: MadeUp.list(folder).map { ($0.name, String(decoding: $0.data, as: UTF8.self)) }) }
    var saves: [String: String] {
        more.reduce(into: Self.saves(in: folder)) { all, place in for (name, text) in Self.saves(in: place.folder) { all["\(place.name): \(name)"] = text } }
    }
    /// What the store says and Nightforge doesn't believe yet, it has been saying for two days.
    func doubtsLong() { for key in records.games.keys where records.games[key]?.doubtful != nil { records.games[key]?.doubtful = Date(timeIntervalSinceNow: -2 * day) } }
    /// Whether the call that comes is an upload to Epic.
    private(set) var uploads = false
    /// No room for another copy.
    var isFull = false
    /// The disk is full once so many of the cloud's saves are in place, and the ones from before can't be put back either.
    var fullAfter: Int?
    private var placed: [String] = []
    func hasInBackups(_ text: String) -> Bool { MadeUp.list(backups).contains { String(decoding: $0.data, as: UTF8.self) == text } }

    func hasOfCloud(_ text: String) -> Bool { MadeUp.list(backups).contains { $0.name.contains("/Cloud/") && String(decoding: $0.data, as: UTF8.self) == text } }

    private func backUp(_ sources: [CloudSaveBackup.Source]) -> Bool {
        // Each a second later than the last: a backup is named by its second.
        copies += 1
        return CloudSaveBackup.run(sources, game: "Probe", store: "Store", backups: backups,
                                   now: Date(timeIntervalSince1970: 1_700_000_000 + Double(copies)), reserve: isFull ? .max / 2 : 0, home: URL(fileURLWithPath: "/nowhere")).isKept
    }
    private var copies = 0
    /// This Mac's saves to Backups, before the cloud's take their place. With `fullAfter` it is done here as far as it goes: the sync ends there.
    private func backUpOwn(_ sources: [CloudSaveBackup.Source], whole: Bool) -> Bool {
        guard backUp(sources) else { return false }
        guard let room = fullAfter, let here = SaveFolder.read(folder) else { return true }
        let theirs = whole ? world.epic().last?.files ?? [:] : Dictionary(uniqueKeysWithValues: world.gog().map { (String($0.key.dropFirst("saves/".count)), $0.value) })
        let come = theirs.filter { whole || record.there[SaveFolder.key($0.key)] != MadeUp.hash(Data($0.value.utf8)) }
        try? SaveUndo.begin(SaveFolder(saves: here.saves.filter { whole || come[$0.value.path] != nil }), in: folder, at: undo)
        placed = come.keys.sorted().prefix(room).map { $0 }
        for name in placed { write(name, come[name]!) }
        return false
    }
    /// A conflict puts nothing in place, so nothing was cut off.
    private func ended(_ state: CloudSaves.State) {
        if state == .conflict, fullAfter != nil, SaveUndo.isOpen(at: undo) { SaveUndo.takeBack(folder, at: undo, came: placed) }
    }
    /// Those the sync may go by, as the stores look for them.
    private func copies(of name: String, _ saves: URL) -> [URL] { CloudSaveBackup.copies(of: name, game: "Probe", store: "Store", since: [game, saves], backups: backups) }

    private func through(_ arguments: [String], _ run: ([String]) -> Legendary.Output?) async -> Legendary.Output? {
        guard !gone else { return nil }
        uploads = arguments.contains("--force-upload")
        await beforeRun?(asked.count + 1)
        asked.append(arguments)
        if let left = lineGoesAfter {
            guard left > 0 else { return Legendary.Output(status: 1, output: Data(), log: "") }
            lineGoesAfter = left - 1
        }
        return run(arguments)
    }

    private func keep(_ record: CloudSaveRecord, _ key: String) {
        if let left = keepsLeft {
            guard left > 0 else { return gone = true }
            keepsLeft = left - 1
        }
        records.games[key] = record
    }

    /// What every round begins with, network or not.
    private func look(_ round: SaveRound, _ filter: SaveFilter, whole: Bool) {
        for (key, record) in records.games {
            let undo = CloudSaveRecords.undo(key, in: store), place = URL(fileURLWithPath: record.folder, isDirectory: true)
            let takesBack = round == .start && (!SaveUndo.isOpen(at: undo) || backUp([CloudSaveBackup.Source(name: "saves", folder: place, filter: filter)]))
            records.games[key] = record.looked(round, undo: undo, takesBack: takesBack, filter: filter, whole: whole, loaded: loaded)
        }
    }

    @discardableResult
    func gog(_ round: SaveRound, _ turn: SaveTurn = SaveTurn()) async -> CloudSaves.State {
        if rule == .asIn040 {
            guard round != .missed else { return said ?? .nothing }  // there was none
            if round == .start { _ = backUp([CloudSaveBackup.Source(name: "saves", folder: folder)]) }
            let result = world.gogdl(["save-sync", folder.path, "1", "--os", "windows", "--ts", String(before ?? 0), "--name", "saves", round == .end ? "--skip-download" : "--skip-upload"])
            // Its time was taken for the next sync's whatever it had done; a conflict it only tells in its log.
            if result?.status == 0, let time = result?.text.split(whereSeparator: \.isWhitespace).last.flatMap({ Double($0) }) {
                (before, said) = (time, result?.log.contains("Files in conflict") == true ? .failed : .synced)
            } else {
                said = .failed
            }
            return said!
        }
        defer { if round == .start, !gone { _ = records.starts("1") } }  // the game starts then
        look(round, SaveFilter(), whole: false)
        guard world.online else { return .failed }
        let places = [(name: "saves", folder: folder)] + more
        let sync = GOGCloudSync(id: "1", system: "windows", game: "Probe", turn: turn, backUp: { $0.map { self.backUp($0.map { .cloud($0) }) } ?? self.backUpOwn(places.map { CloudSaveBackup.Source(name: $0.name, folder: $0.folder) }, whole: false) },
                                run: { await self.through($0) { self.world.gogdl($0) } }, note: { self.notes.append($0) },
                                keep: { self.keep($0, CloudSaveRecords.key("1/\($1.name)", $1.folder)) })
        said = await sync.sync(places.map { place in
            let key = CloudSaveRecords.key("1/\(place.name)", place.folder)
            return GOGCloudSync.Folder(location: GOGSaves.Location(name: place.name, folder: place.folder), record: records.games[key] ?? CloudSaveRecord(),
                                       undo: CloudSaveRecords.undo(key, in: store), before: before, loaded: loaded, copies: copies(of: place.name, place.folder))
        }, round)
        ended(said!)
        return said!
    }

    @discardableResult
    func epic(_ round: SaveRound, _ turn: SaveTurn = SaveTurn()) async -> CloudSaves.State {
        if rule == .asIn040 {
            guard round != .missed else { return said ?? .nothing }
            if round == .start { _ = backUp([CloudSaveBackup.Source(name: "saves", folder: folder, filter: world.filter)]) }
            let result = world.legendary(["sync-saves", "ProbeGame", "-y", "--accept-path", round == .end ? "--skip-download" : "--skip-upload"], folder: folder)
            said = round == .end ? Legendary.saveUpload(status: result?.status ?? -1, log: result?.log ?? "").state : result?.status == 0 ? .synced : .failed
            return said!
        }
        let filter = world.filter, own = CloudSaveBackup.Source(name: "saves", folder: folder, filter: filter), key = key
        defer { if round == .start, !gone { _ = records.starts("1") } }
        look(round, filter, whole: true)
        let sync = EpicCloudSync(app: "ProbeGame", folder: folder, filter: filter, game: "Probe", undo: undo, loaded: loaded, copies: copies(of: "saves", folder), turn: turn,
                                 backUp: { $0.map { self.backUp([.cloud($0)]) } ?? self.backUpOwn([own], whole: true) },
                                 run: { arguments, folder in await self.through(arguments) { self.world.legendary($0, folder: folder ?? self.folder) } },
                                 note: { self.notes.append($0) }, keep: { self.keep($0, key) })
        said = await sync.sync(record, round)
        ended(said!)
        return said!
    }
}
