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
        check(record.plan(here: ["b": "1"], there: ["a": "x"]) == .init(give: ["b"]), "missing on one side: gone here stays so, gone there goes up again")
        check(record.plan(here: ["a": "2", "b": "1", "new": "1"], there: ["a": "x", "b": "x", "other": "x"]) == .init(take: ["other"], give: ["a", "new"]), "what only one side has stands in nobody's way")
        check(CloudSaveRecord().plan(here: ["a": "1"], there: ["a": "x"]) == .init(conflict: ["a"]), "nothing noted and both hold one: neither")

        record.left = ["a", "b"]
        var next = record
        next.beforeRound(["a", "b", "c"], made: nil)
        check(next.here == record.here && next.left == ["a", "b", "c"], "all there: the note stands")
        next = record
        next.beforeRound(["a"], made: nil)
        check(next.here == ["a": "1"] && next.there == ["a": "x"], "gone between two rounds: nothing is known of that one any more")
        next = record
        next.beforeRound(["z"], made: nil, whole: true)
        check(next.here == record.here, "a state as a whole: another name changes nothing")
        next.beforeRound([], made: nil, whole: true)
        check(next.here.isEmpty && next.there.isEmpty, "none left: it does")
        for whole in [false, true] {
            next = record
            next.beforeRound(["a", "b"], made: 5, whole: whole)
            check(next.here.isEmpty && next.there.isEmpty && next.made == 5, "the same names in a folder made anew: nothing in common")
            for (names, loaded, stays) in [(Set(["a", "b"]), [], true), (["a"], [], true), ([], [], false), (["a", "b"], [4.0...6.0], false), (["a", "b"], [7.0...8.0], true), (["a", "b"], [4.0...6.0, 7.0...8.0], false), (["a", "b"], [2.0...4.0, 7.0...8.0], true)] {
                next = record
                next.open = true
                next.beforeRound(names, made: 5, whole: whole, loaded: loaded.map { Date(timeIntervalSince1970: $0.lowerBound)...Date(timeIntervalSince1970: $0.upperBound) })
                check(next.here["a"] == (stays ? "1" : nil) && next.made == 5, "made anew while a round is open, \(names.count) files, \(loaded.count) downloads: \(stays ? "the game did it" : "nothing in common")")
            }
        }

        let old = #"{"folder": "/f", "made": 5, "here": {"a": "1"}, "there": {"a": "x"}, "left": ["a"], "seen": {}, "seenOf": [], "compared": true, "sent": {}, "open": true, "hollow": false}"#
        check((try? JSONDecoder().decode(CloudSaveRecord.self, from: Data(old.utf8)))?.here == ["a": "1"], "a note from before a folder's new beginning was noted is read")

        var records = CloudSaveRecords(games: ["1/saves": CloudSaveRecord(folder: "/games/Fox/Saves", here: ["a": "1"], open: true), "2/saves": CloudSaveRecord(folder: "/games/Foxes/Saves", here: ["a": "1"], open: true)])
        records.belong(to: "Geralt")
        check(records.games.count == 2 && records.account?.contains("Geralt") == false, "the account the notes are about, and not by name")
        records.belong(to: "Geralt")
        records.forgetSaves(in: URL(fileURLWithPath: "/games/Fox", isDirectory: true))
        check(records.games["1/saves"]?.here.isEmpty == true && records.games["2/saves"]?.here.isEmpty == false, "removed with its saves: that game begins anew, no other")
        records.unsent = ["1": ["/games/Fox/Saves": ["a": "1"]]]
        records.close("1/", isReplaced: true)
        let lies = records.unsent
        records.close("1/", isReplaced: false)
        check(lies?["1"] != nil && records.unsent?["1"] == nil, "what an update took away stays noted")
        check(records.games["1/saves"]?.open == false && records.games["2/saves"]?.open == true, "a round that is with the store, for this game alone")
        records.downloadBegins("1")
        let begun = records.loading["1"]
        records.downloadBegins("1")
        records.downloadEnded("1")
        let game = URL(fileURLWithPath: "/games/Fox", isDirectory: true), time = records.loadedWith("1", game, game.appendingPathComponent("Saves"))
        check(begun != nil && time.map(\.lowerBound) == [begun] && records.loadedWith("1", game, URL(fileURLWithPath: "/games/Foxes")).isEmpty && records.loadedWith("2", game, game).isEmpty,
              "what came with a download, in the game's own folder alone")
        // Updates before the first start: each by itself, as the game may be played past Nightforge between them. A clock that was set back changes nothing.
        let ended = time[0].upperBound
        for later in [100.0, 50, 200] {
            records.downloadBegins("1", now: ended + later)
            records.downloadEnded("1", now: ended + later + 5)
        }
        let all = records.loadedWith("1", game, game)
        check(all.count == 4 && all.contains(begun!) && [102.0, 52, 202].allSatisfy { all.contains(ended + $0) } && [30.0, 60, 150].allSatisfy { !all.contains(ended + $0) }, "a download and three updates, and nothing between them: \(all)")
        records.downloadBegins("1", now: ended + 300)
        records.downloadBegins("1", now: ended + 400)
        check(records.times("1", now: ended + 500).last == (ended + 300)...(ended + 500), "an update that was cut off: until now")
        records.downloadEnded("1", now: ended + 600)
        check(records.loadedWith("1", game, game).map(\.upperBound).last == ended + 600 && records.loaded["1"]?.lowerBound == ended + 300, "and once it is through")
        check(records.starts("1") && !records.starts("1") && records.loadedWith("1", game, game).isEmpty, "until it is started")
        let before = #"{"games": {}, "cloud": {}, "loading": {}, "loaded": {"1": [700000000, 700000100]}}"#
        check((try? JSONDecoder().decode(CloudSaveRecords.self, from: Data(before.utf8)))?.times("1") == [Date(timeIntervalSinceReferenceDate: 700_000_000)...Date(timeIntervalSinceReferenceDate: 700_000_100)], "the notes from before there was more than one time are read")
        records.games["1/more saves@x"] = CloudSaveRecord(folder: "/games/Fox/Saves/More")
        records.games["1/elsewhere@x"] = CloudSaveRecord(folder: "/games/Foxes")
        records.games["1/more saves@y"] = CloudSaveRecord(folder: "/games/Fox/Save")
        check(records.folders(of: "1", in: game) == ["Save", "Saves/More"].map { CloudSaveBackup.Source(name: "more saves", folder: URL(fileURLWithPath: "/games/Fox/\($0)", isDirectory: true)) },
              "the save folders an update may write to, two of one name too: \(records.folders(of: "1", in: game))")
        records.belong(to: "Ciri")
        check(records.games.isEmpty, "another account's cloud has nothing in common with this Mac")

        // One folder, however the way there is spelled; another one is another.
        let mac = Mac(MadeUp()), link = mac.home.appendingPathComponent("link", isDirectory: true)
        try? FileManager.default.createSymbolicLink(at: link, withDestinationURL: mac.folder.deletingLastPathComponent())
        check(CloudSaveRecords.key("1/saves", link.appendingPathComponent("Probe")) == CloudSaveRecords.key("1/saves", mac.folder)
              && CloudSaveRecords.key("1/saves", link.appendingPathComponent("not there/yet")) == CloudSaveRecords.key("1/saves", mac.folder.deletingLastPathComponent().appendingPathComponent("not there/yet"))
              && CloudSaveRecords.key("1/saves", link) != CloudSaveRecords.key("1/saves", mac.folder), "a note is for one folder, whichever way leads there")
        let paths = SaveFolder.folders(of: ["SaveGames/Deep/a", "SaveGames/b", "c"])
        check(["savegames/x", "savegames/deep/x", "savegames/new/x", "new/x", "x"].map { SaveFolder.spelled($0, as: paths) } == ["SaveGames/x", "SaveGames/Deep/x", "SaveGames/new/x", "new/x", "x"],
              "folders as they are spelled there")
    }

    // MARK: - What the programs say

    static func reading() {
        let line = "[AUTH] DEBUG: x\n[SAVES] INFO: Files in cloud: 3\n[SAVES] DEBUG: Files: [{'bytes': 5, 'last_modified': '2026-12-30T15:50:56.500000+00:00', 'hash': 'h1', 'name': \"saves/Pok\\xe9mon's \\u2028\\\\.sav\", 'x': None}, "
            + "{'bytes': 5, 'last_modified': '2026-12-30T16:50:56+01:00', 'hash': '\(GOGSaves.gone)', 'name': 'saves/gone.sav', 'deleted': True}, {'bytes': 5, 'last_modified': '2026-12-30T10:00:00+00:00', 'hash': 'h2', 'name': 'other/a.sav'}]\n[SAVES] INFO: Nothing to do\n"
        let cloud = GOGSaves.cloud(inLog: line, location: "saves")
        check(cloud?.all == ["Pok\u{e9}mon's \u{2028}\\.sav"] && cloud?.files.count == 1 && cloud?.newest == 1_798_645_856.5 && cloud?.isNothing == false, "GOG's list out of gogdl's log: \(String(describing: cloud))")
        check(GOGSaves.cloud(inLog: "[SAVES] INFO: No files in cloud, uploading\n", location: "saves")?.isNothing == true, "an empty cloud")
        let none = GOGSaves.cloud(inLog: line, location: "none")
        check(none?.isNothing == false && none?.files.isEmpty == true, "nothing for this folder, but something for the game")
        for broken in ["", "[SAVES] INFO: Files in cloud: 3\n[SAVES] INFO: Nothing to do\n", line.replacingOccurrences(of: "}]", with: "}"), line.replacingOccurrences(of: "'name'", with: "'path'"),
                       line.replacingOccurrences(of: "saves/Pok", with: "saves/../Pok"), line.replacingOccurrences(of: "2026-12-30T15", with: "yesterday")] {
            check(GOGSaves.cloud(inLog: broken, location: "saves") == nil, "not a list Nightforge knows: nothing is known, nothing moves")
        }
        let twice = "[SAVES] DEBUG: Files: [{'last_modified': '2026-12-30T10:00:00+00:00', 'hash': 'h1', 'name': 'saves/A.sav'}, {'last_modified': '2026-12-30T10:00:00+00:00', 'hash': 'h2', 'name': 'saves/a.sav'}]\n"
        check(GOGSaves.cloud(inLog: twice, location: "saves") == nil, "two names this disk can't tell apart")
        check(GOGSaves.time("2026-12-30T15:50:56Z") == GOGSaves.time("2026-12-30T15:50:56+00:00") && GOGSaves.time("soon") == nil
              && GOGSaves.time("2026-12-30T15:50:56.123456+00:00") == 1_798_645_856.123456, "times with a zone, as Python reads them")
        check(PythonLiteral.parse("[1, -2.5, 'a\\'b', \"c\", {'k': [True, None]}, []]") as? [Any] != nil && PythonLiteral.parse("[1, 2") == nil && PythonLiteral.parse("[1] x") == nil, "Python's way to print a list")
        // What gogdl does with these switches is read from its source, for this version.
        let components = (try? String(contentsOfFile: "components/manifest.json", encoding: .utf8)) ?? ""
        check(components.range(of: #"gogdl[^"]*/releases/download/v1\.4\.0/"#, options: .regularExpression) != nil, "another gogdl: run tests/CloudSyncTest/probe.sh with it first, then change this line")
        check(components.contains("/legendary/releases/download/0.21.1/"), "another legendary: the same")

        let filter = EpicSaves.filter(fromMetadata: Data(#"{"metadata": {"customAttributes": {"CloudIncludeList": {"value": "Saves/,*.sav,cfg/*.ini"}, "CloudExcludeList": {"value": "Saves/cache/,.tmp"}}}}"#.utf8))
        check(["Saves/a.dat", "deep/er/b.sav", "cfg/user.ini", "cfg/deep/x.ini"].allSatisfy(filter.keeps), "Epic's lists: what is a save")
        check(!["Game.exe", "Saves/cache/x", "Saves/a.tmp", "user.ini"].contains(where: filter.keeps), "and what isn't")
        // Where the saves are, before legendary has noted it (core.py, get_save_path).
        let fox = URL(fileURLWithPath: "/Games/Fox", isDirectory: true)
        func place(_ value: String, account: String? = "geralt") -> String? {
            EpicSaves.folder(fromMetadata: (try? JSONSerialization.data(withJSONObject: ["metadata": ["customAttributes": ["CloudSaveFolder": ["value": value]]]])) ?? Data(), in: fox, account: account)?.path
        }
        check(place("{InstallDir}\\Saved\\SaveGames\\") == "/Games/Fox/Saved/SaveGames" && place("{installdir}") == "/Games/Fox" && place("{InstallDir}/Saves/{EpicID}") == "/Games/Fox/Saves/geralt", "saves in the game's own folder")
        for elsewhere in ["{AppData}/Fox", "{UserDir}\\My Games", "{InstallDir}/../Other", "{InstallDir}/{Unknown}", "Saves", ""] { check(place(elsewhere) == nil, "not in the game's folder: \(elsewhere)") }
        check(place("{InstallDir}/{EpicID}", account: nil) == nil && EpicSaves.folder(fromMetadata: Data("{}".utf8), in: fox, account: nil) == nil, "nor where the metadata don't say")
        check(EpicSaves.filter(fromMetadata: Data("{}".utf8)) == SaveFilter() && SaveFilter().keeps("anything") && !SaveFilter(exclude: ["*.log"]).keeps("a.log"), "no lists: everything is")
        check(EpicSaves.states(inList: "Save games:\n- Fox (\"Fox\")\n + 2026.12.30-15.50.56.manifest\n + 2026.12.29-15.50.56.manifest\n") == ["2026.12.30-15.50.56.manifest", "2026.12.29-15.50.56.manifest"]
              && EpicSaves.states(inList: "Save games:\n") == [] && EpicSaves.states(inList: "") == nil, "Epic's list of states; no list isn't an empty one")
        let time = Date(timeIntervalSince1970: 1_798_645_856.7)
        check(EpicSaves.name(of: time) == "2026.12.30-15.50.56.manifest" && EpicSaves.time(of: "2026.12.30-15.50.56.manifest") == Date(timeIntervalSince1970: 1_798_645_856), "a state's name is its time")
        let done = "[Core] INFO: Successfully completed savegame download.\n"
        check(EpicSaves.arrived(status: 0, log: done) && !EpicSaves.arrived(status: 1, log: done) && !EpicSaves.arrived(status: 0, log: "")
              && !EpicSaves.arrived(status: 0, log: "[Core] ERROR: Chunk part for a is missing, file may be corrupted!\n" + done), "a fetch that says it's done with a part missing isn't")
        let half = "[Core] ERROR: Chunk x not in file list, save data may be incomplete!\n"
        check(EpicSaves.isBroken(status: 0, log: half) && !EpicSaves.isBroken(status: 1, log: half) && !EpicSaves.isBroken(status: 0, log: half + "[Core] ERROR: Download failed, status code: 500\n") && !EpicSaves.isBroken(status: 0, log: done),
              "a state nobody can fetch, and one that just didn't come")
        check(EpicSaves.fetched(inLog: "[Core] INFO: Downloading \"Fox/manifests/2026.12.30-15.50.56.manifest\"...\n") == "2026.12.30-15.50.56.manifest" && EpicSaves.fetched(inLog: done) == nil, "which state came")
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
        // No room for the copy itself – here a save that isn't there any more: nothing of it stays, and nothing is to be taken back.
        mac.remove("b.sav")
        let cut = (try? SaveUndo.begin(before, in: folder, at: mac.undo)) == nil
        check(cut && !SaveUndo.isOpen(at: mac.undo) && MadeUp.list(mac.undo.deletingLastPathComponent()).isEmpty, "half a copy doesn't stay: \(MadeUp.list(mac.undo.deletingLastPathComponent()).map(\.name))")
        check(SaveFolder.key("Sub/Pok\u{e9}mon.SAV") == SaveFolder.key("sub/Poke\u{301}mon.sav"), "one name however it is spelled")
    }

    /// A folder that is there but can't be listed isn't an empty one: the cloud's saves would go over the ones in it, with no copy of those.
    static func unlisted() async {
        for epic in [false, true] {
            // Written to but not listed; listed, but its files can't be looked at.
            for (below, rights) in [("", 0o300), ("Slots/", 0o300), ("", 0o600), ("Slots/", 0o600)] as [(String, mode_t)] {
                let world = MadeUp(), mac = Mac(world), other = Mac(world), name = below + "a.sav", store = epic ? "Epic" : "GOG"
                func sync(_ mac: Mac, _ round: SaveRound) async -> CloudSaves.State { epic ? await mac.epic(round) : await mac.gog(round) }
                func play(_ mac: Mac, _ text: String) async {
                    _ = await sync(mac, .start)
                    world.pass(3600)
                    mac.write(name, text)
                }
                await play(mac, "1 h")
                _ = await sync(mac, .end)
                await play(other, "elsewhere, 2 h")
                _ = await sync(other, .end)
                mac.write(name, "here, 3 h")
                let folder = mac.folder.appendingPathComponent(below).path
                chmod(folder, rights)
                let start = await sync(mac, .start), end = await sync(mac, .end), large = SaveFolder.isTooLarge(mac.folder)
                chmod(folder, 0o700)
                let there = epic ? world.epic().last?.files[name] : world.gog()["saves/" + name]
                check(start == .failed && end == .failed && !large && mac.saves == [name: "here, 3 h"] && there == "elsewhere, 2 h",
                      "\(store): a folder that can't be listed (“\(below)”, \(String(rights, radix: 8))) stays as it is, here and there: \(start), \(end), \(mac.saves), \(there ?? "–")")
                _ = await sync(mac, .start)
                check(mac.saves[name] == "here, 3 h" || mac.hasInBackups("here, 3 h"), "\(store): and once it can, nothing of it is lost: \(mac.saves)")

                // The saves are gone, nobody can see that at the start, and the game begins anew: the cloud's hours stay.
                let shop = MadeUp(), anew = Mac(shop)
                _ = await sync(anew, .start)
                anew.write(name, "41 h")
                _ = await sync(anew, .end)
                shop.pass(3600)
                anew.remove(name)
                chmod(anew.folder.appendingPathComponent(below).path, rights)
                let blind = await sync(anew, .start)
                chmod(anew.folder.appendingPathComponent(below).path, 0o700)
                anew.write(name, "anew, 5 min")
                let after = await sync(anew, .end), kept = epic ? shop.epic().last?.files[name] : shop.gog()["saves/" + name]
                // An empty folder that can be listed is no riddle, whatever could be said of files in it.
                let told = rights == 0o300 ? after == .conflict : kept == "41 h" || anew.hasOfCloud("41 h")
                check((rights == 0o600 || blind == .failed) && told && (rights == 0o600 || kept == "41 h"),
                      "\(store): begun anew where nobody could look (“\(below)”, \(String(rights, radix: 8))): \(blind), \(after), \(kept ?? "–")")
            }
        }
    }

    /// legendary's folder for one sync: a list with this game and that save folder alone, everything else is the player's own.
    static func staging() {
        let home = Mac(MadeUp()).home, config = home.appendingPathComponent("legendary", isDirectory: true), staged = home.appendingPathComponent("staged", isDirectory: true), fm = FileManager.default
        try? fm.createDirectory(at: config.appendingPathComponent("tmp"), withIntermediateDirectories: true)
        try? fm.createDirectory(at: config.appendingPathComponent("metadata"), withIntermediateDirectories: true)
        let list = Data(#"{"Fox": {"app_name": "Fox", "save_path": "/games/Fox", "version": "1"}, "Bear": {"app_name": "Bear"}}"#.utf8)
        for (name, data) in ["installed.json": list, "user.json": Data("one".utf8), "user.json.lock": Data(), "installed.json.lock": Data()] { try? data.write(to: config.appendingPathComponent(name)) }
        try? Legendary.stage("Fox", saves: home.appendingPathComponent("saves"), in: staged, from: config)
        let own = (try? JSONSerialization.jsonObject(with: Data(contentsOf: staged.appendingPathComponent("installed.json")))) as? [String: [String: String]]
        check(own == ["Fox": ["app_name": "Fox", "save_path": home.path + "/saves", "version": "1"]] && (try? Data(contentsOf: config.appendingPathComponent("installed.json"))) == list,
              "legendary's folder for a sync: one game, another save folder: \(String(describing: own))")
        let file = open(staged.path + "/user.json", O_WRONLY | O_TRUNC)  // as legendary writes a new sign-in
        _ = Foundation.write(file, "two", 3)
        close(file)
        func inode(_ url: URL) -> Int? { (try? fm.attributesOfItem(atPath: url.path))?[.systemFileNumber] as? Int }
        check((try? String(contentsOf: config.appendingPathComponent("user.json"), encoding: .utf8)) == "two", "a renewed sign-in stays the player's")
        check(inode(staged.appendingPathComponent("user.json.lock")) == inode(config.appendingPathComponent("user.json.lock")) && !fm.fileExists(atPath: staged.appendingPathComponent("installed.json.lock").path)
              && !fm.fileExists(atPath: staged.appendingPathComponent("tmp").path) && fm.fileExists(atPath: staged.appendingPathComponent("metadata").path), "with the same lock on it")
        check((try? Legendary.stage("Wolf", saves: home, in: home.appendingPathComponent("other"), from: config)) == nil, "a game that isn't installed: no run")
    }

    // MARK: - Corners

    static func corners(_ world: MadeUp) async {
        // Another computer uploads between the look and the upload.
        world.clear()
        var mac = Mac(world)
        world.putGOG("saves/a.sav", "v1", at: world.now - day)
        await mac.gog(.start)
        mac.write("a.sav", "Mac v2")
        world.pass(60)
        var calls = 0
        world.between = {
            calls += 1
            if calls == 2 { world.putGOG("saves/a.sav", "PC v2", at: world.now) }
        }
        let state = await mac.gog(.end)
        world.between = nil
        check(state == .failed && world.gog()["saves/a.sav"] == "PC v2", "GOG: another computer was faster: \(state), \(world.gog())")

        // The upload arrives and the line goes before anyone says so; another round without a network, then all is well again.
        for epic in [false, true] {
            world.clear()
            mac = Mac(world)
            if epic { world.putEpic(["a.sav": "v1"], at: world.now - day) } else { world.putGOG("saves/a.sav", "v1", at: world.now - day) }
            func sync(_ round: SaveRound) async -> CloudSaves.State { epic ? await mac.epic(round) : await mac.gog(round) }
            _ = await sync(.start)
            mac.write("a.sav", "Mac v2")
            mac.lineGoesAfter = 2
            let first = await sync(.end)
            mac.lineGoesAfter = nil
            world.pass(3600)
            world.online = false
            _ = await sync(.start)
            mac.write("a.sav", "Mac v3")
            world.online = true
            let second = await sync(.end), there = epic ? world.epic().last?.files["a.sav"] : world.gog()["saves/a.sav"]
            check(first == .failed && second == .synced && there == "Mac v3", "\(epic ? "Epic" : "GOG"): it arrived and nobody said so: no conflict later: \(first), \(second), \(there ?? "–")")
        }

        // The same, but the game was removed and loaded again before the next look: what was sent says nothing any more.
        for epic in [false, true] {
            world.clear()
            mac = Mac(world)
            if epic { world.putEpic(["a.sav": "v1"], at: world.now - day) } else { world.putGOG("saves/a.sav", "v1", at: world.now - day) }
            func sync(_ round: SaveRound) async { _ = epic ? await mac.epic(round) : await mac.gog(round) }
            await sync(.start)
            mac.write("a.sav", "40 h")
            mac.lineGoesAfter = 2
            await sync(.end)
            mac.lineGoesAfter = nil
            mac.wipe()
            world.pass(3600)
            world.online = false
            await sync(.start)
            mac.write("a.sav", "10 min")
            world.online = true
            await sync(.end)
            let there = epic ? world.epic().last?.files["a.sav"] : world.gog()["saves/a.sav"]
            check(mac.said == .conflict && there == "40 h" && mac.hasInBackups("10 min"), "\(epic ? "Epic" : "GOG"): it arrived, then a new folder: a conflict, the cloud stays: \(there ?? "–")")
        }

        // The game took a save away itself, then it was loaded again: a new one of that name didn't come out of the cloud's.
        world.clear()
        mac = Mac(world)
        for name in ["a", "b"] { world.putGOG("saves/\(name).sav", "40 h", at: world.now - day) }
        await mac.gog(.start)
        mac.remove("a.sav")
        await mac.gog(.end)
        mac.wipe()
        world.online = false
        await mac.gog(.start)
        mac.write("a.sav", "10 min")
        world.online = true
        await mac.gog(.end)
        check(mac.said == .conflict && world.gog()["saves/a.sav"] == "40 h", "GOG: taken away by the game, then loaded again: \(mac.said.map { "\($0)" } ?? "–"), \(world.gog())")

        // Another computer sends its state in the moment this Mac does, for Epic: both are there, neither goes over the other.
        world.clear()
        mac = Mac(world)
        world.putEpic(["a.sav": "v1"], at: world.now - day)
        await mac.epic(.start)
        mac.write("a.sav", "Mac v2")
        world.between = { world.putEpic(["a.sav": "PC v2"], at: world.now + 5) }
        let both = await mac.epic(.end)
        world.between = nil
        check(both != .synced && world.epic().contains { $0.files["a.sav"] == "PC v2" }, "Epic: another computer was faster: \(both)")
        let next = await mac.epic(.start)
        check(next == .conflict && mac.saves == ["a.sav": "Mac v2"], "Epic: and the next start leaves this Mac's: \(next), \(mac.saves)")

        // A file taken away elsewhere, an empty file here, another spelling, a link.
        world.clear()
        mac = Mac(world)
        world.putGOG("saves/Slot1.sav", "v1", at: world.now - day)
        world.putGOG("saves/slot1.SAV", "", at: world.now - day)
        world.putGOG("saves/away.sav", "", at: world.now - day)
        await mac.gog(.start)
        check(mac.saves == ["Slot1.sav": "v1"], "GOG: a file taken away elsewhere is none: \(mac.saves)")
        mac.remove("Slot1.sav")
        mac.write("SLOT1.sav", "Mac v2")
        mac.write("cut off.sav", "")
        await mac.gog(.end)
        check(mac.said == .synced && world.gog()["saves/Slot1.sav"] == "Mac v2" && world.gog()["saves/SLOT1.sav"] == nil && world.gog()["saves/cut off.sav"] == nil,
              "GOG: one file however it is spelled, and an empty one is no save: \(world.gog())")
        let elsewhere = mac.home.appendingPathComponent("elsewhere.sav")
        try? Data("the player's".utf8).write(to: elsewhere)
        try? FileManager.default.createSymbolicLink(at: mac.folder.appendingPathComponent("link.sav"), withDestinationURL: elsewhere)
        world.putGOG("saves/link.sav", "PC", at: world.now)
        await mac.gog(.start)
        check((try? String(contentsOf: elsewhere, encoding: .utf8)) == "the player's" && (try? FileManager.default.destinationOfSymbolicLink(atPath: mac.folder.path + "/link.sav")) != nil, "GOG: a link the player made stays")

        // Nightforge quit in the middle of putting files in place.
        world.clear()
        mac = Mac(world)
        for name in ["a", "b"] { world.putGOG("saves/\(name).sav", "v1", at: world.now - day) }
        await mac.gog(.start)
        try? SaveUndo.begin(SaveFolder.read(mac.folder)!, in: mac.folder, at: mac.undo)
        for name in ["a", "b"] { world.putGOG("saves/\(name).sav", "PC v2", at: world.now) }
        mac.write("a.sav", "PC v2")
        world.online = false
        await mac.gog(.start)
        check(mac.saves == ["a.sav": "v1", "b.sav": "v1"], "GOG: half a fetch is taken back, also without a network: \(mac.saves)")
        world.online = true
        await mac.gog(.start)
        check(mac.saves == ["a.sav": "PC v2", "b.sav": "PC v2"] && mac.said == .synced, "GOG: and comes whole the next time")

        // The same for Epic, where the folder is empty in between.
        world.clear()
        mac = Mac(world)
        world.putEpic(["a.sav": "v1"], at: world.now - day)
        await mac.epic(.start)
        try? SaveUndo.begin(SaveFolder.read(mac.folder)!, in: mac.folder, at: mac.undo)
        mac.remove("a.sav")
        mac.write("half.sav", "PC")
        check(await mac.epic(.end) == .failed && world.epic().count == 1, "Epic: half a fetch never goes up")
        await mac.epic(.start)
        check(mac.saves == ["a.sav": "v1"] && mac.said == .synced, "Epic: it is taken back: \(mac.saves)")

        // Nothing can be said of the folder or the cloud: nothing moves.
        world.clear()
        mac = Mac(world)
        world.putGOG("saves/a.sav", "v1", at: world.now)
        mac.write("a.sav", "Mac")
        let silent = GOGCloudSync(id: "1", system: "windows", game: "Probe", turn: SaveTurn(), backUp: { _ in true },
                                  run: { arguments in
                                      world.gogdl(arguments).map {
                                          Legendary.Output(status: $0.status, output: $0.output, log: "[SAVES] INFO: Files in cloud: 1\n[SAVES] INFO: Nothing to do\n")
                                      }
                                  }, note: { _ in }, keep: { _, _ in })
        let place = GOGCloudSync.Folder(location: GOGSaves.Location(name: "saves", folder: mac.folder), record: CloudSaveRecord(), undo: mac.undo)
        check(await silent.sync([place], .end) == .failed && world.gog() == ["saves/a.sav": "v1"], "GOG: a gogdl that lists nothing: no upload")
        check(world.removals.isEmpty, "and gogdl never found a reason to delete in the cloud: \(world.removals)")
    }

    // MARK: - One at a time

    @MainActor
    static func syncs() async {
        let syncs = SaveSyncs()
        var order: [String] = []
        @Sendable func work(_ name: String, _ time: Double) -> @MainActor (SaveTurn) async -> CloudSaves.State {
            { _ in order.append(name + " begins"); try? await Task.sleep(for: .seconds(time)); order.append(name + " ends"); return .synced }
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

        // An update waits for the round on its way up, and the game's next sync for the update; another game's doesn't.
        order = []
        async let round = syncs.run("gog/1", work("round", 0.3))
        try? await Task.sleep(for: .seconds(0.05))
        let may = await syncs.updateBegins("gog/1")
        order.append("update begins")
        async let missed = syncs.run("gog/1", work("missed", 0.01))
        async let beside = syncs.run("gog/2", work("other", 0.01))
        try? await Task.sleep(for: .seconds(0.3))
        let quits = !syncs.isBusy  // nothing Nightforge's end waits for
        order.append("update ends")
        syncs.updateEnds("gog/1")
        _ = await (round, missed, beside)
        check(may && quits && order == ["round begins", "round ends", "update begins", "other begins", "other ends", "update ends", "missed begins", "missed ends"], "an update between two syncs: \(order)")

        // It gives way after a while, and the start it was for has waited that long already.
        async let long = syncs.run("gog/1", work("hangs", 3))
        try? await Task.sleep(for: .seconds(0.05))
        let since = Date(), update = await syncs.updateBegins("gog/1", patience: 0.5), next = await syncs.run("gog/1", patience: 1, work("start", 0.01)), both = Date().timeIntervalSince(since)
        check(!update && next == nil && both < 1.35, "the update and the start after it wait no longer than the start alone: \(update), \(String(describing: next)), \(both) s")
        let called = Task { await syncs.updateBegins("gog/1") }
        try? await Task.sleep(for: .seconds(0.05))
        called.cancel()
        let cancelled = Date(), off = await called.value
        check(!off && Date().timeIntervalSince(cancelled) < 0.5, "called off, it waits no more")
        _ = await long

        // What goes up is a copy: from there on an update may begin beside it.
        async let copied = syncs.run("gog/1") { turn in
            let goes = turn.goesUp()
            try? await Task.sleep(for: .seconds(1))
            return goes ? .synced : .failed
        }
        try? await Task.sleep(for: .seconds(0.05))
        let atOnce = Date(), beginsBeside = await syncs.updateBegins("gog/1"), after = Date().timeIntervalSince(atOnce), goesOn = syncs.isBusy
        syncs.updateEnds("gog/1")
        check(beginsBeside && after < 0.5 && goesOn, "an update waits for the copy, not for the upload: \(beginsBeside) after \(after) s, \(goesOn)")
        check(await copied == .synced, "and the upload goes on")
        // The round it sends first holds it up only so long: nothing of that one counts then, and nobody waits for it any more.
        let goes = LockedValue<Bool?>(nil), places = LockedValue(false)
        let asked = Date(), sent = await syncs.updateBegins("gog/1", patience: 0.4, isOpen: { true }, send: {
            _ = await syncs.run("gog/1") { turn in
                try? await Task.sleep(for: .seconds(1.5))
                if turn.place({ true }) != nil { places.withLock { $0 = true } }
                goes.withLock { $0 = turn.goesUp() }
                return .failed
            }
        }), held = Date().timeIntervalSince(asked)
        syncs.updateEnds("gog/1")
        let startsAt = Date(), then = await syncs.run("gog/1", patience: 5, work("start", 0.01)), waits = Date().timeIntervalSince(startsAt)
        check(sent && held > 0.3 && held < 1 && then == .synced && waits < 0.5, "a round that hangs holds an update up for a while: \(sent) after \(held) s, then \(String(describing: then)) after \(waits) s")
        try? await Task.sleep(for: .seconds(1.5))
        check(goes.withLock { $0 } == false && !places.withLock { $0 } && !syncs.isBusy, "and it puts nothing in place and sends nothing after that")

        // A round nobody saw the end of is about to go up, and the game is started: it goes up beside it, and the start waits for the look alone.
        for epic in [false, true] {
            let world = MadeUp(), mac = Mac(world)
            if epic { world.putEpic(["a.sav": "v1"], at: world.now - 5000) } else { world.putGOG("saves/a.sav", "v1", at: world.now - 5000) }
            func round(_ round: SaveRound, _ turn: SaveTurn) async -> CloudSaves.State { epic ? await mac.epic(round, turn) : await mac.gog(round, turn) }
            _ = await round(.start, SaveTurn())
            mac.write("a.sav", "Mac v2")
            world.pass(120)
            let calls = mac.asked.count
            mac.beforeRun = { if $0 == calls + 1 { try? await Task.sleep(for: .seconds(0.2)) } }
            async let missed = syncs.run("1") { await round(.missed, $0) }
            try? await Task.sleep(for: .seconds(0.05))
            let start = await syncs.run("1") { await round(.start, $0) }, waited = mac.asked.count - calls, left = await missed
            await syncs.finish(within: 5)
            let cloud = epic ? world.epic().last?.files ?? [:] : world.gog()
            check(left == .failed && start == .syncing && waited <= 3 && cloud.values.sorted() == ["Mac v2"],
                  "\(epic ? "Epic" : "GOG"): a start right after Nightforge opened: \(String(describing: left)), \(String(describing: start)) after \(waited) calls, \(cloud)")
        }
    }

    // MARK: - Any order

    /// Orders that lost a save once, by the steps there were then: a clock set back between two updates, a folder made anew.
    static let onceWrong: [UInt64] = [1570, 2022, 2548, 3754, 8114]

    /// Rounds on two Macs and a PC in any order, with everything that goes wrong. Every save is a number, and it is known
    /// which one it came out of: whatever replaces a save has to have come out of it.
    static func anyOrder() async {
        var lost: [String] = [], stuck: [String] = [], moves = 0, conflicts = 0, cutOff = 0
        let environment = ProcessInfo.processInfo.environment, trace = environment["TRACE"].flatMap(UInt64.init)
        let once = trace == nil ? onceWrong : [], all = trace.map { [$0] } ?? Array(0..<UInt64(environment["ORDERS"] ?? "400")!)
        // `more`: with a disk that is full while the cloud's saves are put in place, and a game played past Nightforge between two updates.
        for (seed, more) in once.map({ ($0, false) }) + all.map({ ($0, environment["STEPS"] != "old") }) {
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
            // What came with the game or an update: nobody played it.
            var brought: Set<String> = []
            func brings() -> [String: String] {
                let id = next(nil)
                brought.insert(id)
                return [epic ? "id" : "s\(Int.random(in: 0..<4, using: &random))": id]
            }
            // Nightforge went in this Mac's last sync. The next one goes well: twice in a row leaves two saves side by side, which is safe but no conflict.
            var mends = [false, false]
            // And at Epic it went just after the cloud's saves were put in place, before that was noted: played elsewhere next, that is a
            // conflict until both are the same again (docs/TODO.md, "Grenzen"). So it is where the disk was full in the middle of that.
            var unnoted = [false, false]
            // The folder was removed by hand while a round was open. Begun anew it is taken for the game's own work, and what it replaces in the cloud is in Backups.
            var begunAnew = [false, false]
            // Played past Nightforge from a file an update had put over a save: that is the player's now, and the one from before – or what was played on from it – is in Backups (docs/TODO.md, "Grenzen").
            var past: Set<String> = []
            func isPast(_ id: String, _ new: String) -> Bool { !past.isDisjoint(with: from[new]!.union([new])) && from.contains { ($0.key == id || $0.value.contains(id)) && (macs[0].hasInBackups($0.key) || macs[1].hasInBackups($0.key)) } }
            func cloud() -> [String: String] { epic ? world.epic().last?.files ?? [:] : world.gog() }
            func judge(_ what: String, _ before: [String: String], _ after: [String: String], staysAway: Set<String> = [], isKept: (String) -> Bool = { _ in false }) {
                for (name, id) in before where after[name] != id && !isKept(id) {
                    guard let new = after[name] else {
                        if !staysAway.contains(name) { lost.append("seed \(seed): \(what): \(name) \(id) is gone") }
                        continue
                    }
                    if from[new]?.contains(id) != true, !isPast(id, new) { lost.append("seed \(seed): \(what): \(name) \(id) replaced by \(new), which didn't come out of it") }
                }
            }
            /// A conflict has a reason: each side has something that didn't come out of the other's.
            func judgeConflict(_ here: [String: String], _ there: [String: String]) {
                func isNew(_ save: (key: String, value: String), beside other: [String: String]) -> Bool {
                    guard let old = other[save.key] else { return !epic }
                    return old != save.value && from[old]?.contains(save.value) != true
                }
                let names = { (saves: [String: String]) in epic ? saves.filter { $0.key == "id" } : saves }
                let own = names(here), cloud = names(there)
                if !own.contains(where: { isNew($0, beside: cloud) }) || !cloud.contains(where: { isNew($0, beside: own) }) { stuck.append("seed \(seed): a conflict between \(own) here and \(cloud) there") }
            }
            /// False when Nightforge went in the middle of it: no game starts then.
            @discardableResult
            func sync(_ index: Int, _ round: SaveRound) async -> Bool {
                let mac = macs[index], there = cloud(), here = mac.saves, calm = mends[index], isHalf = SaveUndo.isOpen(at: mac.undo)
                if Int.random(in: 0..<12, using: &random) == 0 { world.lie(after: Int.random(in: 0..<3, using: &random), times: 1) }
                if Int.random(in: 0..<4, using: &random) == 0 {
                    world.fail(["GET", "PUT"].randomElement(using: &random), after: Int.random(in: 0..<3, using: &random), how: ["500", "cut", epic ? "part" : "500"].randomElement(using: &random)!)
                }
                world.online = Int.random(in: 0..<4, using: &random) != 0
                if calm {
                    world.fail(nil, after: 0, how: "")
                    world.lie(after: 0, times: 0)
                    world.online = true
                }
                if !calm, Int.random(in: 0..<16, using: &random) == 0 { mac.keepsLeft = Int.random(in: 0..<5, using: &random) }  // Nightforge goes in the middle of it
                if more, !calm {
                    if Int.random(in: 0..<8, using: &random) == 0 { mac.fullAfter = Int.random(in: 0..<4, using: &random) }
                    mac.isFull = Int.random(in: 0..<8, using: &random) == 0
                }
                let state = epic ? await mac.epic(round) : await mac.gog(round)
                let gone = mac.gone
                mends[index] = gone
                (mac.keepsLeft, mac.fullAfter, mac.isFull) = (nil, nil, false)
                world.fail(nil, after: 0, how: "")
                world.lie(after: 0, times: 0)
                world.online = true
                moves += 1
                if state == .conflict {
                    conflicts += 1
                    if !unnoted[index] { judgeConflict(here, there) }
                }
                let isCut = SaveUndo.isOpen(at: mac.undo)
                if isCut, !isHalf { cutOff += 1 }
                if isCut || epic && gone && round == .start && mac.saves != here { unnoted[index] = true } else if state == .synced, !gone { unnoted[index] = false }
                // Epic keeps every state: only the "id" that goes through all of them says whether one came out of the other.
                judge("\(epic ? "Epic" : "GOG") cloud, Mac \(index)", epic ? there.filter { $0.key == "id" } : there, cloud(), isKept: { begunAnew[index] && mac.hasOfCloud($0) })
                // Played on half a fetch: that round is in Backups, as the next line says.
                judge("Mac \(index)", isHalf && round == .start ? [:] : (epic ? here.filter { $0.key == "id" } : here).filter { !brought.contains($0.value) }, mac.saves)
                for (name, id) in here where mac.saves[name] != id && !mac.hasInBackups(id) { lost.append("seed \(seed): Mac \(index): \(name) \(id) was replaced and isn't in Backups") }
                if trace != nil { print("Mac \(index) \(round): \(state)\(gone ? ", gone" : ""); here \(here) → \(mac.saves); there \(there) → \(cloud()); \(mac.notes.last ?? "")") }
                return !gone
            }
            func play(_ index: Int) {
                let mac = macs[index]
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
            }
            for _ in 0..<14 {
                world.pass(Double.random(in: 5..<5000, using: &random))
                let step = Int.random(in: 0..<(more ? 13 : 11), using: &random)
                defer { if trace != nil { print("Step \(step): Mac 0 \(macs[0].saves), Mac 1 \(macs[1].saves), cloud \(cloud())") } }
                switch step {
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
                    let index = Int.random(in: 0..<2, using: &random), isOpen = macs[index].record.open
                    if Bool.random(using: &random) {
                        macs[index].wipe()
                        if isOpen { begunAnew[index] = true }
                    } else {
                        macs[index].load(brings(), byHand: Bool.random(using: &random))
                    }
                    taken[index] = [:]
                case 11:  // two updates and no start, and the game was played between them, from the Finder
                    let index = Int.random(in: 0..<2, using: &random), before = macs[index].saves
                    macs[index].update([:])
                    world.pass(600)
                    play(index)
                    past.formUnion(macs[index].saves.filter { before[$0.key] != $0.value && !from[$0.value]!.isDisjoint(with: brought) }.values)
                    world.pass(600)
                    macs[index].update(brings())
                case 10:  // an update brings a file along
                    macs[Int.random(in: 0..<2, using: &random)].update(brings())
                case 4:  // to another drive
                    macs[Int.random(in: 0..<2, using: &random)].move()
                case 5:  // Nightforge is opened, long after
                    let index = Int.random(in: 0..<2, using: &random)
                    macs[index].doubtsLong()
                    await sync(index, .missed)
                case 3:  // the clock goes wrong
                    world.ahead = Double.random(in: -3 * day..<3 * day, using: &random)
                default:
                    let index = Int.random(in: 0..<2, using: &random), mac = macs[index]
                    guard await sync(index, .start) else { continue }
                    world.pass(Double.random(in: 5..<4000, using: &random))
                    play(index)
                    if Int.random(in: 0..<6, using: &random) == 0 { mac.anew() }
                    if Int.random(in: 0..<5, using: &random) == 0 {  // an update comes before the round is up: the stores send it first, and that may fail
                        world.pass(60)
                        guard await sync(index, .missed) else { continue }
                        mac.update(brings())
                    }
                    if Int.random(in: 0..<5, using: &random) != 0 { await sync(index, .end) }  // else Nightforge isn't there any more
                }
            }
            if epic == false, !world.removals.isEmpty { lost.append("seed \(seed): gogdl deleted \(world.removals)") }
        }
        check(lost.isEmpty, "\(moves) syncs in any order, \(conflicts) of them a conflict: no save is replaced by one that didn't come out of it" + (lost.isEmpty ? "" : ": \(lost.count), \(lost.prefix(5))"))
        check(stuck.isEmpty, "and none is a conflict that isn't one" + (stuck.isEmpty ? "" : ": \(stuck.count), \(stuck.prefix(5))"))
        check(conflicts > 0 && conflicts < moves / 2 && (cutOff > 0 || environment["STEPS"] == "old"), "and most of them aren't a conflict: \(conflicts) of \(moves); \(cutOff) times the disk was full in the middle")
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
        func takes(_ what: String) { usleep(UInt32(((try? JSONDecoder().decode([Double].self, from: Data(contentsOf: file.appendingPathExtension(what))))?.first ?? 0) * 1e6)) }
        // "update 42 … --path <folder>" and "install Fox …": the files beside the cloud's, into the game's folder.
        let deaf = FileManager.default.fileExists(atPath: file.appendingPathExtension("deaf").path)
        if arguments.contains("update") || arguments.contains("--update-only") {
            takes("takes")
            let brings = (try? JSONDecoder().decode([String: [String: String]].self, from: Data(contentsOf: file.appendingPathExtension("update")))) ?? [:]
            for (folder, files) in brings { for (name, text) in files { try? Data(text.utf8).write(to: URL(fileURLWithPath: folder, isDirectory: true).appendingPathComponent(name)) } }
            print("[cli] INFO: Finished installation process in 0 seconds.")
            exit(0)
        }
        takes("line")
        if deaf { exit(1) }
        let result: Legendary.Output?
        if arguments[0] == "gogdl" {
            result = world.gogdl(Array(arguments.dropFirst(4)))  // after --auth-config-path <file>
        } else {
            let config = URL(fileURLWithPath: ProcessInfo.processInfo.environment["LEGENDARY_CONFIG_PATH"] ?? "-", isDirectory: true)
            let installed = (try? Data(contentsOf: config.appendingPathComponent("installed.json"))) ?? Data()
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
            store.fetch = { url, _ in
                guard online.withLock({ $0 }) else { throw URLError(.notConnectedToInternet) }
                if url.path.hasSuffix("/other") {  // each version keeps its saves in the player's own folders
                    return Data(#"{"content": {"Windows": {"cloudStorage": {"enabled": true, "locations": [{"name": "saves", "location": "<?SAVED_GAMES?>/Other"}]}}, "MacOS": {"cloudStorage": {"enabled": true, "locations": [{"name": "saves", "location": "<?APPLICATION_SUPPORT?>/Other"}]}}}}"#.utf8)
                }
                if url.path.hasSuffix("/third") {
                    return Data(#"{"content": {"Windows": {"cloudStorage": {"enabled": true, "locations": [{"name": "saves", "location": "<?SAVED_GAMES?>/Third"}]}}, "MacOS": {"cloudStorage": {"enabled": false, "locations": []}}}}"#.utf8)
                }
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
        let noted = (try? JSONDecoder().decode(CloudSaveRecords.self, from: Data(contentsOf: gog.appendingPathComponent("cloud.json"))))?.games.first { $0.key.hasPrefix("42/saves@") }?.value
        check(!fm.fileExists(atPath: game.path) && noted != nil && noted?.here.isEmpty == true, "GOG: removed with its saves, nothing is known of them any more")

        // An update, with the last round on this Mac alone: that goes up first.
        text("MZ", game.appendingPathComponent("probe.exe"))
        text(#"{"name": "Probe", "buildId": "1", "clientId": "c", "playTasks": [{"isPrimary": true, "path": "probe.exe"}]}"#, game.appendingPathComponent("goggame-42.info"))
        write(["42": GOGInstall(id: "42", path: game, platform: .windows, build: "1", language: "en-US", size: 1)], gog.appendingPathComponent("installed.json"))
        store = opened()
        _ = await store.library()
        _ = await store.syncSaves(probe, upload: false)
        text("42 h, on this Mac alone", save)
        write([game.path: ["Saves/slot1.sav": "as it comes"]], file.appendingPathExtension("update"))
        let updated = await store.update(probe, progress: { _ in }), brought = (try? String(contentsOf: save, encoding: .utf8)) ?? "–"
        let started = await store.syncSaves(probe, upload: false)
        check(updated == .updated && brought == "as it comes" && started == .synced && (try? String(contentsOf: save, encoding: .utf8)) == "42 h, on this Mac alone" && MadeUp(file).gog() == ["saves/slot1.sav": "42 h, on this Mac alone"]
              && inBackups("42 h, on this Mac alone"), "GOG: an update puts a file of its own over a save: the round went up before, comes back and is in Backups: \(updated), \(brought), \(started), \((try? String(contentsOf: save, encoding: .utf8)) ?? "–")")
        store.recordStart(probe)
        text("43 h", save)
        check(await store.syncSaves(probe, upload: true) == .synced && MadeUp(file).gog() == ["saves/slot1.sav": "43 h"], "GOG: and the round after it goes up")

        // The Windows version, then the Mac version: each has its folder, and its own note of what it has in common with the cloud.
        let info = #"{"name": "Other", "buildId": "1", "clientId": "other", "playTasks": [{"isPrimary": true, "path": "probe.exe"}]}"#
        let windows = GOGDL.windowsGamesDir.appendingPathComponent("Other", isDirectory: true), app = GOGDL.macGamesDir.appendingPathComponent("Other.app", isDirectory: true)
        let windowsSave = GOGSaves.windowsUser(in: Engine.prefix).appendingPathComponent("Saved Games/Other/slot1.sav")
        let macSave = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Other/slot1.sav")
        func read(_ url: URL) -> String { (try? String(contentsOf: url, encoding: .utf8)) ?? "–" }
        text(info, windows.appendingPathComponent("goggame-43.info"))
        text("MZ", windows.appendingPathComponent("probe.exe"))
        write(GOGLibrary(games: [GOGGame(id: "43", title: "Other")], loaded: Date()), gog.appendingPathComponent("library.json"))
        write(["43": GOGInstall(id: "43", path: windows, platform: .windows, build: "1", language: "en-US", size: 1)], gog.appendingPathComponent("installed.json"))
        world.clear()
        world.putGOG("saves/slot1.sav", "40 h", at: world.now)
        world.save(to: file)
        store = opened()
        guard let other = await store.library().first(where: { $0.gameID == .gog("43") }) else { return check(false, "GOG: the other game is in the library") }
        online.withLock { $0 = false }
        let unknown = await store.syncSaves(other, upload: true)
        online.withLock { $0 = true }
        _ = await store.syncSaves(other, upload: false)
        text("41 h", windowsSave)
        check(store.missedRound(other), "GOG: a round has begun")
        store = opened()
        _ = await store.library()
        let missed = store.missedRound(other), sent = await store.syncSaves(other, .missed)
        check(missed && sent == .synced && !store.missedRound(other) && MadeUp(file).gog() == ["saves/slot1.sav": "41 h"], "GOG: Nightforge wasn't there when it ended, and is opened again: it goes up: \(sent), \(MadeUp(file).gog())")
        try? await store.uninstall(other)
        text(info, app.appendingPathComponent("Contents/Resources/goggame-43.info"))
        write(["43": GOGInstall(id: "43", path: app, platform: .mac, build: "1", language: "en-US", size: 1)], gog.appendingPathComponent("installed.json"))
        store = opened()
        guard let mac = await store.library().first(where: { $0.gameID == .gog("43") }), mac.platform == .mac else { return check(false, "GOG: the Mac version is in the library") }
        let start = await store.syncSaves(mac, upload: false), came = read(macSave)
        text(came + " + 10 min", macSave)
        let end = await store.syncSaves(mac, upload: true)
        check(start == .synced && came == "41 h" && end == .synced && MadeUp(file).gog() == ["saves/slot1.sav": "41 h + 10 min"] && read(windowsSave) == "41 h",
              "GOG: then the Mac version, whose folder is new: the save comes first: \(start), \(came), \(end), \(MadeUp(file).gog())")
        store = opened()
        _ = await store.library()
        online.withLock { $0 = false }
        let silent = await store.syncSaves(mac, upload: true)
        online.withLock { $0 = true }
        check(unknown == .nothing && silent == .failed, "GOG: no network: nobody asked before, or a save that isn't there yet – but not “no cloud”: \(unknown), \(silent)")

        // GOG keeps no saves of the Mac version, but the Windows version's: asked anew, before its first start.
        let noInfo = #"{"name": "Third", "buildId": "1", "clientId": "third", "playTasks": [{"isPrimary": true, "path": "probe.exe"}]}"#
        let third = GOGDL.windowsGamesDir.appendingPathComponent("Third", isDirectory: true), thirdApp = GOGDL.macGamesDir.appendingPathComponent("Third.app", isDirectory: true)
        text(noInfo, thirdApp.appendingPathComponent("Contents/Resources/goggame-44.info"))
        write(GOGLibrary(games: [GOGGame(id: "44", title: "Third")], loaded: Date()), gog.appendingPathComponent("library.json"))
        write(["44": GOGInstall(id: "44", path: thirdApp, platform: .mac, build: "1", language: "en-US", size: 1)], gog.appendingPathComponent("installed.json"))
        world.clear()
        world.putGOG("saves/slot1.sav", "40 h", at: world.now)
        world.save(to: file)
        store = opened()
        guard let without = await store.library().first(where: { $0.gameID == .gog("44") }) else { return check(false, "GOG: the third game is in the library") }
        let asked = store.hasCloudSaves(without), none = await store.syncSaves(without, upload: false), known = store.hasCloudSaves(without)
        try? await store.uninstall(without)
        text(noInfo, third.appendingPathComponent("goggame-44.info"))
        text("MZ", third.appendingPathComponent("probe.exe"))
        write(["44": GOGInstall(id: "44", path: third, platform: .windows, build: "1", language: "en-US", size: 1)], gog.appendingPathComponent("installed.json"))
        store = opened()
        guard let with = await store.library().first(where: { $0.gameID == .gog("44") }), with.platform == .windows else { return check(false, "GOG: its Windows version is in the library") }
        let new = store.hasCloudSaves(with)
        // As before a start (LibraryModel): not for a game without a cloud.
        if new != false { _ = await store.syncSaves(with, upload: false) }
        let thirdSave = read(GOGSaves.windowsUser(in: Engine.prefix).appendingPathComponent("Saved Games/Third/slot1.sav"))
        check(asked == nil && none == .noCloud && known == false && new == nil && thirdSave == "40 h" && store.hasCloudSaves(with) == true,
              "GOG: no cloud for the Mac version, one for the Windows version: \(String(describing: asked)), \(none), \(String(describing: known)), then \(String(describing: new)), \(thirdSave)")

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
        let ownList = try? Data(contentsOf: Legendary.configDir.appendingPathComponent("installed.json"))
        var epicStore = EpicStore()
        epicStore.online = { false }
        guard let foxGame = await epicStore.library().first(where: { $0.gameID == .epic("Fox") }) else { return check(false, "Epic: the game is in the library") }
        check(await epicStore.syncSaves(foxGame, upload: false) == .synced && (try? String(contentsOf: foxSave, encoding: .utf8)) == "40 h", "Epic, through the store: the save comes, though the game's files are newer")
        check(fm.fileExists(atPath: fox.appendingPathComponent("Fox.exe").path), "Epic: and the game is still there")
        text("41 h", foxSave)
        let up = await epicStore.syncSaves(foxGame, upload: true)
        check(up == .synced && MadeUp(file).epic().last?.files == ["Saves/a.sav": "41 h"], "Epic: the round goes up, the saves alone: \(up), \(MadeUp(file).epic())")
        check((try? Data(contentsOf: Legendary.configDir.appendingPathComponent("installed.json"))) == ownList, "Epic: legendary's own list of games stays as it was")

        // To another drive, saves and all; then a round whose end Nightforge didn't see.
        let drive = fm.homeDirectoryForCurrentUser.appendingPathComponent("Drive/Nightforge Games/Epic Games/Fox", isDirectory: true)
        try? fm.createDirectory(at: drive.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? fm.copyItem(at: fox, to: drive)
        epicStore.recordMove(from: fox, to: drive)
        try? fm.removeItem(at: fox)
        let movedList = ["Fox": ["app_name": "Fox", "install_path": drive.path, "executable": "Fox.exe", "version": "1", "save_path": fox.path]]
        text(String(decoding: (try? JSONSerialization.data(withJSONObject: movedList)) ?? Data(), as: UTF8.self), Legendary.configDir.appendingPathComponent("installed.json"))
        epicStore = EpicStore()
        epicStore.online = { false }
        guard let fox2 = await epicStore.library().first(where: { $0.gameID == .epic("Fox") }) else { return check(false, "Epic: the moved game is in the library") }
        let save2 = drive.appendingPathComponent("Saves/a.sav"), moved = await epicStore.syncSaves(fox2, upload: false)
        text("42 h", save2)
        let open = epicStore.missedRound(fox2), later = await epicStore.syncSaves(fox2, .missed)
        check(moved == .synced && open && later == .synced && !epicStore.missedRound(fox2) && MadeUp(file).epic().last?.files == ["Saves/a.sav": "42 h"],
              "Epic: moved to another drive, and a round nobody saw the end of: it goes up: \(moved), \(later), \(MadeUp(file).epic().last?.files ?? [:])")
        text("Mac", save2)
        let there = MadeUp(file)
        there.putEpic(["Saves/a.sav": "PC"], at: Date().timeIntervalSince1970 + 3600)
        there.save(to: file)
        check(await epicStore.syncSaves(fox2, upload: false) == .conflict && inBackups("Mac") && (try? String(contentsOf: save2, encoding: .utf8)) == "Mac", "Epic: changed on both sides, nothing moves, and this Mac's is in Backups")
        check(!MadeUp.list(Engine.supportDir.appendingPathComponent("Backups")).contains { $0.name.hasSuffix("Fox.exe") }, "Epic: only the saves are copied there")

        // An update, with the last round on this Mac alone: that goes up first.
        text("PC", save2)
        _ = await epicStore.syncSaves(fox2, upload: false)
        epicStore.recordStart(fox2)
        text("PC + 1 h, on this Mac alone", save2)
        text(#"{"Windows": [{"app_name": "Fox", "build_version": "2"}]}"#, Legendary.configDir.appendingPathComponent("assets.json"))
        write([drive.path: ["Saves/a.sav": "as it comes"]], file.appendingPathExtension("update"))
        let epicUpdate = await epicStore.update(fox2, progress: { _ in }), epicBrought = read(save2), epicStart = await epicStore.syncSaves(fox2, upload: false)
        check(epicUpdate == .updated && epicBrought == "as it comes" && epicStart == .synced && read(save2) == "PC + 1 h, on this Mac alone" && MadeUp(file).epic().last?.files == ["Saves/a.sav": "PC + 1 h, on this Mac alone"] && inBackups("PC + 1 h, on this Mac alone"),
              "Epic: an update puts a file of its own over a save: the round went up before, comes back and is in Backups: \(epicUpdate), \(epicBrought), \(epicStart), \(read(save2))")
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
