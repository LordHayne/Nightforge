import Foundation

/// Which program starts one of Nightforge's Steam games: the same choice as for Epic and GOG
/// (GameProgram – the options' pick, a profile's, D3DMetal's DirectX 12 program), made through
/// Steam, which starts what appinfo names. Two ways to another program (Windows Steam, Nov 2026):
/// - One of the game's own launch options goes by its type. steam://launch/<id>/Option1 starts the
///   option of that type straight away, without Steam asking which one (SteamUI.dll looks the name
///   up in its table of ELaunchOptionType). Rocket League's without anti-cheat is type option1 and
///   starts RocketLeague.exe instead of RocketLeague_EAC.exe. Steam passes no arguments this way.
/// - Any other program goes into the game's LaunchOptions: "\"C:\…\Control_DX12.exe\" %command%".
///   steamclient64.dll finds %command% (V_stristr), puts its own command line there and starts the
///   first word of the result (V_ParseShellCommandLine), in the launch option's working folder.
///   Steam's program follows as an argument, which games ignore (as with script extender loaders).
///   Steam reads LaunchOptions from userdata/<id>/config/localconfig.vdf when it starts and writes
///   its copy back when it quits, so they're written only while it's down (apply). Nightforge touches
///   only the lines it wrote itself (`record`): a player's script extender loader looks the same.
enum SteamProgram {
    enum Route: Equatable {
        /// Steam's default launch option (-applaunch), with Nightforge's arguments after it.
        case standard
        /// A launch option of the game's own, by its type in Steam's spelling ("Option1").
        case option(type: String, executable: String)
        /// Another program, relative to the game folder ("Control_DX12.exe"), in the LaunchOptions.
        case program(String)
    }

    /// The launch option types steam://launch takes, in Steam's spelling. Not "default" and "none",
    /// which games give several options, nor the VR ones.
    static let types = ["safemode": "SafeMode", "multiplayer": "Multiplayer", "config": "Config", "server": "Server",
                        "editor": "Editor", "manual": "Manual", "benchmark": "Benchmark",
                        "option1": "Option1", "option2": "Option2", "option3": "Option3"]

    /// The program Nightforge counts as the store's: the launch option without anti-cheat when the
    /// game has one (Rocket League), else Steam's default. Relative to the game folder.
    static func storeProgram(_ entries: [SteamCatalog.LaunchEntry]) -> String? {
        (SteamCatalog.antiCheatOff(entries) ?? entries.first)?.executable
    }

    /// How a start of `game` reaches the program GameProgram picks, `layer` being the one it draws with.
    static func route(_ game: Game, layer: GraphicsLayer, options: GameOptions, profile: GameProfile?) -> Route {
        route(entries: SteamCatalog.launchEntries(appID: game.appID, steamRoot: game.steamRoot), installDir: game.installDir,
              layer: layer, chosen: options.program, profile: profile?.executable)
    }

    static func route(entries: [SteamCatalog.LaunchEntry], installDir: URL, layer: GraphicsLayer, chosen: String,
                      profile: String?) -> Route {
        guard let standard = entries.first, let store = storeProgram(entries) else { return .standard }
        let program = GameProgram.resolve(store: file(store, in: installDir), installDir: installDir, layer: layer,
                                          chosen: chosen, profile: profile)
        let base = installDir.standardizedFileURL.path + "/"
        guard program.path.hasPrefix(base) else { return .standard }
        let relative = String(program.path.dropFirst(base.count))
        if standard.starts(relative) { return .standard }
        // One of Steam's own, if no other option shares its type (Steam would take the first).
        let ofType = { (type: String) in entries.filter { $0.type.lowercased() == type.lowercased() } }
        if let option = entries.first(where: { $0.starts(relative) && $0.betaKey.isEmpty }),
           let type = types[option.type.lowercased()], ofType(option.type).count == 1 {
            return .option(type: type, executable: option.executable)
        }
        guard FileManager.default.fileExists(atPath: program.path) else { return .standard }
        return .program(relative)
    }

    /// The launch option type Steam for Mac starts without asking (steam://launch/<id>/<type>): with more
    /// than one option for macOS on the public branch, steam://run shows Steam's choice (Drawful 2:
    /// standalone or the Jackbox Megapicker, 8.11.). Steam's first one, when no other shares its type.
    /// Nil when Steam wouldn't ask, or the type has no name steam://launch takes ("default", "none").
    static func macLaunchType(_ entries: [SteamCatalog.LaunchEntry]) -> String? {
        let offered = entries.filter { $0.betaKey.isEmpty }
        guard offered.count > 1, let first = offered.first, let type = types[first.type.lowercased()],
              offered.filter({ $0.type.lowercased() == first.type.lowercased() }).count == 1 else { return nil }
        return type
    }

