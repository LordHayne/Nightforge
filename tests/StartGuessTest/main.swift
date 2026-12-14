import Foundation

// How often what Nightforge knows before a game's first start picks the way it runs on (docs/ENTWURF-SMARTER-START.md):
// the games in fixtures/games.json, each with what its files say (GameKind) and the ways documented to work and to fail,
// measured with the app's own decision (LaunchHealth.decide, `sorted`) and the way rules as they go out
// (profiles/way-rules.json). Profiles and what a game learned about itself stay out; reports and what games of the same
// sort proved come in as the app takes them. The measure counts the first way only – the first start is what the player
// sees. A first way that is neither documented to work nor to fail counts as a miss: it isn't known to work.
//
// Pinned at the end: a rule change, or a change to the ladder, that picks fewer ways right fails this series – before the
// list is signed. fixtures/blind.json holds games whose first way was written down from the rules before it was proven;
// they count apart ("blind"), and an empty list is no failure. The fixture's "soft" part holds games proven only by a start
// before the strict count of 13.12.2026 (StartEvidence.sinceStrict): shown apart ("weicher Beleg"), outside the quote and
// the sort learning, until a start by the strict count confirms them.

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
        /// Proven only before the strict count (`softAbout` in games.json): measured apart, never in the quote.
        var soft: [Game]?
    }

    struct Hint: Decodable {
        var graphics: String
        var source: String
    }

    struct Game: Decodable {
        var name: String
        var key: String
        var featuresFrom: String?
        var kind: GameKind
        var d3d12Program: Bool?
        var hint: Hint?
        var works: [String]
        var fails: [String]
        var proof: String?
        var scored: Bool?
        /// PCGamingWiki's DirectX versions where one is 12 (profiles/pcgw.json): a fact about the game.
        var pcgwDirectX: [String]?
        /// Blind games only: the first way written down before the game was started, and with the rules of which `changed`.
        var predicted: String?
        var predictedOn: String?
        var rulesChanged: String?
        /// Soft games only: why the proof is soft (the date, the count it came by).
        var softBecause: String?

        var counts: Bool { scored ?? true }
        var proven: Bool { !works.isEmpty || !fails.isEmpty }
        var facts: GameFacts { GameFacts(pcgwDirectX: pcgwDirectX) }
    }

    struct Blind: Decodable {
        var games: [Game]
    }

    /// profiles/mac.json; an entry that isn't a profile costs only itself, as in the app (ProfileDocument).
    struct MacList: Decodable {
        struct Lenient: Decodable {
            let profile: GameProfile?
            init(from decoder: Decoder) throws { profile = try? GameProfile(from: decoder) }
        }
        var games: [String: Lenient]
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

    /// Under winecx, as the test Macs run it: D3DMetal there, no Vulkan layer, no KosmicKrisp. `rules` nil: as up to 0.3.8.
    static func decided(_ game: Game, profile: GameProfile? = nil, report: Bool = false, rules: WayRules? = nil, facts: Bool = true,
                        filesDecide: Bool = true) -> LaunchHealth.Decided {
        LaunchHealth.decide(for: analysis(game), profile: profile, hint: report ? sourceHint(game) : nil, rules: rules,
                            facts: facts ? game.facts : GameFacts(), d3dMetal: true, vulkanLayer: false, kosmicKrisp: false,
                            filesDecide: filesDecide)
    }

    static func sourceHint(_ game: Game) -> SourceHint? {
        guard let hint = game.hint, let layer = GraphicsLayer(rawValue: hint.graphics) else { return nil }
        return SourceHint(graphics: layer, source: hint.source)
    }

    /// What games of the same sort teach, each game left out of its own lesson: their documented working ways as proofs
    /// (StartEvidence.sortScores). A way that worked only with a profile's arguments (It Takes Two's -dx12) proves the recipe,
    /// not the way, and is left out, as StartEvidence.speaksForItsWay does. `closest`: the least kinship that counts.
    static func sortPoints(_ game: Game, _ games: [Game], closest: Int) -> [String: Int] {
        var proofs: [String: StartEvidence.Proof] = [:]
        for other in games where other.key != game.key {
            let worked = other.works.filter { $0.split(separator: " ").dropFirst().allSatisfy { d3d11Switches.contains(String($0)) } }
            proofs[other.key] = StartEvidence.Proof(kind: other.kind, worked: Set(worked))
        }
        return StartEvidence.sortScores(for: game.kind, excluding: game.key, proofs: proofs, closest: closest).mapValues(\.points)
    }

    static func bySort(_ decided: LaunchHealth.Decided, _ game: Game, _ games: [Game], closest: Int = StartEvidence.closestKin) -> [LaunchAttempt] {
        LaunchHealth.sorted(decided.attempts, keepingFirst: decided.keepsFirst, bySort: sortPoints(game, games, closest: closest))
    }

    /// A candidate rule not in the list yet, measured on top of the app's ladder.
    struct Candidate {
        var name: String
        var feature: String
        var apply: (Game, GameAnalysis, [LaunchAttempt]) -> [LaunchAttempt]
    }

    static func front(_ ladder: [LaunchAttempt], _ way: LaunchAttempt) -> [LaunchAttempt] {
        [way] + ladder.filter { $0.id != way.id }
    }

    static let candidates: [Candidate] = [
        Candidate(name: "R2", feature: "eigene Engine mit DirectX 11 und 12, ohne eigenes DX12-Programm: DXMT zuerst, auch bei PCGamingWiki nur DX12") { _, analysis, ladder in
            analysis.engine == .other && analysis.apis.isSuperset(of: [.d3d11, .d3d12]) && analysis.d3d12Program == nil
                ? front(ladder, LaunchAttempt(graphics: .dxmt)) : ladder
        },
        Candidate(name: "R4", feature: "Unity 5 mit DirectX 11: DXVK zuerst (ein Spiel, wartet)") { _, analysis, ladder in
            guard analysis.engine == .unity, WayRule.Version(analysis.engineVersion)?.major == 5, analysis.usesD3D11 else { return ladder }
            return front(ladder, LaunchAttempt(graphics: .dxvk, arguments: analysis.preferD3D11Arguments))
        },
    ]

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

    static func read<T: Decodable>(_ type: T.Type, _ path: String) -> (T, Data)? {
        guard let data = FileManager.default.contents(atPath: path), let value = try? JSONDecoder().decode(type, from: data) else { return nil }
        return (value, data)
    }

    /// The fixtures are public: no home folders, no drive names, no Windows user folders.
    static func checkPublic(_ data: Data, _ name: String) {
        let text = String(decoding: data, as: UTF8.self).lowercased()
        for leak in ["/Users/", "/Volumes/", "\\\\users\\\\", "C:/users", "/home/"] {
            check(!text.contains(leak.lowercased()), "\(name) names a personal path (\(leak))")
        }
    }

    static func checkShape(_ game: Game) {
        check(Set(game.kind.apis.compactMap(GameAnalysis.API.init(rawValue:))).count == game.kind.apis.count,
              "\(game.name): an API the analysis doesn't know")
        check(Set(game.works.map(wayClass)).isDisjoint(with: game.fails.map(wayClass)), "\(game.name): a way both works and fails")
    }

    static func main() {
        TestDefaults.useWorkFolder()
        let paths = Array(CommandLine.arguments.dropFirst())
        let fixturePath = paths.first ?? "tests/StartGuessTest/fixtures/games.json"
        let rulesPath = paths.count > 1 ? paths[1] : "profiles/way-rules.json"
        let blindPath = paths.count > 2 ? paths[2] : "tests/StartGuessTest/fixtures/blind.json"
        let macPath = paths.count > 3 ? paths[3] : "profiles/mac.json"
        guard let (fixture, fixtureData) = read(Fixture.self, fixturePath) else {
            print("FAIL: \(fixturePath) unreadable")
            exit(1)
        }
        guard let rulesData = FileManager.default.contents(atPath: rulesPath), let fileRules = WayRules.decode(rulesData, origin: .app) else {
            print("FAIL: \(rulesPath) isn't a way-rules list this Nightforge reads")
            exit(1)
        }
        checkPublic(fixtureData, fixturePath)
        for game in fixture.games {
            checkShape(game)
            check(game.counts ? !game.works.isEmpty : true, "\(game.name): scored without a documented working way")
        }
        // Every rule in the list is one this Nightforge reads whole: one it can't would go out and do nothing.
        let written = ((try? JSONSerialization.jsonObject(with: rulesData)) as? [String: Any])?["rules"] as? [Any] ?? []
        check(written.count == fileRules.rules.count, "every rule in \(rulesPath) is read (\(fileRules.rules.count) of \(written.count))")

        let scored = fixture.games.filter(\.counts)
        let setA = scored.filter { $0.featuresFrom == "evidence" }
        let setB = scored.filter { $0.featuresFrom != "evidence" }
        func app(_ rules: WayRules, report: Bool = true, facts: Bool = true, sort: Bool = true) -> (Game) -> [LaunchAttempt] {
            { game in
                let made = decided(game, report: report, rules: rules, facts: facts)
                return sort ? bySort(made, game, scored) : made.attempts
            }
        }
        let now = app(fileRules)
        func legacy(_ game: Game) -> [LaunchAttempt] { decided(game).attempts }
        /// The reports first where they fit, as up to 0.3.8; the rules where none does.
        func reportsFirst(_ game: Game) -> [LaunchAttempt] {
            LaunchHealth.hinted(sourceHint(game), analysis: analysis(game), d3dMetal: true) == nil
                ? app(fileRules, report: false, sort: false)(game) : decided(game, report: true).attempts
        }

        print("Measured on: \(fixture.measuredOn)")
        print("Way rules: \(rulesPath), changed \(fileRules.changed): \(fileRules.rules.map(\.id).joined(separator: ", "))")
        let soft = fixture.soft ?? []
        print("Games: \(scored.count) with a documented way (A, files read by Nightforge: \(setA.count); B, rebuilt from logs and docs: \(setB.count)); \(fixture.games.count - scored.count) shown, not counted; \(soft.count) with a soft proof, apart")
        print("")
        print("| Weg-Wahl | Treffer | Fehlgriff | unbelegt | Versuche bis Bild | kein Weg auf der Leiter |")
        print("|---|---|---|---|---|---|")
        let variants: [(String, [Game], (Game) -> [LaunchAttempt])] = [
            ("Messlatte: immer WineD3D", scored, { _ in [LaunchAttempt(graphics: .wined3d)] }),
            ("Messlatte: immer DXMT (Engine.defaultGraphics)", scored, { [LaunchAttempt(graphics: .dxmt, arguments: analysis($0).preferD3D11Arguments)] }),
            ("bis 0.3.8, vor den Dateien (filesDecide: false)", scored, { decided($0, filesDecide: false).attempts }),
            ("bis 0.3.8: nur Dateien", scored, legacy),
            ("bis 0.3.8: nur Dateien, Set A", setA, legacy),
            ("bis 0.3.8: nur Dateien, Set B", setB, legacy),
            ("bis 0.3.8: Dateien + Berichte", scored, { decided($0, report: true).attempts }),
            ("bis 0.3.8: Dateien + Sortenlernen (jede Verwandtschaft)", scored, { bySort(decided($0), $0, scored, closest: 1) }),
            ("bis 0.3.8: Dateien + Sortenlernen nur gleiche Version (R6)", scored, { bySort(decided($0), $0, scored) }),
            ("way-rules.json ohne PCGamingWiki-Angabe", scored, app(fileRules, report: false, facts: false, sort: false)),
            ("way-rules.json", scored, app(fileRules, report: false, sort: false)),
            ("way-rules.json, Set A", setA, app(fileRules, report: false, sort: false)),
            ("way-rules.json, Berichte davor (wie bis 0.3.8)", scored, reportsFirst),
            ("way-rules.json + Berichte nur ohne Datei-Befund (R5)", scored, app(fileRules, sort: false)),
            ("**0.4 wie in der App: way-rules.json + R5 + Sortenlernen R6**", scored, now),
            ("eingebaute Regeln (falls keine Liste lesbar), wie in der App", scored, app(WayRules.builtIn)),
        ]
        var measured: [String: Tally] = [:]
        for (name, games, ladder) in variants {
            let result = tally(games, ladder)
            measured[name] = result
            print(line(name, result))
        }

        // What each rule of the list brings, measured against the list without it; and the bar every rule has to clear
        // (docs/ENTWURF-SMARTER-START.md 1): two documented games for it, none against it.
        print("")
        print("| Regel | Merkmal → Weg | greift bei | gewinnt | verliert |")
        print("|---|---|---|---|---|")
        for rule in fileRules.rules {
            var without = fileRules
            without.rules.removeAll { $0.id == rule.id }
            var gains: [String] = [], losses: [String] = []
            for game in scored {
                let (before, after) = (outcome(app(without)(game).first?.id ?? "", game), outcome(now(game).first?.id ?? "", game))
                if after == .hit, before != .hit { gains.append(game.name) }
                if before == .hit, after != .hit { losses.append("\(game.name) (\(after.rawValue))") }
            }
            let ruled = fixture.games.filter { fileRules.match(analysis($0), facts: $0.facts, d3dMetal: true)?.id == rule.id }
            let hits = ruled.filter { $0.counts && outcome(now($0).first?.id ?? "", $0) == .hit }
            let against = ruled.filter { $0.counts && outcome(now($0).first?.id ?? "", $0) == .wrong }
            let way = (rule.first.map { "\($0.rawValue) zuerst" } ?? "") + rule.add.map { " + \($0.rawValue)" }.joined()
            print("| \(rule.id) | → \(way) | \(ruled.map(\.name).joined(separator: ", ")) | \(gains.isEmpty ? "–" : gains.joined(separator: ", ")) | \(losses.isEmpty ? "–" : losses.joined(separator: ", ")) |")
            check(hits.count >= 2, "\(rule.id): at least two documented games speak for it (\(hits.count))")
            check(against.isEmpty, "\(rule.id): nothing in the measure against it (\(against.map(\.name).joined(separator: ", ")))")
            check(gains.count >= losses.count, "\(rule.id): it doesn't lower the quote")
        }

        // Candidates for the list, measured on top of today's ladder: not in the list until they clear the bar.
        print("")
        print("| Kandidat | Merkmal | gewinnt | verliert |")
        print("|---|---|---|---|")
        for candidate in candidates {
            var gains: [String] = [], losses: [String] = []
            for game in scored {
                let ladder = now(game)
                let (before, after) = (outcome(ladder.first?.id ?? "", game), outcome(candidate.apply(game, analysis(game), ladder).first?.id ?? "", game))
                if after == .hit, before != .hit { gains.append(game.name) }
                if before == .hit, after != .hit { losses.append("\(game.name) (\(after.rawValue))") }
            }
            print("| \(candidate.name) | \(candidate.feature) | \(gains.isEmpty ? "–" : gains.joined(separator: ", ")) | \(losses.isEmpty ? "–" : losses.joined(separator: ", ")) |")
        }

        // Every game: the first way up to 0.3.8, with the reports, and as 0.4 starts it.
        print("")
        print("| Spiel | Set | Merkmale | belegt | bis 0.3.8: Dateien | + Berichte | 0.4 | weil |")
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
            let made = decided(game, report: true, rules: fileRules)
            let set = game.counts ? (game.featuresFrom == "evidence" ? "A" : "B") : "–"
            print("| \(game.name) | \(set) | \(features) | \(game.works.joined(separator: ", ")) | \(cell(legacy(game))) | \(cell(decided(game, report: true).attempts)) | \(cell(now(game))) | \(made.from) |")
        }

        // The misses as 0.4 starts, and which candidate's feature would have caught each.
        print("")
        print("| Fehlgriff 0.4 | gewählt | belegt | Merkmal, das es verraten hätte |")
        print("|---|---|---|---|")
        for game in scored where outcome(now(game).first?.id ?? "", game) != .hit {
            let fixing = candidates.filter { outcome($0.apply(game, analysis(game), now(game)).first?.id ?? "", game) == .hit }
            let why = fixing.isEmpty ? "keins in GameKind" : fixing.map { "\($0.name): \($0.feature)" }.joined(separator: "; ")
            print("| \(game.name) | \(now(game).first?.id ?? "–") (\(outcome(now(game).first?.id ?? "", game).rawValue)) | \(game.works.joined(separator: ", ")) | \(why) |")
        }

        // Far Cry 3: 32 bit, Direct3D 9 beside 10 and 11. Its ladder had no WineD3D, so the diagnosis "Direct3D 9 failed,
        // take WineD3D" had nowhere to go (13.12.2026); R3 gave it one, built into the ladder since package 2.
        if let farCry = fixture.games.first(where: { $0.key == "steam.220240" }) {
            for ladder in [legacy(farCry), now(farCry)] {
                check(ladder.last?.graphics == .wined3d && ladder.first?.graphics != .wined3d, "R3 is built in: WineD3D is Far Cry 3's last way, the first stays")
            }
        }

        // A game with a profile tested on a Mac keeps its way: the rules stand below the profile.
        if let (mac, _) = read(MacList.self, macPath) {
            let profiles = Dictionary(uniqueKeysWithValues: mac.games.compactMap { key, value in value.profile.map { (key.lowercased(), $0) } })
            var compared = 0
            for game in fixture.games {
                let key = game.key.hasPrefix("steam.") ? String(game.key.dropFirst(6)) : game.key.lowercased()
                guard var profile = profiles[key], profile.graphics != nil else { continue }
                profile.source = "mac"
                compared += 1
                check(decided(game, profile: profile, report: true, rules: fileRules).attempts == decided(game, profile: profile, report: true).attempts,
                      "\(game.name): its tested profile's ways stay as they were")
            }
            check(compared >= 5, "the profiles of the measured games are compared (\(compared))")
        } else {
            check(false, "\(macPath) unreadable")
        }

        // Blind: games whose first way the rules gave before anyone knew whether it works. Written down from the start plan
        // line of their first start, proven afterwards; they never taught a rule (docs/LIVETEST-0.4.md, H9).
        if let (blind, blindData) = read(Blind.self, blindPath) {
            checkPublic(blindData, blindPath)
            var tally = Tally(), open: [String] = []
            for game in blind.games {
                checkShape(game)
                check(!(fixture.games + (fixture.soft ?? [])).contains { $0.key == game.key }, "\(game.name): in games.json, so not blind")
                let today = decided(game, report: true, rules: fileRules).attempts.first?.id ?? "–"
                guard game.proven else {
                    open.append("\(game.name) (Vorhersage \(game.predicted ?? "fehlt, heute: " + today))")
                    continue
                }
                guard let predicted = game.predicted, game.predictedOn != nil, game.rulesChanged != nil else {
                    check(false, "\(game.name): proven, but no prediction written down before (predicted, predictedOn, rulesChanged)")
                    continue
                }
                switch outcome(predicted, game) {
                case .hit: tally.hits += 1
                case .wrong: tally.wrong += 1
                case .unproven: tally.unproven += 1
                }
            }
            print("")
            print("blind: \(tally.hits)/\(tally.total)" + (tally.total == 0 ? " (noch kein Spiel belegt)" : ", \(tally.wrong) Fehlgriff, \(tally.unproven) unbelegt")
                  + (open.isEmpty ? "" : "; offen: " + open.joined(separator: ", ")))
        } else {
            check(false, "\(blindPath) unreadable")
        }

        // Soft proof: a way proven only before the strict count of 13.12.2026 (StartEvidence.sinceStrict). Shown with what
        // the app picks today, never in the quote above nor in the sort learning, until a start by the strict count
        // confirms it; then it moves to `games` and the pins rise (docs/ENTWURF-SMARTER-START.md, Nachmessung 14.12.).
        var softTally = Tally()
        var softRows: [String] = []
        for game in soft {
            checkShape(game)
            check(!game.works.isEmpty && game.softBecause?.isEmpty == false, "\(game.name): a soft proof names its way and why it's soft")
            check(!fixture.games.contains { $0.key == game.key }, "\(game.name): soft and counted at once")
            let first = now(game).first?.id ?? "–"
            switch outcome(first, game) {
            case .hit: softTally.hits += 1
            case .wrong: softTally.wrong += 1
            case .unproven: softTally.unproven += 1
            }
            softRows.append("\(game.name): 0.4 \(first) (\(outcome(first, game).rawValue)), bis 0.3.8 \(legacy(game).first?.id ?? "–") – \(game.softBecause ?? "")")
        }
        print("")
        print("weicher Beleg (zählt nicht in die Quote): \(softTally.hits)/\(softTally.total)" + (softRows.isEmpty ? "" : "; " + softRows.joined(separator: "; ")))

        // Pinned (13.12.2026; Gunman Contracts, raised to 21 of 23 on 14.12., stays a soft proof below until a start by the
        // strict count confirms it): up to 0.3.8 the files alone picked 14 of 22; the rules from the files 19, with
        // PCGamingWiki's DirectX fact 20, and so does the whole of 0.4 with the reports below the rules and the closer sort.
        // A change that picks fewer fails here; one that picks more raises the pin.
        let old = measured["bis 0.3.8: nur Dateien"]!
        let whole = measured["**0.4 wie in der App: way-rules.json + R5 + Sortenlernen R6**"]!
        check(old.hits >= 14, "up to 0.3.8 the files alone picked \(old.hits), pinned 14 (still the way for games with an anti-cheat)")
        check(measured["way-rules.json ohne PCGamingWiki-Angabe"]!.hits >= 19, "the rules without PCGamingWiki's fact picked \(measured["way-rules.json ohne PCGamingWiki-Angabe"]!.hits), pinned 19")
        check(measured["way-rules.json"]!.hits >= 20, "the rules picked \(measured["way-rules.json"]!.hits), pinned 20")
        check(whole.hits >= 20, "0.4 as the app starts picked \(whole.hits), pinned 20")
        check(whole.noWay == 0, "every counted game has a working way on its ladder")
        check(measured["eingebaute Regeln (falls keine Liste lesbar), wie in der App"]!.hits >= 20, "the built-in rules pick as many")
        check(soft.contains { $0.key == "steam.2421750" }, "Gunman Contracts stands apart as a soft proof (6.12.2026, before the strict count)")
        check(whole.hits > measured["Messlatte: immer WineD3D"]!.hits, "the rules beat WineD3D for everything")
        check(measured["way-rules.json + Berichte nur ohne Datei-Befund (R5)"]!.hits >= measured["way-rules.json, Berichte davor (wie bis 0.3.8)"]!.hits,
              "reports below the rules pick no fewer right than above them")

        print("")
        print(failures == 0 ? "StartGuessTest: all checks passed" : "StartGuessTest: \(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}
