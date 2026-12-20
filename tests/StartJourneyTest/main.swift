import Foundation

// Whether self-healing arrives over several Plays (docs/ENTWURF-SMARTER-START.md 2.6): tests/StartGuessTest measures the first
// way alone. The documented games, and every ladder the files can give with each of its ways as the only one that works, are
// played Play after Play in a simulated world (World.swift) until the game runs on a proven way – with players who wait, who
// leave a black screen after seconds, who only look in, and with what happens between two Plays. Properties, no single values:
// a way that works is found and kept, a broken one is never proven and is left, no Play and no row of Plays goes round in
// circles, and a way that isn't Nightforge's to change never changes. The same worlds in every run (Seeded).

@main
struct StartJourneyTest {
    static var failures: [String: Int] = [:]
    /// Other worlds, to look further than the series does: JOURNEY_SEED=1, 2, … (none in the chain).
    static let seed = ProcessInfo.processInfo.environment["JOURNEY_SEED"].flatMap(UInt64.init) ?? 0

    /// `property`: what was violated; the first two journeys of each are shown.
    static func check(_ condition: Bool, _ property: String, _ journey: Journey? = nil) {
        guard !condition else { return }
        failures[property, default: 0] += 1
        if failures[property]! <= 2 {
            print("FAIL: \(property)" + (journey.map { "\n   " + $0.trace.suffix(14).joined(separator: "\n   ") } ?? ""))
        }
    }

    struct Fixture: Decodable { var games: [Game] }

    struct Game: Decodable {
        struct Hint: Decodable { var graphics: String, source: String }
        var name: String
        var kind: GameKind
        var d3d12Program: Bool?
        var hint: Hint?
        var works: [String]
        var pcgwDirectX: [String]?
    }

    static var games: [Game] = []

    static func journey(_ game: Game) -> Journey {
        var analysis = GameAnalysis()
        analysis.apis = Set(game.kind.apis.compactMap(GameAnalysis.API.init(rawValue:)))
        analysis.engine = GameAnalysis.GameEngine(rawValue: game.kind.engine) ?? .other
        analysis.engineVersion = game.kind.engineVersion
        analysis.middleware = game.kind.middleware
        analysis.launcher = game.kind.launcher
        analysis.is64Bit = game.kind.bits.map { $0 == 64 }
        if game.d3d12Program == true { analysis.d3d12Program = "DX12.exe" }
        let journey = Journey(analysis)
        journey.facts = GameFacts(pcgwDirectX: game.pcgwDirectX)
        if let hint = game.hint, let layer = GraphicsLayer(rawValue: hint.graphics) {
            journey.reports = [SourceHint(graphics: layer, source: hint.source)]
        }
        return journey
    }

    /// "d3dmetal -dx12" is the way "d3dmetal" with a profile's argument.
    static func wayClass(_ id: String) -> String {
        id.split(separator: " ").filter { !$0.hasPrefix("-") || ["-dx11", "-d3d11", "-force-d3d11"].contains($0) }.joined(separator: " ")
    }

    struct Case {
        var name: String
        var make: () -> Journey
        var good: [String]
        /// What its other ways do, whatever the law plays.
        var bad: Way?
    }

    static let invented: [(name: String, apis: Set<GameAnalysis.API>, engine: GameAnalysis.GameEngine, version: String?, bits64: Bool, kosmicKrisp: Bool)] = [
        ("Unreal 4.20", [.d3d11, .d3d12], .unreal, "4.20", true, false), ("Unreal 5.3", [.d3d11, .d3d12], .unreal, "5.3", true, false),
        ("DirectX 11", [.d3d11], .other, nil, true, false), ("32 Bit, DirectX 9 und 11", [.d3d9, .d3d11], .other, nil, false, false),
        ("ohne Befund", [], .other, nil, true, false), ("ohne Befund, 32 Bit", [], .other, nil, false, false),
        ("DirectX 9, KosmicKrisp", [.d3d9], .other, nil, true, true),
    ]

    /// Games whose way is never Nightforge's to change (NextStart.handsOff): not on a journey, but in Laws.locked.
    static let handsOff: Set<String> = ["Overwatch", "Counter-Strike 2"]

