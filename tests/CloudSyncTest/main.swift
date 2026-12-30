// When a save goes to GOG's or Epic's cloud and when one comes from there (CloudSaveSync, GOGCloudSaves, EpicCloudSaves):
//   tests/CloudSyncTest/run.sh      with the stores and their programs made up (worlds.swift)
//   tests/CloudSyncTest/probe.sh    the same cases with gogdl and legendary themselves against a server on 127.0.0.1
// Each case also runs the way 0.4.0 did it and has to be red there.
import Foundation

enum Rule { case now, asIn040 }

/// A Mac with one game: its save folder and what Nightforge keeps beside it.
final class Mac: @unchecked Sendable {
    let world: World
    let rule: Rule
    let home: URL
    var folder: URL
    var record = CloudSaveRecord()
    var before: Double?
    var said: CloudSaves.State?
    var notes: [String] = []
    /// The arguments the programs got.
    var asked: [[String]] = []
    /// After so many calls none gets through any more.
    var lineGoesAfter: Int?

    private func through(_ arguments: [String], _ run: ([String]) -> Legendary.Output?) -> Legendary.Output? {
        asked.append(arguments)
        if let left = lineGoesAfter {
            guard left > 0 else { return Legendary.Output(status: 1, output: Data(), log: "") }
            lineGoesAfter = left - 1
        }
        return run(arguments)
    }

    init(_ world: World, _ rule: Rule = .now) {
        (self.world, self.rule) = (world, rule)
        home = FileManager.default.temporaryDirectory.appendingPathComponent("mac-\(UUID().uuidString)", isDirectory: true)
        folder = home.appendingPathComponent("prefix/Saved Games/Probe", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: home) }

    var undo: URL { home.appendingPathComponent("Undo", isDirectory: true) }
    var backups: URL { home.appendingPathComponent("Backups", isDirectory: true) }

    func write(_ name: String, _ text: String, at time: Double? = nil) { MadeUp.write(Data(text.utf8), name, in: folder, at: time ?? world.now + world.ahead) }
    func remove(_ name: String) { unlink(folder.path + "/" + name) }
    /// The game removed and loaded again, with its saves.
    func wipe() {
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }
    var saves: [String: String] { Dictionary(uniqueKeysWithValues: MadeUp.list(folder).map { ($0.name, String(decoding: $0.data, as: UTF8.self)) }) }
    func hasInBackups(_ text: String) -> Bool { MadeUp.list(backups).contains { String(decoding: $0.data, as: UTF8.self) == text } }

    private func backUp(_ filter: SaveFilter = SaveFilter()) {
        // Each a second later than the last: a backup is named by its second.
        copies += 1
        _ = CloudSaveBackup.run([CloudSaveBackup.Source(name: "saves", folder: folder, filter: filter)], game: "Probe", store: "Store", backups: backups,
                                now: Date(timeIntervalSince1970: 1_700_000_000 + Double(copies)), reserve: 0, home: URL(fileURLWithPath: "/nowhere"))
    }
    private var copies = 0

    // MARK: GOG

    /// Before a round (`upload` false: with the look every start takes, network or not) and after one.
    @discardableResult
    func gog(upload: Bool) async -> CloudSaves.State {
        if rule == .asIn040 {
            let result = world.gogdl(["save-sync", folder.path, "1", "--os", "windows", "--ts", String(before ?? 0), "--name", "saves", upload ? "--skip-download" : "--skip-upload"])
            // Its time was taken for the next sync's whatever it had done; a conflict it only tells in its log.
            if result?.status == 0, let time = result?.text.split(whereSeparator: \.isWhitespace).last.flatMap({ Double($0) }) {
                (before, said) = (time, result?.log.contains("Files in conflict") == true ? .failed : .synced)
            } else {
                said = .failed
            }
            return said!
        }
        if !record.folder.isEmpty { record = upload ? record.afterRound() : record.beforeStart(undo: undo, whole: false) }
        guard world.online else { return .failed }
        let sync = GOGCloudSync(id: "1", system: "windows", location: GOGSaves.Location(name: "saves", folder: folder), game: "Probe", before: before, undo: undo,
                                backUp: { self.backUp() }, run: { self.through($0) { self.world.gogdl($0) } }, note: { self.notes.append($0) },
                                keep: { self.record = $0 })
        said = await sync.sync(record, upload: upload)
        return said!
    }

    // MARK: Epic

