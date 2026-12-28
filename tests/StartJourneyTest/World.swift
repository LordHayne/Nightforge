import Foundation
import ObjectiveC

// A simulated world for self-healing: what a game does on each of its ways, what the player does, and the start loop's
// course between them – LibraryModel.launch, survivesFirstSeconds, waitForPicture and confirmOnceDrawing – on a clock of the
// test's own. Every decision is the app's: the ladder (LaunchHealth.startWays), the watches (FirstSecondsWatch,
// PictureWatch, StillPicture), the judgements (earlyEnd, endedStart, verdict, watched, quitEnd, endedBriefly, review), the
// diagnosis and the next start (StartDiagnosis, CloserLook, LadderGrowth, NextStart). What's written here is only the order
// they are asked in and what Nightforge would see.
//
// Not played: the curtain and its sinking (the picture comes when the world says so), Steam's and the engine's restarts,
// EngineRollback (it has a series of its own), the root question, a window of the game's own that the player closes, what
// another company's launcher does while the start waits for it (StarterWait has its own), and a game that won't go away when
// it's ended.

/// Splitmix64: the same worlds in every run.
struct Seeded: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func chance(_ share: Double) -> Bool { Double.random(in: 0..<1, using: &self) < share }
}

/// The app's settings for this test: in memory, as thousands of Plays write them.
final class MemoryDefaults: UserDefaults {
    private var values: [String: Any] = [:]
    override func object(forKey name: String) -> Any? { values[name] }
    override func set(_ value: Any?, forKey name: String) { values[name] = value }
    override func set(_ value: Bool, forKey name: String) { values[name] = value }
    override func removeObject(forKey name: String) { values[name] = nil }
    override func data(forKey name: String) -> Data? { values[name] as? Data }
    override func string(forKey name: String) -> String? { values[name] as? String }
    override func stringArray(forKey name: String) -> [String]? { values[name] as? [String] }
    override func bool(forKey name: String) -> Bool { values[name] as? Bool ?? false }
    override func dictionaryRepresentation() -> [String: Any] { values }