    /// Steam would ask which option to start and steam://launch can't name the one to take: several
    /// options, the first with a type it has no name for ("none", "") or shared with another – or
    /// the player's own arguments, which steam://launch doesn't carry. `steam_osx -applaunch` starts
    /// the first option as Steam orders them, and takes arguments.
    static func macNeedsApplaunch(_ entries: [SteamCatalog.LaunchEntry], hasArguments: Bool) -> Bool {
        guard entries.filter({ $0.betaKey.isEmpty }).count > 1 else { return false }
        return macLaunchType(entries) == nil || hasArguments
    }

    /// How a start reaches Steam for Mac.
    enum MacHandOver: Equatable {
        /// steam://launch/<id>/<type>: Steam's first option by its type, without arguments.
        case launch(String)
        /// `steam_osx -applaunch <id> <arguments>`, handed to the running Steam (MacSteam.applaunch); steam://run if none takes it.
        case applaunch
        /// steam://run/<id>.
        case run
    }

    /// The way for a start with `arguments` (the player's own and Nightforge's switch, MacUnityScreen). Arguments never go by
    /// steam://run/<id>//<arguments>: Steam for Mac asks then whether the start may pass them (ShowGameArgs, Valheim's
    /// "-screen-fullscreen 1", 22.11.2026), while steam://run/<id> alone started it without a question (twice). -applaunch
    /// carries arguments (the Windows Steam starts every game of Nightforge's so, with a profile's too). Without arguments
    /// as before: several options go by steam://launch where its type has a name (Drawful 2, 8.11.), else by -applaunch.
    static func macHandOver(_ entries: [SteamCatalog.LaunchEntry], arguments: String) -> MacHandOver {
        if arguments.isEmpty, let type = macLaunchType(entries) { return .launch(type) }
        if !arguments.isEmpty || macNeedsApplaunch(entries, hasArguments: false) { return .applaunch }
        return .run
    }

    /// steam://launch/<id>/<type>, for Steam's command line.
    static func url(appID: Int, type: String) -> String { "steam://launch/\(appID)/\(type)" }

    /// What the game's LaunchOptions say for `route`: the program before Steam's command, or nil. `variables`: what this game
    /// alone is to see (GameStarter), whichever program starts.
    static func launchOptions(_ route: Route, installDir: URL, variables: [String: String] = [:]) -> String? {
        let starter = GameStarter.words(variables) ?? ""
        guard case .program(let relative) = route else { return starter.isEmpty ? nil : starter + "%command%" }
        return starter + "\"" + Engine.windowsPath(of: file(relative, in: installDir)) + "\" %command%"
    }

    private static func file(_ relative: String, in installDir: URL) -> URL {
        installDir.appendingPathComponent(relative.replacingOccurrences(of: "\\", with: "/")).standardizedFileURL
    }

    // MARK: - LaunchOptions in localconfig.vdf

    /// What the game about to start needs in its LaunchOptions until Steam next starts (apply): app ID
    /// → the value, "" for none of Nightforge's.
    private static var wanted: [Int: String] = [:]
    /// The variables of a game's own (`prepare`), for the later looks at the same start.
    private static var variables: [Int: [String: String]] = [:]
    private static let lock = NSLock()

    /// Notes what `game`'s LaunchOptions should say for a start by `route`. True when the running Steam
    /// has to restart for it: an account's file says otherwise, and it isn't the player's own. `variables`: what this game
    /// alone is to see; nil for those of the start's first look.
    @discardableResult
    static func prepare(_ game: Game, route: Route, variables: [String: String]? = nil) -> Bool {
        var own = lock.withLock {
            if let variables { Self.variables[game.appID] = variables }
            return Self.variables[game.appID] ?? [:]
        }
        if !own.isEmpty, !GameStarter.install() {
            GameLog.note("\(game.name) starts without \(GameEnvironment.describe(own)): game-start.exe isn't there")
            own = [:]
        }
        return prepare(appID: game.appID, value: launchOptions(route, installDir: game.installDir, variables: own), steamRoot: game.steamRoot)
    }