    /// Direct3D 9 on a ladder without Wine's own Direct3D: only the diagnosis can name the way (Far Cry 3, 13.12.2026).
    static func onlyTheDiagnosisKnows(_ cases: [Case]) -> [Case] {
        cases.filter { one in !one.make().ladder().contains { $0.graphics == .wined3d } }.map { Case(name: $0.name + ", Direct3D 9", make: $0.make, good: ["wined3d"], bad: .direct3D9) }
    }

    static func cases() -> [Case] {
        games.filter { !$0.works.isEmpty && !handsOff.contains($0.name) }.map { game in Case(name: game.name, make: { journey(game) }, good: game.works.map(wayClass)) }
            + invented.flatMap { one -> [Case] in
                let make = { () -> Journey in
                    var analysis = GameAnalysis(apis: one.apis, engine: one.engine, engineVersion: one.version)
                    analysis.is64Bit = one.bits64
                    let journey = Journey(analysis)
                    journey.kosmicKrisp = one.kosmicKrisp
                    return journey
                }
                return make().ladder().map { way in Case(name: "\(one.name), nur \(way.id)", make: make, good: [way.id]) }
            }
    }

    // MARK: - The way there

    /// Plays a journey may take to the proof of a way that works. A player who is another one at every Play leaves two games in
    /// five within a minute, now and then just when it's on that way, and black screens too soon to tell: `unsteady`. It bounds
    /// that player's bad luck, not the app: in one world of sixty (JOURNEY_SEED) one of 1,500 such journeys took more than 40.
    static let limit = 12, unsteady = 60

    struct Score {
        var plays: [Int] = [], starts: [Int] = [], proven: [Int] = [], missed = 0, unproven = 0
        /// Not reached by a player who leaves every black screen too soon to tell (Player.leavesTooSoon).
        var tooSoon = 0

        static let head = "".padding(toLength: 32, withPad: " ", startingAt: 0) + "Reisen  Plays Ø  max  Starts Ø  max  nie  bewiesen Ø  max  nie"

        func row(_ name: String) -> String {
            func cell(_ text: String, _ width: Int) -> String { String(repeating: " ", count: max(0, width - text.count)) + text }
            func mean(_ list: [Int]) -> String { list.isEmpty ? "–" : String(format: "%.2f", Double(list.reduce(0, +)) / Double(list.count)) }
            func most(_ list: [Int]) -> String { list.max().map(String.init) ?? "–" }
            return name.padding(toLength: 32, withPad: " ", startingAt: 0) + cell("\(plays.count + missed)", 6) + cell(mean(plays), 9) + cell(most(plays), 5)
                + cell(mean(starts), 10) + cell(most(starts), 5) + cell("\(missed)", 5) + cell(mean(proven), 12) + cell(most(proven), 5) + cell("\(unproven)", 5)
        }
    }

    /// The bound on one Play: every way once, the same way again at most `NextStart.againLimit` times, the quiet second start.
    static func bounded(_ played: Played, _ journey: Journey) {
        check(!played.endless && played.starts.count <= journey.ladder().count + NextStart.againLimit + 1, "Ein Play startet zu oft", journey)
        check(Set(played.ways).count == played.ways.count, "Ein Play kehrt zu einem Weg zurück, der darin schon scheiterte", journey)
    }

    /// Plays until the game runs on a way that works, and until that way is proven.
    static func travel(_ journey: Journey, into score: inout Score, within limit: Int = limit, player: () -> Player) {
        var starts = 0, reached = false
        for play in 1...limit {
            let player = player()
            let played = journey.play(player)
            starts += played.starts.count
            bounded(played, journey)
            check(!played.confirmed || journey.kind(journey.now.way).good, "Ein kaputter Weg gilt als bewiesen", journey)
            if played.good, !reached {
                reached = true
                score.plays.append(play)
                score.starts.append(starts)
            }
            check(!played.good || player.justLooks || played.confirmed, "Ein Weg, auf dem lange gespielt wurde, gilt nicht als bewiesen", journey)
            if played.good, played.confirmed {
                score.proven.append(play)
                return
            }
        }
        if reached { score.unproven += 1 } else { score.missed += 1 }
    }

    static func world(_ journey: Journey, _ one: Case, good: Way = .works, bad: Way) {
        journey.otherwise = bad
        for way in one.good { journey.ways[way] = good }
    }