    @discardableResult
    func epic(upload: Bool) async -> CloudSaves.State {
        if rule == .asIn040 {
            let result = world.legendary(["sync-saves", "ProbeGame", "-y", "--accept-path", upload ? "--skip-download" : "--skip-upload"], folder: folder)
            said = upload ? Legendary.saveUpload(status: result?.status ?? -1, log: result?.log ?? "").state : result?.status == 0 ? .synced : .failed
            return said!
        }
        let filter = world.filter
        if !record.folder.isEmpty { record = upload ? record.afterRound(filter: filter) : record.beforeStart(undo: undo, filter: filter, whole: true) }
        let sync = EpicCloudSync(app: "ProbeGame", folder: folder, filter: filter, game: "Probe", undo: undo, moved: nil, backUp: { self.backUp(filter) },
                                 run: { self.through($0) { self.world.legendary($0, folder: self.folder) } }, note: { self.notes.append($0) },
                                 keep: { self.record = $0 })
        said = await sync.sync(record, upload: upload)
        return said!
    }
}

/// What a case has to come to: in the cloud (Epic: its newest state), on the Mac, and what the player is told.
struct End: Equatable {
    var cloud: [String: String]
    var mac: [String: String]
    var said: CloudSaves.State?
}

struct Case {
    let name: String
    var worksIn040 = false
    let play: (World, Mac) async -> Void
    let end: End
    /// Texts that have to be in Backups.
    var kept: [String] = []
}

let day = 86_400.0