    static func prepare(appID: Int, value: String?, steamRoot: URL, record: URL = SteamProgram.record) -> Bool {
        lock.withLock { wanted[appID] = value ?? "" }
        let ours = written(record)[appID] ?? []
        return configs(steamRoot: steamRoot).contains { config in
            guard let data = try? Data(contentsOf: config) else { return false }
            return edited(String(decoding: data, as: UTF8.self), appID: appID, value: value, ours: ours) != nil
        }
    }

    /// Writes what `prepare` noted into every account's localconfig.vdf, with Steam down (it starts next).
    /// Only when a process list says so: one that isn't there says nothing (Steam would write its copy
    /// back over the file when it quits). Before an account's file first changes, a copy of it stays
    /// beside it (localconfig.vdf.nightforge-backup).
    static func apply(steamRoot: URL, record: URL = SteamProgram.record, isDown: () -> Bool = { steamIsDown },
                      log: (String) -> Void = GameLog.note) {
        let changes = lock.withLock { wanted }.sorted { $0.key < $1.key }
        guard !changes.isEmpty else { return }
        guard isDown() else { return log("LaunchOptions not written: it isn't certain that Steam is down") }
        let before = written(record)
        var known = before
        // Noted before the files change: a line Nightforge wrote is always one it knows, even after a crash.
        for (appID, value) in changes where !value.isEmpty { known[appID, default: []].insert(value) }
        guard save(known, to: record) else { return log("LaunchOptions not written: \(record.lastPathComponent) can't be saved") }
        let noted = known
        let fm = FileManager.default
        var complete = true
        /// A value that a file holds because this run wrote it.
        struct Claim: Hashable { var appID: Int; var value: String }
        var wrote = Set<Claim>()
        for config in configs(steamRoot: steamRoot) {
            guard let data = try? Data(contentsOf: config) else { continue }
            let original = String(decoding: data, as: UTF8.self)
            var text = original
            var touched: [Claim] = []
            for change in changes {
                let value = change.value.isEmpty ? nil : change.value
                guard let next = edited(text, appID: change.key, value: value, ours: known[change.key] ?? []) else { continue }
                text = next
                if let value { touched.append(Claim(appID: change.key, value: value)) }
            }
            guard text != original else { continue }
            let backup = config.appendingPathExtension("nightforge-backup")
            guard fm.fileExists(atPath: backup.path) || (try? fm.copyItem(at: config, to: backup)) != nil,
                  (try? Data(text.utf8).write(to: config, options: .atomic)) != nil
            else {
                complete = false
                continue
            }
            wrote.formUnion(touched)
        }
        // A value noted above but written to no file (every write failed, or the line was there already – the
        // player's own, the same by chance) isn't Nightforge's: it would take the player's away later as its own.
        for (appID, value) in changes where !value.isEmpty {
            if !wrote.contains(Claim(appID: appID, value: value)), !(before[appID]?.contains(value) ?? false) {
                known[appID]?.remove(value)
            }
        }
        // Every file says what was wanted now: each game keeps only that value (none once taken away).
        if complete {
            for (appID, value) in changes {
                known[appID] = !value.isEmpty && known[appID]?.contains(value) == true ? [value] : nil
            }
        }
        if known != noted { _ = save(known, to: record) }
    }

    /// Steam is known to be down: a process list that is there says so (ProcessListing). One that
    /// isn't (ps failed or hung) says nothing.
    static var steamIsDown: Bool { Engine.steamRunningKnown == false }

    /// The LaunchOptions Nightforge has written, by app ID (Application Support/Nightforge). Only a line
    /// that says exactly one of them is Nightforge's to change or take away.
    static var record: URL { Engine.supportDir.appendingPathComponent("launchoptions-written.json") }

    static func written(_ record: URL = SteamProgram.record) -> [Int: Set<String>] {
        guard let data = try? Data(contentsOf: record),
              let stored = try? JSONDecoder().decode([String: [String]].self, from: data) else { return [:] }
        return Dictionary(stored.compactMap { key, values in Int(key).map { ($0, Set(values)) } }) { first, _ in first }
    }

    private static func save(_ written: [Int: Set<String>], to record: URL) -> Bool {
        let stored = Dictionary(uniqueKeysWithValues: written.filter { !$0.value.isEmpty }.map { (String($0.key), $0.value.sorted()) })
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(stored) else { return false }
        try? FileManager.default.createDirectory(at: record.deletingLastPathComponent(), withIntermediateDirectories: true)
        return (try? data.write(to: record, options: .atomic)) != nil
    }

