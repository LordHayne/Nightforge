// Reads installed games and says what their files show and which way the way rules would start them on first:
// tests/StartGuessProbe/run.sh [--json] [--launch] [--time] [folder ...]   (docs/ENTWURF-SMARTER-START.md, package 4)
// Only reads (GameAnalysis.analyze looks at file names and program headers); nothing is started, nothing is written.
// The output names a game by its folder's name, never by a path.
import Foundation

@main
struct StartGuessProbe {
    /// One game as the probe found it: what a fixture entry of tests/StartGuessTest wants to know before the proof.
    struct Row: Codable {
        var name: String
        var appID: Int?
        var kind: GameKind
        var d3d12Program: Bool
        var predicted: String?
        var rule: String?
        var from: String
        var rulesChanged: String
        var locked: Bool
        var pcgwDirectX: [String]?
        /// Anti-cheat by name, as the rule file and Nightforge's own names found it, with what it means (AntiCheatEffect).
        var antiCheatFound: [String]? = nil
        /// With --launch: the program the store starts, relative to the game's folder (no path of this Mac).
        var launch: String? = nil
    }

    /// Folders a library may be called, whose sub-folders are games.
    static let libraryNames: Set<String> = ["common", "epic games", "gog games"]
    /// Where the search doesn't go: a Wine prefix's system folders.
    static let skipped: Set<String> = ["windows", "users", "syswow64", "system32", "program files", "common files", "dosdevices"]

    /// The libraries under `root`: `root` itself when it is one or holds games directly; else every steamapps/common,
    /// "Epic Games" and "GOG Games" found up to `depth` folders down, "Nightforge Games" and Wine's "Program Files (x86)/Steam" included.
    static func librariesUnder(_ root: URL, depth: Int = 9) -> [URL] {
        let fm = FileManager.default
        var found: [URL] = []
        func walk(_ folder: URL, _ level: Int) {
            let name = folder.lastPathComponent.lowercased()
            if libraryNames.contains(name) && (name != "common" || folder.deletingLastPathComponent().lastPathComponent.lowercased() == "steamapps") {
                found.append(folder)
                return
            }
            guard level < depth,
                  let items = try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey],
                                                          options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { return }
            for item in items.sorted(by: { $0.path < $1.path }) where (try? item.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true {
                if !skipped.contains(item.lastPathComponent.lowercased()) { walk(item, level + 1) }
            }
        }
        walk(root, 0)
        return found
    }

    /// Steam's app IDs by install folder, from the appmanifest files beside a library's `common`.
    static func appIDs(in library: URL) -> [String: Int] {
        let steamapps = library.deletingLastPathComponent()
        guard steamapps.lastPathComponent.lowercased() == "steamapps",
              let files = try? FileManager.default.contentsOfDirectory(at: steamapps, includingPropertiesForKeys: nil) else { return [:] }
        var ids: [String: Int] = [:]
        for file in files where file.lastPathComponent.hasPrefix("appmanifest_") && file.pathExtension == "acf" {
            let id = file.deletingPathExtension().lastPathComponent.dropFirst("appmanifest_".count)
            guard let appID = Int(id), let text = try? String(contentsOf: file, encoding: .utf8),
                  let pattern = try? Regex("\"installdir\"\\s+\"([^\"]+)\""), let match = text.firstMatch(of: pattern),
                  match.output.count == 2, let folder = match.output[1].substring else { continue }
            ids[String(folder)] = appID
        }
        return ids
    }

    /// PCGamingWiki's DirectX list by app ID, from the list that ships with this checkout.
    static func pcgwDirectX() -> [String: [String]] {
        guard let data = FileManager.default.contents(atPath: "profiles/pcgw.json"),
              let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let listed = object["directX"] as? [String: [String]] else { return [:] }
        return listed
    }