let gogCases: [Case] = [
    Case(name: "new on this Mac, the first start without a network, two rounds", play: { world, mac in
        world.putGOG("saves/slot1.sav", "40 h", at: world.now - 40 * day)
        world.putGOG("saves/slot2.sav", "20 h", at: world.now - 40 * day)
        world.online = false
        await mac.gog(upload: false)
        world.online = true
        mac.write("autosave.sav", "10 min")
        await mac.gog(upload: true)
        await mac.gog(upload: false)
        world.pass(60)
        mac.write("autosave.sav", "30 min")
        await mac.gog(upload: true)
    }, end: End(cloud: ["saves/slot1.sav": "40 h", "saves/slot2.sav": "20 h", "saves/autosave.sav": "30 min"],
                mac: ["slot1.sav": "40 h", "slot2.sav": "20 h", "autosave.sav": "30 min"], said: .synced)),
    Case(name: "the same, and the game writes over the same name", play: { world, mac in
        world.putGOG("saves/slot1.sav", "40 h", at: world.now - 40 * day)
        world.online = false
        await mac.gog(upload: false)
        world.online = true
        mac.write("slot1.sav", "10 min")
        await mac.gog(upload: true)
        await mac.gog(upload: false)
        world.pass(60)
        mac.write("slot1.sav", "30 min")
        await mac.gog(upload: true)
    }, end: End(cloud: ["saves/slot1.sav": "40 h"], mac: ["slot1.sav": "30 min"], said: .conflict), kept: ["10 min", "30 min"]),
    Case(name: "synced before, removed and loaded again, then the first start without a network", play: { world, mac in
        world.putGOG("saves/slot1.sav", "40 h", at: world.now - 40 * day)
        world.putGOG("saves/slot2.sav", "20 h", at: world.now - 40 * day)
        await mac.gog(upload: false)
        world.pass(day)
        mac.wipe()
        world.online = false
        await mac.gog(upload: false)
        world.online = true
        mac.write("slot1.sav", "10 min")
        await mac.gog(upload: true)
    }, end: End(cloud: ["saves/slot1.sav": "40 h", "saves/slot2.sav": "20 h"], mac: ["slot1.sav": "10 min"], said: .conflict), kept: ["10 min"]),
    Case(name: "nothing here, the cloud full", worksIn040: true, play: { world, mac in
        world.putGOG("saves/slot1.sav", "40 h", at: world.now - 40 * day)
        await mac.gog(upload: false)
    }, end: End(cloud: ["saves/slot1.sav": "40 h"], mac: ["slot1.sav": "40 h"], said: .synced)),
    Case(name: "saves here, the cloud empty", worksIn040: true, play: { world, mac in
        mac.write("a.sav", "Mac v1")
        mac.write("sub/b.sav", "Mac v1")
        await mac.gog(upload: true)
    }, end: End(cloud: ["saves/a.sav": "Mac v1", "saves/sub/b.sav": "Mac v1"], mac: ["a.sav": "Mac v1", "sub/b.sav": "Mac v1"], said: .synced)),
    Case(name: "both changed", play: { world, mac in
        world.putGOG("saves/a.sav", "v1", at: world.now - 40 * day)
        await mac.gog(upload: false)
        world.pass(day)
        mac.write("a.sav", "Mac v2")
        world.putGOG("saves/a.sav", "PC v2", at: world.now)
        await mac.gog(upload: false)
        world.pass(60)
        mac.write("a.sav", "Mac v3")
        await mac.gog(upload: true)
    }, end: End(cloud: ["saves/a.sav": "PC v2"], mac: ["a.sav": "Mac v3"], said: .conflict), kept: ["Mac v3"]),
    Case(name: "the cloud newer, and a file here that never went up", play: { world, mac in
        world.putGOG("saves/a.sav", "v1", at: world.now - 40 * day)
        await mac.gog(upload: false)
        mac.write("only here.sav", "old", at: world.now - 39 * day)
        world.pass(day)
        world.putGOG("saves/a.sav", "PC v2", at: world.now)
        await mac.gog(upload: false)
    }, end: End(cloud: ["saves/a.sav": "PC v2"], mac: ["a.sav": "PC v2", "only here.sav": "old"], said: .synced), kept: ["v1"]),
    Case(name: "this Mac newer, and a file the game took away", play: { world, mac in
        world.putGOG("saves/a.sav", "v1", at: world.now - 40 * day)
        world.putGOG("saves/auto1.sav", "x", at: world.now - 40 * day)
        await mac.gog(upload: false)
        world.pass(day)
        mac.remove("auto1.sav")
        mac.write("a.sav", "Mac v2")
        await mac.gog(upload: true)
        await mac.gog(upload: false)
    }, end: End(cloud: ["saves/a.sav": "Mac v2", "saves/auto1.sav": "x"], mac: ["a.sav": "Mac v2"], said: .synced)),
    Case(name: "this Mac's clock two days ahead, played elsewhere, then here", play: { world, mac in
        world.putGOG("saves/a.sav", "v1", at: world.now - 40 * day)
        world.putGOG("saves/b.sav", "v1", at: world.now - 40 * day)
        world.ahead = 2 * day
        await mac.gog(upload: false)
        world.pass(3600)
        world.putGOG("saves/a.sav", "PC v2", at: world.now)
        await mac.gog(upload: false)
        mac.write("b.sav", "Mac v2 after \(mac.saves["a.sav"] ?? "")")
        await mac.gog(upload: true)
    }, end: End(cloud: ["saves/a.sav": "PC v2", "saves/b.sav": "Mac v2 after PC v2"], mac: ["a.sav": "PC v2", "b.sav": "Mac v2 after PC v2"], said: .synced)),
    Case(name: "the clock was ahead and is right again", play: { world, mac in
        world.putGOG("saves/a.sav", "v1", at: world.now - 40 * day)
        world.ahead = 2 * day
        await mac.gog(upload: false)
        world.ahead = 0
        world.pass(3600)
        mac.write("a.sav", "Mac v2")
        await mac.gog(upload: true)
    }, end: End(cloud: ["saves/a.sav": "Mac v2"], mac: ["a.sav": "Mac v2"], said: .synced)),
    Case(name: "one of three files doesn't come, then a round", play: { world, mac in
        for name in ["a", "b", "c"] { world.putGOG("saves/\(name).sav", "v1", at: world.now - 40 * day) }
        world.fail("GET", after: 1, how: "500")
        await mac.gog(upload: false)
        world.fail(nil, after: 0, how: "")
        world.pass(60)
        mac.write("a.sav", "Mac v2")
        await mac.gog(upload: true)
    }, end: End(cloud: ["saves/a.sav": "v1", "saves/b.sav": "v1", "saves/c.sav": "v1"], mac: ["a.sav": "Mac v2"], said: .conflict), kept: ["Mac v2"]),
    Case(name: "the second file doesn't go up, later it does", play: { world, mac in
        for name in ["a", "b"] { world.putGOG("saves/\(name).sav", "v1", at: world.now - 40 * day) }
        await mac.gog(upload: false)
        world.pass(60)
        for name in ["a", "b"] { mac.write("\(name).sav", "Mac v2") }
        world.fail("PUT", after: 1, how: "500")
        let first = await mac.gog(upload: true)
        world.fail(nil, after: 0, how: "")
        await mac.gog(upload: false)
        await mac.gog(upload: true)
        if first == .synced { mac.said = .failed }  // said to be with GOG, and it wasn't
    }, end: End(cloud: ["saves/a.sav": "Mac v2", "saves/b.sav": "Mac v2"], mac: ["a.sav": "Mac v2", "b.sav": "Mac v2"], said: .synced)),
    Case(name: "the line goes in the middle of an upload", play: { world, mac in
        for name in ["a", "b"] { world.putGOG("saves/\(name).sav", "v1", at: world.now - 40 * day) }
        await mac.gog(upload: false)
        world.pass(60)
        for name in ["a", "b"] { mac.write("\(name).sav", "Mac v2") }
        world.pass(60)
        world.fail("PUT", after: 1, how: "cut")
        await mac.gog(upload: true)
        world.fail(nil, after: 0, how: "")
        await mac.gog(upload: false)
        await mac.gog(upload: true)
    }, end: End(cloud: ["saves/a.sav": "Mac v2", "saves/b.sav": "Mac v2"], mac: ["a.sav": "Mac v2", "b.sav": "Mac v2"], said: .synced)),
    Case(name: "the note comes from another Mac, the folder has only a part", play: { world, mac in
        for name in ["a", "b"] { world.putGOG("saves/\(name).sav", "v1", at: world.now - 40 * day) }
        await mac.gog(upload: false)
        mac.remove("b.sav")
        world.pass(60)
        await mac.gog(upload: false)
        mac.write("a.sav", "Mac v2")
        await mac.gog(upload: true)
    }, end: End(cloud: ["saves/a.sav": "Mac v2", "saves/b.sav": "v1"], mac: ["a.sav": "Mac v2", "b.sav": "v1"], said: .synced)),
    Case(name: "from 0.4.0: played elsewhere since its last sync", worksIn040: true, play: { world, mac in
        mac.write("a.sav", "v1", at: world.now - 40 * day)
        mac.before = world.now - 30 * day
        world.putGOG("saves/a.sav", "PC v2", at: world.now - day)
        await mac.gog(upload: false)
    }, end: End(cloud: ["saves/a.sav": "PC v2"], mac: ["a.sav": "PC v2"], said: .synced)),
    Case(name: "no note of a last sync, both sides hold different saves", play: { world, mac in
        world.putGOG("saves/a.sav", "PC v2", at: world.now - 2 * day)
        mac.write("a.sav", "Mac v2", at: world.now - day)
        await mac.gog(upload: false)
        world.pass(60)
        await mac.gog(upload: true)
        mac.write("a.sav", "Mac v3")
        await mac.gog(upload: true)
    }, end: End(cloud: ["saves/a.sav": "PC v2"], mac: ["a.sav": "Mac v3"], said: .conflict)),
    Case(name: "names: accents, a quote, another folder that begins alike", worksIn040: true, play: { world, mac in
        world.putGOG("saves/Pok\u{e9}mon's.sav", "v1", at: world.now - 40 * day)
        world.putGOG("saves/deep/er/Caf\u{e9}.sav", "v1", at: world.now - 40 * day)
        world.putGOG("saves2/other.sav", "other", at: world.now - 40 * day)
        await mac.gog(upload: false)
        world.pass(60)
        mac.write("new.sav", "Mac v2")
        await mac.gog(upload: true)
    }, end: End(cloud: ["saves/Pok\u{e9}mon's.sav": "v1", "saves/deep/er/Caf\u{e9}.sav": "v1", "saves2/other.sav": "other", "saves/new.sav": "Mac v2"],
                mac: ["Pok\u{e9}mon's.sav": "v1", "deep/er/Caf\u{e9}.sav": "v1", "new.sav": "Mac v2"], said: .synced)),
]

