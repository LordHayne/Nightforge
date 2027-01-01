// GOG's and Epic's cloud and the programs that speak to them, made up in memory: what gogdl 1.4.0 (`save-sync`) and
// legendary 0.21.1 (`sync-saves`, `list-saves`) do with the arguments Nightforge gives them, their failures included. Written
// from what the programs themselves showed against tests/CloudSyncTest/stores.py; `probe.sh` runs the same cases with them.
import CryptoKit
import Foundation

/// Where a series runs: the made-up programs here, or the real ones against the server on 127.0.0.1.
protocol World: AnyObject, Sendable {
    /// The store's clock, which is right.
    var now: Double { get }
    /// How far this Mac's clock is ahead: gogdl's own time of a sync comes from it.
    var ahead: Double { get set }
    /// `seconds` pass (made up: at once).
    func pass(_ seconds: Double)
    func clear()
    var online: Bool { get set }
    /// The store turns requests down after `after` good ones ("500"), or the line goes ("cut"); "part": Epic turns one part of a
    /// state down and takes the rest. nil: all is well.
    func fail(_ method: String?, after: Int, how: String)
    /// After so many good ones, so many of GOG's lists say that nothing is there (404), though there is.
    func lie(after: Int, times: Int)
    func gogdl(_ arguments: [String]) -> Legendary.Output?
    func legendary(_ arguments: [String], folder: URL) -> Legendary.Output?
    /// A save from another computer.
    func putGOG(_ name: String, _ text: String, at: Double)
    func removeGOG(_ name: String)
    /// "saves/slot1.sav" → what is in it.
    func gog() -> [String: String]
    /// Epic's save state from another computer, whole.
    func putEpic(_ files: [String: String], at: Double)
    /// The states by name, the one uploaded last at the end.
    func epic() -> [(name: String, files: [String: String])]
    /// Epic's include and exclude lists for the game.
    var filter: SaveFilter { get set }
}

final class MadeUp: World, @unchecked Sendable {
    struct File { var data: Data; var modified: Double }
    var now = 1_800_000_000.0
    var ahead = 0.0
    var online = true
    var filter = SaveFilter()
    var clouds: [String: File] = [:]
    var states: [(name: String, files: [String: Data])] = []
    /// States Epic took without all of their parts.
    var halves: Set<String> = []
    private var lies = (after: 0, times: 0)
    /// What happens elsewhere right before a program asks the store, for a test that wants to be there.
    var between: (() -> Void)?
    var removals: [String] = []
    private var failure: (method: String, after: Int, how: String)?

    func pass(_ seconds: Double) { now += seconds }
    func clear() {
        (clouds, states, online, failure, filter, removals, between, ahead) = ([:], [], true, nil, SaveFilter(), [], nil, 0)
        (halves, lies) = ([], (0, 0))
    }
    func lie(after: Int, times: Int) { lies = (after, times) }
    func fail(_ method: String?, after: Int, how: String) { failure = method.map { ($0, after, how) } }
    func putGOG(_ name: String, _ text: String, at: Double) { clouds[name] = File(data: Data(text.utf8), modified: at) }
    func removeGOG(_ name: String) { clouds[name] = nil }
    func gog() -> [String: String] { clouds.mapValues { String(decoding: $0.data, as: UTF8.self) } }
    func putEpic(_ files: [String: String], at: Double) {
        states.append((EpicSaves.name(of: Date(timeIntervalSince1970: at)), files.mapValues { Data($0.utf8) }))
    }
    func epic() -> [(name: String, files: [String: String])] { states.map { ($0.name, $0.files.mapValues { String(decoding: $0, as: UTF8.self) }) } }

    private func fails(_ method: String) -> String? {
        guard let at = failure, at.method == method else { return nil }
        if at.after > 0 {
            failure?.after -= 1
            return nil
        }
        return at.how
    }