    private static func configs(steamRoot: URL) -> [URL] {
        let users = steamRoot.appendingPathComponent("userdata", isDirectory: true)
        return ((try? FileManager.default.contentsOfDirectory(at: users, includingPropertiesForKeys: nil)) ?? [])
            .map { $0.appendingPathComponent("config/localconfig.vdf") }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    /// `text` (a localconfig.vdf) with `appID`'s LaunchOptions set to `value` – nil takes Nightforge's
    /// away – and the rest exactly as Steam wrote it. A line counts as Nightforge's only when it says one
    /// of `ours` (what it wrote, `record`). nil when nothing changes: it says so already, the player put
    /// their own there, or the file isn't one (cut off, no UserLocalConfigStore).
    static func edited(_ text: String, appID: Int, value: String?, ours: Set<String>) -> String? {
        let names = ["UserLocalConfigStore", "Software", "Valve", "Steam", "apps", String(appID)]
        let target = names.map { $0.lowercased() }
        let chars = Array(text.unicodeScalars)
        var objects: [[String]: Int] = [:]  // where each object's brace opens, by its keys (lower-cased)
        var path: [String] = []
        var key: (text: String, start: Int)?
        var found: (keyStart: Int, valueStart: Int, valueEnd: Int, value: String)?
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if c == "\"" {
                // A quoted string; Steam escapes quotes and backslashes inside.
                let start = i
                var content = String.UnicodeScalarView()
                i += 1
                while i < chars.count, chars[i] != "\"" {
                    if chars[i] == "\\", i + 1 < chars.count {
                        let next = chars[i + 1]
                        content.append(next == "n" ? "\n" : next == "t" ? "\t" : next)
                        i += 2
                    } else {
                        content.append(chars[i])
                        i += 1
                    }
                }
                guard i < chars.count else { return nil }
                i += 1
                if let pending = key {
                    if path == target, pending.text.lowercased() == "launchoptions" {
                        found = (pending.start, start, i, String(content))
                    }
                    key = nil
                } else {
                    key = (String(content), start)
                }
            } else if c == "{" {
                guard let pending = key else { return nil }
                path.append(pending.text.lowercased())
                objects[path] = i
                key = nil
                i += 1
            } else if c == "}" {
                guard key == nil, !path.isEmpty else { return nil }
                path.removeLast()
                i += 1
            } else if c == " " || c == "\t" || c == "\n" || c == "\r" {
                i += 1
            } else {
                return nil
            }
        }
        guard path.isEmpty, key == nil, objects[[target[0]]] != nil else { return nil }

        func slice(_ range: Range<Int>) -> String { String(String.UnicodeScalarView(chars[range])) }
        func quoted(_ text: String) -> String {
            "\"" + text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
        }
        if let found {
            if let value {
                guard found.value != value, found.value.isEmpty || ours.contains(found.value) else { return nil }
                return slice(0..<found.valueStart) + quoted(value) + slice(found.valueEnd..<chars.count)
            }
            guard ours.contains(found.value) else { return nil }
            // The whole line goes, with the line break before it.
            var start = found.keyStart
            while start > 0, chars[start - 1] == "\t" || chars[start - 1] == " " { start -= 1 }
            if start > 0, chars[start - 1] == "\n" {
                start -= start > 1 && chars[start - 2] == "\r" ? 2 : 1
            } else {
                start = found.keyStart
            }
            return slice(0..<start) + slice(found.valueEnd..<chars.count)
        }
        guard let value else { return nil }
        // Under the deepest of the keys down to the game that's there, first thing after its brace,
        // indented as Steam does.
        let depth = (1...target.count).last { objects[Array(target.prefix($0))] != nil } ?? 1
        let open = objects[Array(target.prefix(depth))] ?? 0
        let newline = text.contains("\r\n") ? "\r\n" : "\n"
        func tabs(_ count: Int) -> String { String(repeating: "\t", count: count) }
        var lines = ""
        for level in depth..<target.count {
            lines += newline + tabs(level) + quoted(names[level]) + newline + tabs(level) + "{"
        }
        lines += newline + tabs(target.count) + quoted("LaunchOptions") + "\t\t" + quoted(value)
        for level in (depth..<target.count).reversed() {
            lines += newline + tabs(level) + "}"
        }
        return slice(0..<(open + 1)) + lines + slice((open + 1)..<chars.count)
    }
}
