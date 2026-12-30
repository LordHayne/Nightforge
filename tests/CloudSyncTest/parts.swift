// The pieces of the cloud sync one by one, any order of rounds and failures, and the way through the two stores.
import Foundation

extension CloudSyncTest {
    // MARK: - The rule

    static func rule() {
        var record = CloudSaveRecord()
        record.here = ["a": "1", "b": "1"]
        record.there = ["a": "x", "b": "x"]
        check(record.plan(here: ["a": "1", "b": "1"], there: ["a": "x", "b": "x"]) == .init(), "nothing changed, nothing moves")
        check(record.plan(here: ["a": "2", "b": "1"], there: ["a": "x", "b": "x"]) == .init(give: ["a"]), "changed here: it goes up")
        check(record.plan(here: ["a": "1", "b": "1"], there: ["a": "y", "b": "x"]) == .init(take: ["a"]), "changed there: it comes")
        check(record.plan(here: ["a": "2", "b": "1"], there: ["a": "y", "b": "x"]) == .init(conflict: ["a"]), "changed on both sides: neither")
        check(record.plan(here: ["a": "2", "b": "1"], there: ["a": "x", "b": "y"]) == .init(conflict: ["a", "b"]), "one here, another there: a game's files belong together")
        check(record.plan(here: ["b": "1"], there: ["a": "x"]) == .init(), "missing on one side: no reason to do anything")
        check(record.plan(here: ["a": "2", "b": "1", "new": "1"], there: ["a": "x", "b": "x", "other": "x"]) == .init(take: ["other"], give: ["a", "new"]), "what only one side has stands in nobody's way")
        check(CloudSaveRecord().plan(here: ["a": "1"], there: ["a": "x"]) == .init(conflict: ["a"]), "nothing noted and both hold one: neither")

        record.left = ["a", "b"]
        var next = record
        next.beforeRound(["a", "b", "c"])
        check(next.here == record.here && next.left == ["a", "b", "c"], "all there: the note stands")
        next = record
        next.beforeRound(["a"])
        check(next.here == ["a": "1"] && next.there == ["a": "x"], "gone between two rounds: nothing is known of that one any more")
        next = record
        next.beforeRound(["a"], whole: true)
        check(next.here == record.here, "a state as a whole: one file less changes nothing")
        next.beforeRound(["z"], whole: true)
        check(next.here.isEmpty && next.there.isEmpty, "none of them left: it does")

        var records = CloudSaveRecords(games: ["1/saves": CloudSaveRecord(folder: "/games/Fox/Saves", here: ["a": "1"]), "2/saves": CloudSaveRecord(folder: "/games/Foxes/Saves", here: ["a": "1"])])
        records.belong(to: "Geralt")
        check(records.games.count == 2 && records.account?.contains("Geralt") == false, "the account the notes are about, and not by name")
        records.belong(to: "Geralt")
        records.forgetSaves(in: URL(fileURLWithPath: "/games/Fox", isDirectory: true))
        check(records.games["1/saves"]?.here.isEmpty == true && records.games["2/saves"]?.here.isEmpty == false, "removed with its saves: that game begins anew, no other")
        records.belong(to: "Ciri")
        check(records.games.isEmpty, "another account's cloud has nothing in common with this Mac")
        let words: [CloudSaves.State] = [[.synced, .conflict, .failed], [.synced, .failed], [.nothing, .synced], [.nothing]].map { CloudSaves.State.together($0) }
        check(words == [.conflict, .failed, .synced, .nothing], "one word for several save folders: \(words)")
    }

    // MARK: - What the programs say