    static func hash(_ data: Data) -> String {
        data.isEmpty ? GOGSaves.gone : Insecure.MD5.hash(data: data + Data("packed".utf8)).map { String(format: "%02x", $0) }.joined()
    }

    static func iso(_ time: Double) -> String {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.timeZone = TimeZone(identifier: "UTC")
        format.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return format.string(from: Date(timeIntervalSince1970: time.rounded(.down))) + String(format: "%.6f", time - time.rounded(.down)).dropFirst() + "+00:00"
    }

    /// The files below a folder as a program that isn't written in Swift sees them, byte for byte.
    static func list(_ folder: URL) -> [(name: String, data: Data, time: Double)] {
        ExactCopy.names(in: folder).map { String(decoding: $0, as: UTF8.self) }.sorted().map { name in
            var info = stat()
            stat(folder.path + "/" + name, &info)
            return (name, FileManager.default.contents(atPath: folder.path + "/" + name) ?? Data(), Double(info.st_mtimespec.tv_sec) + Double(info.st_mtimespec.tv_nsec) / 1e9)
        }
    }

    static func write(_ data: Data, _ name: String, in folder: URL, at time: Double) {
        let path = folder.path + "/" + name
        try? FileManager.default.createDirectory(atPath: (path as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
        let file = open(path, O_CREAT | O_WRONLY | O_TRUNC, 0o644)
        _ = data.withUnsafeBytes { Foundation.write(file, $0.baseAddress, $0.count) }
        close(file)
        try? ExactCopy.stamp(path, Date(timeIntervalSince1970: time))
    }

    func gogdl(_ arguments: [String]) -> Legendary.Output? {
        func value(_ name: String) -> String { arguments.firstIndex(of: name).map { arguments[$0 + 1] } ?? "" }
        let folder = URL(fileURLWithPath: arguments[1], isDirectory: true), location = value("--name"), last = Double(value("--ts")) ?? 0
        var log = "", ended = false
        func say(_ level: String, _ text: String) { log += "[SAVES] \(level): \(text)\n" }
        func end(_ status: Int32 = 0, _ time: Double? = nil) -> Legendary.Output {
            Legendary.Output(status: status, output: Data((status == 0 ? "\(time ?? now + ahead)" : "").utf8), log: log)
        }
        guard online else { return end(1) }
        between?()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let local = Self.list(folder)
        var clouds = clouds
        if lies.after > 0 { lies.after -= 1 } else if lies.times > 0 {
            lies.times -= 1
            clouds = [:]
        }
        say("INFO", "Local files: \(local.count)")
        if !clouds.isEmpty {
            say("INFO", "Files in cloud: \(clouds.count)")
            let quoted = { (text: String) in text.contains("'") ? "\"\(text)\"" : "'\(text)'" }
            if arguments.contains("--debug") {
                say("DEBUG", "Files: [" + clouds.sorted { $0.key < $1.key }.map {
                    "{'bytes': \($0.value.data.count), 'last_modified': '\(Self.iso($0.value.modified))', 'hash': '\(Self.hash($0.value.data))', 'name': \(quoted($0.key)), 'content_type': None}"
                }.joined(separator: ", ") + "]")
            }
        }
        let cloud = clouds.filter { $0.key.hasPrefix(location) }.map { full, file -> (name: String, full: String, file: File) in
            (full.range(of: location + "/").map { full.replacingCharacters(in: $0, with: "") } ?? full, full, file)
        }
        func upload(_ files: [(name: String, data: Data, time: Double)]) {
            for file in files where !ended {
                switch fails("PUT") {
                case "cut"?: ended = true
                case .some: say("ERROR", "There was an error uploading a file")
                case nil: self.clouds[location + "/" + file.name] = File(data: file.data, modified: now)
                }
            }
        }
        func download(_ files: [(name: String, full: String, file: File)]) {
            for file in files where !ended {
                guard file.full == location + "/" + file.name else {  // asked for in this folder, where it isn't
                    say("ERROR", "Downloading file failed")
                    continue
                }
                switch fails("GET") {
                case "cut"?: ended = true
                case .some: say("ERROR", "Downloading file failed")
                case nil: Self.write(file.file.data, file.name, in: folder, at: file.file.modified)
                }
            }
        }
        let there = cloud.filter { !$0.file.data.isEmpty }
        if !local.isEmpty, cloud.isEmpty {
            say("INFO", "No files in cloud, uploading")
            upload(local)
            return end(ended ? 1 : 0)
        }
        if local.isEmpty, !cloud.isEmpty {
            say("INFO", "No files locally, downloading")
            download(there)
            return end(ended ? 1 : 0)
        }
        // By bytes, as Python compares.
        func same(_ a: String, _ b: String) -> Bool { Array(a.utf8) == Array(b.utf8) }
        let newHere = local.filter { $0.time > last }, newThere = there.filter { $0.file.modified > last }
        if !newHere.isEmpty, !newThere.isEmpty {
            say("WARNING", "Files in conflict force downloading or uploading of files")
        } else if !newHere.isEmpty {
            guard !arguments.contains("--skip-upload") else {
                say("WARNING", "Refused to download files, newer files locally")
                return end(0, last)
            }
            upload(newHere)
            for file in there where !ended && !local.contains(where: { same($0.name, file.name) }) {
                say("INFO", "DELETING IN CLOUD \(file.name)")
                removals.append(file.full)
                self.clouds[location + "/" + file.name] = nil
            }
        } else if !newThere.isEmpty {
            guard !arguments.contains("--skip-download") else {
                say("WARNING", "Refused to upload files, newer files in the cloud")
                return end(0, last)
            }
            download(newThere)
            for file in local where !ended && !cloud.contains(where: { same($0.name, file.name) }) {
                say("INFO", "DELETING LOCALLY \(file.name)")
                unlink(folder.path + "/" + file.name)
            }
        } else {
            say("INFO", "Nothing to do")
        }
        return end(ended ? 1 : 0)
    }

    func legendary(_ arguments: [String], folder: URL) -> Legendary.Output? {
        guard online else { return Legendary.Output(status: 1, output: Data(), log: "[cli] ERROR: Login failed! Cannot continue with download process.\n") }
        if arguments[0] == "list-saves" {
            let list = states.isEmpty ? "" : "- Probe Game (\"\(arguments[1])\")\n" + states.map { " + \($0.name)\n" }.sorted().joined()
            return Legendary.Output(status: 0, output: Data("Save games:\n\(list)".utf8), log: "[cli] INFO: Getting list of saves...\n")
        }
        var log = "[cli] INFO: Got \(states.isEmpty ? 0 : 1) remote save game(s)\n"
        func end(_ status: Int32 = 0) -> Legendary.Output { Legendary.Output(status: status, output: Data(), log: log) }
        let has = { (option: String) in arguments.contains(option) }, forced = has("--force-upload")
        between?()
        let newest = Self.list(folder).map(\.time).max(), last = states.last
        guard newest != nil || last != nil else {
            log += "[cli] INFO: No cloud or local savegame found.\n"
            return end()
        }
        let there = last.flatMap { EpicSaves.time(of: $0.name)?.timeIntervalSince1970 }
        if !has("--force-download"), !forced, let newest, let there, abs(newest - there) < 60 {
            log += "[cli] INFO: Save game for \"Probe Game\" is up to date, skipping...\n"
            return end()
        }
        if has("--force-download") || newest == nil || !forced && there.map({ $0 > newest! }) == true {
            if has("--skip-download") {
                log += "[cli] INFO: Save game downloading is disabled, skipping...\n"
                return end()
            }
            guard let last else { return end(1) }
            log += "[Core] INFO: Downloading \"\(arguments[1])/manifests/\(last.name)\"...\n"
            for file in Self.list(folder) where filter.keeps(file.name) { unlink(folder.path + "/" + file.name) }
            if fails("GET") != nil {
                log += "[Core] ERROR: Download failed, status code: 500\n"
                return end()
            }
            if halves.contains(last.name) {
                log += "[Core] ERROR: Chunk ProbeGame/2026/chunk.chunk not in file list, save data may be incomplete!\n[Core] ERROR: No chunks were available, aborting.\n"
                return end()
            }
            for (name, data) in last.files.sorted(by: { $0.key < $1.key }) {
                switch fails("GET") {
                case "cut"?: return end(1)
                case .some:
                    log += "[Core] ERROR: Download failed, status code: 500\n[Core] ERROR: Chunk part for \(name) is missing, file may be corrupted!\n"
                    Self.write(Data(), name, in: folder, at: there!)
                case nil: Self.write(data, name, in: folder, at: there!)
                }
            }
            log += "[Core] INFO: Successfully completed savegame download.\n"
            return end()
        }
        if has("--skip-upload") {
            log += "[cli] INFO: Save game uploading is disabled, skipping...\n"
            return end()
        }
        log += "[cli] INFO: Uploading local savegame...\n"
        let files = Self.list(folder).filter { filter.keeps($0.name) }
        guard !files.isEmpty else {
            log += "[Core] INFO: No files to upload. If you believe this is incorrect run command with \"--disable-filters\"\n"
            return end()
        }
        // By the clock on the wall when the file was written, and today's distance to UTC.
        let date = Date(timeIntervalSince1970: newest!), zone = TimeZone.current
        let name = EpicSaves.name(of: date + Double(zone.secondsFromGMT(for: date) - zone.secondsFromGMT()))
        let answer = fails("PUT")
        if answer == "cut" { return end(1) }
        if answer == nil || answer == "part" {
            states.removeAll { $0.name == name }
            states.append((name, Dictionary(uniqueKeysWithValues: files.map { ($0.name, $0.data) })))
            if answer == nil { halves.remove(name) } else {
                halves.insert(name)
                failure = nil
            }
        }
        log += "[Core] INFO: Finished uploading savegame.\n"
        return end()
    }
}

/// The programs themselves, from their public source, against stores.py on 127.0.0.1 (probe.sh).
final class Real: World, @unchecked Sendable {
    let gogdlProgram: String, legendaryProgram: String, server: String
    /// What legendary knows of its player and the game.
    let config: URL
    /// False once a run changed that list of games: each gets a folder of its own (`Legendary.stage`).
    private(set) var configStays = true
    init(gogdl: String, legendary: String, port: String, config: String) {
        (gogdlProgram, legendaryProgram, server) = (gogdl, legendary, "http://127.0.0.1:\(port)/control/")
        self.config = URL(fileURLWithPath: config, isDirectory: true)
    }

    var now: Double { Date().timeIntervalSince1970 }
    var ahead = 0.0
    func pass(_ seconds: Double) { usleep(1_100_000) }
    func clear() { ask("clear"); filter = SaveFilter() }
    var online = true { didSet { ask("online?is=\(online ? 1 : 0)") } }
    func fail(_ method: String?, after: Int, how: String) {
        ask("fail" + (method.map { "?method=\($0)&after=\(after)&" + (how == "part" ? "how=500&times=1" : "how=\(how)") } ?? ""))
    }
    func lie(after: Int, times: Int) { ask("lie?after=\(after)&times=\(times)") }
    var filter = SaveFilter() {
        didSet {
            var attributes = ["CloudSaveFolder": ["type": "STRING", "value": "{UserSavedGames}/Probe"]]
            if !filter.include.isEmpty { attributes["CloudIncludeList"] = ["type": "STRING", "value": filter.include.joined(separator: ",")] }
            if !filter.exclude.isEmpty { attributes["CloudExcludeList"] = ["type": "STRING", "value": filter.exclude.joined(separator: ",")] }
            ask("epic", (try? JSONSerialization.data(withJSONObject: attributes)) ?? Data())
        }
    }

    @discardableResult
    private func ask(_ what: String, _ body: Data = Data()) -> Data {
        var request = URLRequest(url: URL(string: server + what)!)
        request.httpMethod = "POST"
        request.httpBody = body
        let answer = LockedValue(Data()), done = DispatchSemaphore(value: 0)
        URLSession.shared.dataTask(with: request) { data, _, _ in
            answer.withLock { $0 = data ?? Data() }
            done.signal()
        }.resume()
        done.wait()
        return answer.withLock { $0 }
    }

    private func run(_ program: String, _ arguments: [String], _ more: [String: String] = [:]) -> Legendary.Output? {
        let process = Process(), out = Pipe(), log = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        FileManager.default.createFile(atPath: log.path, contents: nil)
        defer { try? FileManager.default.removeItem(at: log) }
        process.executableURL = URL(fileURLWithPath: program)
        process.arguments = arguments
        process.environment = ProcessInfo.processInfo.environment.merging(more) { $1 }
        process.standardOutput = out
        process.standardError = try? FileHandle(forWritingTo: log)
        guard (try? process.run()) != nil else { return nil }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return Legendary.Output(status: process.terminationStatus, output: data, log: (try? String(contentsOf: log, encoding: .utf8)) ?? "")
    }

    func gogdl(_ arguments: [String]) -> Legendary.Output? { run(gogdlProgram, arguments) }
    /// As `Legendary.run(_:saves:of:timeout:)` does it.
    func legendary(_ arguments: [String], folder: URL) -> Legendary.Output? {
        ask("legendary?saves=nowhere")
        let staged = FileManager.default.temporaryDirectory.appendingPathComponent("legendary-\(UUID().uuidString)", isDirectory: true), list = config.appendingPathComponent("installed.json")
        defer { try? FileManager.default.removeItem(at: staged) }
        let before = try? Data(contentsOf: list)
        guard (try? Legendary.stage(arguments[1], saves: folder, in: staged, from: config)) != nil else { return nil }
        let result = run(legendaryProgram, arguments, ["LEGENDARY_CONFIG_PATH": staged.path])
        if before == nil || (try? Data(contentsOf: list)) != before { configStays = false }
        return result
    }

    private func address(_ text: String) -> String { text.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? text }
    func putGOG(_ name: String, _ text: String, at: Double) { ask("put?store=gog&name=\(address(name))&at=\(at)", Data(text.utf8)) }
    func removeGOG(_ name: String) { ask("remove?name=\(address(name))") }
    private var state: [String: Any] { (try? JSONSerialization.jsonObject(with: ask("state"))) as? [String: Any] ?? [:] }
    func gog() -> [String: String] { (state["gog"] as? [String: [String: Any]] ?? [:]).compactMapValues { $0["text"] as? String } }

    /// Another computer: legendary itself, from a folder of its own.
    func putEpic(_ files: [String: String], at: Double) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("pc-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        for (name, text) in files { MadeUp.write(Data(text.utf8), name, in: folder, at: at) }
        _ = legendary(["sync-saves", "ProbeGame", "-y", "--accept-path", "--force-upload"], folder: folder)
    }

    /// What legendary fetches from it: only the newest state can be looked into.
    func epic() -> [(name: String, files: [String: String])] {
        let names = (state["epic"] as? [String] ?? []).filter { $0.contains("/manifests/") }.map { String($0.split(separator: "/").last!) }.sorted()
        guard !names.isEmpty else { return [] }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("look-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        _ = legendary(["sync-saves", "ProbeGame", "-y", "--accept-path", "--skip-upload", "--force-download"], folder: folder)
        let newest = Dictionary(uniqueKeysWithValues: MadeUp.list(folder).map { ($0.name, String(decoding: $0.data, as: UTF8.self)) })
        return names.dropLast().map { ($0, [:]) } + [(names.last!, newest)]
    }
}