let epicCases: [Case] = [
    Case(name: "new on this Mac, the first start without a network, one round", play: { world, mac in
        world.putEpic(["slot1.sav": "40 h", "slot2.sav": "20 h"], at: world.now - 40 * day)
        world.online = false
        await mac.epic(upload: false)
        world.online = true
        mac.write("autosave.sav", "10 min")
        await mac.epic(upload: true)
    }, end: End(cloud: ["slot1.sav": "40 h", "slot2.sav": "20 h"], mac: ["autosave.sav": "10 min"], said: .conflict), kept: ["10 min"]),
    Case(name: "synced before, removed and loaded again, then the first start without a network", play: { world, mac in
        world.putEpic(["slot1.sav": "40 h"], at: world.now - 40 * day)
        await mac.epic(upload: false)
        mac.wipe()
        world.online = false
        await mac.epic(upload: false)
        world.online = true
        mac.write("slot1.sav", "10 min")
        await mac.epic(upload: true)
    }, end: End(cloud: ["slot1.sav": "40 h"], mac: ["slot1.sav": "10 min"], said: .conflict), kept: ["10 min"]),
    Case(name: "nothing here, the cloud full", worksIn040: true, play: { world, mac in
        world.putEpic(["slot1.sav": "40 h"], at: world.now - 40 * day)
        await mac.epic(upload: false)
    }, end: End(cloud: ["slot1.sav": "40 h"], mac: ["slot1.sav": "40 h"], said: .synced)),
    Case(name: "saves here, the cloud empty", worksIn040: true, play: { world, mac in
        mac.write("a.sav", "Mac v1")
        await mac.epic(upload: true)
    }, end: End(cloud: ["a.sav": "Mac v1"], mac: ["a.sav": "Mac v1"], said: .synced)),
    Case(name: "both changed, this Mac later", play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - 40 * day)
        await mac.epic(upload: false)
        world.putEpic(["a.sav": "PC v2"], at: world.now - 7200)
        mac.write("a.sav", "Mac v2", at: world.now - 3600)
        await mac.epic(upload: false)
        mac.write("a.sav", "Mac v3")
        await mac.epic(upload: true)
    }, end: End(cloud: ["a.sav": "PC v2"], mac: ["a.sav": "Mac v3"], said: .conflict), kept: ["Mac v3"]),
    Case(name: "both changed, the cloud later", play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - 40 * day)
        await mac.epic(upload: false)
        mac.write("a.sav", "Mac v2", at: world.now - 7200)
        mac.write("only here.sav", "x", at: world.now - 7200)
        world.putEpic(["a.sav": "PC v2"], at: world.now - 3600)
        await mac.epic(upload: false)
    }, end: End(cloud: ["a.sav": "PC v2"], mac: ["a.sav": "Mac v2", "only here.sav": "x"], said: .conflict), kept: ["Mac v2"]),
    Case(name: "this Mac's clock two days behind", play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - 3600)
        await mac.epic(upload: false)
        mac.write("a.sav", "Mac v2", at: world.now - 2 * day)
        await mac.epic(upload: true)
        await mac.epic(upload: false)
    }, end: End(cloud: ["a.sav": "Mac v2"], mac: ["a.sav": "Mac v2"], said: .synced)),
    Case(name: "a round of half a minute", play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - 30)
        await mac.epic(upload: false)
        mac.write("a.sav", "Mac v2")
        await mac.epic(upload: true)
    }, end: End(cloud: ["a.sav": "Mac v2"], mac: ["a.sav": "Mac v2"], said: .synced)),
    Case(name: "the cloud newer: it comes, and this Mac's is in Backups", worksIn040: true, play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - 40 * day)
        await mac.epic(upload: false)
        world.putEpic(["a.sav": "PC v2"], at: world.now - 3600)
        await mac.epic(upload: false)
    }, end: End(cloud: ["a.sav": "PC v2"], mac: ["a.sav": "PC v2"], said: .synced), kept: ["v1"]),
    Case(name: "a part doesn't come, then a round", play: { world, mac in
        world.putEpic(["a.sav": "v1", "b.sav": "w1"], at: world.now - 40 * day)
        world.fail("GET", after: 1, how: "500")
        await mac.epic(upload: false)
        world.fail(nil, after: 0, how: "")
        mac.write("a.sav", "Mac v2")
        await mac.epic(upload: true)
    }, end: End(cloud: ["a.sav": "v1", "b.sav": "w1"], mac: ["a.sav": "Mac v2"], said: .conflict), kept: ["Mac v2"]),
    Case(name: "the line goes in the middle of a fetch", play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - 40 * day)
        await mac.epic(upload: false)
        world.putEpic(["a.sav": "PC v2", "b.sav": "PC v2"], at: world.now - 3600)
        world.fail("GET", after: 1, how: "cut")
        await mac.epic(upload: false)
        world.fail(nil, after: 0, how: "")
    }, end: End(cloud: ["a.sav": "PC v2", "b.sav": "PC v2"], mac: ["a.sav": "v1"], said: .failed), kept: ["v1"]),
    Case(name: "Epic turns the upload down", play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - 40 * day)
        await mac.epic(upload: false)
        mac.write("a.sav", "Mac v2")
        world.fail("PUT", after: 0, how: "500")
        await mac.epic(upload: true)
        world.fail(nil, after: 0, how: "")
    }, end: End(cloud: ["a.sav": "v1"], mac: ["a.sav": "Mac v2"], said: .failed)),
    Case(name: "the line goes in the middle of an upload, the next one brings it up", worksIn040: true, play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - 40 * day)
        await mac.epic(upload: false)
        mac.write("a.sav", "Mac v2")
        world.fail("PUT", after: 0, how: "cut")
        await mac.epic(upload: true)
        world.fail(nil, after: 0, how: "")
        await mac.epic(upload: true)
    }, end: End(cloud: ["a.sav": "Mac v2"], mac: ["a.sav": "Mac v2"], said: .synced)),
    Case(name: "saves in the game's own folder: just loaded, the cloud full", play: { world, mac in
        world.filter = SaveFilter(include: ["Saves/*", "*.sav"])
        world.putEpic(["Saves/a.sav": "40 h"], at: world.now - 40 * day)
        mac.write("Game.exe", "MZ")
        mac.write("Data/big.pak", "x")
        await mac.epic(upload: false)
        world.pass(120)
        mac.write("Saves/a.sav", (mac.saves["Saves/a.sav"] ?? "new game") + " 10 min")
        await mac.epic(upload: true)
    }, end: End(cloud: ["Saves/a.sav": "40 h 10 min"], mac: ["Game.exe": "MZ", "Data/big.pak": "x", "Saves/a.sav": "40 h 10 min"], said: .synced)),
    Case(name: "from 0.4.0: played elsewhere since its last sync", worksIn040: true, play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - 40 * day)
        mac.write("a.sav", "v1", at: world.now - 40 * day)
        world.putEpic(["a.sav": "PC v2"], at: world.now - day)
        await mac.epic(upload: false)
    }, end: End(cloud: ["a.sav": "PC v2"], mac: ["a.sav": "PC v2"], said: .synced), kept: ["v1"]),
    Case(name: "an older save put back by the player", play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - 40 * day)
        await mac.epic(upload: false)
        mac.write("a.sav", "Mac v2", at: world.now - 3600)
        await mac.epic(upload: true)
        mac.write("a.sav", "v1", at: world.now - 40 * day)
        await mac.epic(upload: false)
        await mac.epic(upload: true)
    }, end: End(cloud: ["a.sav": "v1"], mac: ["a.sav": "v1"], said: .synced)),
]

