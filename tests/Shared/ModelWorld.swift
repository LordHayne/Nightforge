// The real LibraryModel on a made-up Mac: an empty home with Nightforge's Steam folders and a GOG library in it,
// no window, no network. What the model can then do is everything that decides from what its stores found:
// the selection, the pages, the marks, the downloads, the questions it asks.
//
// Never from here: launch, startInput, connecting a store, anything with Steam for Mac. The model would go on to
// the real processes of this Mac. The run.sh sets HOME and CFFIXED_USER_HOME; `begin` stops the test if it's the
// real home all the same. A LibraryView drawn here would start the app's watchers in its onAppear (startInput, Steam,
// the update check): `begin` sets LibraryModel.watchersOff, which libraryAppeared and startInput look at, and
// `startedNothing` is what a test asks afterwards.
import AppKit
import Foundation

/// Every address fails at once: nothing leaves the test, and a scan doesn't wait for a server.
final class NoNetwork: URLProtocol {
    nonisolated(unsafe) static var asked: [String] = []
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.asked.append(request.url?.absoluteString ?? "")
        client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
    }
    override func stopLoading() {}
}

@MainActor
enum ModelWorld {
    static let home = FileManager.default.homeDirectoryForCurrentUser

    /// First thing in main().
    static func begin() {
        guard let real = getpwuid(getuid()).flatMap({ String(cString: $0.pointee.pw_dir) }), real != home.path else {
            print("✗ the run.sh didn't give the test a home of its own")
            exit(1)
        }
        LibraryModel.watchersOff = true
        TestDefaults.useWorkFolder()
        TestDrives.none()  // no drive, whatever is plugged into this Mac or mounted by another series meanwhile
        URLProtocol.registerClass(NoNetwork.self)
        // Epic's free game of the week is asked with a session of its own, which NoNetwork doesn't see: a test that draws the
        // whole LibraryView (it calls startInput) would really ask Epic. Off for every test here, only in memory.
        UserDefaults.standard.register(defaults: [EpicFreeGames.switchKey: false])
        _ = NSApplication.shared  // the model asks NSApp whether it's in front; no window, no Dock icon without run()
        try? FileManager.default.createDirectory(at: steamapps, withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: Engine.steamRoot.appendingPathComponent("steam.exe").path, contents: Data())
    }

    static var steamapps: URL { Engine.steamRoot.appendingPathComponent("steamapps", isDirectory: true) }
    static var gogFolder: URL { Engine.supportDir.appendingPathComponent("GOG", isDirectory: true) }

    /// A game in Nightforge's Steam. `flags` as Steam writes them: 4 installed, 1026 waiting for its download.
    static func steamGame(_ appID: Int, _ name: String, flags: Int = 4, size: Int64 = 1_000_000_000, toDownload: Int64 = 0,
                          downloaded: Int64 = 0, lastPlayed: Int = 0, updateResult: Int = 0) {
        let folder = name.replacingOccurrences(of: ":", with: "")
        let dir = steamapps.appendingPathComponent("common/\(folder)", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: dir.appendingPathComponent("\(folder).exe").path, contents: Data("MZ".utf8))
        let manifest = """
        "AppState"
        {
        \t"appid"\t\t"\(appID)"
        \t"name"\t\t"\(name)"
        \t"StateFlags"\t\t"\(flags)"
        \t"installdir"\t\t"\(folder)"
        \t"LastPlayed"\t\t"\(lastPlayed)"
        \t"SizeOnDisk"\t\t"\(size)"
        \t"BytesToDownload"\t\t"\(toDownload)"
        \t"BytesDownloaded"\t\t"\(downloaded)"
        \t"UpdateResult"\t\t"\(updateResult)"
        \t"buildid"\t\t"1"
        }

        """
        try? manifest.write(to: steamapps.appendingPathComponent("appmanifest_\(appID).acf"), atomically: true, encoding: .utf8)
    }

    /// Launch options in Nightforge's Steam's appinfo.vdf (v29, keys in a string table): per app its Windows options as
    /// (program, arguments, type, description), in Steam's order.
    static func appinfo(_ apps: [(Int, [(executable: String, arguments: String, type: String, description: String)])]) {
        func le32(_ value: UInt32) -> [UInt8] { withUnsafeBytes(of: value.littleEndian, Array.init) }
        var table: [String] = []
        func key(_ name: String) -> [UInt8] {
            if let index = table.firstIndex(of: name) { return le32(UInt32(index)) }
            table.append(name)
            return le32(UInt32(table.count - 1))
        }
        func object(_ name: String, _ body: [UInt8]) -> [UInt8] { [0] + key(name) + body + [8] }
        func string(_ name: String, _ value: String) -> [UInt8] { [1] + key(name) + Array(value.utf8) + [0] }
        var body: [UInt8] = []
        for (appID, options) in apps {
            var launch: [UInt8] = []
            for (index, option) in options.enumerated() {
                launch += object("\(index)", string("executable", option.executable) + string("arguments", option.arguments)
                                 + string("type", option.type) + string("description", option.description)
                                 + object("config", string("oslist", "windows")))
            }
            let kv = object("appinfo", object("config", object("launch", launch))) + [8]
            let header = [UInt8](repeating: 0, count: 60)
            body += le32(UInt32(appID)) + le32(UInt32(header.count + kv.count)) + header + kv
        }
        body += le32(0)
        var strings = le32(UInt32(table.count))
        for name in table { strings += Array(name.utf8) + [0] }
        let offset = UInt64(16 + body.count)
        let file = Engine.steamRoot.appendingPathComponent("appcache/appinfo.vdf")
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data(le32(0x0756_4429) + le32(1) + withUnsafeBytes(of: offset.littleEndian, Array.init) + body + strings).write(to: file)
    }

    /// Steam has forgotten it: manifest and folder gone.
    static func removeSteamGame(_ appID: Int, _ name: String) {
        try? FileManager.default.removeItem(at: steamapps.appendingPathComponent("appmanifest_\(appID).acf"))
        try? FileManager.default.removeItem(at: steamapps.appendingPathComponent("common/\(name.replacingOccurrences(of: ":", with: ""))"))
    }

    /// GOG connected, with these games in the account (not on the Mac). A model reads it once: before its first scan.
    static func gogLibrary(_ games: [(id: String, title: String)]) {
        try? FileManager.default.createDirectory(at: gogFolder, withIntermediateDirectories: true)
        try? Data(#"{"username":"tester"}"#.utf8).write(to: gogFolder.appendingPathComponent("account.json"))
        var library = GOGLibrary()
        library.games = games.map { GOGGame(id: $0.id, title: $0.title) }
        try? JSONEncoder().encode(library).write(to: gogFolder.appendingPathComponent("library.json"))
    }

    /// A scan asked for and done, the way ⌘R's is.
    static func scan(_ model: LibraryModel) async {
        let before = model.lastScan
        model.reload()
        for _ in 0..<1200 {
            if model.lastScan != before, !model.isScanning { return }
            try? await Task.sleep(for: .milliseconds(25))
        }
        print("✗ a scan didn't finish within 30 s")
        exit(1)
    }

    /// Lets what the model started by itself (a look at a game, a question to its store) run.
    static func settle(_ milliseconds: Int = 30) async {
        try? await Task.sleep(for: .milliseconds(milliseconds))
    }
}

/// The same numbers on every Mac; the seed that failed is in the message.
struct WorldRandom {
    private var state: UInt64
    init(_ seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func below(_ limit: Int) -> Int { limit <= 0 ? 0 : Int(next() % UInt64(limit)) }
    mutating func pick<T>(_ list: [T]) -> T { list[below(list.count)] }
}
