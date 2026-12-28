// Anti-cheat and launchers by file name (FileDetection, package 4b of docs/ENTWURF-SMARTER-START.md): the rule file from
// FileDetectionRuleSets as the app reads it, the part of the syntax it accepts, its bounds, broken and newer files, game folders
// made of names only (no real game files) for each effect, and the lists going first: tests/FileDetectionTest/run.sh
import Foundation

@main
struct FileDetectionTest {
    nonisolated(unsafe) static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("nightforge-file-detection-test-\(UUID().uuidString)", isDirectory: true)

    /// A game folder of empty files (and empty folders, for names that end in "/"), by their paths inside it.
    static func folder(_ name: String, _ paths: [String]) throws -> URL {
        let dir = root.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for path in paths {
            let item = dir.appendingPathComponent(path)
            if path.hasSuffix("/") {
                try FileManager.default.createDirectory(at: item, withIntermediateDirectories: true)
            } else {
                try FileManager.default.createDirectory(at: item.deletingLastPathComponent(), withIntermediateDirectories: true)
                try Data().write(to: item)
            }
        }
        return dir
    }

    static func profile(_ json: String) -> GameProfile? { try? JSONDecoder().decode(GameProfile.self, from: Data(json.utf8)) }

    static func document(_ antiCheat: String, _ launcher: String = #"[{"name": "Some", "patterns": ["(?:^|/)some\\.exe$"]}]"#,
                         format: Int = 1) -> Data {
        Data(#"{"formatVersion": \#(format), "antiCheat": \#(antiCheat), "launcher": \#(launcher)}"#.utf8)
    }

    static func main() async throws {
        TestDefaults.useWorkFolder()
        defer { try? FileManager.default.removeItem(at: root) }

        // MARK: The repository's file, as the app reads it
        let file = URL(fileURLWithPath: "profiles/file-detection.json")
        guard let detection = FileDetection.load(file) else {
            print("✗ profiles/file-detection.json isn't read")
            exit(1)
        }
        let antiCheatRules = detection.rules.filter { $0.section == .antiCheat }
        let launcherRules = detection.rules.filter { $0.section == .launcher }
        check(antiCheatRules.count == 22 && Set(antiCheatRules.map(\.name)).count == 16, "16 anti-cheat systems, 22 rules: \(antiCheatRules.count)")
        check(launcherRules.count == 11 && Set(launcherRules.map(\.name)).count == 10, "10 launchers, 11 rules: \(launcherRules.count)")
        check(detection.commit == "243cf741921d2c8fd6b844f83831edf4692cf788", "the upstream commit: \(detection.commit ?? "–")")
        check(detection.rules.allSatisfy { !$0.needle.isEmpty }, "every rule has a text to look for first")
        let tabled = Set(AntiCheatSystem.table.map(\.id))
        check(Set(antiCheatRules.map(\.name)).isSubset(of: tabled), "every anti-cheat of the file has its effect set: "
              + "\(Set(antiCheatRules.map(\.name)).subtracting(tabled).sorted())")
        let licence = (try? String(contentsOf: URL(fileURLWithPath: "profiles/LICENSE-filedetectionrulesets"), encoding: .utf8)) ?? ""
        check(licence.contains("MIT License") && licence.contains("Copyright (c) 2021 SteamDB") && licence.contains(detection.commit ?? "?"),
              "the MIT licence beside it, with the commit")

        // MARK: The accepted part of the syntax
        for good in ["(?:^|/)BEService(?:_x64)?\\.exe$", "\\.xem$", "^(?:GameCenter)?_chromeresources", "(?:^|/)Punkbuster(?:$|/)",
                     "(?:^|/)(?:EasyAntiCheat(?:_x64)?|eac_server64)\\.dll$", "Adobe AIR", "a\\-b\\_c"] {
            check(FileDetection.check(good) != nil, "accepted: \(good)")
        }
        check(FileDetection.check("(?:^|/)BEService(?:_x64)?\\.exe$")! == (4, "beservice"), "ways and the text to look for")
        check(FileDetection.check("(?:^|/)(?:EasyAntiCheat(?:_x64)?|eac_server64)\\.dll$")! == (6, ".dll"), "… with a choice inside")
        let catastrophic = ["(a+)+$", "(?:a+)+b", "(?:a|aa)*c", "a*", "a+", "a{2,}", "a{2}", ".", ".*", "[a-z]", "(a)", "(?=a)", "(?!a)",
                            "(?<=a)b", "\\w", "\\d", "\\b", "\\1", "a??", "(?:a)?+", "(?:a", "a)", "", "ä", "a;b",
                            String(repeating: "a", count: 201), "(?:(?:(?:(?:(?:a)))))",
                            String(repeating: "(?:a|b)", count: 7), String(repeating: "(?:a)?", count: 7), String(repeating: "a?", count: 7)]
        for bad in catastrophic { check(FileDetection.check(bad) == nil, "refused: \(bad)") }
        check(FileDetection.check(String(repeating: "(?:a|b)", count: 6)) != nil && FileDetection.check(String(repeating: "a?", count: 6)) != nil,
              "64 ways are still fine")

        // MARK: Broken or newer files: none of it counts
        check(FileDetection.parse(document(#"[{"name": "Guard", "patterns": ["(?:^|/)guard\\.sys$"]}]"#)) != nil, "a small file of its own")
        check(FileDetection.parse(document(#"[{"name": "Guard", "patterns": ["(?:^|/)guard\\.sys$"]}]"#, format: 2)) == nil, "a newer format")
        check(FileDetection.parse(document(#"[{"name": "Guard", "patterns": ["(a+)+$"]}]"#)) == nil, "one bad pattern: nothing")
        check(FileDetection.parse(document(#"[{"name": "Guard", "patterns": ["x"]}, {"name": "Guard", "patterns": ["y"]}]"#)) == nil, "a name twice")
        check(FileDetection.parse(document(#"[{"name": "Gu ard", "patterns": ["x"]}]"#)) == nil, "a name with a space")
        check(FileDetection.parse(document(#"[{"name": "Guard", "patterns": []}]"#)) == nil, "a name without a pattern")
        check(FileDetection.parse(document("[]", "[]")) == nil, "no rules at all")
        check(FileDetection.parse(Data("{\"formatVersion\": 1, \"antiCheat\": [".utf8)) == nil, "cut off")
        check(FileDetection.parse(Data("[1, 2]".utf8)) == nil, "not the shape")
        let many = (0..<201).map { #"{"name": "G\#($0)", "patterns": ["x\#($0)"]}"# }.joined(separator: ",")
        check(FileDetection.parse(document("[" + many + "]")) == nil, "too many rules")
        var big = document(#"[{"name": "Guard", "patterns": ["x"]}]"#)
        big.append(Data(repeating: 0x20, count: FileDetection.maxFileSize))
        check(FileDetection.parse(big) == nil, "too big")
        check(FileDetection.load(root.appendingPathComponent("missing.json")) == nil, "not there")

        // MARK: Bounds of a look
        check(detection.find(in: ["eac/" + String(repeating: "x", count: 400) + "/beservice.exe"]).antiCheat.isEmpty, "a path too long isn't asked")
        let paths = (0..<5000).map { "folder\($0)/file\($0).dat" } + ["battleye/beservice_x64.exe"]
        let late = detection.find(in: paths, budget: 0)
        check(!late.complete && late.antiCheat.isEmpty, "its time ran out: the look ends early and says so")
        let started = Date()
        let whole = detection.find(in: paths + (0..<45_000).map { "a/b/c/name\($0).dll" })
        check(whole.complete && whole.antiCheat == ["BattlEye"], "50 000 paths, all asked: \(whole.antiCheat)")
        print("  50 000 paths in \(Int(Date().timeIntervalSince(started) * 1000)) ms")

        // MARK: Game folders by effect (names only)
        func analyze(_ name: String, _ paths: [String], with rules: FileDetection? = detection) throws -> GameAnalysis {
            GameAnalysis.analyze(installDir: try folder(name, paths), launchExecutable: nil, detection: rules)
        }
        // Stops: kernel drivers, by the file's rules only.
        let ace = try analyze("ace", ["Game.exe", "Win64/AntiCheatExpert/", "Win64/BlackCall64.aes", "Randgrid.sys"])
        check(ace.antiCheat == ["Anti-Cheat Expert", "Nexon Game Security", "Ricochet"], "stopping systems, in the table's order: \(ace.antiCheat)")
        check(ace.antiCheat.allSatisfy { AntiCheatSystem.effect(ofName: $0) == .stops } && ace.antiCheatOnline == nil, "… each one stops")
        check(WayRules.locked(ace, profile: nil, blocked: false), "… and fixes the way")
        check(try analyze("ace-without", ["Game.exe", "Win64/AntiCheatExpert/"], with: nil).antiCheat.isEmpty,
              "without the rule file, only Nightforge's own names count")
        check(GameAnalysis.hasAntiCheatFiles(in: root.appendingPathComponent("ace"), detection: detection)
              && !GameAnalysis.hasAntiCheatFiles(in: root.appendingPathComponent("ace"), detection: nil), "the look before a start, likewise")
        // Stops a game without single player: Easy Anti-Cheat, BattlEye (deep, by the rule; the folder by Nightforge's name).
        let eac = try analyze("eac", ["Game.exe", "EasyAntiCheat/EasyAntiCheat_EOS_Setup.exe", "Binaries/Win64/BEService_x64.exe"])
        check(eac.antiCheat == ["Easy Anti-Cheat", "BattlEye"], "Easy Anti-Cheat and BattlEye: \(eac.antiCheat)")
        check(eac.antiCheat.allSatisfy { AntiCheatSystem.effect(ofName: $0) == .stopsOnlineOnlyGames }, "… which stop games without single player")
        // Only online: PunkBuster is said, the way stays free.
        let pb = try analyze("pb", ["Game.exe", "pb/PnkBstrA.exe", "PunkBuster/"])
        check(pb.antiCheat.isEmpty && pb.antiCheatOnline == ["PunkBuster"] && pb.antiCheatUnknown == nil, "PunkBuster: online only")
        check(!WayRules.locked(pb, profile: nil, blocked: false) && !GameAnalysis.hasAntiCheatFiles(in: root.appendingPathComponent("pb"), detection: detection),
              "… its way isn't fixed, nothing of the start changes")
        check(pb.kind.antiCheat == false, "… and its sort keeps no anti-cheat")
        // Not decided: only the problem report names it.
        let equ8 = try analyze("equ8", ["Game.exe", "equ8_conf.json", "NEP2.dll"])
        check(equ8.antiCheat.isEmpty && equ8.antiCheatOnline == nil && equ8.antiCheatUnknown == ["EQU8", "NetEase Yidun"],
              "EQU8 and Yidun: not set yet (\(equ8.antiCheatUnknown ?? []))")
        let newer = FileDetection.parse(document(#"[{"name": "New_Guard", "patterns": ["(?:^|/)newguard\\.sys$"]}]"#))
        let fresh = try analyze("newguard", ["Game.exe", "bin/NewGuard.sys"], with: newer)
        check(fresh.antiCheat.isEmpty && fresh.antiCheatUnknown == ["New Guard"], "a system the table doesn't know yet: only named")
        check(AntiCheatWay.fileBlock(antiCheat: fresh.antiCheat, listsKnow: false, onlineOnlyGame: true, startsWithout: false) == nil,
              "… and never blocks")
        // Harmless: a VAC game stays unmarked (Counter-Strike 2 is blocked by its app ID in the list, not here).
        let vac = try analyze("vac", ["game/bin/win64/cs2.exe", "game/csgo/pak01_dir.vpk", "game/bin/win64/steam_api64.dll", "game/csgo/cfg/"])
        check(vac.antiCheat.isEmpty && vac.antiCheatOnline == nil && vac.antiCheatUnknown == nil && vac.launcher == nil, "a VAC game: nothing")
        check(AntiCheatSystem.effect(ofName: "VAC") == .harmless, "VAC is harmless")
        check(AntiCheatWay.fileBlock(antiCheat: vac.antiCheat, listsKnow: false, onlineOnlyGame: true, startsWithout: false) == nil, "… no block")
        check(try analyze("near", ["Game.exe", "pbsvc.txt", "BEService.exe.bak", "readme_xem.txt"]).antiCheat.isEmpty, "near names say nothing")

        // MARK: Launchers: the rule file's first, Nightforge's own after
        for (paths, name) in [(["EAappInstaller.exe"], "EA app"), (["launcher/dowser.exe"], "Paradox Launcher"),
                              (["wgc/wgcs_api.exe"], "Wargaming Game Center"), (["GlyphClient.cfg"], "Glyph"),
                              (["MarbleStation/MarbleStation.exe"], "Netmarble Launcher"), (["Support/UplayInstaller.exe"], "Ubisoft Connect"),
                              (["bin/upc_r1_loader.dll"], "Ubisoft Connect"), (["Rockstar-Games-Launcher.exe"], "Rockstar Games Launcher"),
                              (["gaijin_downloader.exe"], "Gaijin Launcher"), (["nxsteam.exe"], "Nexon Launcher")] {
            let found = try analyze("launcher-\(name)-\(paths[0].count)", ["Game.exe"] + paths)
            check(found.launcher == name, "\(paths[0]): \(name), not \(found.launcher ?? "nothing")")
        }
        check(try analyze("glyph-deep", ["Game.exe", "data/GlyphClient.cfg"]).launcher == nil, "Glyph only at the top, as its rule says")
        check(FileDetection.launcherName("New_Store") == "New Store", "a launcher the names don't know: by its rule's name")
        // Far Cry 3's tree from GameAnalysisTest (names only), with a PunkBuster folder as older Ubisoft games may have one:
        // Ubisoft Connect, PunkBuster said, the way stays free for R3 and the ladder.
        let farCry3 = try analyze("farcry3", ["bin/FarCry3.exe", "bin/FarCry3_d3d11.exe", "bin/upc_r1_loader.dll",
                                              "UbisoftConnectInstaller.exe", "pb/pbsv.dll"])
        check(farCry3.launcher == "Ubisoft Connect" && farCry3.antiCheatOnline == ["PunkBuster"] && !WayRules.locked(farCry3, profile: nil, blocked: false),
              "Far Cry 3 with PunkBuster: Ubisoft Connect, PunkBuster said, its way free")

        // MARK: The lists first
        let listBlock = AntiCheatBlock(antiCheat: ["BattlEye"], geforceNow: nil)
        check(AntiCheatWay.listsKnow(listBlock: listBlock, profile: nil, listed: false), "a block of the lists")
        check(AntiCheatWay.listsKnow(listBlock: nil, profile: profile(#"{"antiCheat": []}"#), listed: false), "a Mac profile: it runs after all")
        check(AntiCheatWay.listsKnow(listBlock: nil, profile: profile(#"{"antiCheatOnline": ["Easy Anti-Cheat"]}"#), listed: false), "online only in a profile")
        check(AntiCheatWay.listsKnow(listBlock: nil, profile: profile(#"{"ownAntiCheat": true}"#), listed: false), "a protection of its own")
        check(AntiCheatWay.listsKnow(listBlock: nil, profile: profile(#"{"notYet": "Soon."}"#), listed: false), "not yet")
        check(AntiCheatWay.listsKnow(listBlock: nil, profile: nil, listed: true), "AreWeAntiCheatYet lists it (as running)")
        check(AntiCheatWay.listsKnow(listBlock: nil, profile: nil, listed: nil), "a list from before the index can't say: no block")
        check(!AntiCheatWay.listsKnow(listBlock: nil, profile: profile(#"{"graphics": "dxmt"}"#), listed: false), "a fix alone says nothing of it")

        let stops = AntiCheatWay.fileBlock(antiCheat: ace.antiCheat, listsKnow: false, onlineOnlyGame: false, startsWithout: false)
        check(stops?.antiCheat == ace.antiCheat && stops?.onlineOnly == false && stops?.fromFiles == true && stops?.geforceNow == nil,
              "a stopping system: blocked, single player or not")
        check(AntiCheatWay.fileBlock(antiCheat: ace.antiCheat, listsKnow: true, onlineOnlyGame: true, startsWithout: false) == nil, "… unless a list knows it")
        check(AntiCheatWay.fileBlock(antiCheat: ace.antiCheat, listsKnow: false, onlineOnlyGame: true, startsWithout: true) == nil,
              "… or Steam starts it without its anti-cheat")
        check(AntiCheatWay.fileBlock(antiCheat: eac.antiCheat, listsKnow: false, onlineOnlyGame: false, startsWithout: false) == nil,
              "Easy Anti-Cheat with single player: said, not blocked")
        let online = AntiCheatWay.fileBlock(antiCheat: eac.antiCheat, listsKnow: false, onlineOnlyGame: true, startsWithout: false)
        check(online?.onlineOnly == true && online?.fromFiles == true, "… without single player: blocked")
        check(AntiCheatWay.fileBlock(antiCheat: ["Easy Anti-Cheat", "XIGNCODE3"], listsKnow: false, onlineOnlyGame: false, startsWithout: false)?
              .onlineOnly == false, "one stopping system among others: a full block")
        check(AntiCheatWay.fileBlock(antiCheat: [], listsKnow: false, onlineOnlyGame: true, startsWithout: false) == nil, "PunkBuster alone: no block")

        // A game its files block: "Doesn't run on a Mac", the reason the lists' blocks give.
        var game = Game(appID: 999_001, name: "Guarded", bottle: Bottle(name: "Nightforge", url: root, isBuiltIn: true), steamRoot: root,
                        steamExeWindowsPath: "", installDir: try folder("guarded", ["Game.exe", "Randgrid.sys"]), sizeOnDisk: 1)
        game.install = .installed
        game.antiCheatBlock = stops
        let rated = Compatibility.of(game, profile: nil, analysis: ace)
        check(rated.level == .no && rated.note == L10n.t("Its anti-cheat needs Windows itself."), "rated like the lists' blocks: \(rated.level)")
        check(Compatibility.of({ var g = game; g.antiCheatBlock = nil; return g }(), profile: nil, analysis: pb).note
              == L10n.t("Online play with %@ doesn't work on a Mac.", "PunkBuster"), "PunkBuster: said on the page, the game starts")

        // MARK: The list's index of AreWeAntiCheatYet's games
        func list(_ extra: String) throws -> URL {
            let url = root.appendingPathComponent("profiles-\(UUID().uuidString).json")
            try Data(#"{"formatVersion": 1, "generated": "2026-12-13T00:00:00Z", "games": {"10": {"name": "x"}}\#(extra)}"#.utf8).write(to: url)
            return url
        }
        let indexed = ProfileStore(bundledURL: try list(#", "antiCheatListed": ["2767030", "epic.fn"]"#), remoteURL: nil, keys: [], appWayRules: nil)
        check(await indexed.antiCheatListed(steamAppID: 2_767_030, epicNamespace: nil) == true, "listed by its Steam app ID")
        check(await indexed.antiCheatListed(steamAppID: nil, epicNamespace: "fn") == true, "… or its Epic namespace")
        check(await indexed.antiCheatListed(steamAppID: 1, epicNamespace: "other") == false, "not listed")
        let older = ProfileStore(bundledURL: try list(""), remoteURL: nil, keys: [], appWayRules: nil)
        check(await older.antiCheatListed(steamAppID: 2_767_030, epicNamespace: nil) == nil, "a list from before the index can't say")
        check(ProfileStore.decodeAntiCheatListed(Data(#"{"formatVersion": 2, "games": {}, "antiCheatListed": ["1"]}"#.utf8)) == nil,
              "a newer list isn't read")

        // MARK: The list brings the rules (`fileDetection`): the list's, else the app's own, else Nightforge's names
        let guardRules = #"{"formatVersion": 1, "antiCheat": [{"name": "Listed_Guard", "patterns": ["(?:^|/)listedguard\\.sys$"]}], "#
            + #""launcher": [{"name": "Some", "patterns": ["(?:^|/)some\\.exe$"]}]}"#
        func listWith(_ field: String?) throws -> URL {
            try list(field.map { #", "fileDetection": "# + $0 } ?? "")
        }
        func rulesOf(_ field: String?) async throws -> FileDetection? {
            await ProfileStore(bundledURL: try listWith(field), remoteURL: nil, keys: [], appWayRules: nil, appFileDetection: detection).fileDetection()
        }
        let fromList = try await rulesOf(guardRules)
        check(fromList?.origin == .list && fromList?.find(in: ["x/listedguard.sys"]).antiCheat == ["Listed_Guard"], "a list with good rules: its rules")
        check(fromList?.find(in: ["battleye/beservice.exe"]).antiCheat.isEmpty == true, "… and not the app's")
        check(FileDetection.sourceNote(fromList) == "File detection: rules from the profile list (2)", "its log line: \(FileDetection.sourceNote(fromList))")
        let own = try await rulesOf(nil)
        check(own?.origin == .builtIn && own?.commit == detection.commit, "a list without the field: the app's own")
        check(FileDetection.sourceNote(own).hasPrefix("File detection: rules built in ("), "its log line: \(FileDetection.sourceNote(own))")
        check(FileDetection.sourceNote(nil) == "File detection: no rule file, own names only", "no file at all")
        for (what, field) in [("a bad pattern", guardRules.replacingOccurrences(of: "(?:^|/)listedguard", with: "(a+)+")),
                              ("a newer format", guardRules.replacingOccurrences(of: #""formatVersion": 1"#, with: #""formatVersion": 2"#)),
                              ("not an object", "[1, 2]"), ("a string", #""rules""#), ("empty", "{}"),
                              ("too many rules", #"{"formatVersion": 1, "antiCheat": [\#(many)], "launcher": [{"name": "Some", "patterns": ["x"]}]}"#),
                              ("too big", String(guardRules.dropLast()) + #", "pad": ""# + String(repeating: "x", count: FileDetection.maxFileSize) + #""}"#)] {
            let used = try await rulesOf(field)
            check(used?.origin == .builtIn && used?.commit == detection.commit, "\(what) in the list: the app's own file counts")
        }
        let nothing = await ProfileStore(bundledURL: try listWith(#"{"formatVersion": 2}"#), remoteURL: nil, keys: [], appWayRules: nil,
                                         appFileDetection: nil).fileDetection()
        check(nothing == nil, "no good rules anywhere: nil, GameAnalysis has its own names")
        check(FileDetection.inProfileList(Data(#"{"formatVersion": 1, "games": {}}"#.utf8)) == nil, "no field: nil")
        check(FileDetection.current?.commit == detection.commit || FileDetection.current == nil, "a test store doesn't touch what's in use")

        // MARK: The newer rules count (FileDetection.pick, as WayRules.pick): by when their upstream commit was made
        check(detection.commitDate == ISO8601DateFormatter().date(from: "2026-04-01T22:58:29Z"),
              "the app's file says when its commit was made (git's %cI, with its offset)")
        func dated(_ commit: String, _ date: String?) -> String {
            let source = #""source": {"commit": "\#(commit)""# + (date.map { #", "commitDate": "\#($0)""# } ?? "") + "}, "
            return guardRules.replacingOccurrences(of: #"{"formatVersion": 1, "#, with: #"{"formatVersion": 1, \#(source)"#)
        }
        let olderList = try await rulesOf(dated(String(repeating: "1", count: 40), "2025-06-01T12:00:00+02:00"))
        check(olderList?.origin == .builtIn && olderList?.commit == detection.commit, "an older list than the app's copy: the app's rules")
        let listedOlder = FileDetection.inProfileList(Data(#"{"formatVersion": 1, "games": {}, "fileDetection": \#(dated(String(repeating: "1", count: 40), "2025-06-01T12:00:00+02:00"))}"#.utf8))
        check(listedOlder?.origin == .list && FileDetection.pick(list: listedOlder, app: detection)?.origin == .builtIn, "…as pick has it")
        check(FileDetection.sourceNote(detection, listed: listedOlder) == "File detection: rules built in (33), newer than the profile list's",
              "…and the log says why: \(FileDetection.sourceNote(detection, listed: listedOlder))")
        let newerList = try await rulesOf(dated(String(repeating: "2", count: 40), "2026-11-30T09:00:00Z"))
        check(newerList?.origin == .list && newerList?.commit == String(repeating: "2", count: 40), "a newer list: its rules")
        let sameCommit = try await rulesOf(dated(detection.commit ?? "", "2026-04-02T00:58:29+02:00"))
        check(sameCommit?.origin == .list, "the same commit: the list's")
        let sameTime = try await rulesOf(dated(String(repeating: "3", count: 40), "2026-04-01T22:58:29Z"))
        check(sameTime?.origin == .list, "another commit of the same time (another offset): the list's")
        let undated = try await rulesOf(dated(String(repeating: "4", count: 40), nil))
        check(undated?.origin == .list, "a list that doesn't say when: the list's, as before")
        let unreadable = try await rulesOf(dated(String(repeating: "5", count: 40), "yesterday"))
        check(unreadable?.origin == .list, "a date that can't be read: the list's")
        let numbered = try await rulesOf(guardRules.replacingOccurrences(of: #"{"formatVersion": 1, "#,
                                                                         with: #"{"formatVersion": 1, "source": {"commit": "6666666666666666666666666666666666666666", "commitDate": 20260402}, "#))
        check(numbered?.origin == .list && numbered?.commitDate == nil, "a date that isn't text: the list's rules still count, undated")
        let appUndated = FileDetection.parse(Data(guardRules.utf8))
        check(appUndated?.commitDate == nil && FileDetection.pick(list: listedOlder, app: appUndated)?.origin == .list,
              "an app copy that doesn't say when: the list's")
        check(FileDetection.pick(list: nil, app: detection)?.origin == .builtIn && FileDetection.pick(list: listedOlder, app: nil)?.origin == .list
              && FileDetection.pick(list: nil, app: nil) == nil, "one alone serves; neither: nil")

        print(failures == 0 ? "✓ FileDetection" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}