    static func main() {
        TestDefaults.useWorkFolder()
        var arguments = Array(CommandLine.arguments.dropFirst())
        let asJSON = arguments.contains("--json")
        // --launch: hand the analysis the program Steam starts (appinfo), as the app does; without it the analysis picks the
        // game's biggest program, which is not always the game's (Far Cry 3: an installer).
        let withLaunch = arguments.contains("--launch")
        // --time: the analysis's time per game on stderr (milliseconds, folder name).
        let withTime = arguments.contains("--time")
        arguments.removeAll { $0 == "--json" || $0 == "--launch" || $0 == "--time" }
        let epic = EpicInstall.all(fromJSON: (try? Data(contentsOf: Legendary.configDir.appendingPathComponent("installed.json"))) ?? Data())
        let steamRoot = URL(fileURLWithPath: NSHomeDirectory() + "/Library/Application Support/Steam", isDirectory: true)
        guard let rulesData = FileManager.default.contents(atPath: "profiles/way-rules.json"),
              let rules = WayRules.decode(rulesData, origin: .app) else {
            print("profiles/way-rules.json isn't a list this Nightforge reads (run from the repository)")
            exit(1)
        }
        let home = NSHomeDirectory()
        let roots = arguments.isEmpty
            ? ["/Volumes/Games", home + "/Library/Application Support/Steam", home + "/Library/Application Support/Nightforge"]
            : arguments
        var libraries: [URL] = []
        for root in roots {
            let url = URL(fileURLWithPath: (root as NSString).expandingTildeInPath, isDirectory: true)
            guard FileManager.default.fileExists(atPath: url.path) else {
                if !arguments.isEmpty { FileHandle.standardError.write(Data("not there: \(url.lastPathComponent)\n".utf8)) }
                continue
            }
            let inside = librariesUnder(url)
            for library in inside.isEmpty ? [url] : inside where !libraries.contains(library) { libraries.append(library) }
        }
        let wiki = pcgwDirectX()
        // The app's copy of the anti-cheat and launcher rules is the repository's (FileDetection, package 4b).
        let detection = FileDetection.load(URL(fileURLWithPath: "profiles/file-detection.json"))
        var rows: [Row] = []
        for library in libraries {
            let ids = appIDs(in: library)
            let games = ((try? FileManager.default.contentsOfDirectory(at: library, includingPropertiesForKeys: [.isDirectoryKey],
                                                                       options: [.skipsHiddenFiles])) ?? [])
                .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true }
                .sorted { $0.lastPathComponent.lowercased() < $1.lastPathComponent.lowercased() }
            for game in games {
                let launch = !withLaunch ? nil
                    : ids[game.lastPathComponent].flatMap { SteamCatalog.launchExecutable(appID: $0, steamRoot: steamRoot) }
                        ?? epic.values.first { $0.path.lastPathComponent == game.lastPathComponent && !$0.executable.isEmpty }?.executable
                let began = Date()
                let analysis = GameAnalysis.analyze(installDir: game, launchExecutable: launch, detection: detection)
                if withTime {
                    FileHandle.standardError.write(Data("time \(Int(Date().timeIntervalSince(began) * 1000)) ms \(game.lastPathComponent)\n".utf8))
                }
                guard !analysis.apis.isEmpty || analysis.engine != .other || analysis.launcher != nil || analysis.is64Bit != nil else { continue }
                let appID = ids[game.lastPathComponent]
                let facts = GameFacts(pcgwDirectX: appID.flatMap { wiki[String($0)] })
                let locked = WayRules.locked(analysis, profile: nil, blocked: false)
                let decided = LaunchHealth.decide(for: analysis, profile: nil, hint: nil, rules: WayRules.forGame(rules, locked: locked),
                                                  facts: facts, d3dMetal: true, vulkanLayer: false, kosmicKrisp: false, filesDecide: true)
                let cheats = analysis.antiCheat.map { "\($0) (\(AntiCheatSystem.effect(ofName: $0).rawValue))" }
                    + (analysis.antiCheatOnline ?? []).map { "\($0) (onlinePlay)" } + (analysis.antiCheatUnknown ?? []).map { "\($0) (unknown)" }
                rows.append(Row(name: game.lastPathComponent, appID: appID, kind: analysis.kind, d3d12Program: analysis.d3d12Program != nil,
                                predicted: decided.attempts.first?.id, rule: decided.rule, from: String(describing: decided.from),
                                rulesChanged: rules.changed, locked: locked, pcgwDirectX: facts.pcgwDirectX,
                                antiCheatFound: cheats.isEmpty ? nil : cheats, launch: launch))
            }
        }
        if asJSON {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            print(String(decoding: (try? encoder.encode(rows)) ?? Data("[]".utf8), as: UTF8.self))
            return
        }
        print("\(rows.count) games read, rules of \(rules.changed)")
        for row in rows {
            let kind = row.kind
            let engine = kind.engine + (kind.engineVersion.map { " " + $0 } ?? "")
            let flags = [kind.launcher, row.antiCheatFound?.joined(separator: ", "), row.d3d12Program ? "own DX12 program" : nil,
                         kind.d3d12From.map { "DX12 from \($0)" }].compactMap { $0 }
            print("\(row.name) | \(engine) | \(kind.bits.map { "\($0) bit" } ?? "?") | \(kind.apis.joined(separator: "+")) | "
                  + "\(row.predicted ?? "-")\(row.rule.map { " (rule \($0))" } ?? "") | \(flags.joined(separator: ", "))")
        }
    }
}