    static func mixedWorld(_ journey: Journey, _ one: Case, _ random: inout Seeded) {
        for way in journey.ladder() {
            journey.ways[way.id] = !way.arguments.isEmpty && random.chance(0.2) ? .refusesSwitch : Way.failures.randomElement(using: &random)!
        }
        for way in one.good { journey.ways[way] = [Way.works, .works, .secondTry, .needsInterfaceOff, .needsRuntime].randomElement(using: &random)! }
    }

    static func measureJourneys(_ cases: [Case]) {
        enum Who: String, CaseIterable { case patient = "wartet, spielt lange", changing = "jedes Mal anders", same = "immer gleich" }
        for who in Who.allCases {
            print("\n– Der Spieler: \(who.rawValue)")
            print(Score.head)
            for bad in Way.failures.map(Optional.some) + [.standsAtBox, .direct3D9, nil, .freezes] {
                var random = Seeded(state: 20_261_220 + seed), score = Score()
                for _ in 0..<(who == .patient && bad != nil ? 1 : 3) {
                    for one in bad == .direct3D9 ? onlyTheDiagnosisKnows(cases) : cases {
                        let journey = one.make()
                        if let bad { world(journey, one, bad: bad) } else { mixedWorld(journey, one, &random) }
                        let same = Player.any(&random)
                        let before = (score.missed, score.unproven)
                        travel(journey, into: &score, within: who == .changing ? unsteady : limit) { who == .patient ? .patient : who == .same ? same : .any(&random) }
                        if score.missed > before.0, who == .same, same.leavesTooSoon {
                            score.tooSoon += 1
                        } else {
                            check(score.missed == before.0, "Der Weg, der läuft, wird nie erreicht (\(who.rawValue))", journey)
                        }
                        check(score.unproven == before.1 || who == .same && same.justLooks, "Der Weg, der läuft, wird nie bewiesen (\(who.rawValue))", journey)
                    }
                }
                print(score.row("  " + (bad?.label ?? "alles gemischt")) + (score.tooSoon > 0 ? "   (\(score.tooSoon)× geht der Spieler jedes Mal zu früh)" : ""))
            }
        }
    }

    /// The way that works builds its shaders for 156 s before its picture: a player who gives up at the curtain's question
    /// now and then mustn't lose it at the first time. How often it's played to its proof depends on how often that player waits.
    static func measureLate(_ cases: [Case]) {
        print("\n– Der Weg, der läuft, zeigt sein Bild erst nach 156 s; der Spieler ist jedes Mal anders")
        print(Score.head)
        for bad in [Way.endsSilently, .hangs, .hangsBusy, .black] {
            var random = Seeded(state: 20_261_221 + seed), score = Score()
            for _ in 0..<3 {
                for one in cases {
                    let journey = one.make()
                    world(journey, one, good: .worksLate, bad: bad)
                    let before = score.missed
                    travel(journey, into: &score, within: unsteady) { .any(&random) }
                    check(score.missed == before, "Ein Weg, der lange lädt, wird nie erreicht", journey)
                }
            }
            print(score.row("  " + bad.label))
        }
    }

    static func main() {
        MemoryDefaults.use()
        try? FileManager.default.createDirectory(at: Journey.steam.appendingPathComponent("logs"), withIntermediateDirectories: true)
        let arguments = CommandLine.arguments
        guard arguments.count > 2, let data = FileManager.default.contents(atPath: arguments[1]),
              let fixture = try? JSONDecoder().decode(Fixture.self, from: data),
              let rules = FileManager.default.contents(atPath: arguments[2]).flatMap({ WayRules.decode($0, origin: .app) })
        else {
            print("FAIL: no fixture or rules")
            exit(1)
        }
        games = fixture.games
        Journey.rules = rules
        let began = Date()
        let cases = cases()
        measureJourneys(cases)
        measureLate(cases)
        Laws.run(cases)

        print(String(format: "\n%d Reisen, %.1f s", Journey.count, Date().timeIntervalSince(began)))
        for (property, count) in failures.sorted(by: { $0.value > $1.value }) { print("✗ \(count)× \(property)") }
        print(failures.isEmpty ? "✓ all checks passed" : "\(failures.count) properties failed")
        exit(failures.isEmpty ? 0 : 1)
    }
}
