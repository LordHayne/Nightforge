import Foundation

// How often a game's files alone pick the way it runs on (docs/ENTWURF-SMARTER-START.md): the games in
// fixtures/games.json, each with what its files say (GameKind) and the ways documented to work and to fail.
// Profiles, reports and what a game learned about itself stay out; the reports come in as a variant of their
// own. The measure counts the first way only – the first start is what the player sees. A first way that is
// neither documented to work nor to fail counts as a miss: it isn't known to work.
//
// The rules proposed in the draft are measured here before they are built. Pinned at the end: a change to
// the ladder that picks fewer ways right fails this series.

@main
struct StartGuessTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("FAIL: \(message)")
        }
    }

    struct Fixture: Decodable {
        var measuredOn: String
        var games: [Game]
    }

    struct Hint: Decodable {
        var graphics: String
        var source: String
    }

    struct Game: Decodable {
        var name: String
        var key: String
        var featuresFrom: String
        var kind: GameKind
        var d3d12Program: Bool?
        var hint: Hint?
        var works: [String]
        var fails: [String]
        var proof: String
        var scored: Bool?
        /// PCGamingWiki's DirectX versions where one is 12 (profiles/pcgw.json): a fact about the game.
        var pcgwDirectX: [String]?

        var counts: Bool { scored ?? true }
    }

    // MARK: - What the files say

    static func analysis(_ game: Game) -> GameAnalysis {
        var analysis = GameAnalysis()
        analysis.apis = Set(game.kind.apis.compactMap(GameAnalysis.API.init(rawValue:)))
        analysis.engine = GameAnalysis.GameEngine(rawValue: game.kind.engine) ?? .other
        analysis.engineVersion = game.kind.engineVersion
        analysis.middleware = game.kind.middleware
        analysis.launcher = game.kind.launcher
        analysis.antiCheat = game.kind.antiCheat ? ["anti-cheat"] : []
        analysis.is64Bit = game.kind.bits.map { $0 == 64 }
        analysis.usesDLSS = game.kind.middleware.contains("dlss")
        if game.d3d12Program == true { analysis.d3d12Program = "DX12.exe" }
        return analysis
    }

    /// A way as the measure compares it: the layer and a DirectX 11 switch. Other arguments (-dx12, -nolauncher)
    /// belong to the start's recipe (StartRecipe), not to the choice of way.
    static let d3d11Switches: Set<String> = ["-dx11", "-d3d11", "-force-d3d11"]

    static func wayClass(_ id: String) -> String {
        let parts = id.split(separator: " ").map(String.init)
        guard let layer = parts.first else { return id }
        return ([layer] + parts.dropFirst().filter(d3d11Switches.contains)).joined(separator: " ")
    }

    enum Outcome: String {
        case hit = "Treffer"
        case wrong = "Fehlgriff"
        case unproven = "unbelegt"
    }

    static func outcome(_ way: String, _ game: Game) -> Outcome {
        let way = wayClass(way)
        if game.works.map(wayClass).contains(way) { return .hit }
        if game.fails.map(wayClass).contains(way) { return .wrong }
        return .unproven
    }

    /// The tries to the first documented working way: every way before it counts, also one nothing is known
    /// about. Nil: no working way on the ladder at all.
    static func tries(_ ladder: [LaunchAttempt], _ game: Game) -> Int? {
        let works = Set(game.works.map(wayClass))
        return ladder.firstIndex { works.contains(wayClass($0.id)) }.map { $0 + 1 }
    }

    // MARK: - The ladders measured

    /// Under winecx, as the test Macs run it: D3DMetal there, no Vulkan layer, no KosmicKrisp.
    static func today(_ analysis: GameAnalysis, hint: SourceHint? = nil, filesDecide: Bool = true) -> [LaunchAttempt] {
        LaunchHealth.attempts(for: analysis, profile: nil, hint: hint, d3dMetal: true, vulkanLayer: false,
                              kosmicKrisp: false, filesDecide: filesDecide)
    }

    static func sourceHint(_ game: Game) -> SourceHint? {
        guard let hint = game.hint, let layer = GraphicsLayer(rawValue: hint.graphics) else { return nil }
        return SourceHint(graphics: layer, source: hint.source)
    }

    static func front(_ ladder: [LaunchAttempt], _ way: LaunchAttempt) -> [LaunchAttempt] {
        [way] + ladder.filter { $0.id != way.id }
    }

    static func version(_ text: String?) -> (major: Int, minor: Int)? {
        let parts = (text ?? "").split(separator: ".").compactMap { Int($0) }
        guard let major = parts.first else { return nil }
        return (major, parts.count > 1 ? parts[1] : 0)
    }

    struct Rule {
        var name: String
        /// The file feature it reads.
        var feature: String
        var apply: (Game, GameAnalysis, [LaunchAttempt]) -> [LaunchAttempt]
    }

    /// Another engine with DirectX 11 and 12 and no DirectX 12 program of its own: whether the files say which of
    /// the two it draws with. They don't today – Just Cause 4 and Overwatch run on DXMT, Guardians of the Galaxy
    /// only on D3DMetal, with the same GameKind.
    static func ownEngineWithBoth(_ analysis: GameAnalysis) -> Bool {
        analysis.engine == .other && analysis.apis.isSuperset(of: [.d3d11, .d3d12]) && analysis.d3d12Program == nil
    }

    static let rules: [Rule] = [
        Rule(name: "R1", feature: "Unreal ab 4.26 mit DirectX 12 (Versionsressource, Programmtext): D3DMetal zuerst, ohne -dx11") { _, analysis, ladder in
            guard analysis.engine == .unreal, analysis.apis.contains(.d3d12), let v = version(analysis.engineVersion),
                  v.major > 4 || (v.major == 4 && v.minor >= 26) else { return ladder }
            return front(ladder, LaunchAttempt(graphics: .d3dmetal))
        },
        Rule(name: "R2", feature: "eigene Engine mit DirectX 11 und 12, ohne eigenes DX12-Programm: DXMT zuerst") { _, analysis, ladder in
            ownEngineWithBoth(analysis) ? front(ladder, LaunchAttempt(graphics: .dxmt)) : ladder
        },
        Rule(name: "R2b", feature: "wie R2, außer PCGamingWiki nennt DirectX 12 als einzige Version (profiles/pcgw.json)") { game, analysis, ladder in
            ownEngineWithBoth(analysis) && game.pcgwDirectX != ["12"] ? front(ladder, LaunchAttempt(graphics: .dxmt)) : ladder
        },
        Rule(name: "R3", feature: "32 Bit mit Direct3D 9 neben 10/11: WineD3D auf die Leiter") { _, analysis, ladder in
            guard analysis.is64Bit == false, analysis.usesD3D9, analysis.usesD3D11,
                  !ladder.contains(where: { $0.graphics == .wined3d }) else { return ladder }
            return ladder + [LaunchAttempt(graphics: .wined3d)]
        },
        Rule(name: "R4", feature: "Unity 5 mit DirectX 11: DXVK zuerst") { _, analysis, ladder in
            guard analysis.engine == .unity, version(analysis.engineVersion)?.major == 5, analysis.usesD3D11 else { return ladder }
            return front(ladder, LaunchAttempt(graphics: .dxvk, arguments: analysis.preferD3D11Arguments))
        },
    ]

    /// The rules from the files alone, and with PCGamingWiki's DirectX fact; R4 stands on one game.
    static let fromFilesAlone = ["R1", "R2", "R3"]
    static let proposed = ["R1", "R2b", "R3"]

    static func withRules(_ names: [String], _ game: Game, _ analysis: GameAnalysis, _ ladder: [LaunchAttempt]) -> [LaunchAttempt] {
        rules.filter { names.contains($0.name) }.reduce(ladder) { $1.apply(game, analysis, $0) }
    }

    /// What games of the same sort teach, each game left out of its own lesson: their documented working ways as
    /// proofs (StartEvidence.sortScores), the files' ladder ordered by them (LaunchHealth.ordered). A way that
    /// worked only with a profile's arguments (It Takes Two's -dx12) proves the recipe, not the way, and is left
    /// out, as StartEvidence.speaksForItsWay does.
    /// `closest`: only games of the same engine version and APIs count (StartEvidence.kinship 3 and up).
    static func bySort(_ game: Game, _ ladder: [LaunchAttempt], _ games: [Game], closest: Bool = false) -> [LaunchAttempt] {
        var proofs: [String: StartEvidence.Proof] = [:]
        for other in games where other.key != game.key {
            guard !closest || StartEvidence.kinship(game.kind, other.kind) >= 3 else { continue }
            let worked = other.works.filter { $0.split(separator: " ").dropFirst().allSatisfy { d3d11Switches.contains(String($0)) } }
            proofs[other.key] = StartEvidence.Proof(kind: other.kind, worked: Set(worked))
        }
        let scores = StartEvidence.sortScores(for: game.kind, excluding: game.key, proofs: proofs)
        return LaunchHealth.ordered(ladder, bySort: scores.mapValues(\.points))
    }

    // MARK: - Counting

    struct Tally {
        var hits = 0, wrong = 0, unproven = 0
        var tries = 0, noWay = 0
        var total: Int { hits + wrong + unproven }
        var quote: String { total == 0 ? "–" : "\(hits)/\(total) (\(Int((Double(hits) / Double(total) * 100).rounded())) %)" }
    }

    static func tally(_ games: [Game], _ ladder: (Game) -> [LaunchAttempt]) -> Tally {
        var tally = Tally()
        for game in games {
            let list = ladder(game)
            switch outcome(list.first?.id ?? "", game) {
            case .hit: tally.hits += 1
            case .wrong: tally.wrong += 1
            case .unproven: tally.unproven += 1
            }
            if let count = tries(list, game) { tally.tries += count } else { tally.noWay += 1 }
        }
        return tally
    }

    static func line(_ name: String, _ tally: Tally) -> String {
        "| \(name) | \(tally.quote) | \(tally.wrong) | \(tally.unproven) | \(tally.tries) | \(tally.noWay) |"
    }

    static func main() {
        TestDefaults.useWorkFolder()
        let path = CommandLine.arguments.dropFirst().first ?? "tests/StartGuessTest/fixtures/games.json"
        guard let data = FileManager.default.contents(atPath: path),
              let fixture = try? JSONDecoder().decode(Fixture.self, from: data) else {
            print("FAIL: \(path) unreadable")
            exit(1)
        }

        // The fixture is public: no home folders, no drive names, no Windows user folders.
        let text = String(decoding: data, as: UTF8.self)
        for leak in ["/Users/", "/Volumes/", "\\\\users\\\\", "C:/users", "/home/"] {
            check(!text.lowercased().contains(leak.lowercased()), "fixture names a personal path (\(leak))")
        }
        for game in fixture.games {
            check(Set(game.kind.apis.compactMap(GameAnalysis.API.init(rawValue:))).count == game.kind.apis.count,
                  "\(game.name): an API the analysis doesn't know")
            check(game.counts ? !game.works.isEmpty : true, "\(game.name): scored without a documented working way")
            check(Set(game.works.map(wayClass)).isDisjoint(with: game.fails.map(wayClass)), "\(game.name): a way both works and fails")
        }

        let scored = fixture.games.filter(\.counts)
        let setA = scored.filter { $0.featuresFrom == "evidence" }
        let setB = scored.filter { $0.featuresFrom != "evidence" }
        let analyses = Dictionary(uniqueKeysWithValues: fixture.games.map { ($0.key, analysis($0)) })
        func files(_ game: Game) -> [LaunchAttempt] { today(analyses[game.key]!) }
        func reports(_ game: Game) -> [LaunchAttempt] { today(analyses[game.key]!, hint: sourceHint(game)) }
        func ruled(_ names: [String]) -> (Game) -> [LaunchAttempt] { { withRules(names, $0, analyses[$0.key]!, files($0)) } }
        /// The reports first where they fit, as today; the rules where none does.
        func reportsAndRules(_ game: Game) -> [LaunchAttempt] {
            LaunchHealth.hinted(sourceHint(game), analysis: analyses[game.key]!, d3dMetal: true) == nil
                ? ruled(proposed)(game) : reports(game)
        }
        /// … the reports only where the files name no renderer at all (R5).
        func rulesThenReports(_ game: Game) -> [LaunchAttempt] {
            analyses[game.key]!.apis.isEmpty ? reports(game) : ruled(proposed)(game)
        }

        print("Measured on: \(fixture.measuredOn)")
        print("Games: \(scored.count) with a documented way (A, files read by Nightforge: \(setA.count); B, rebuilt from logs and docs: \(setB.count)); \(fixture.games.count - scored.count) shown, not counted")
        print("")
        print("| Weg-Wahl | Treffer | Fehlgriff | unbelegt | Versuche bis Bild | kein Weg auf der Leiter |")
        print("|---|---|---|---|---|---|")
        let variants: [(String, (Game) -> [LaunchAttempt])] = [
            ("Messlatte: immer WineD3D", { _ in [LaunchAttempt(graphics: .wined3d)] }),
            ("Messlatte: immer DXMT (Engine.defaultGraphics)", { [LaunchAttempt(graphics: .dxmt, arguments: analyses[$0.key]!.preferD3D11Arguments)] }),
            ("vor den Dateien (filesDecide: false)", { today(analyses[$0.key]!, filesDecide: false) }),
            ("heute: nur Dateien", files),
            ("heute: Dateien, Set A", files),
            ("heute: Dateien, Set B", files),
            ("heute: Dateien + Berichte", reports),
            ("heute: Dateien + Sortenlernen", { bySort($0, files($0), scored) }),
            ("heute: Dateien + Sortenlernen, nur gleiche Version", { bySort($0, files($0), scored, closest: true) }),
        ]
        var measured: [String: Tally] = [:]
        for (name, ladder) in variants {
            let games = name.hasSuffix("Set A") ? setA : name.hasSuffix("Set B") ? setB : scored
            let result = tally(games, ladder)
            measured[name] = result
            print(line(name, result))
        }
        for rule in rules {
            let result = tally(scored, ruled([rule.name]))
            measured[rule.name] = result
            print(line("+ \(rule.name) allein", result))
        }
        let filesAlone = tally(scored, ruled(fromFilesAlone))
        let combined = tally(scored, ruled(proposed))
        let combinedA = tally(setA, ruled(proposed))
        print(line("+ " + fromFilesAlone.joined(separator: "+") + " (nur Dateien)", filesAlone))
        let withReports = tally(scored, reportsAndRules)
        print(line("+ " + proposed.joined(separator: "+"), combined))
        print(line("+ " + proposed.joined(separator: "+") + ", Set A", combinedA))
        let reportsLast = tally(scored, rulesThenReports)
        print(line("+ " + proposed.joined(separator: "+") + " + Berichte, wo sie passen (wie heute)", withReports))
        print(line("+ " + proposed.joined(separator: "+") + ", Berichte nur ohne Datei-Befund (R5)", reportsLast))
        print(line("+ " + (proposed + ["R4"]).joined(separator: "+"), tally(scored, ruled(proposed + ["R4"]))))

        // What each rule changes, game by game.
        print("")
        print("| Regel | Merkmal | gewinnt | verliert |")
        print("|---|---|---|---|")
        for rule in rules {
            var gains: [String] = [], losses: [String] = []
            for game in fixture.games {
                let before = outcome(files(game).first?.id ?? "", game), after = outcome(ruled([rule.name])(game).first?.id ?? "", game)
                guard before != after || files(game) != ruled([rule.name])(game) else { continue }
                if !game.counts { gains.append("(\(game.name): Leiter \(ruled([rule.name])(game).map(\.id).joined(separator: ", ")))"); continue }
                if after == .hit, before != .hit { gains.append(game.name) }
                if before == .hit, after != .hit { losses.append("\(game.name) (\(after.rawValue))") }
            }
            print("| \(rule.name) | \(rule.feature) | \(gains.isEmpty ? "–" : gains.joined(separator: ", ")) | \(losses.isEmpty ? "–" : losses.joined(separator: ", ")) |")
        }

        // Every game: the first way today, with the reports, with the rules.
        print("")
        print("| Spiel | Set | Merkmale | belegt | heute: Dateien | + Berichte | + Sorte | + \(proposed.joined(separator: "+")) |")
        print("|---|---|---|---|---|---|---|---|")
        for game in fixture.games {
            let kind = game.kind
            let features = [kind.engine + (kind.engineVersion.map { " " + $0 } ?? ""), kind.apis.joined(separator: "+"),
                            kind.bits.map { "\($0) Bit" } ?? "", game.d3d12Program == true ? "DX12-Programm" : ""]
                .filter { !$0.isEmpty }.joined(separator: ", ")
            func cell(_ ladder: [LaunchAttempt]) -> String {
                let first = ladder.first?.id ?? "–"
                return "\(first) (\(outcome(first, game).rawValue))"
            }
            let set = game.counts ? (game.featuresFrom == "evidence" ? "A" : "B") : "–"
            print("| \(game.name) | \(set) | \(features) | \(game.works.joined(separator: ", ")) | \(cell(files(game))) | \(cell(reports(game))) | \(cell(bySort(game, files(game), scored))) | \(cell(ruled(proposed)(game))) |")
        }

        // The misses of the files alone, and which rule's feature would have caught each.
        print("")
        print("| Fehlgriff heute | gewählt | belegt | Merkmal, das es verraten hätte |")
        print("|---|---|---|---|")
        for game in scored where outcome(files(game).first?.id ?? "", game) != .hit {
            let fixing = rules.filter { outcome(ruled([$0.name])(game).first?.id ?? "", game) == .hit }
            let why = fixing.isEmpty ? "keins in GameKind" : fixing.map { "\($0.name): \($0.feature)" }.joined(separator: "; ")
            print("| \(game.name) | \(files(game).first?.id ?? "–") (\(outcome(files(game).first?.id ?? "", game).rawValue)) | \(game.works.joined(separator: ", ")) | \(why) |")
        }

        // Far Cry 3: 32 bit, Direct3D 9 beside 10 and 11. Its ladder has no WineD3D today, so the diagnosis
        // "Direct3D 9 failed, take WineD3D" had nowhere to go (13.12.2026); R3 gave it one, built in since package 2.
        if let farCry = fixture.games.first(where: { $0.key == "steam.220240" }) {
            check(files(farCry).last?.graphics == .wined3d && files(farCry).first?.graphics != .wined3d, "R3 is built in: WineD3D is Far Cry 3's last way, the first stays")
            check(ruled(["R3"])(farCry).contains { $0.graphics == .wined3d }, "R3 puts WineD3D on Far Cry 3's ladder")
        }

        // Pinned: the files alone pick 14 of 22 right today (13.12.2026), R1–R3 from the files 19, with
        // PCGamingWiki's DirectX fact 20. A change that picks fewer fails here; one that picks more raises the pin.
        let base = measured["heute: nur Dateien"]!
        check(base.hits >= 14, "the files alone picked \(base.hits), pinned 14")
        check(base.noWay == 0, "every counted game has a working way on its ladder today")
        check(filesAlone.hits >= 19, "R1–R3 from the files picked \(filesAlone.hits), pinned 19")
        check(combined.hits >= 20, "the proposed rules picked \(combined.hits), pinned 20")
        check(combined.hits > measured["Messlatte: immer WineD3D"]!.hits, "the rules beat WineD3D for everything")
        check(reportsLast.hits >= withReports.hits, "reports below the rules pick no fewer right than above them")
        for name in ["R1", "R2", "R2b"] {
            check(measured[name]!.hits > base.hits, "\(name) picks more right than the files alone")
        }

        print("")
        print(failures == 0 ? "StartGuessTest: all checks passed" : "StartGuessTest: \(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}