    /// UserDefaults.standard from here on, as TestDefaults.useWorkFolder does it.
    static func use() {
        let memory = MemoryDefaults(suiteName: TestDefaults.domain("standard"))!
        let getter: @convention(block) (AnyObject) -> UserDefaults = { _ in memory }
        method_setImplementation(class_getClassMethod(UserDefaults.self, #selector(getter: UserDefaults.standard))!, imp_implementationWithBlock(getter))
    }
}

/// How a game behaves on one way.
enum Way: Hashable {
    case works
    /// Every other start ends before its picture, the first one too (ABZU, 10.11.2026: 2 of 7).
    case secondTry
    /// Works once the diagnosis has changed its recipe: NVIDIA's interface kept unloaded (Overwatch, 7.11.2026) …
    case needsInterfaceOff
    /// … or a runtime installed.
    case needsRuntime
    /// … or Rosetta's AVX hint off, and it ends without a word where the hint is on.
    case needsAVXOff
    /// Works, and builds its shaders for 156 s before its picture.
    case worksLate
    /// The graphics layer says it can't draw.
    case layerFails
    /// It draws with Direct3D 9, which on this way is DXVK's and gets no device (Alan Wake).
    case direct3D9
    /// Its box names DirectX 12, which this way doesn't have (Guardians of the Galaxy, 22.12.2026).
    case namesDirectX12
    /// It won't take the switch (Hogwarts Legacy).
    case refusesSwitch
    case endsSilently
    /// The same, after its first seconds.
    case endsLate
    /// The same, and with the AVX hint on it dies on an instruction Rosetta doesn't run.
    case illegalInstruction
    /// A crash dump no rule knows.
    case crashes
    /// A crash report 21 s after its picture, the black window stays (Dead Island 2).
    case crashesAfterPicture
    /// Gone 14 s after its picture, nothing in any log (GTFO).
    case goneAfterPicture
    /// A picture that never moves: no GPU work, no crash report.
    case black
    /// Draws for 40 s, its layer counting the frames, then its picture stands still for good: no crash report.
    case freezes
    /// The same, and its processes go by themselves a minute and a half later.
    case freezesAndGoes
    case hangs
    /// Hangs with the processor busy.
    case hangsBusy
    /// Stands at a window of its own, too small for a picture (an error box, a launcher's window): a question to the player.
    case standsAtBox

    var good: Bool { [.works, .secondTry, .needsInterfaceOff, .needsRuntime, .needsAVXOff, .worksLate].contains(self) }

    /// The ways to fail, for the tables and the random worlds.
    static let failures: [Way] = [.layerFails, .endsSilently, .endsLate, .crashes, .crashesAfterPicture, .goneAfterPicture, .black,
                                  .hangs, .hangsBusy]

    var label: String {
        switch self {
        case .works: return "läuft"
        case .secondTry: return "läuft beim zweiten Anlauf"
        case .needsInterfaceOff: return "läuft ohne NVIDIA-Schnittstelle"
        case .needsRuntime: return "läuft mit Laufzeit"
        case .needsAVXOff: return "läuft ohne AVX"
        case .worksLate: return "läuft, Bild nach 156 s"
        case .layerFails: return "Grafikfehler vor dem Bild"
        case .direct3D9: return "Direct3D 9 ohne Gerät"
        case .namesDirectX12: return "verlangt DirectX 12"
        case .refusesSwitch: return "lehnt Schalter ab"
        case .endsSilently: return "endet still nach 5 s"
        case .endsLate: return "endet still nach 50 s"
        case .illegalInstruction: return "unbekannter Befehl, endet auch ohne AVX"
        case .crashes: return "Absturz vor dem Bild"
        case .crashesAfterPicture: return "Absturz 21 s nach dem Bild"
        case .goneAfterPicture: return "weg 14 s nach dem Bild"
        case .black: return "schwarzes Standbild"
        case .freezes: return "friert nach 40 s Bild ein"
        case .freezesAndGoes: return "friert ein und endet"
        case .hangs: return "hängt ohne Bild"
        case .hangsBusy: return "hängt ohne Bild, rechnet"
        case .standsAtBox: return "steht an einem kleinen Fenster"
        }
    }
}

/// What one start shows, in seconds since it began: all Nightforge can go by.
struct Show {
    var good = false
    /// A window of a picture's size, the curtain sinks.
    var picture: Double?
    /// Only a small window.
    var box = false
    /// Until when it hands the GPU work.
    var drawsUntil = Double.infinity
    /// Its processes are gone by themselves.
    var ends = Double.infinity
    /// It leaves a crash report.
    var report = Double.infinity
    /// Its graphics layer says it can't draw.
    var layerFails = Double.infinity
    /// When a player sees that nothing moves any more; nil: at its picture.
    var freezes: Double?
    var busy = false
    var finding = StartFinding()

    /// `start`: how many times the game was started on this way, this one included.
    init(_ way: Way, start: Int, recipe: StartRecipe) {
        switch way {
        case .secondTry where start % 2 == 1: ends = 5
        case .needsInterfaceOff where recipe.dllOverrides["nvapi64"] != "":
            ends = 8
            report = 8
            finding.dumps = [CrashDump(code: CrashDump.accessViolation, address: 0, module: nil,
                                       stack: [.init(module: "nvapi64.dll", offset: 0x1120), .init(module: "game.exe", offset: 0x113C)],
                                       modules: ["game.exe", "nvapi64.dll"])]
        case .needsRuntime where !recipe.runtimes.contains("vcrun2022"):
            ends = 3
            finding.missingRuntimes = ["vcrun2022"]
        case .needsAVXOff where recipe.avx: ends = 5
        case .works, .secondTry, .needsInterfaceOff, .needsRuntime, .needsAVXOff:
            good = true
            picture = 12
        case .worksLate:
            good = true
            picture = 156
            busy = true
        case .layerFails:
            layerFails = 4
            finding.graphicsFailed = true
        case .direct3D9:
            ends = 6
            finding.direct3D9Failed = true
        case .namesDirectX12:
            ends = 5
            finding.messages = ["Kein geeigneter D3D12 Adapter gefunden. Bitte prüfe die minimalen Voraussetzungen auf der Verkaufsseite."]
        case .refusesSwitch:
            ends = 6
            finding.messages = ["-d3d12, -d3d11, -vulkan, -opengl mutually exclusive"]
        case .endsSilently: ends = 5
        case .endsLate: ends = 50
        case .illegalInstruction:
            ends = 5
            finding.illegalInstruction = recipe.avx
        case .crashes:
            ends = 8
            report = 8
            finding.dumps = [CrashDump(code: CrashDump.accessViolation, address: 0, module: .init(module: "game.exe", offset: 0x10), stack: [],
                                       modules: ["game.exe"])]
        case .crashesAfterPicture:
            picture = 12
            drawsUntil = 33
            report = 33
        case .goneAfterPicture:
            picture = 12
            ends = 26
        case .black:
            picture = 12
            drawsUntil = 13
        case .freezes, .freezesAndGoes:
            picture = 12
            drawsUntil = 52
            freezes = 52
            if way == .freezesAndGoes { ends = 142 }
        case .hangs: break
        case .hangsBusy: busy = true
        case .standsAtBox: box = true
        }
    }
}

/// What the player does in one Play.
struct Player {
    enum End { case nightforge, menu }
    /// How long after the picture a game that works is played, and how it's left.
    var stays: Double = 1800
    var end = End.menu
    /// How long after the picture a game that shows nothing but black is left, through Nightforge.
    var patience: Double = 240
    /// How long a start without a picture is waited for before it's quit through Nightforge; the curtain asks after a minute.
    var nerve: Double = 900
    /// Keys and pointer move all the time: nobody sits still before a black screen.
    var fidgets = false
    /// Nightforge is quit this long after the picture (or the start, without one) while the game runs on: nobody watches.
    var nightforgeQuits: Double?
    /// Plays it again the moment it's gone: the last start's watch is ended by that Play (LibraryModel.endStartWatch).
    var again = false

    static let patient = Player()

    static func any(_ random: inout Seeded) -> Player {
        var player = Player()
        player.stays = random.chance(0.6) ? 1800 : Double.random(in: 5...55, using: &random)
        player.end = random.chance(0.5) ? .menu : .nightforge
        player.patience = random.chance(0.5) ? Double.random(in: 8...40, using: &random) : Double.random(in: 60...240, using: &random)
        player.nerve = random.chance(0.5) ? Double.random(in: 62...120, using: &random) : 900
        player.fidgets = random.chance(0.5)
        return player
    }

    /// When it's quit through Nightforge without a picture.
    var asked: Double { max(nerve, 62) }
    /// Waits long enough for its picture.
    func sees(_ show: Show) -> Bool { show.picture.map { $0 < asked } ?? false }

    /// Leaves every game within a minute.
    var justLooks: Bool { stays < 60 }
    /// Leaves a black screen before anything can tell it from a loading screen: the first look at the game's GPU work comes
    /// with the end of its first seconds, and it takes ten seconds without any (StillPicture.stands).
    var leavesTooSoon: Bool { patience < 36 }

    var label: String {
        var parts = [stays >= 60 ? "spielt lange" : "geht nach \(Int(stays)) s (\(end == .menu ? "Menü" : "Nightforge"))"]
        if patience < 900 { parts.append("Schwarz \(Int(patience)) s\(fidgets ? ", bewegt die Maus" : "")") }
        if nerve < 900 { parts.append("ohne Bild \(Int(nerve)) s") }
        if let nightforgeQuits { parts.append("Nightforge nach \(Int(nightforgeQuits)) s zu") }
        return parts.joined(separator: ", ")
    }
}

/// What one Play came to.
struct Played {
    struct Start { var way: String; var kind: Way; var good: Bool }
    var starts: [Start] = []
    /// Its last start was one of a way that works, with its picture.
    var good = false
    var gaveUp = false
    /// More starts than any Play may take: the loop didn't end.
    var endless = false
    var confirmed = false
    /// The ways in the order they had their start; the same one again at once counts once (CurtainCount.note).
    var ways: [String] {
        var started: [String] = []
        for start in starts { _ = CurtainCount.note(&started, way: start.way) }
        return started
    }

    var line: String { starts.map { "\($0.way) [\($0.kind.label)]" }.joined(separator: " → ") + (gaveUp ? " → aufgegeben" : "") + (confirmed ? " ✓" : "") }
}

/// One game on one Mac, from Play to Play.
final class Journey {
    static var count = 0
    static let steam = FileManager.default.temporaryDirectory.appendingPathComponent("journey-steam", isDirectory: true)
    static var rules = WayRules.builtIn
    static let stamp: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter
    }()

    let id: GameID
    var analysis: GameAnalysis
    var facts = GameFacts()
    var profile: GameProfile?
    var reports: [SourceHint] = []
    /// What games of its sort have proven, as points per way.
    var sort: [String: Int] = [:]
    /// An anti-cheat or a cheat protection of its own (NextStart.handsOff).
    var locked = false
    /// The player's own choice of a layer.
    var fixed: GraphicsLayer?
    var d3dMetal = true
    var kosmicKrisp = false
    var engine = "winecx@1"
    /// Per way (its id), and what any other does.
    var ways: [String: Way] = [:]
    var otherwise = Way.endsSilently
    /// What its next starts do instead, one each.
    var once: [Way] = []

    var clock = Journey.stamp.date(from: "2026-12-20 08:00:00")!
    private var startsOn: [String: Int] = [:]
    private var reported: Date?
    /// The Plays so far, for a failed property.
    var trace: [String] = []
    private var plays = 0

    init(_ analysis: GameAnalysis) {
        Journey.count += 1
        id = .steam(5_000_000 + Journey.count)
        self.analysis = analysis
    }

    /// The game's ways as LibraryModel.insight and launch have them.
    func ladder() -> [LaunchAttempt] {
        let ways = LaunchHealth.startWays(for: analysis, profile: profile, hint: reports.first, reports: reports, game: id, preset: .automatic,
                                          sort: sort, rules: WayRules.forGame(Self.rules, locked: locked), facts: facts,
                                          d3dMetal: d3dMetal, vulkanLayer: false, kosmicKrisp: kosmicKrisp)
        return LaunchHealth.ladder(ways.attempts, preset: .automatic, profile: profile, hint: ways.hint)
    }

    /// The way its next start takes, and whether it's proven.
    var now: (way: String, confirmed: Bool) {
        let attempts = ladder(), now = LaunchHealth.current(id, attempts)
        return (attempts[now.index].id, now.confirmed)
    }

    func kind(_ way: String) -> Way { ways[way] ?? otherwise }

    @discardableResult
    func play(_ player: Player = .patient) -> Played {
        clock += 3600
        plays += 1
        var played = launch(player)
        if fixed == nil { played.confirmed = now.confirmed }
        trace.append("\(plays). \(played.line)  (\(player.label))")
        return played
    }

    /// LibraryModel.launch, from Play to the moment it lets go of the game.
    private func launch(_ player: Player) -> Played {
        var played = Played()
        var attempts = ladder()
        let automatic = fixed == nil
        if automatic {
            review(attempts)
        }
        var quietlyAgain = false, looksCloser = false, sameWayAgain = 0
        var lookedAtProven: String?
        var waysWithoutAVX: Set<String> = []
        while true {
            guard played.starts.count < 30 else {
                played.endless = true
                return played
            }
            // The start, as LibraryModel.launch makes it.
            let learned = LearnedFixes.learned(id)
            var attempt = LaunchAttempt(graphics: fixed ?? Engine.defaultGraphics)
            var proven = false
            if automatic {
                let now = LaunchHealth.current(id, attempts)
                attempt = attempts[now.index]
                proven = now.confirmed
                if !proven { LaunchHealth.recordStart(id, attempts, at: clock) }
            }
            let way = attempt.id
            let recipe = StartRecipe.of(way: attempt, learned: learned, profile: profile, d3dMetalEngine: true)
            if automatic {
                LaunchHealth.adoptRecipe(id, attempts, recorded: nil, starting: recipe)
                if proven, !LaunchHealth.holds(id, attempts, for: recipe) {
                    proven = false
                    LaunchHealth.recipeChanged(id, attempts)
                    LaunchHealth.recordStart(id, attempts, at: clock)
                }
            }
            startsOn[way, default: 0] += 1
            if !recipe.avx { waysWithoutAVX.insert(way) }
            let kind = once.isEmpty ? kind(way) : once.removeFirst()
            let show = Show(kind, start: startsOn[way]!, recipe: recipe)
            played.starts.append(.init(way: way, kind: kind, good: show.good))
            played.good = show.good && player.sees(show)
            let start = Start(journey: self, show: show, layer: attempt.graphics, player: player)

            // Its first seconds, and the wait for its picture on a way not proven.
            var firstSeconds = start.firstSeconds()
            var hung = false, idled = false
            if firstSeconds == .survived,
               LaunchHealth.waitsForPicture(onLadder: automatic && !attempts.isEmpty, proven: proven, ownLauncher: analysis.launcher != nil,
                                            antiCheat: !analysis.antiCheat.isEmpty) {
                let waited = start.waitForPicture()
                idled = waited.idled
                switch waited.end {
                case .picture: break
                case .gone: firstSeconds = .ended
                case .hung: (firstSeconds, hung) = (.ended, true)
                }
            }
            if firstSeconds != .ended {
                start.watch(attempts: automatic ? attempts : [], way: way, recipe: recipe, wasConfirmed: proven, locked: locked)
                start.over()
                return played
            }
            start.over()
            if start.byPlayer {
                start.playerQuit(attempts: automatic ? attempts : [], way: way, recipe: recipe, locked: locked, idled: idled)
                return played
            }
            // What comes after it, in the loop's order.
            let graphicsFailed = show.finding.graphicsFailed, drew = start.showed, crashReport = drew && start.crashReport
            let outcome = LaunchHealth.earlyEnd(trusted: proven, graphicsFailed: graphicsFailed, crashed: proven && !drew && start.crashReport,
                                                drew: drew, pictureFor: start.stood, crashReport: crashReport,
                                                shortEndsBefore: proven ? LaunchHealth.shortEnds(id, attempts) : 0)
            switch LaunchHealth.endedStart(outcome, drew: drew, graphicsFailed: graphicsFailed, atOwnQuestion: false) {
            case .worked:
                if automatic { LaunchHealth.confirm(id, attempts, way: way, recipe: recipe) }
                return played
            case .brief, .ownQuestion:
                if automatic {
                    _ = LaunchHealth.endedBriefly(id, attempts, way: way, locked: locked, crashReport: crashReport,
                                                  playerAtIt: !crashReport && start.playerAtIt)
                }
                return played
            case .failed: break
            }
            var finding = show.finding
            finding.hung = hung
            finding.layer = attempt.graphics
            let found = locked ? nil : StartDiagnosis.diagnose(finding)
            let quietly = proven && LaunchHealth.startsAgainQuietly(outcome, alreadyAgain: quietlyAgain, ownLauncher: analysis.launcher != nil,
                                                                    antiCheat: !analysis.antiCheat.isEmpty)
            if proven {
                LaunchHealth.noteProvenFailed(id, attempts, outcome: outcome)
                if outcome == .keep, !quietly { return played }
            }
            if quietly {
                quietlyAgain = true
                continue
            }
            let antiCheat = found == nil || !analysis.antiCheat.isEmpty
            var before = StartFinding(messages: finding.messages, missingRuntimes: finding.missingRuntimes,
                                       illegalInstruction: finding.illegalInstruction)
            (before.graphicsFailed, before.direct3D9Failed, before.layer) = (graphicsFailed, finding.direct3D9Failed, attempt.graphics)
            let decides = antiCheat ? NextStart.asBefore(StartDiagnosis.diagnose(before)) : found ?? []
            let index = automatic ? LaunchHealth.current(id, attempts).index : 0
            let wasProven = proven || lookedAtProven == way
            let look = !automatic ? CloserLook.Step.none
                : CloserLook.step(unexplained: found.map(StartDiagnosis.unexplained) ?? false, antiCheat: antiCheat, carried: looksCloser,
                                  takenBefore: CloserLook.taken(id, engine: engine), canCarry: true, lastWay: index + 1 >= attempts.count,
                                  proven: wasProven)
            if automatic, !locked, let grown = LadderGrowth.grown(ladder: attempts, index: index, found: decides, antiCheat: antiCheat, d3dMetal: d3dMetal) {
                attempts = grown.ladder
                LadderGrowth.keep(grown.added, for: id)
            }
            var next = NextStart.after(NextStart.Failed(ladder: !automatic ? [] : locked ? [attempts[index]] : attempts, index: locked ? 0 : index,
                                                        proven: wasProven, learned: learned, recipe: recipe, found: decides, antiCheat: antiCheat,
                                                        againSoFar: sameWayAgain, look: look))
            let ruledOut = automatic && !locked ? NextStart.ruledOut(by: decides, in: attempts, at: index) : []
            if automatic { next = LaunchHealth.within(played.ways, next: next, id, attempts, ruledOut: ruledOut, locked: locked) }
            switch next {
            case .again(let changed, let why):
                sameWayAgain += 1
                if why == [NextStart.closerLook] {
                    if wasProven { lookedAtProven = way }
                    looksCloser = true
                    CloserLook.noteTaken(id, engine: engine)
                } else if changed != learned {
                    LearnedFixes.keep(changed, for: id)
                }
            case .noOtherWay, .keepsItsPlace:
                return played
            case .way(let other, _):
                if look == .nextWay {
                    looksCloser = true
                    CloserLook.noteTaken(id, engine: engine)
                }
                LaunchHealth.advance(id, attempts, to: other, ruledOut: ruledOut, locked: locked)
            case .giveUp:
                LaunchHealth.startOver(id, attempts, locked: locked)
                if let back = learned.withAVXBack(after: played.ways, withoutAVX: waysWithoutAVX) { LearnedFixes.keep(back, for: id) }
                played.gaveUp = true
                return played
            }
        }
    }

    /// A Play whose game hands its start to another company's launcher (Ubisoft Connect: Far Cry 3, 13.12.2026), which signs in,
    /// takes too long or ends: StarterWait tells the player, and nothing is judged.
    func playThroughStarter(for minutes: Double) {
        clock += 3600
        plays += 1
        let attempts = ladder(), way = now
        review(attempts)
        if !way.confirmed { LaunchHealth.recordStart(id, attempts, at: clock) }
        LaunchHealth.handedToStarter(id, attempts)
        steamLog(from: clock, to: clock.addingTimeInterval(minutes * 60))
        clock += minutes * 60
        trace.append("\(plays). \(way.way) → Starter davor, \(Int(minutes)) min")
    }

    /// Steam's word of the game's last start and end, on disk once it's asked for.
    private var steamLog = ""

    func steamLog(from start: Date, to end: Date) {
        steamLog = [(start, "added :"), (end, "removed:")].map { at, what in
            "[\(Self.stamp.string(from: at))] Game process \(what) AppID \(id.steamAppID ?? 0) \"game.exe\", ProcID 100"
        }.joined(separator: "\n")
    }

    /// What the next Play does first: how the last start went that nobody watched to its end.
    func review(_ attempts: [LaunchAttempt]) {
        guard !LaunchHealth.current(id, attempts).confirmed else { return }
        try? Data(steamLog.utf8).write(to: Self.steam.appendingPathComponent("logs/console_log.txt"))
        LaunchHealth.review(id, attempts, steamRoot: Self.steam, locked: locked) { since in self.reported.map { $0 >= since } ?? false }
    }

    /// One start between its first second and its end.
    final class Start {
        enum Wait { case picture, gone, hung }

        private let journey: Journey
        private let show: Show
        private let layer: GraphicsLayer
        private let player: Player
        private let began: Date
        private var t: Double = 0
        private var lastSeen: Date?
        /// The player quits it through Nightforge; it is gone, by whatever.
        private var quitAt = Double.infinity
        private var gone: Double
        private(set) var byPlayer = false
        /// The player leaves it through its own menu: no word of that reaches Nightforge.
        private var throughMenu = false

        /// The player used the controls while its picture stood (HandsWatch): who leaves through the game's menu did, and so
        /// did who moves the mouse all the time.
        var playerAtIt: Bool { showed && (throughMenu || player.fidgets) }

        init(journey: Journey, show: Show, layer: GraphicsLayer, player: Player) {
            (self.journey, self.show, self.layer, self.player, began) = (journey, show, layer, player, journey.clock)
            gone = show.ends
            if let picture = show.picture, player.sees(show) {
                if show.good, player.end == .menu {
                    throughMenu = picture + player.stays <= gone
                    gone = min(gone, picture + player.stays)
                }
                else { quitAt = show.good ? picture + player.stays : (show.freezes ?? picture) + player.patience }
            } else {
                quitAt = player.asked
            }
            if quitAt < gone { gone = quitAt } else { quitAt = .infinity }
        }

        private var id: GameID { journey.id }
        private var running: Bool { t < gone }
        /// Nightforge is gone: no word of the player's reaches it, and no curtain sinks.
        private var unwatched: Bool { player.nightforgeQuits.map { t >= (show.picture ?? 0) + $0 } ?? false }
        var showed: Bool { LaunchHealth.showedPicture(id, since: began) }
        var stood: TimeInterval? { LaunchHealth.pictureStood(id, since: began, until: lastSeen) }
        var crashReport: Bool { show.report <= t }
        var ranFor: Double { min(t, gone) }

        /// The clock goes on, and what happens by then happens.
        private func pass(_ seconds: Double) {
            t += seconds
            journey.clock = began.addingTimeInterval(t)
            if let picture = show.picture, picture <= t, picture < gone, !showed {
                LaunchHealth.pictureShown(id, at: began.addingTimeInterval(picture))
            }
            if show.report <= t { journey.reported = began.addingTimeInterval(show.report) }
            if quitAt <= t, !byPlayer, !unwatched {
                byPlayer = true
                LaunchHealth.playerQuit(id, at: began.addingTimeInterval(quitAt))
                // Before a picture the one way to quit is the curtain's "isn't starting?", a minute in.
                if !showed { LaunchHealth.saidNotStarting(id, at: began.addingTimeInterval(quitAt)) }
            }
            if running { lastSeen = journey.clock }
        }

        /// Its processes are ended by Nightforge.
        private func end() { gone = min(gone, t) }

        /// The frame lines its layer has written: DXMT one every 10 s, the others here none.
        private var frameLines: Int {
            guard layer == .dxmt, let picture = show.picture else { return 0 }
            return max(0, Int((min(t, gone, show.drawsUntil) - picture) / 10))
        }

        /// LibraryModel.survivesFirstSeconds.
        func firstSeconds() -> FirstSecondsWatch.Verdict {
            var watch = FirstSecondsWatch(), looks = 0
            while watch.continues(after: t) {
                pass(1)
                if let verdict = watch.look(running ? .running(1) : .gone) { return verdict }
                looks += 1
                if (looks % 2 == 0 && !showed && crashReport) || (running && show.layerFails <= t) {
                    end()
                    return .ended
                }
            }
            return watch.verdictAtEnd
        }

        /// The processor time of the game's processes; nil with none there.
        private var cpu: Double? { running ? (show.busy ? t : 1) : nil }

        /// LibraryModel.waitForPicture.
        func waitForPicture() -> (end: Wait, idled: Bool) {
            var watch = PictureWatch(), absent = 0
            while true {
                pass(5)
                if showed || frameLines > 0 || PictureWatch.isPicture(windowSize: running && show.box ? "420×300" : nil) { return (.picture, false) }
                absent = running ? 0 : absent + 1
                if absent >= 2 { return (.gone, watch.idles) }
                if watch.look(span: 5, cpu: cpu, playerAsked: false) == .hung {
                    end()
                    return (.hung, true)
                }
            }
        }

        /// LibraryModel.confirmOnceDrawing.
        func watch(attempts: [LaunchAttempt], way: String, recipe: StartRecipe, wasConfirmed: Bool, locked: Bool) {
            let stillCounts = LaunchHealth.stillPictureCounts(onLadder: !attempts.isEmpty, locked: locked, macVersion: false)
            var still = StillPicture(), stillSaid = false, absent = 0, looks = 0, work = PictureWatch()
            while true {
                if unwatched { return }
                absent = running ? 0 : absent + 1
                // Half a minute after its end: no look to come would see anything new.
                guard absent < 6 else {
                    StartJourneyTest.check(false, "Eine Beobachtung endet nicht, obwohl das Spiel weg ist", journey)
                    return
                }
                let gone = LaunchHealth.looksGone(absent: absent, nextPlay: player.again && !running)
                looks += 1
                let verdict = LaunchHealth.verdict(drewFrames: frameLines > 0, showedPicture: showed, running: !gone, ranFor: t, pictureFor: stood)
                var stillVerdict = StillPicture.Verdict.none
                if running, showed, !stillSaid { stillVerdict = still.look(look()) }
                else if running, !showed, stillCounts { _ = work.look(span: 5, cpu: cpu, playerAsked: false) }
                if LaunchHealth.looksForCrash(showed: showed, verdict: verdict, look: looks, still: stillVerdict), crashReport {
                    if !attempts.isEmpty { _ = LaunchHealth.endedBriefly(id, attempts, way: way, locked: locked, crashReport: true) }
                    return
                }
                if case .still = stillVerdict {
                    stillSaid = true
                    if stillCounts {
                        _ = LaunchHealth.endedBriefly(id, attempts, way: way, locked: locked, stillPicture: true)
                        return
                    }
                    stillVerdict = .none
                }
                let standsStill = stillCounts && still.stands
                if stillCounts { LaunchHealth.noteStill(id, standsStill, since: began, at: journey.clock) }
                switch LaunchHealth.watched(verdict, running: !gone, still: stillVerdict, standsStill: standsStill, byPlayer: byPlayer, stood: stood, ranFor: t,
                                            atOwnQuestion: false) {
                case .goOn:
                    pass(5)
                    continue
                case .confirm:
                    if !attempts.isEmpty { LaunchHealth.confirm(id, attempts, way: way, recipe: recipe) }
                case .quit:
                    playerQuit(attempts: attempts, way: way, recipe: recipe, locked: locked, standsStill: standsStill, idled: work.idles)
                case .brief:
                    if !attempts.isEmpty { _ = LaunchHealth.endedBriefly(id, attempts, way: way, locked: locked, playerAtIt: playerAtIt) }
                case .endedWithoutPicture where wasConfirmed && !attempts.isEmpty && !locked && journey.analysis.launcher == nil:
                    _ = LaunchHealth.endedWithoutPicture(id, attempts, way: way, locked: locked)
                case .endedWithoutPicture, .ended:
                    if wasConfirmed, !attempts.isEmpty { LaunchHealth.noteStart(id, attempts, short: false) }
                }
                return
            }
        }

        private func look() -> StillPicture.Look {
            let picture = show.picture ?? 0, drawn = min(t, show.drawsUntil)
            return StillPicture.Look(now: journey.clock, onScreen: true, handsOff: false, idleFor: player.fidgets ? 1 : t,
                                     gpu: GPUWork.Sample(busy: 0.2 + max(0, drawn - picture) * 0.3, lastSubmitted: UInt64(max(0, drawn) * 1_000_000_000)),
                                     cpu: drawn * 0.5 + (t - drawn) * 0.01, macCPU: t * 0.4, frameLines: frameLines > 0 ? frameLines : nil)
        }

        /// LibraryModel.playerQuitEnds.
        func playerQuit(attempts: [LaunchAttempt], way: String, recipe: StartRecipe, locked: Bool, standsStill: Bool = false, idled: Bool) {
            guard !attempts.isEmpty else { return }
            switch LaunchHealth.quitEnd(showedPicture: showed, pictureFor: LaunchHealth.pictureStood(id, since: began, until: LaunchHealth.quitDate(id)),
                                        crashReport: crashReport, standsStill: standsStill,
                                        saidNotStarting: LaunchHealth.saidNotStarting(id, since: began)) {
            case .nothing: return
            case .crashed: _ = LaunchHealth.endedBriefly(id, attempts, way: way, locked: locked, crashReport: true)
            case .stoodStill: _ = LaunchHealth.endedBriefly(id, attempts, way: way, locked: locked, stillPicture: !LaunchHealth.counts(id, attempts))
            case .notStarted:
                guard !locked, journey.analysis.launcher == nil else { return }
                _ = LaunchHealth.endedWithoutPicture(id, attempts, way: way, locked: locked, stillWorking: !idled)
            case .confirm: LaunchHealth.confirm(id, attempts, way: way, recipe: recipe)
            }
        }

        /// To its end, whoever watches, with Steam's word of it.
        func over() {
            if gone > t { pass(min(gone, 20_000) - t + 1) }
            journey.steamLog(from: began.addingTimeInterval(1), to: began.addingTimeInterval(gone))
        }
    }
}