    static func reading() {
        let line = "[AUTH] DEBUG: x\n[SAVES] INFO: Files in cloud: 3\n[SAVES] DEBUG: Files: [{'bytes': 5, 'last_modified': '2026-12-30T15:50:56.500000+00:00', 'hash': 'h1', 'name': \"saves/Pok\\xe9mon's \\u2028\\\\.sav\", 'x': None}, "
            + "{'bytes': 5, 'last_modified': '2026-12-30T16:50:56+01:00', 'hash': '\(GOGSaves.gone)', 'name': 'saves/gone.sav', 'deleted': True}, {'bytes': 5, 'last_modified': '2026-12-30T10:00:00+00:00', 'hash': 'h2', 'name': 'other/a.sav'}]\n[SAVES] INFO: Nothing to do\n"
        let cloud = GOGSaves.cloud(inLog: line, location: "saves")
        check(cloud?.all == ["Pok\u{e9}mon's \u{2028}\\.sav"] && cloud?.files.count == 1 && cloud?.newest == 1_798_645_856.5 && cloud?.wasEmpty == false, "GOG's list out of gogdl's log: \(String(describing: cloud))")
        check(GOGSaves.cloud(inLog: "[SAVES] INFO: No files in cloud, uploading\n", location: "saves")?.wasEmpty == true, "an empty cloud")
        check(GOGSaves.cloud(inLog: line, location: "none")?.wasEmpty == true, "nothing for this folder")
        for broken in ["", "[SAVES] INFO: Files in cloud: 3\n[SAVES] INFO: Nothing to do\n", line.replacingOccurrences(of: "}]", with: "}"), line.replacingOccurrences(of: "'name'", with: "'path'"),
                       line.replacingOccurrences(of: "saves/Pok", with: "saves/../Pok"), line.replacingOccurrences(of: "2026-12-30T15", with: "yesterday")] {
            check(GOGSaves.cloud(inLog: broken, location: "saves") == nil, "not a list Nightforge knows: nothing is known, nothing moves")
        }
        let twice = "[SAVES] DEBUG: Files: [{'last_modified': '2026-12-30T10:00:00+00:00', 'hash': 'h1', 'name': 'saves/A.sav'}, {'last_modified': '2026-12-30T10:00:00+00:00', 'hash': 'h2', 'name': 'saves/a.sav'}]\n"
        check(GOGSaves.cloud(inLog: twice, location: "saves") == nil, "two names this disk can't tell apart")
        check(GOGSaves.time("2026-12-30T15:50:56Z") == GOGSaves.time("2026-12-30T15:50:56+00:00") && GOGSaves.time("soon") == nil, "times with a zone")
        check(PythonLiteral.parse("[1, -2.5, 'a\\'b', \"c\", {'k': [True, None]}, []]") as? [Any] != nil && PythonLiteral.parse("[1, 2") == nil && PythonLiteral.parse("[1] x") == nil, "Python's way to print a list")
        // What gogdl does with these switches is read from its source, for this version.
        let components = (try? String(contentsOfFile: "components/manifest.json", encoding: .utf8)) ?? ""
        check(components.range(of: #"gogdl[^"]*/releases/download/v1\.4\.0/"#, options: .regularExpression) != nil, "another gogdl: run tests/CloudSyncTest/probe.sh with it first, then change this line")
        check(components.contains("/legendary/releases/download/0.21.1/"), "another legendary: the same")

        let filter = EpicSaves.filter(fromMetadata: Data(#"{"metadata": {"customAttributes": {"CloudIncludeList": {"value": "Saves/,*.sav,cfg/*.ini"}, "CloudExcludeList": {"value": "Saves/cache/,.tmp"}}}}"#.utf8))
        check(["Saves/a.dat", "deep/er/b.sav", "cfg/user.ini", "cfg/deep/x.ini"].allSatisfy(filter.keeps), "Epic's lists: what is a save")
        check(!["Game.exe", "Saves/cache/x", "Saves/a.tmp", "user.ini"].contains(where: filter.keeps), "and what isn't")
        check(EpicSaves.filter(fromMetadata: Data("{}".utf8)) == SaveFilter() && SaveFilter().keeps("anything") && !SaveFilter(exclude: ["*.log"]).keeps("a.log"), "no lists: everything is")
        check(EpicSaves.states(inList: "Save games:\n- Fox (\"Fox\")\n + 2026.12.30-15.50.56.manifest\n + 2026.12.29-15.50.56.manifest\n") == ["2026.12.30-15.50.56.manifest", "2026.12.29-15.50.56.manifest"]
              && EpicSaves.states(inList: "Save games:\n") == [] && EpicSaves.states(inList: "") == nil, "Epic's list of states; no list isn't an empty one")
        let time = Date(timeIntervalSince1970: 1_798_645_856.7)
        check(EpicSaves.name(of: time) == "2026.12.30-15.50.56.manifest" && EpicSaves.time(of: "2026.12.30-15.50.56.manifest") == Date(timeIntervalSince1970: 1_798_645_856), "a state's name is its time")
        let done = "[Core] INFO: Successfully completed savegame download.\n"
        check(EpicSaves.arrived(status: 0, log: done) && !EpicSaves.arrived(status: 1, log: done) && !EpicSaves.arrived(status: 0, log: "")
              && !EpicSaves.arrived(status: 0, log: "[Core] ERROR: Chunk part for a is missing, file may be corrupted!\n" + done), "a fetch that says it's done with a part missing isn't")
    }

    // MARK: - Copies

    static func bytes(_ name: String) -> [UInt8] { Array(name.utf8) }

    static func copies() {
        let mac = Mac(MadeUp())
        let folder = mac.folder, target = mac.home.appendingPathComponent("target", isDirectory: true)
        mac.write("Pok\u{e9}mon.sav", "v1", at: 1_700_000_000)
        try? ExactCopy.put(folder.appendingPathComponent("Pok\u{e9}mon.sav"), at: "de\u{e9}p/Pok\u{e9}mon.sav", in: target)
        try? ExactCopy.put(folder.appendingPathComponent("Pok\u{e9}mon.sav"), at: "Poke\u{301}mon.sav", in: target, modified: Date(timeIntervalSince1970: 1_800_000_000))
        try? ExactCopy.name("empty\u{e9}.sav", in: target, modified: Date(timeIntervalSince1970: 1))
        check(ExactCopy.names(in: target) == [bytes("de\u{e9}p/Pok\u{e9}mon.sav"), bytes("Poke\u{301}mon.sav"), bytes("empty\u{e9}.sav")], "names stay as they are, byte for byte")
        check(MadeUp.list(target).map(\.time).sorted() == [1, 1_700_000_000, 1_800_000_000], "with the time they had, or the one asked for")
        check((try? ExactCopy.name("empty\u{e9}.sav", in: target, modified: Date())) == nil, "a name that is there already isn't written over")
        mac.write("a.sav.nightforge-\(UUID().uuidString)", "half")
        mac.write("my.nightforge-notes", "the player's")
        ExactCopy.tidy(folder)
        check(Set(mac.saves.keys) == ["Pok\u{e9}mon.sav", "my.nightforge-notes"], "what a copy that was cut off left goes, nothing else: \(mac.saves.keys)")

        mac.wipe()
        mac.write("a.sav", "v1")
        mac.write("b.sav", "v1")
        guard let before = SaveFolder.read(folder) else { return check(false, "the folder can be read") }
        try? SaveUndo.begin(before, in: folder, at: mac.undo)
        check(SaveUndo.isOpen(at: mac.undo), "a fetch begins")
        mac.write("a.sav", "half")
        mac.remove("b.sav")
        mac.write("c.sav", "came")
        check(SaveUndo.takeBack(folder, at: mac.undo, came: ["a.sav", "c.sav"]) && mac.saves == ["a.sav": "v1", "b.sav": "v1"] && !SaveUndo.isOpen(at: mac.undo), "and is taken back whole: \(mac.saves)")
        check(SaveFolder.key("Sub/Pok\u{e9}mon.SAV") == SaveFolder.key("sub/Poke\u{301}mon.sav"), "one name however it is spelled")
    }

    // MARK: - Corners

    static func corners(_ world: MadeUp) async {
        // Another computer uploads between the look and the upload.
        world.clear()
        var mac = Mac(world)
        world.putGOG("saves/a.sav", "v1", at: world.now - day)
        await mac.gog(upload: false)
        mac.write("a.sav", "Mac v2")
        world.pass(60)
        var calls = 0
        world.between = {
            calls += 1
            if calls == 2 { world.putGOG("saves/a.sav", "PC v2", at: world.now) }
        }
        let state = await mac.gog(upload: true)
        world.between = nil
        check(state == .failed && world.gog()["saves/a.sav"] == "PC v2", "GOG: another computer was faster: \(state), \(world.gog())")

        // The upload arrives and the line goes before anyone says so; another round without a network, then all is well again.
        for epic in [false, true] {
            world.clear()
            mac = Mac(world)
            if epic { world.putEpic(["a.sav": "v1"], at: world.now - day) } else { world.putGOG("saves/a.sav", "v1", at: world.now - day) }
            func sync(_ upload: Bool) async -> CloudSaves.State { epic ? await mac.epic(upload: upload) : await mac.gog(upload: upload) }
            _ = await sync(false)
            mac.write("a.sav", "Mac v2")
            mac.lineGoesAfter = 2
            let first = await sync(true)
            mac.lineGoesAfter = nil
            world.pass(3600)
            world.online = false
            _ = await sync(false)
            mac.write("a.sav", "Mac v3")
            world.online = true
            let second = await sync(true), there = epic ? world.epic().last?.files["a.sav"] : world.gog()["saves/a.sav"]
            check(first == .failed && second == .synced && there == "Mac v3", "\(epic ? "Epic" : "GOG"): it arrived and nobody said so: no conflict later: \(first), \(second), \(there ?? "–")")
        }

        // The same, but the game was removed and loaded again before the next look: what was sent says nothing any more.
        for epic in [false, true] {
            world.clear()
            mac = Mac(world)
            if epic { world.putEpic(["a.sav": "v1"], at: world.now - day) } else { world.putGOG("saves/a.sav", "v1", at: world.now - day) }
            func sync(_ upload: Bool) async { _ = epic ? await mac.epic(upload: upload) : await mac.gog(upload: upload) }
            await sync(false)
            mac.write("a.sav", "40 h")
            mac.lineGoesAfter = 2
            await sync(true)
            mac.lineGoesAfter = nil
            mac.wipe()
            world.pass(3600)
            world.online = false
            await sync(false)
            mac.write("a.sav", "10 min")
            world.online = true
            await sync(true)
            let there = epic ? world.epic().last?.files["a.sav"] : world.gog()["saves/a.sav"]
            check(mac.said == .conflict && there == "40 h" && mac.hasInBackups("10 min"), "\(epic ? "Epic" : "GOG"): it arrived, then a new folder: a conflict, the cloud stays: \(there ?? "–")")
        }

        // The game took a save away itself, then it was loaded again: a new one of that name didn't come out of the cloud's.
        world.clear()
        mac = Mac(world)
        for name in ["a", "b"] { world.putGOG("saves/\(name).sav", "40 h", at: world.now - day) }
        await mac.gog(upload: false)
        mac.remove("a.sav")
        await mac.gog(upload: true)
        mac.wipe()
        world.online = false
        await mac.gog(upload: false)
        mac.write("a.sav", "10 min")
        world.online = true
        await mac.gog(upload: true)
        check(mac.said == .conflict && world.gog()["saves/a.sav"] == "40 h", "GOG: taken away by the game, then loaded again: \(mac.said.map { "\($0)" } ?? "–"), \(world.gog())")

        // Another computer sends its state in the moment this Mac does, for Epic: both are there, neither goes over the other.
        world.clear()
        mac = Mac(world)
        world.putEpic(["a.sav": "v1"], at: world.now - day)
        await mac.epic(upload: false)
        mac.write("a.sav", "Mac v2")
        world.between = { world.putEpic(["a.sav": "PC v2"], at: world.now + 5) }
        let both = await mac.epic(upload: true)
        world.between = nil
        check(both != .synced && world.epic().contains { $0.files["a.sav"] == "PC v2" }, "Epic: another computer was faster: \(both)")
        let next = await mac.epic(upload: false)
        check(next == .conflict && mac.saves == ["a.sav": "Mac v2"], "Epic: and the next start leaves this Mac's: \(next), \(mac.saves)")

        // A file taken away elsewhere, an empty file here, another spelling, a link.
        world.clear()
        mac = Mac(world)
        world.putGOG("saves/Slot1.sav", "v1", at: world.now - day)
        world.putGOG("saves/slot1.SAV", "", at: world.now - day)
        world.putGOG("saves/away.sav", "", at: world.now - day)
        await mac.gog(upload: false)
        check(mac.saves == ["Slot1.sav": "v1"], "GOG: a file taken away elsewhere is none: \(mac.saves)")
        mac.remove("Slot1.sav")
        mac.write("SLOT1.sav", "Mac v2")
        mac.write("cut off.sav", "")
        await mac.gog(upload: true)
        check(mac.said == .synced && world.gog()["saves/Slot1.sav"] == "Mac v2" && world.gog()["saves/SLOT1.sav"] == nil && world.gog()["saves/cut off.sav"] == nil,
              "GOG: one file however it is spelled, and an empty one is no save: \(world.gog())")
        let elsewhere = mac.home.appendingPathComponent("elsewhere.sav")
        try? Data("the player's".utf8).write(to: elsewhere)
        try? FileManager.default.createSymbolicLink(at: mac.folder.appendingPathComponent("link.sav"), withDestinationURL: elsewhere)
        world.putGOG("saves/link.sav", "PC", at: world.now)
        await mac.gog(upload: false)
        check((try? String(contentsOf: elsewhere, encoding: .utf8)) == "the player's" && (try? FileManager.default.destinationOfSymbolicLink(atPath: mac.folder.path + "/link.sav")) != nil, "GOG: a link the player made stays")

        // Nightforge quit in the middle of putting files in place.
        world.clear()
        mac = Mac(world)
        for name in ["a", "b"] { world.putGOG("saves/\(name).sav", "v1", at: world.now - day) }
        await mac.gog(upload: false)
        try? SaveUndo.begin(SaveFolder.read(mac.folder)!, in: mac.folder, at: mac.undo)
        for name in ["a", "b"] { world.putGOG("saves/\(name).sav", "PC v2", at: world.now) }
        mac.write("a.sav", "PC v2")
        world.online = false
        await mac.gog(upload: false)
        check(mac.saves == ["a.sav": "v1", "b.sav": "v1"], "GOG: half a fetch is taken back, also without a network: \(mac.saves)")
        world.online = true
        await mac.gog(upload: false)
        check(mac.saves == ["a.sav": "PC v2", "b.sav": "PC v2"] && mac.said == .synced, "GOG: and comes whole the next time")

        // The same for Epic, where the folder is empty in between.
        world.clear()
        mac = Mac(world)
        world.putEpic(["a.sav": "v1"], at: world.now - day)
        await mac.epic(upload: false)
        try? SaveUndo.begin(SaveFolder.read(mac.folder)!, in: mac.folder, at: mac.undo)
        mac.remove("a.sav")
        mac.write("half.sav", "PC")
        check(await mac.epic(upload: true) == .failed && world.epic().count == 1, "Epic: half a fetch never goes up")
        await mac.epic(upload: false)
        check(mac.saves == ["a.sav": "v1"] && mac.said == .synced, "Epic: it is taken back: \(mac.saves)")

        // Nothing can be said of the folder or the cloud: nothing moves.
        world.clear()
        mac = Mac(world)
        world.putGOG("saves/a.sav", "v1", at: world.now)
        mac.write("a.sav", "Mac")
        mac.record.folder = mac.folder.path
        let silent = GOGCloudSync(id: "1", system: "windows", location: GOGSaves.Location(name: "saves", folder: mac.folder), game: "Probe", before: nil, undo: mac.undo, backUp: {},
                                  run: { arguments in
                                      world.gogdl(arguments).map {
                                          Legendary.Output(status: $0.status, output: $0.output, log: "[SAVES] INFO: Files in cloud: 1\n[SAVES] INFO: Nothing to do\n")
                                      }
                                  }, note: { _ in }, keep: { _ in })
        check(await silent.sync(CloudSaveRecord(), upload: true) == .failed && world.gog() == ["saves/a.sav": "v1"], "GOG: a gogdl that lists nothing: no upload")
        check(world.removals.isEmpty, "and gogdl never found a reason to delete in the cloud: \(world.removals)")
    }

    // MARK: - One at a time

    @MainActor
    static func syncs() async {
        let syncs = SaveSyncs()
        var order: [String] = []
        @Sendable func work(_ name: String, _ time: Double) -> @MainActor () async -> CloudSaves.State {
            { order.append(name + " begins"); try? await Task.sleep(for: .seconds(time)); order.append(name + " ends"); return .synced }
        }
        async let first = syncs.run("gog/1", work("upload", 0.3))
        try? await Task.sleep(for: .seconds(0.05))
        async let second = syncs.run("gog/1", work("start", 0.01))
        async let other = syncs.run("gog/2", work("other", 0.01))
        let said = await [first, second, other]
        check(said == [.synced, .synced, .synced] && order.firstIndex(of: "upload ends")! < order.firstIndex(of: "start begins")! && order.firstIndex(of: "other ends")! < order.firstIndex(of: "upload ends")!,
              "a game's syncs one after the other, another game's beside them: \(order)")
        async let hanging = syncs.run("gog/1", work("hangs", 0.6))
        try? await Task.sleep(for: .seconds(0.05))
        let given = await syncs.run("gog/1", patience: 0.1, work("start", 0.01))
        check(given == nil && syncs.isBusy, "a start doesn't wait for ever")
        let begun = Date()
        await syncs.finish(within: 0.1)
        check(syncs.isBusy && Date().timeIntervalSince(begun) < 0.4, "nor does the end of Nightforge")
        await syncs.finish(within: 5)
        check(!syncs.isBusy, "but it waits for what comes to its end")
        _ = await hanging
    }

    // MARK: - Any order

    /// Rounds on two Macs and a PC in any order, with everything that goes wrong. Every save is a number, and it is known
    /// which one it came out of: whatever replaces a save has to have come out of it.
    static func anyOrder() async {
        var lost: [String] = [], moves = 0, conflicts = 0
        for seed in 0..<UInt64(ProcessInfo.processInfo.environment["ORDERS"] ?? "400")! {
            var random = Numbers(seed)
            let world = MadeUp()
            world.now += Double(seed)
            var from: [String: Set<String>] = [:], count = 0
            func next(_ parent: String?) -> String {
                count += 1
                let id = "\(count)"
                from[id] = (parent.flatMap { from[$0] } ?? []).union(parent.map { [$0] } ?? [])
                return id
            }
            let epic = seed % 2 == 1
            let macs = [Mac(world), Mac(world)]
            // What a game took away itself: a new save of that name goes on from it.
            var taken: [[String: String]] = [[:], [:]]
            func cloud() -> [String: String] { epic ? world.epic().last?.files ?? [:] : world.gog() }
            func judge(_ what: String, _ before: [String: String], _ after: [String: String], staysAway: Set<String> = []) {
                for (name, id) in before where after[name] != id {
                    guard let new = after[name] else {
                        if !staysAway.contains(name) { lost.append("seed \(seed): \(what): \(name) \(id) is gone") }
                        continue
                    }
                    if from[new]?.contains(id) != true { lost.append("seed \(seed): \(what): \(name) \(id) replaced by \(new), which didn't come out of it") }
                }
            }
            func sync(_ index: Int, upload: Bool) async {
                let mac = macs[index], there = cloud(), here = mac.saves
                if Int.random(in: 0..<4, using: &random) == 0 {
                    world.fail(["GET", "PUT"].randomElement(using: &random), after: Int.random(in: 0..<3, using: &random), how: ["500", "cut"].randomElement(using: &random)!)
                }
                world.online = Int.random(in: 0..<4, using: &random) != 0
                let state = epic ? await mac.epic(upload: upload) : await mac.gog(upload: upload)
                world.fail(nil, after: 0, how: "")
                world.online = true
                moves += 1
                if state == .conflict { conflicts += 1 }
                // Epic keeps every state: only the "id" that goes through all of them says whether one came out of the other.
                judge("\(epic ? "Epic" : "GOG") cloud, Mac \(index)", epic ? there.filter { $0.key == "id" } : there, cloud())
                judge("Mac \(index)", epic ? here.filter { $0.key == "id" } : here, mac.saves)
            }
            for _ in 0..<14 {
                world.pass(Double.random(in: 5..<5000, using: &random))
                switch Int.random(in: 0..<10, using: &random) {
                case 0...1:  // played on the PC, which always has the cloud's saves first
                    if epic {
                        var files = cloud()
                        files["id"] = next(files["id"])
                        files["s\(Int.random(in: 0..<3, using: &random))"] = files["id"]
                        world.putEpic(files, at: world.now)
                    } else {
                        let name = "saves/s\(Int.random(in: 0..<4, using: &random))"
                        world.putGOG(name, next(cloud()[name]), at: world.now)
                    }
                case 2:  // the game removed and loaded again
                    let index = Int.random(in: 0..<2, using: &random)
                    macs[index].wipe()
                    taken[index] = [:]
                case 3:  // the clock goes wrong
                    world.ahead = Double.random(in: -3 * day..<3 * day, using: &random)
                default:
                    let index = Int.random(in: 0..<2, using: &random), mac = macs[index]
                    await sync(index, upload: false)
                    world.pass(Double.random(in: 5..<4000, using: &random))
                    if epic {
                        let id = next(mac.saves["id"])
                        mac.write("id", id)
                        mac.write("s\(Int.random(in: 0..<3, using: &random))", id)
                    } else {
                        for _ in 0..<Int.random(in: 1..<3, using: &random) {
                            let name = "s\(Int.random(in: 0..<4, using: &random))"
                            if Int.random(in: 0..<5, using: &random) == 0, let id = mac.saves[name] {
                                taken[index][name] = id
                                mac.remove(name)
                            } else {
                                mac.write(name, next(mac.saves[name] ?? taken[index][name]))
                            }
                        }
                    }
                    await sync(index, upload: true)
                }
            }
            if epic == false, !world.removals.isEmpty { lost.append("seed \(seed): gogdl deleted \(world.removals)") }
        }
        check(lost.isEmpty, "\(moves) syncs in any order, \(conflicts) of them a conflict: no save is replaced by one that didn't come out of it" + (lost.isEmpty ? "" : ": \(lost.count), \(lost.prefix(5))"))
        check(conflicts > 0 && conflicts < moves / 2, "and most of them aren't a conflict: \(conflicts) of \(moves)")
    }

    struct Numbers: RandomNumberGenerator {
        var state: UInt64
        init(_ seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 &+ 1 }
        mutating func next() -> UInt64 {
            state ^= state << 13
            state ^= state >> 7
            state ^= state << 17
            return state
        }
    }

    // MARK: - Through the stores

    /// The two programs as components in the test's own home: this test program again, with the cloud in a file.
    static func install(_ component: String, _ name: String, world: URL) {
        let folder = ComponentStore.shared.root.appendingPathComponent("\(component)/0.0.0-made-up", isDirectory: true), fm = FileManager.default
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let program = folder.appendingPathComponent(name)
        try? Data("#!/bin/sh\nexec \"\(CommandLine.arguments[0])\" --play \(name) \"\(world.path)\" \"$@\"\n".utf8).write(to: program)
        try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: program.path)
        for note in [".sha256", ".runs-packed"] { fm.createFile(atPath: folder.appendingPathComponent(note).path, contents: nil) }
    }

    /// `--play gogdl|legendary <the cloud's file> <arguments>`
    static func playProgram(_ arguments: [String]) -> Never {
        let file = URL(fileURLWithPath: arguments[1]), world = MadeUp(file)
        let result: Legendary.Output?
        if arguments[0] == "gogdl" {
            result = world.gogdl(Array(arguments.dropFirst(4)))  // after --auth-config-path <file>
        } else {
            let installed = (try? Data(contentsOf: Legendary.configDir.appendingPathComponent("installed.json"))) ?? Data()
            world.filter = EpicSaves.filter(of: arguments[3])
            result = EpicInstall.saveFolder(of: arguments[3], fromJSON: installed).flatMap { world.legendary(Array(arguments.dropFirst(2)), folder: $0) }
        }
        world.save(to: file)
        FileHandle.standardOutput.write(result?.output ?? Data())
        FileHandle.standardError.write(Data((result?.log ?? "").utf8))
        exit(result?.status ?? 2)
    }

    @MainActor
    static func throughTheStores() async {
        guard Engine.supportDir.path.hasPrefix(ProcessInfo.processInfo.environment["HOME"] ?? "-"), NSHomeDirectory().contains("/cloud-sync-test") else {
            return check(false, "the stores need a home of their own: \(Engine.supportDir.path)")
        }
        let fm = FileManager.default, file = Engine.supportDir.appendingPathComponent("cloud-of-the-test.json")
        install(GOGDL.componentID, "gogdl", world: file)
        install(Legendary.componentID, "legendary", world: file)
        func write<T: Encodable>(_ value: T, _ url: URL) {
            try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? JSONEncoder().encode(value).write(to: url)
        }
        func text(_ text: String, _ url: URL) {
            try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? Data(text.utf8).write(to: url)
        }
        func inBackups(_ text: String) -> Bool {
            MadeUp.list(Engine.supportDir.appendingPathComponent("Backups")).contains { String(decoding: $0.data, as: UTF8.self) == text }
        }

        // GOG: a game with its saves in its own folder.
        let gog = Engine.supportDir.appendingPathComponent("GOG", isDirectory: true)
        let game = GOGDL.windowsGamesDir.appendingPathComponent("Probe", isDirectory: true), save = game.appendingPathComponent("Saves/slot1.sav")
        text(#"{"name": "Probe", "buildId": "1", "clientId": "c", "playTasks": [{"isPrimary": true, "path": "probe.exe"}]}"#, game.appendingPathComponent("goggame-42.info"))
        text("MZ", game.appendingPathComponent("probe.exe"))
        write(GOGLibrary(games: [GOGGame(id: "42", title: "Probe")], loaded: Date()), gog.appendingPathComponent("library.json"))
        write(["42": GOGInstall(id: "42", path: game, platform: .windows, build: "1", language: "en-US", size: 1)], gog.appendingPathComponent("installed.json"))
        text(#"{"username": "Geralt"}"#, gog.appendingPathComponent("account.json"))
        text("{}", GOGDL.authFile)
        let world = MadeUp()
        world.putGOG("saves/slot1.sav", "40 h", at: world.now)
        world.save(to: file)
        let online = LockedValue(true)
        func opened() -> GOGStore {
            let store = GOGStore()
            store.online = { false }  // no downloads, no library
            store.fetch = { _, _ in
                guard online.withLock({ $0 }) else { throw URLError(.notConnectedToInternet) }
                return Data(#"{"content": {"Windows": {"cloudStorage": {"enabled": true, "locations": [{"name": "saves", "location": "<?INSTALL?>/Saves"}]}}}}"#.utf8)
            }
            return store
        }
        var store = opened()
        guard let probe = await store.library().first(where: { $0.gameID == .gog("42") }) else { return check(false, "GOG: the game is in the library") }
        check(await store.syncSaves(probe, upload: false) == .synced && (try? String(contentsOf: save, encoding: .utf8)) == "40 h", "GOG, through the store: the save comes")
        try? fm.removeItem(at: save.deletingLastPathComponent())
        online.withLock { $0 = false }
        _ = await store.syncSaves(probe, upload: false)
        text("10 min", save)
        store = opened()
        online.withLock { $0 = true }
        let after = await store.syncSaves(probe, upload: true)
        check(after == .conflict && MadeUp(file).gog() == ["saves/slot1.sav": "40 h"], "GOG: ten minutes don't replace forty hours, also after Nightforge was opened anew: \(after), \(MadeUp(file).gog())")
        check(inBackups("10 min"), "GOG: and they are in Backups")
        // The player takes the cloud's: the next round goes up again.
        text("40 h", save)
        _ = await store.syncSaves(probe, upload: false)
        text("41 h", save)
        check(await store.syncSaves(probe, upload: true) == .synced && MadeUp(file).gog() == ["saves/slot1.sav": "41 h"], "GOG: the same on both sides again: the next round goes up")
        try? await store.uninstall(probe)
        let noted = (try? JSONDecoder().decode(CloudSaveRecords.self, from: Data(contentsOf: gog.appendingPathComponent("cloud.json"))))?.games["42/saves"]
        check(!fm.fileExists(atPath: game.path) && noted != nil && noted?.here.isEmpty == true, "GOG: removed with its saves, nothing is known of them any more")

        // Epic: the same, with a list of what is a save.
        let epic = Engine.supportDir.appendingPathComponent("Epic", isDirectory: true)
        let fox = Legendary.gamesDir.appendingPathComponent("Fox", isDirectory: true), foxSave = fox.appendingPathComponent("Saves/a.sav")
        text("MZ", fox.appendingPathComponent("Fox.exe"))
        write(EpicLibrary(games: [EpicGame(appName: "Fox", title: "Fox", folder: "Fox", cloudSaves: true)], loaded: Date()), epic.appendingPathComponent("library.json"))
        text(#"{"displayName": "Geralt"}"#, epic.appendingPathComponent("account.json"))
        text("{}", Legendary.configDir.appendingPathComponent("user.json"))
        let list = ["Fox": ["app_name": "Fox", "install_path": fox.path, "executable": "Fox.exe", "version": "1", "save_path": fox.path]]
        text(String(decoding: (try? JSONSerialization.data(withJSONObject: list)) ?? Data(), as: UTF8.self), Legendary.configDir.appendingPathComponent("installed.json"))
        text(#"{"metadata": {"customAttributes": {"CloudIncludeList": {"value": "Saves/"}}}}"#, Legendary.configDir.appendingPathComponent("metadata/Fox.json"))
        world.clear()
        world.putEpic(["Saves/a.sav": "40 h"], at: Date().timeIntervalSince1970 - 40 * day)
        world.save(to: file)
        let epicStore = EpicStore()
        epicStore.online = { false }
        guard let foxGame = await epicStore.library().first(where: { $0.gameID == .epic("Fox") }) else { return check(false, "Epic: the game is in the library") }
        check(await epicStore.syncSaves(foxGame, upload: false) == .synced && (try? String(contentsOf: foxSave, encoding: .utf8)) == "40 h", "Epic, through the store: the save comes, though the game's files are newer")
        check(fm.fileExists(atPath: fox.appendingPathComponent("Fox.exe").path), "Epic: and the game is still there")
        text("41 h", foxSave)
        let up = await epicStore.syncSaves(foxGame, upload: true)
        check(up == .synced && MadeUp(file).epic().last?.files == ["Saves/a.sav": "41 h"], "Epic: the round goes up, the saves alone: \(up), \(MadeUp(file).epic())")
        text("Mac", foxSave)
        let there = MadeUp(file)
        there.putEpic(["Saves/a.sav": "PC"], at: Date().timeIntervalSince1970 + 3600)
        there.save(to: file)
        check(await epicStore.syncSaves(foxGame, upload: false) == .conflict && inBackups("Mac") && (try? String(contentsOf: foxSave, encoding: .utf8)) == "Mac", "Epic: changed on both sides, nothing moves, and this Mac's is in Backups")
        check(!MadeUp.list(Engine.supportDir.appendingPathComponent("Backups")).contains { $0.name.hasSuffix("Fox.exe") }, "Epic: only the saves are copied there")
    }
}

extension MadeUp {
    private struct Kept: Codable {
        struct File: Codable { var data: Data; var modified: Double }
        struct State: Codable { var name: String; var files: [String: Data] }
        var now: Double, clouds: [String: File], states: [State]
    }

    convenience init(_ file: URL) {
        self.init()
        guard let kept = try? JSONDecoder().decode(Kept.self, from: Data(contentsOf: file)) else { return }
        now = kept.now + 1
        clouds = kept.clouds.mapValues { File(data: $0.data, modified: $0.modified) }
        states = kept.states.map { ($0.name, $0.files) }
    }

    func save(to file: URL) {
        let kept = Kept(now: now, clouds: clouds.mapValues { Kept.File(data: $0.data, modified: $0.modified) }, states: states.map { Kept.State(name: $0.name, files: $0.files) })
        try? JSONEncoder().encode(kept).write(to: file)
    }
}