@main
enum CloudSyncTest {
    static var failures = 0

    static func check(_ passed: Bool, _ what: String) {
        if passed { return print("✓ \(what)") }
        failures += 1
        print("✗ \(what)")
    }

    static func play(_ store: String, _ cases: [Case], in world: World, madeUp: Bool) async {
        for one in cases {
            func end(_ rule: Rule) async -> (End, Mac) {
                world.clear()
                let mac = Mac(world, rule)
                await one.play(world, mac)
                let cloud = store == "GOG" ? world.gog() : world.epic().last?.files ?? [:]
                return (End(cloud: cloud, mac: mac.saves, said: mac.said), mac)
            }
            let (now, mac) = await end(.now)
            check(now == one.end, "\(store): \(one.name)" + (now == one.end ? "" : " – \(now) instead of \(one.end); \(mac.notes); \(mac.asked)"))
            for text in one.kept { check(mac.hasInBackups(text), "\(store): \(one.name) – “\(text)” is in Backups") }
            if madeUp, !one.worksIn040 {
                let (then, _) = await end(.asIn040)
                check(then != one.end, "… and red the way 0.4.0 did it")
            }
        }
    }

    static func main() async {
        if CommandLine.arguments.dropFirst().first == "--play" { playProgram(Array(CommandLine.arguments.dropFirst(2))) }
        let environment = ProcessInfo.processInfo.environment
        if let gogdl = environment["PROBE_GOGDL"], let legendary = environment["PROBE_LEGENDARY"], let port = environment["PROBE_PORT"] {
            let real = Real(gogdl: gogdl, legendary: legendary, port: port)
            await play("GOG", gogCases, in: real, madeUp: false)
            await play("Epic", epicCases, in: real, madeUp: false)
        } else {
            let world = MadeUp()
            await play("GOG", gogCases, in: world, madeUp: true)
            await play("Epic", epicCases, in: world, madeUp: true)
            rule()
            reading()
            copies()
            await corners(world)
            await syncs()
            await anyOrder()
            await throughTheStores()
        }
        print(failures == 0 ? "All good" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}
