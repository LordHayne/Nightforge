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
//
// The reports have a table of their own (3.2, 14.12.2026): per source, how often the report alone would pick the documented
// first way, and how often the documented way is on the ladder only because a report put a missing way at its end. Not
// pinned, so that a source getting better shows; pinned is that a report's way never changes the first way nor costs a try.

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
        /// The remedies (rule ids of StartDiagnosis) the game is documented to need for its way to run, `needsFrom` the source;
        /// [] where it is documented to run without one, nil where that isn't documented (not counted, "nicht belegt").
        var needs: [String]?
        var needsFrom: String?
        /// Ways that run once `needs` are in place, where without them they failed (My Time at Sandrock: DXMT with the Reflex remedy).
        var worksWithNeeds: [String]?
        /// File names in the game's folder that a rule of profiles/way-rules.json may ask (GameAnalysis.fileNames), as far as
        /// the fixture knows them: only the ones that matter for a documented remedy. nil: the names weren't looked at.
        var files: [String]?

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
        analysis.fileNames = game.files.map { Set($0.map { $0.lowercased() }) }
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

    /// The ways the game's report names that its ladder lacks (LaunchHealth.withReports, 3.2): the app puts them at the end,
    /// behind the order what games of its sort proved gives the rest (`LaunchHealth.startWays`).
    static func reportWays(_ made: LaunchHealth.Decided, _ game: Game) -> [LaunchAttempt] {
        LaunchHealth.withReports(made.attempts, reports: sourceHint(game).map { [$0] } ?? [], analysis: analysis(game), d3dMetal: true)
            .added.map(\.attempt)
    }

    /// The first way the report alone would give: its layer first on the ladder the files shape (`LaunchHealth.ways`), with the
    /// DirectX 11 switch that ladder gives it. Nil where the files leave it no first place (Direct3D 9 alone: Highball's DXMT
    /// for Left 4 Dead 2 and Dishonored).
    static func reportAlone(_ game: Game) -> LaunchAttempt? {
        guard let hint = sourceHint(game) else { return nil }
        let ladder = LaunchHealth.ways(analysis(game), first: hint.graphics, profile: nil, d3dMetal: true, vulkanLayer: false,
                                       kosmicKrisp: false, filesDecide: true)
        return ladder.first?.graphics == hint.graphics ? ladder.first : nil
    }

    static func sourceName(_ source: String) -> String {
        source == "pcgw" ? "PCGamingWiki (nur DirectX 12)" : SourceHint.name(of: source)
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

    // MARK: - The fixed rule: every remedy with its file feature, or the reason there is none

    struct RemedyFeatures: Decodable {
        struct Entry: Decodable {
            var id: String
            /// "file": a feature in the game's files, read by `file`'s `symbol`; "everyGame": the remedy is in every start;
            /// "none": no feature, `because` says why.
            var ahead: String
            var feature: String?
            var because: String?
            var file: String?
            var symbol: String?
        }
        var rules: [Entry]
        /// The app's own remedies, which no diagnosis rule gives (StartRecipe.ownRemedies): each with where the code holds it.
        var ownRemedies: [Entry]?
    }

    /// StartDiagnosis.rules and the table in `path` say the same ids; each entry names its feature and where the code reads it,
    /// or says why there is none (docs/ROADMAP.md, Startregeln: a new remedy comes with this entry and a test).
    static func checkRemedyFeatures(_ path: String) {
        guard let (table, data) = read(RemedyFeatures.self, path) else {
            check(false, "\(path) unreadable")
            return
        }
        checkPublic(data, path)
        let coded = StartDiagnosis.rules.map(\.id)
        let written = table.rules.map(\.id)
        check(Set(written).count == written.count, "\(path): a rule is listed twice")
        for id in coded where !written.contains(id) { check(false, "rule \(id) has no entry in \(path): its file feature, or why there is none") }
        for id in written where !coded.contains(id) { check(false, "\(path) lists \(id), which StartDiagnosis.rules no longer has") }
        for entry in table.rules {
            switch entry.ahead {
            case "file":
                check(entry.feature?.isEmpty == false, "\(entry.id): a file feature is named")
            case "everyGame", "none":
                check(entry.because?.isEmpty == false, "\(entry.id): says why (\(entry.ahead))")
            default:
                check(false, "\(entry.id): ahead is file, everyGame or none")
            }
            if let file = entry.file, let symbol = entry.symbol {
                let text = (try? String(contentsOfFile: file, encoding: .utf8)) ?? ""
                check(text.contains(symbol), "\(entry.id): \(symbol) is no longer in \(file)")
            } else {
                check(entry.ahead == "none", "\(entry.id): names the file and the symbol where the code reads it")
            }
        }
        let ahead = table.rules.filter { $0.ahead == "file" }.count
        // The app's own remedies, apart from the table's rules: the same ids as StartRecipe.ownRemedies, each with its reason and
        // the place the code holds it.
        let ownCoded = StartRecipe.ownRemedies(d3dMetalEngine: true).map(\.id), ownWritten = (table.ownRemedies ?? []).map(\.id)
        check(Set(ownWritten) == Set(ownCoded) && ownWritten.count == ownCoded.count,
              "\(path): ownRemedies list the app's own remedies (\(ownWritten) against \(ownCoded))")
        check(Set(ownWritten).isDisjoint(with: coded), "\(path): an own remedy isn't a rule of StartDiagnosis")
        for entry in table.ownRemedies ?? [] {
            check(entry.ahead == "everyGame" && entry.because?.isEmpty == false, "\(entry.id): an own remedy holds for every game on its ways and says why")
            let text = entry.file.flatMap { try? String(contentsOfFile: $0, encoding: .utf8) } ?? ""
            check(entry.symbol.map(text.contains) == true, "\(entry.id): \(entry.symbol ?? "its symbol") is in \(entry.file ?? "its file")")
        }
        print("")
        print("Regeln mit Abhilfe: \(coded.count); vorab am Dateimerkmal \(ahead), für jedes Spiel \(table.rules.filter { $0.ahead == "everyGame" }.count), "
              + "kein Merkmal \(table.rules.filter { $0.ahead == "none" }.count); eigene Abhilfen der App: \(ownWritten.count) (\(ownWritten.joined(separator: ", ")))")
    }

    // MARK: - Remedies before the first start

    /// Remedies that go into every start whatever the game (Engine.physXUpdateLoaderOff; the roots WindowsRoots puts into every
    /// prefix): they are in the prediction, and never counted as too many.
    static let forEveryGame: Set<String> = ["physx-update-loader", "untrusted-root"]
    /// The app's own remedies (StartRecipe.ownRemedies: Apple's nvapi64 and nvngx out on DXMT and DXVK under winecx): in every
    /// start on those ways of a game without an anti-cheat or a profile's word on the DLLs. In the prediction where they hold,
    /// and like `forEveryGame` never counted as too many (21.12.2026).
    static let ownRemedies = Set(StartRecipe.ownRemedies(d3dMetalEngine: true).map(\.id))

    /// The way rules the remedies are read from (profiles/way-rules.json, set once in `main`).
    nonisolated(unsafe) static var remedyRules = WayRules.builtIn

    /// The first start of `game` on `way` as the app makes it under winecx: the remedies StartRecipe.ahead gives (the place the app
    /// decides; `rules` the way rules', the app's own before them) and the recipe (StartRecipe.of with the way, the game's profile
    /// and no lesson yet). An anti-cheat or a cheat protection of its own as WayRules.locked reads it (the analysis, the profile,
    /// a block by app ID: ProfileStore.blockedDespiteVAC).
    static func firstStart(_ game: Game, way: LaunchAttempt, profile: GameProfile?, rules: WayRules) -> (ahead: StartRecipe.Ahead, recipe: StartRecipe) {
        let found = analysis(game)
        let appID = game.key.hasPrefix("steam.") ? Int(game.key.dropFirst(6)) : nil
        let locked = WayRules.locked(found, profile: profile, blocked: appID.map(ProfileStore.blockedDespiteVAC.contains) == true)
        let ahead = StartRecipe.ahead(rules: rules.remedies(found, facts: game.facts), layer: way.graphics, d3dMetalEngine: true,
                                      handsOff: locked, profile: profile, proven: false, provenRecipe: nil)
        let recipe = StartRecipe.of(way: way, learned: StartRecipe.Learned(), profile: profile, launcherSwitch: nil,
                                    d3dMetalEngine: true, ahead: ahead)
        return (ahead, recipe)
    }

    /// The rules whose remedy the app puts into the first start of `game` on `way` (`firstStart`), by name: the app's own by its
    /// id, a rule of the list that keeps nvapi64 and nvngx out as the Reflex rule's, the two kept out by the profile alone as
    /// "nvidia-interface".
    static func remedies(_ game: Game, way: LaunchAttempt, profile: GameProfile?) -> Set<String> {
        let (ahead, recipe) = firstStart(game, way: way, profile: profile, rules: remedyRules)
        let own = Set(ahead.applied.map(\.rule)).intersection(ownRemedies)
        let reflex = ahead.applied.contains { !ownRemedies.contains($0.rule) && $0.dllsOff.contains("nvapi64") && $0.dllsOff.contains("nvngx") }
        var rules = forEveryGame.union(own)
        if reflex { rules.insert(StartDiagnosis.reflexRule) }
        if !reflex, own.isEmpty, ["nvapi64", "nvngx"].contains(where: { recipe.dllOverrides[$0] == "" }) { rules.insert("nvidia-interface") }
        if !recipe.avx { rules.insert("illegal-instruction") }
        if !recipe.runtimes.isEmpty { rules.insert("missing-runtime") }
        return rules
    }

    /// Where nvapi64 and nvngx being out of the first start come from: the profile, a rule of the list, the app's own remedy.
    /// Empty when they aren't out.
    static func nvapiOffBy(_ game: Game, way: LaunchAttempt, profile: GameProfile?, rules: WayRules) -> [String] {
        let (ahead, recipe) = firstStart(game, way: way, profile: profile, rules: rules)
        guard ["nvapi64", "nvngx"].allSatisfy({ recipe.dllOverrides[$0] == "" }) else { return [] }
        let named = Set((profile?.dllOverrides ?? [:]).filter { $0.value.isEmpty }.keys.map(StartRecipe.Learned.dllName))
        return (named.isSuperset(of: ["nvapi64", "nvngx"]) ? ["Profil"] : [])
            + ahead.applied.filter { $0.dllsOff.contains("nvapi64") && $0.dllsOff.contains("nvngx") }.map(\.rule)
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
        let featuresPath = paths.count > 4 ? paths[4] : "tests/StartGuessTest/fixtures/remedy-features.json"
        guard let (fixture, fixtureData) = read(Fixture.self, fixturePath) else {
            print("FAIL: \(fixturePath) unreadable")
            exit(1)
        }
        guard let rulesData = FileManager.default.contents(atPath: rulesPath), let fileRules = WayRules.decode(rulesData, origin: .app) else {
            print("FAIL: \(rulesPath) isn't a way-rules list this Nightforge reads")
            exit(1)
        }
        remedyRules = fileRules
        checkPublic(fixtureData, fixturePath)
        for game in fixture.games {
            checkShape(game)
            check(game.needs == nil || game.needsFrom?.isEmpty == false, "\(game.name): needs come with their source")
            check(game.counts ? !game.works.isEmpty : true, "\(game.name): scored without a documented working way")
        }
        // Every rule in the list is one this Nightforge reads whole: one it can't would go out and do nothing.
        let written = ((try? JSONSerialization.jsonObject(with: rulesData)) as? [String: Any])?["rules"] as? [Any] ?? []
        check(written.count == fileRules.rules.count, "every rule in \(rulesPath) is read (\(fileRules.rules.count) of \(written.count))")

        let scored = fixture.games.filter(\.counts)
        let setA = scored.filter { $0.featuresFrom == "evidence" }
        let setB = scored.filter { $0.featuresFrom != "evidence" }
        /// `reportWays`: the ways the report names that the ladder lacks go at its end (3.2), as in the app.
        func app(_ rules: WayRules, report: Bool = true, facts: Bool = true, sort: Bool = true, reportWays: Bool = false) -> (Game) -> [LaunchAttempt] {
            { game in
                let made = decided(game, report: report, rules: rules, facts: facts)
                return (sort ? bySort(made, game, scored) : made.attempts) + (report && reportWays ? Self.reportWays(made, game) : [])
            }
        }
        let now = app(fileRules, reportWays: true)
        let beforeReportWays = app(fileRules)
        /// The rejected place: the report's way right behind the first – moved there where the ladder has it further back,
        /// put there where it lacks it.
        func reportSecond(_ game: Game) -> [LaunchAttempt] {
            let ladder = beforeReportWays(game)
            guard let way = reportAlone(game), ladder.count > 1, ladder.first?.graphics != way.graphics,
                  LaunchHealth.reportFits(way.graphics, analysis(game), d3dMetal: true) else { return ladder }
            let rest = ladder.dropFirst().filter { $0.graphics != way.graphics }
            return [ladder[0], ladder.first { $0.graphics == way.graphics } ?? LaunchAttempt(graphics: way.graphics, arguments: way.graphics == .d3dmetal ? [] : analysis(game).preferD3D11Arguments)] + rest
        }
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
            ("way-rules.json + R5 + Sortenlernen R6, ohne Wege aus Berichten (bis 14.12.)", scored, beforeReportWays),
            ("Weg aus dem Bericht direkt hinter dem ersten (verworfen)", scored, reportSecond),
            ("**0.4 wie in der App: way-rules.json + R5 + Sortenlernen R6 + Wege aus Berichten am Ende**", scored, now),
            ("eingebaute Regeln (falls keine Liste lesbar), wie in der App", scored, app(WayRules.builtIn, reportWays: true)),
        ]
        var measured: [String: Tally] = [:]
        for (name, games, ladder) in variants {
            let result = tally(games, ladder)
            measured[name] = result
            print(line(name, result))
        }

        // Way and remedy together (21.12.2026): what the app puts into the first start besides the way – the recipe's remedies –
        // against what the game is documented to need (`needs`; nil: not documented, not counted). The lines above stay as they
        // were: they count the way alone. Here a way that fails only for want of a remedy the app also gives counts as right
        // (`worksWithNeeds`), and a remedy missing or too many is counted apart.
        let macProfiles: [String: GameProfile] = {
            guard let (mac, _) = read(MacList.self, macPath) else { return [:] }
            return Dictionary(uniqueKeysWithValues: mac.games.compactMap { key, value in
                value.profile.map { profile in var profile = profile; profile.source = "mac"; return (key.lowercased(), profile) }
            })
        }()
        func profile(of game: Game) -> GameProfile? {
            macProfiles[game.key.hasPrefix("steam.") ? String(game.key.dropFirst(6)) : game.key.lowercased()]
        }
        struct FixTally {
            var games = 0, both = 0, wayOnly = 0, missing: [String] = [], extra: [String] = []
        }
        func fixes(_ games: [Game], _ name: String) -> FixTally {
            var tally = FixTally()
            print("")
            print("Abhilfe vorab, \(name) (für jedes Spiel in der Vorhersage: \(forEveryGame.sorted().joined(separator: ", ")); "
                  + "auf dxmt und dxvk ohne Cheat-Schutz, nie überflüssig: \(ownRemedies.sorted().joined(separator: ", "))):")
            print("| Spiel | Weg | Abhilfe vorhergesagt | belegt nötig | Urteil |")
            print("|---|---|---|---|---|")
            for game in games {
                guard let needs = game.needs, let way = now(game).first else { continue }
                tally.games += 1
                let given = remedies(game, way: way, profile: profile(of: game))
                let own = given.subtracting(forEveryGame)
                let missing = Set(needs).subtracting(given), extra = own.subtracting(needs).subtracting(ownRemedies)
                let wayRight = outcome(way.id, game) == .hit || (game.worksWithNeeds ?? []).map(wayClass).contains(wayClass(way.id))
                if wayRight && missing.isEmpty && extra.isEmpty { tally.both += 1 }
                if wayRight { tally.wayOnly += 1 }
                if !missing.isEmpty { tally.missing.append(game.name) }
                if !extra.isEmpty { tally.extra.append(game.name) }
                let verdict = [wayRight ? "Weg ok" : "Weg falsch", missing.isEmpty ? nil : "fehlt: " + missing.sorted().joined(separator: ", "),
                               extra.isEmpty ? nil : "überflüssig: " + extra.sorted().joined(separator: ", ")].compactMap { $0 }.joined(separator: "; ")
                print("| \(game.name) | \(way.id) | \(own.isEmpty ? "–" : own.sorted().joined(separator: ", ")) | "
                      + "\(needs.isEmpty ? "–" : needs.joined(separator: ", ")) | \(verdict) |")
            }
            print("Weg und Abhilfe richtig: \(tally.both)/\(tally.games); Weg richtig (mit der Abhilfe): \(tally.wayOnly)/\(tally.games); "
                  + "fehlende Abhilfe: \(tally.missing.count)\(tally.missing.isEmpty ? "" : " (" + tally.missing.joined(separator: ", ") + ")"); "
                  + "überflüssige Abhilfe: \(tally.extra.count)\(tally.extra.isEmpty ? "" : " (" + tally.extra.joined(separator: ", ") + ")")")
            return tally
        }
        let fixedHard = fixes(scored, "Spiele mit belegtem Weg")

        // The reports apart (docs/ENTWURF-SMARTER-START.md 3.2): how often each source alone would pick the documented first way,
        // and how often the documented way is on the ladder only because a report put it there. Not pinned: here it shows
        // when a source gets better.
        struct ReportTally {
            var games: [String] = [], unfit: [String] = [], added: [String] = [], onlyThus: [String] = []
            var alone = Tally(), app = 0
        }
        var bySource: [(String, ReportTally)] = []
        for source in ["highball", "agw", "pcgw", ""] {
            var count = ReportTally()
            for game in scored {
                guard let hint = sourceHint(game), source.isEmpty || hint.source == source else { continue }
                count.games.append(game.name)
                if let way = reportAlone(game) {
                    switch outcome(way.id, game) {
                    case .hit: count.alone.hits += 1
                    case .wrong: count.alone.wrong += 1
                    case .unproven: count.alone.unproven += 1
                    }
                } else {
                    count.unfit.append(game.name)
                }
                if outcome(now(game).first?.id ?? "", game) == .hit { count.app += 1 }
                let (without, with) = (beforeReportWays(game), now(game))
                if with.count > without.count { count.added.append(game.name) }
                if tries(without, game) == nil, tries(with, game) != nil { count.onlyThus.append(game.name) }
            }
            bySource.append((source.isEmpty ? "alle Berichte" : sourceName(source), count))
        }
        print("")
        print("| Bericht | Spiele mit Bericht | träfe allein den ersten Weg | Fehlgriff | unbelegt | passt nicht zu den Dateien | 0.4 trifft bei denselben | Weg ans Ende gesetzt | belegter Weg erst so auf der Leiter |")
        print("|---|---|---|---|---|---|---|---|---|")
        func names(_ list: [String]) -> String { list.isEmpty ? "0" : "\(list.count) (\(list.joined(separator: ", ")))" }
        for (name, count) in bySource {
            print("| \(name) | \(count.games.count) | \(count.alone.hits)/\(count.games.count) | \(count.alone.wrong) | \(count.alone.unproven) | \(names(count.unfit)) | \(count.app)/\(count.games.count) | \(names(count.added)) | \(names(count.onlyThus)) |")
        }
        // Where the report's way goes: where the first way misses, is the files' second way the documented one, or the report's?
        let misses = scored.filter { outcome(beforeReportWays($0).first?.id ?? "", $0) != .hit }
        let secondRight = misses.filter { game in beforeReportWays(game).dropFirst().first.map { outcome($0.id, game) == .hit } ?? false }
        let reportRight = misses.filter { game in reportAlone(game).map { outcome($0.id, game) == .hit } ?? false }
        print("")
        print("Wo der erste Weg danebenliegt (\(misses.count): \(misses.map(\.name).joined(separator: ", "))): der zweite Weg der Leiter ist belegt bei \(secondRight.count), der Weg eines Berichts bei \(reportRight.count)")

        // What each rule of the list brings, measured against the list without it; and the bar every rule has to clear
        // (docs/ENTWURF-SMARTER-START.md 1): two documented games for it, none against it.
        print("")
        print("| Regel | Merkmal → Weg | greift bei | gewinnt | verliert |")
        print("|---|---|---|---|---|")
        for rule in fileRules.rules where rule.picksWay {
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
            // A game the rule sends the wrong way needs a tested profile (profiles/mac.json) that names a way documented to
            // work: REANIMAL crashed on D3DMetal until 23.12.2026 and carried one for DXMT. Without one the rule falls.
            let uncovered = against.filter { game in
                guard let layer = profile(of: game)?.graphics else { return true }
                return !game.works.contains { $0.split(separator: " ").first.map(String.init) == layer.rawValue }
            }
            if !against.isEmpty { print("  \(rule.id), Ausnahme mit geprüftem Profil: \(against.filter { game in !uncovered.contains { $0.key == game.key } }.map(\.name).joined(separator: ", "))") }
            check(uncovered.isEmpty, "\(rule.id): nothing in the measure against it without a tested profile (\(uncovered.map(\.name).joined(separator: ", ")))")
            check(against.count * 3 <= hits.count, "\(rule.id): an exception stays one – \(against.count) against, \(hits.count) for it")
            check(gains.count >= losses.count, "\(rule.id): it doesn't lower the quote")
        }

        // Every game without itself (23.12.2026). The quote above counts the rules on the very games they were made from,
        // so it says how well they describe those games, not how well they guess a new one. Here a rule decides a game's
        // way only where it would stand in the list had nobody ever seen that game: two other counted games it sends a
        // documented way (the bar above), and a version boundary (`engineFrom`) no lower than the lowest version among
        // them. The sort learning already leaves the game itself out. A new rule that fits only the games it was read
        // from raises the quote above and leaves this one where it is.
        func withoutItself(_ game: Game) -> WayRules {
            var rules = fileRules
            rules.rules = fileRules.rules.compactMap { rule in
                guard rule.picksWay else { return rule }
                let others = scored.filter { other in
                    other.key != game.key && fileRules.match(analysis(other), facts: other.facts, d3dMetal: true)?.id == rule.id
                        && outcome(now(other).first?.id ?? "", other) == .hit
                }
                guard others.count >= 2 else { return nil }
                var rule = rule
                if let from = rule.engineFrom, let lowest = others.compactMap({ WayRule.Version($0.kind.engineVersion) }).min(), lowest > from {
                    rule.engineFrom = lowest
                }
                return rule
            }
            return rules
        }
        func unseen(_ game: Game) -> [LaunchAttempt] { app(withoutItself(game), reportWays: true)(game) }
        let withoutItselfTally = tally(scored, unseen)
        let fallen = scored.filter { outcome(now($0).first?.id ?? "", $0) == .hit && outcome(unseen($0).first?.id ?? "", $0) != .hit }
        print("")
        print("| Weg-Wahl | Treffer | Fehlgriff | unbelegt | Versuche bis Bild | kein Weg auf der Leiter |")
        print("|---|---|---|---|---|---|")
        print(line("0.4 wie in der App, jedes Spiel ohne sich selbst (Regel nur mit zwei anderen Spielen, Versionsgrenze beim niedrigsten davon)", withoutItselfTally))
        print("ohne sich selbst kein Treffer mehr: " + (fallen.isEmpty ? "–" : fallen.map { game in
            let first = unseen(game).first?.id ?? "–"
            return "\(game.name) (\(first), \(outcome(first, game).rawValue))"
        }.joined(separator: ", ")))
        let withItself = tally(scored, now)
        check(withoutItselfTally.hits <= withItself.hits, "a game never fares better without itself (\(withoutItselfTally.hits) against \(withItself.hits))")
        check(withoutItselfTally.noWay == 0, "without itself every counted game still has a working way on its ladder")
        check(withoutItselfTally.hits >= 18, "every game without itself: the rules picked \(withoutItselfTally.hits), pinned 18")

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

        var blindFixes = FixTally()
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
                    // An open prediction: written down whole before anyone starts the game, and it stays as written when
                    // the rules change – the line says where today's rules would pick another way.
                    check(game.predicted != nil && game.predictedOn != nil && game.rulesChanged != nil,
                          "\(game.name): an open prediction is written down whole (predicted, predictedOn, rulesChanged)")
                    let predicted = game.predicted ?? "fehlt"
                    open.append("\(game.name) (\(predicted), vorhergesagt am \(game.predictedOn ?? "?")"
                                + (wayClass(predicted) == wayClass(today) ? ")" : ", heute wäre es \(today))"))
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
            check(tally.total >= 3 && tally.hits >= 2, "blind: three games proven after their prediction, two of them hits (\(tally.hits) of \(tally.total))")
            check(open.count >= 1 || tally.total >= 8, "blind: predictions wait for games nobody has started yet (\(open.count) open)")
            // What today's app predicts for them – beside, never instead of, the blind line above.
            let blindFixed = fixes(blind.games, "blind (Vorhersage von heute, nicht die von damals)")
            blindFixes = blindFixed
            for game in blind.games {
                check(game.needs == nil || game.needsFrom?.isEmpty == false, "\(game.name): needs come with their source")
            }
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

        // nvapi64 and nvngx out, and from where (21.12.2026): every game documented to need them out (nvidia-interface,
        // nvidia-reflex) whose first way is DXMT or DXVK, with the list's rules and without them. Overwatch's come from its profile
        // (a game with a cheat protection of its own: the app's own remedy stays out), Sandrock's from the Reflex rule and the app's own.
        let noRules = WayRules(changed: fileRules.changed, rules: [], origin: .app)
        var nvapiRows: [String] = []
        for game in scored + (read(Blind.self, blindPath)?.0.games ?? []) {
            guard let needs = game.needs, !Set(needs).isDisjoint(with: ["nvidia-interface", StartDiagnosis.reflexRule]),
                  let way = now(game).first, [.dxmt, .dxvk].contains(way.graphics) else { continue }
            let with = nvapiOffBy(game, way: way, profile: profile(of: game), rules: fileRules)
            let without = nvapiOffBy(game, way: way, profile: profile(of: game), rules: noRules)
            nvapiRows.append("\(game.name) auf \(way.id): \(with.isEmpty ? "nicht aus" : with.joined(separator: ", "))"
                             + " (ohne Datei-Regeln: \(without.isEmpty ? "nicht aus" : without.joined(separator: ", ")))")
            check(!with.isEmpty && !without.isEmpty, "\(game.name): nvapi64 and nvngx out of its first start on \(way.id), with the list's rules and without")
        }
        print("")
        print("nvapi64/nvngx aus im ersten Start, woher: " + (nvapiRows.isEmpty ? "–" : nvapiRows.joined(separator: "; ")))
        check(nvapiRows.count >= 2, "Overwatch and Sandrock are both counted where nvapi64 and nvngx must be out (\(nvapiRows.count))")

        // Pinned (13.12.2026; Gunman Contracts, raised to 21 of 23 on 14.12., stays a soft proof below until a start by the
        // strict count confirms it): up to 0.3.8 the files alone picked 14 of 22; the rules from the files 19, with
        // PCGamingWiki's DirectX fact 20, and so does the whole of 0.4 with the reports below the rules and the closer sort.
        // 23.12.2026: one more each, REANIMAL no longer crashes on D3DMetal (wrapper/d3dmetal-registers.c).
        // A change that picks fewer fails here; one that picks more raises the pin.
        let old = measured["bis 0.3.8: nur Dateien"]!
        let whole = measured["**0.4 wie in der App: way-rules.json + R5 + Sortenlernen R6 + Wege aus Berichten am Ende**"]!
        // A way from a report only ever goes at the end (3.2): the first way stays, and no way of the files is pushed back.
        let withoutReportWays = measured["way-rules.json + R5 + Sortenlernen R6, ohne Wege aus Berichten (bis 14.12.)"]!
        for game in fixture.games + soft {
            let (with, without) = (now(game), beforeReportWays(game))
            check(Array(with.prefix(without.count)) == without, "\(game.name): the ways from its report only go at the end of the ladder")
        }
        check(whole.hits == withoutReportWays.hits && whole.tries <= withoutReportWays.tries && whole.noWay <= withoutReportWays.noWay,
              "the ways from reports change no first way and cost no try")
        check(old.hits >= 14, "up to 0.3.8 the files alone picked \(old.hits), pinned 14 (still the way for games with an anti-cheat)")
        check(measured["way-rules.json ohne PCGamingWiki-Angabe"]!.hits >= 20, "the rules without PCGamingWiki's fact picked \(measured["way-rules.json ohne PCGamingWiki-Angabe"]!.hits), pinned 20")
        check(measured["way-rules.json"]!.hits >= 21, "the rules picked \(measured["way-rules.json"]!.hits), pinned 21")
        check(whole.hits >= 21, "0.4 as the app starts picked \(whole.hits), pinned 21")
        check(whole.noWay == 0, "every counted game has a working way on its ladder")
        check(measured["eingebaute Regeln (falls keine Liste lesbar), wie in der App"]!.hits >= 21, "the built-in rules pick as many")
        // Way and remedy (21.12.2026): of the games with a documented need, every one gets its remedy and none gets one too many;
        // Overwatch's and Wukong's come from their profiles, Sandrock's from the Reflex module's file name (the rule reflex-module in profiles/way-rules.json).
        // A remedy rule (way-rules.json: dllsOff, avx) clears its own bar: at least one game documented to need the remedy that it
        // holds for, none documented to run without one (needs [] – not counted where nothing is documented).
        let allGames = fixture.games + soft + (read(Blind.self, blindPath)?.0.games ?? [])
        for rule in fileRules.rules where rule.isRemedy {
            let held = allGames.filter { rule.holds(for: analysis($0), facts: $0.facts) }
            let needing = held.filter { !($0.needs ?? []).isEmpty }, running = held.filter { $0.needs?.isEmpty == true }
            print("Abhilfe-Regel \(rule.id): greift bei \(held.map(\.name).joined(separator: ", ")); belegt nötig bei \(needing.count), belegt ohne bei \(running.count)")
            check(needing.count >= 1, "\(rule.id): at least one game documented to need its remedy (\(needing.count))")
            check(running.isEmpty, "\(rule.id): no game documented to run without it (\(running.map(\.name).joined(separator: ", ")))")
        }
        check(fixedHard.games >= 11 && fixedHard.both == fixedHard.games && fixedHard.missing.isEmpty && fixedHard.extra.isEmpty,
              "way and remedy: \(fixedHard.both)/\(fixedHard.games) right, missing \(fixedHard.missing), too many \(fixedHard.extra), pinned 11/11")
        check(blindFixes.games >= 1 && blindFixes.both == blindFixes.games && blindFixes.missing.isEmpty,
              "blind games' remedies as today's app gives them: \(blindFixes.both)/\(blindFixes.games), missing \(blindFixes.missing)")
        check(soft.contains { $0.key == "steam.2421750" }, "Gunman Contracts stands apart as a soft proof (6.12.2026, before the strict count)")
        check(whole.hits > measured["Messlatte: immer WineD3D"]!.hits, "the rules beat WineD3D for everything")
        check(measured["way-rules.json + Berichte nur ohne Datei-Befund (R5)"]!.hits >= measured["way-rules.json, Berichte davor (wie bis 0.3.8)"]!.hits,
              "reports below the rules pick no fewer right than above them")

        checkRemedyFeatures(featuresPath)

        print("")
        print(failures == 0 ? "StartGuessTest: all checks passed" : "StartGuessTest: \(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}
