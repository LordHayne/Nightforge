import Foundation

/// What happened to each start, one line per event, never rewritten: which way, on which engine, on
/// which Mac, and what the game said. It stays on this Mac. It's what a better choice can be made from
/// later, and the number that says whether the choices get better: how many games Nightforge had never
/// seen came up on their first way.
enum StartEvidence {
    enum Event: String, Codable {
        /// `ended`: the start came to an end that is neither: the player quit, closed the game's own question, or
        /// it ended before it counted as working – with `picture` when it had drawn one, without it when the start
        /// wasn't judged (`End.picture`). Every start that was recorded gets exactly one of worked, failed or ended
        /// (`begin`, `close`, `closeLeftOpen`), so that what's learned by sort isn't learned from half. `gaveUp`
        /// follows the last way's `failed`: it's the Play's end, not a start's.
        case started, worked, failed, gaveUp, ended
    }

    struct Entry: Codable, Equatable {
        var at: Date
        var game: String
        var event: Event
        var way: String?
        var engine: String?
        var mac: String?
        /// The way had already proven itself when this start began: no first start.
        var known: Bool?
        /// The game's own words, without what identifies the player.
        var reason: String?
        /// With a start: the game's sort and all the start was made of, so that what one game taught can be
        /// asked for by sort later.
        var kind: GameKind?
        var recipe: StartRecipe?
        /// With a failure: what the diagnosis made of it (StartDiagnosis.line).
        var diagnosis: [String]?
        /// With an end: whether the game had drawn a picture, and how long the start had run. An `ended` without
        /// `picture` wasn't judged: Nightforge ended first, or a newer start of the game began (`End.picture`).
        var picture: Bool?
        var seconds: Int?
        /// With a start: a profile shaped it (GameProfile.shapesStart) – what it proves is the profile's, not its sort's.
        var profiled: Bool?
        /// With a start: the state it ran on – Nightforge's version and when it was built (Updater.currentBuilt:
        /// test builds share a version), the engine's parts (EngineBuild.parts) – and what the game is called, so
        /// that a list of games that run can say what a start was seen on (scripts/laeuft-liste.py). Missing in
        /// lines from before 14.11.2026.
        var nightforge: String?
        var built: Date?
        var parts: [String]?
        var name: String?
        /// With a start: it carried Wine's debug channels, after one nothing explained (CloserLook).
        var closerLook: Bool?
    }

    /// Games Nightforge had never seen, by how their first start went (`worked`: it drew a picture that stood,
    /// LaunchHealth.verdict – an end soon after a picture goes on record as `ended`, 5.12.2026).
    struct Summary: Equatable {
        var firstWay = 0
        var laterWay = 0
        var noWay = 0
        var open = 0
    }

    /// 13.12.2026: from here on only `worked` counts as a start that worked (`summary(_:since:)`).
    static let sinceStrict = Date(timeIntervalSince1970: 1_797_120_000)

    static var url: URL { Engine.supportDir.appendingPathComponent("start-evidence.jsonl") }

    static func note(_ event: Event, game: GameID, way: String, engine: String? = nil, known: Bool? = nil,
                     reason: String? = nil, kind: GameKind? = nil, recipe: StartRecipe? = nil, diagnosis: [String]? = nil,
                     picture: Bool? = nil, seconds: Int? = nil, profiled: Bool? = nil, closerLook: Bool? = nil,
                     name: String? = nil, parts: [String]? = nil, to file: URL = url) {
        var entry = Entry(at: Date(), game: game.key, event: event, way: way, engine: engine, known: known)
        entry.profiled = profiled == true ? true : nil
        entry.closerLook = closerLook == true ? true : nil
        entry.kind = kind
        entry.recipe = recipe
        entry.picture = picture
        entry.seconds = seconds
        entry.diagnosis = diagnosis.flatMap { $0.isEmpty ? nil : $0.map { GameLog.redacted(String($0.prefix(240))) } }
        if event == .started {
            entry.mac = "\(ProblemReport.chip) · macOS \(ProblemReport.osVersion)"
            entry.nightforge = Updater.currentVersion
            entry.built = Updater.currentBuilt
            entry.parts = parts.flatMap { $0.isEmpty ? nil : $0 }
            entry.name = name.flatMap { $0.isEmpty ? nil : $0 }
        }
        entry.reason = reason.map { GameLog.redacted(String($0.prefix(240))) }
        append(entry, to: file)
        if event == .worked || event == .gaveUp {
            let so = summary(load(from: file))
            GameLog.note("First starts so far: \(so.firstWay) on the first way, \(so.laterWay) on a later one, "
                         + "\(so.noWay) on none, \(so.open) still open")
        }
    }

    private static func append(_ entry: Entry, to file: URL) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = .sortedKeys
        guard let line = try? encoder.encode(entry) else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let descriptor = open(file.path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
        guard descriptor >= 0 else { return }
        try? FileHandle(fileDescriptor: descriptor, closeOnDealloc: true).write(contentsOf: line + Data([0x0A]))
    }

    static func load(from file: URL = url) -> [Entry] {
        guard let text = try? String(contentsOf: file, encoding: .utf8) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return text.split(whereSeparator: \.isNewline).compactMap { try? decoder.decode(Entry.self, from: Data($0.utf8)) }
    }

    // MARK: - One end for every start

    /// A recorded start whose end isn't on record yet (`begin`): the game, its way, when it began and the record it's in.
    /// Every way out of the start closes it (`close`): the first writes the end, a second one for the same start isn't
    /// written. Up to 21.12.2026 a start could go without an end: Nightforge quit while it watched, a proven way's start
    /// that counted as working, one called off before the game came up, the engine before taking over (docs/TODO.md,
    /// "Beweisbuch: jeder Start ein Ende").
    struct OpenStart: Equatable {
        let id: UUID
        let game: GameID
        let way: String
        let at: Date
        let file: URL
    }

    /// What a way out of a start puts on record: `worked`, `failed` or `ended`, and what it says.
    struct End: Equatable {
        var event: Event
        var reason: String?
        var diagnosis: [String]?
        /// With `ended`: whether it drew a picture. nil: the start wasn't judged – its readers take it as no outcome
        /// (scripts/laeuft-liste.py, tests/StartGuessProbe/blind-from-log.py), and the proofs as nothing (`proofs`).
        var picture: Bool?
        var seconds: Int?

        /// It counted as working (LaunchHealth.confirm). A way not proven before: `worked`. A way proven before
        /// (`known` at its start): an end with its picture, not a second `worked` – `summary` counts every `worked`
        /// as a start that worked, and one on a proven way would turn a game's first start that never worked into
        /// one that did; the proofs (`proofs`) took the way as worked from the start's `known` already, so its
        /// picture adds nothing there; scripts/laeuft-liste.py reads the end by its reason as a clean start.
        static func worked(proven: Bool, seconds: Int) -> End {
            proven ? End(event: .ended, reason: Reason.workedAgain, picture: true, seconds: seconds) : End(event: .worked)
        }

        /// Called off – the player went back, a new Play – or Steam or the store didn't start it: the game never came up.
        static func notStarted(calledOff: Bool, seconds: Int) -> End {
            End(event: .ended, reason: calledOff ? Reason.calledOffBeforeStart : Reason.notStarted, picture: false, seconds: seconds)
        }

        /// Started, and not watched past that. Never for a recorded start today (every one is watched): only so that
        /// the way out has its end, should that change.
        static let notWatched = End(event: .ended, reason: Reason.notWatched)

        /// Called off while the start waited for another company's launcher to start the game again (StarterWait).
        static func calledOffAtLauncher(picture: Bool, seconds: Int) -> End {
            End(event: .ended, reason: Reason.calledOffAtLauncher, picture: picture, seconds: seconds)
        }

        /// The player quit while Steam set the game up – its install script, the redistributables in its folder (SteamSetup) –
        /// before the game came: its way wasn't tried, so not judged.
        static func quitInSetup(seconds: Int) -> End {
            End(event: .ended, reason: Reason.quitInSetup, seconds: seconds)
        }

        /// The player went back to Nightforge, or a new Play came, while Steam set the game up: its way wasn't tried. Steam's
        /// setup runs on, and the game it starts after it is followed like any other.
        static func calledOffInSetup(seconds: Int) -> End {
            End(event: .ended, reason: Reason.calledOffInSetup, seconds: seconds)
        }

        /// Called off by a new start: how it would have gone isn't known.
        static func calledOffByNewStart(picture: Bool, seconds: Int, diagnosis: [String]? = nil) -> End {
            End(event: .ended, reason: Reason.calledOffByNewStart, diagnosis: diagnosis, picture: picture, seconds: seconds)
        }

        /// Ended without a picture as far as Nightforge can tell, and may still run or hang: not started again, nothing
        /// against the way.
        static func mayStillRun(picture: Bool, seconds: Int, diagnosis: [String]? = nil) -> End {
            End(event: .ended, reason: Reason.mayStillRun, diagnosis: diagnosis, picture: picture, seconds: seconds)
        }

        /// It failed on the newest engine and ran well this way on the one before (EngineRollback): the start failed,
        /// as the ladder's own steps put it on record.
        static func engineBefore(diagnosis: [String]) -> End {
            End(event: .failed, reason: Reason.engineBefore, diagnosis: diagnosis)
        }

        /// Not judged: Nightforge ended before its end was on record (`closeLeftOpen`).
        static let leftOpen = End(event: .ended, reason: Reason.leftOpen)
        /// Not judged: a newer start of the game began first (`begin`) – a start called off whose task hadn't wound down.
        static let newerStart = End(event: .ended, reason: Reason.newerStart)
        /// Not judged: a way out of the start or its watch that put nothing on record – what closes it at the end of
        /// the start's turn in LibraryModel's loop and of its watch, should a way out be missed.
        static let noJudgement = End(event: .ended, reason: Reason.noJudgement)
    }

    /// The reasons of the ends above, by their exact words: scripts/laeuft-liste.py reads an end by them.
    enum Reason {
        /// A picture, and the game's crash after it: the game left a report (CrashSigns), or was gone within seconds with Wine's word
        /// of it in the log (PictureCrash).
        static let crashReport = "crash report after its first picture"
        static let crashedSoon = "crashed right after its first picture"
        /// Ends whose picture speaks for no way (`proofs`).
        static let crashes: Set<String> = [crashReport, crashedSoon]
        static let workedAgain = "counted as working on its proven way"
        static let calledOffBeforeStart = "called off before the game started"
        static let notStarted = "the game never started"
        static let notWatched = "not watched past its start"
        static let calledOffAtLauncher = "called off while it waited for the game's launcher"
        static let calledOffByNewStart = "called off by a new start"
        static let mayStillRun = "may still run or hang: not started again"
        static let engineBefore = "failed on the newest engine: started on the one before"
        static let leftOpen = "Nightforge ended before the start's end was on record"
        static let newerStart = "a newer start of the game began before its end was on record"
        static let noJudgement = "its start's turn ended with no end on record"
        static let settingsFixed = "ended before its picture: the game's settings file was fixed, the same way starts again"
        static let quitInSetup = "quit by the player while Steam set the game up"
        static let calledOffInSetup = "called off while Steam set the game up"
    }

    private static let openLock = NSLock()
    /// Each game's start whose end isn't on record yet, per record ("<path>\n<game>"): one at a time.
    private static var openStarts: [String: OpenStart] = [:]

    private static func openKey(_ game: String, _ file: URL) -> String { file.path + "\n" + game }

    /// The game's start this Nightforge holds open in `file`, if any.
    static func openStart(of game: GameID, in file: URL = url) -> OpenStart? {
        openLock.withLock { openStarts[openKey(game.key, file)] }
    }

    /// Notes the start and holds it open until its end (`close`). One of the same game still open – a start called off
    /// whose task hasn't wound down yet – is closed first, not judged (`End.newerStart`), so that its end comes before
    /// this start's line: an end after it would be read as this start's.
    static func begin(game: GameID, way: String, engine: String? = nil, known: Bool, kind: GameKind? = nil,
                      recipe: StartRecipe? = nil, profiled: Bool? = nil, closerLook: Bool? = nil, name: String? = nil,
                      parts: [String]? = nil, to file: URL = url) -> OpenStart {
        if let earlier = openStart(of: game, in: file) { close(earlier, .newerStart) }
        // An older start of the game that stands open in the record itself – another Nightforge's (the release beside a
        // test build share it, and the launch closes nothing then, `closeLeftOpenAtLaunch`) – is closed first, not judged,
        // as `closeLeftOpen` does, so that its end comes before this start's line.
        if let old = leftOpen(load(from: file)).first(where: { $0.game == game.key }) { closeAsLeftOpen(old, in: file) }
        note(.started, game: game, way: way, engine: engine, known: known, kind: kind, recipe: recipe, profiled: profiled,
             closerLook: closerLook, name: name, parts: parts, to: file)
        let start = OpenStart(id: UUID(), game: game, way: way, at: Date(), file: file)
        openLock.withLock { openStarts[openKey(game.key, file)] = start }
        return start
    }

    /// Puts the start's end on record – once. False, writing nothing, when it has one already: another way out wrote
    /// it, or a newer start of the game closed it (`begin`).
    @discardableResult
    static func close(_ start: OpenStart, _ end: End) -> Bool {
        guard end.event != .started, end.event != .gaveUp else { return false }
        let key = openKey(start.game.key, start.file)
        let mine = openLock.withLock { () -> Bool in
            guard openStarts[key] == start else { return false }
            openStarts[key] = nil
            return true
        }
        guard mine else { return false }
        note(end.event, game: start.game, way: start.way, reason: end.reason, diagnosis: end.diagnosis,
             picture: end.picture, seconds: end.seconds, to: start.file)
        return true
    }

    /// … in the words of the record's events.
    @discardableResult
    static func close(_ start: OpenStart, _ event: Event, reason: String? = nil, diagnosis: [String]? = nil,
                      picture: Bool? = nil, seconds: Int? = nil) -> Bool {
        close(start, End(event: event, reason: reason, diagnosis: diagnosis, picture: picture, seconds: seconds))
    }

    /// Each game's last start in `entries` with no end after it (worked, failed, ended, gaveUp), in the order they began.
    static func leftOpen(_ entries: [Entry]) -> [Entry] {
        var last: [String: Entry] = [:]
        for entry in entries {
            switch entry.event {
            case .started: last[entry.game] = entry
            case .worked, .failed, .ended, .gaveUp: last[entry.game] = nil
            }
        }
        return last.values.sorted { ($0.at, $0.game) < ($1.at, $1.game) }
    }

    /// At Nightforge's start: each game's last start without an end – Nightforge ended while it was under way or watched
    /// (and up to 21.12.2026 a way out that wrote none) – is closed as not judged (`End.leftOpen`). Its line carries the
    /// start's own time: when it really ended isn't known, and the record claims nothing of the game after it – its
    /// readers that go by a game's last time (scripts/laeuft-liste.py, tests/StartGuessProbe/blind-from-log.py) read
    /// the record as before. Never a start this Nightforge holds open. How many it closed.
    @discardableResult
    static func closeLeftOpen(in file: URL = url) -> Int {
        let held = openLock.withLock { Set(openStarts.values.filter { $0.file == file }.map(\.game.key)) }
        var closed = 0
        for start in leftOpen(load(from: file)) where !held.contains(start.game) {
            closeAsLeftOpen(start, in: file)
            closed += 1
        }
        return closed
    }

    /// The end of a start left open: not judged, at the start's own time.
    private static func closeAsLeftOpen(_ start: Entry, in file: URL) {
        var end = Entry(at: start.at, game: start.game, event: .ended, way: start.way)
        end.reason = End.leftOpen.reason
        append(end, to: file)
    }

    /// `closeLeftOpen` for this Mac's record, as Nightforge starts – not while another copy of it runs (the release in
    /// /Applications beside a test build share the record), which may be watching a start of its own: the next start
    /// of Nightforge without one closes them.
    static func closeLeftOpenAtLaunch(otherCopies: [String] = Engine.otherNightforgeCopies(), file: URL = url) {
        guard otherCopies.isEmpty else {
            GameLog.note("Start evidence: starts left without an end stay open – another Nightforge runs (\(otherCopies.joined(separator: ", ")))")
            return
        }
        let closed = closeLeftOpen(in: file)
        if closed > 0 { GameLog.note("Start evidence: \(closed) start(s) left without an end, closed as not judged") }
    }

    // MARK: - What a sort of game has proven

    /// What one game's starts on this Mac say: its sort, and its ways by how they went.
    struct Proof: Equatable {
        var kind: GameKind?
        var worked: Set<String> = []
        /// Reached a picture and ended before that counted as working (LaunchHealth.verdict).
        var picture: Set<String> = []
        var failed: Set<String> = []
        /// What a way was made of when it worked: the recipe of the start that counted. A proof holds for a
        /// recipe, not for a graphics layer – It Takes Two runs on D3DMetal with its profile's -dx12 and the
        /// PhysX update loader off, and failed on DXMT over PhysX, not over DXMT (10.11.2026). Every start of
        /// the game is read for this, also one a profile shaped: that is the recipe it proves. A way that
        /// worked in a line from before recipes were recorded has none here and stands for whatever it is
        /// started with (`holds`).
        var workedWith: [String: StartRecipe] = [:]
        /// The recipes a way ended without a picture with – also when it worked with another one since.
        var failedWith: [String: [StartRecipe]] = [:]

        /// Whether the game's own proof holds for a start on `way` made of `recipe`: it worked with the same
        /// start (StartRecipe.startsLike), or it worked before recipes were recorded.
        func holds(for recipe: StartRecipe, on way: String) -> Bool {
            if let with = workedWith[way] { return with.startsLike(recipe) }
            return worked.contains(way)
        }

        /// What the diagnosis had changed about the start that worked on `way` (StartRecipe.steps): what a
        /// game of the same sort may need there too.
        func steps(on way: String) -> [String] { workedWith[way]?.steps ?? [] }
    }

    /// Whether a start speaks for its way as such: not shaped by a profile, and started with the way's own
    /// arguments, give or take the switch past a launcher window. It Takes Two runs on D3DMetal with its profile's
    /// -dx12 (10.11.2026): that proves the profile's recipe, not D3DMetal for the next Unreal 4 game.
    static func speaksForItsWay(_ entry: Entry) -> Bool {
        guard entry.profiled != true, let way = entry.way else { return false }
        guard let recipe = entry.recipe else { return true }
        let own = Set(way.split(separator: " ").dropFirst().map(String.init)).union(ProgramText.launcherSwitches)
        return recipe.arguments.allSatisfy(own.contains)
    }

    /// Each game's proof, read from the record in order. A start on a way already proven counts as one more
    /// time it worked; a way that worked isn't made a failure by a later bad start. Starts that don't speak for
    /// their way (`speaksForItsWay`) leave no proof of a way – what their recipe was and how it went is kept
    /// all the same (`workedWith`, `failedWith`): the outcome of a start belongs to the recipe it began with.
    /// An end after a picture is no `worked` but `picture`, and nothing where the game crashed on it (`Reason.crashes`: up to
    /// 30.12.2026 a crash spoke for its way with the next game of the sort); lines from before 5.12.2026 that say otherwise
    /// stay and count as written (GTFO on D3DMetal).
    static func proofs(_ entries: [Entry]) -> [String: Proof] {
        var proofs: [String: Proof] = [:]
        var speaks: [String: Bool] = [:]
        /// The game's start still open: its way and what it was made of.
        var begun: [String: (way: String, recipe: StartRecipe?)] = [:]
        for entry in entries {
            guard let way = entry.way else { continue }
            var proof = proofs[entry.game] ?? Proof()
            if entry.event == .started {
                speaks[entry.game] = speaksForItsWay(entry)
                if let kind = entry.kind { proof.kind = kind }
                begun[entry.game] = (way, entry.recipe)
            }
            if let start = begun[entry.game], start.way == way, let recipe = start.recipe {
                switch entry.event {
                case .worked:
                    proof.workedWith[way] = recipe
                    proof.failedWith[way]?.removeAll { $0.startsLike(recipe) }
                    if proof.failedWith[way]?.isEmpty == true { proof.failedWith[way] = nil }
                case .failed:
                    // A later bad start doesn't undo a recipe that worked, as with the ways below.
                    if proof.workedWith[way]?.startsLike(recipe) != true,
                       proof.failedWith[way]?.contains(where: { $0.startsLike(recipe) }) != true {
                        proof.failedWith[way, default: []].append(recipe)
                    }
                case .started, .ended, .gaveUp:
                    break
                }
            }
            if entry.event == .worked || entry.event == .failed, begun[entry.game]?.way == way { begun[entry.game] = nil }
            if speaks[entry.game] ?? true {
                switch entry.event {
                case .started:
                    if entry.known == true { proof.worked.insert(way) }
                case .worked:
                    proof.worked.insert(way)
                    proof.failed.remove(way)
                case .failed:
                    if !proof.worked.contains(way) { proof.failed.insert(way) }
                case .ended:
                    if entry.picture == true, entry.reason.map(Reason.crashes.contains) != true { proof.picture.insert(way) }
                case .gaveUp:
                    break
                }
            }
            proofs[entry.game] = proof
        }
        return proofs
    }

    /// How much one game's proof says about another: the same sort in full (4), the same engine version and
    /// interfaces (3), the same engine generation and interfaces (2), the same engine generation (1). Nothing
    /// between games whose engine isn't known – "other" is no sort – or of different engines.
    static func kinship(_ a: GameKind, _ b: GameKind) -> Int {
        guard a.engine != "other", a.engine == b.engine, let generation = a.generation, generation == b.generation else { return 0 }
        if a.fine == b.fine { return 4 }
        if a.engineVersion == b.engineVersion, a.apis == b.apis { return 3 }
        if a.apis == b.apis { return 2 }
        return 1
    }

    /// What the proofs of games of the same sort say about a way: points to order by, and how many games stand
    /// behind it with a picture.
    struct SortScore: Equatable {
        var points = 0
        var games = 0
    }

    /// The kinship from which a game's proof counts for another (R6, docs/ENTWURF-SMARTER-START.md 2.4): the same engine
    /// version and interfaces. Every Unreal 4 counted alike up to 0.3.8, and the sort sent ABZU (4.12) and Dead Island 2
    /// (4.25) to D3DMetal, where Deliver Us Mars (4.27) runs and they don't (13.12.2026). 1: every kin, as up to 0.3.8.
    static let closestKin = 3

    /// The ways' scores for a game of `kind`, from every other game's proof: a way that worked counts twice a
    /// way that only reached a picture, each times the kinship. What failed for a kin doesn't count against a
    /// way: the cause is too often not the way (It Takes Two failed on DXMT and DXVK over PhysX's update loader,
    /// 10.11.2026), and an order built on that would keep the next game from a way that suits it.
    /// `closest`: the least kinship that counts.
    static func sortScores(for kind: GameKind, excluding game: String, proofs: [String: Proof],
                           closest: Int = closestKin) -> [String: SortScore] {
        var scores: [String: SortScore] = [:]
        for (other, proof) in proofs where other != game {
            guard let otherKind = proof.kind else { continue }
            let kin = kinship(kind, otherKind)
            guard kin > 0, kin >= closest else { continue }
            for way in proof.worked {
                scores[way, default: SortScore()].points += 2 * kin
                scores[way, default: SortScore()].games += 1
            }
            for way in proof.picture.subtracting(proof.worked) {
                scores[way, default: SortScore()].points += kin
                scores[way, default: SortScore()].games += 1
            }
        }
        return scores
    }

    /// … from this Mac's record, read again only when the file has changed.
    static func sortScores(for kind: GameKind, excluding game: String, file: URL = url, closest: Int = closestKin) -> [String: SortScore] {
        guard kind.engine != "other" else { return [:] }
        return sortScores(for: kind, excluding: game, proofs: knownProofs(file), closest: closest)
    }

    private static let cacheLock = NSLock()
    private static var cache: (path: String, modified: Date?, size: Int?, proofs: [String: Proof])?

    /// Asked of the file system each time: a URL keeps the values it was first asked for.
    static func knownProofs(_ file: URL = url) -> [String: Proof] {
        let attributes = try? FileManager.default.attributesOfItem(atPath: file.path)
        let modified = attributes?[.modificationDate] as? Date, size = (attributes?[.size] as? NSNumber)?.intValue
        cacheLock.lock()
        defer { cacheLock.unlock() }
        if let cache, cache.path == file.path, cache.modified == modified, cache.size == size { return cache.proofs }
        let proofs = proofs(load(from: file))
        cache = (file.path, modified, size, proofs)
        return proofs
    }

    /// Only games whose first entry is a start on a way not yet proven: the ones logged after they already worked don't count.
    /// A way started again with its recipe changed (NextStart.Step.again) is still that way: a game that came up
    /// on its first way at the second start came up on its first way. A later start that found the way proven
    /// (`known`) doesn't count: the player's Quit Game after a picture used to prove a way and went on record
    /// as an end, and Dead Island 2 crashed behind such a picture (13.12.2026). Only `worked` is a start that
    /// worked. `since`: only lines from then on – `sinceStrict` is the day the rule above began, so that the
    /// older lines, left as they are, don't mix into the number.
    static func summary(_ entries: [Entry], since: Date? = nil) -> Summary {
        let entries = since.map { date in entries.filter { $0.at >= date } } ?? entries
        var byGame: [String: [Entry]] = [:]
        for entry in entries { byGame[entry.game, default: []].append(entry) }
        var summary = Summary()
        for list in byGame.values where list.first?.known != true {
            var ways = 0
            var lastWay: String?
            var outcome: Event?
            for entry in list {
                if entry.event == .started, entry.way != lastWay || entry.way == nil {
                    ways += 1
                    lastWay = entry.way
                }
                if entry.event == .worked || entry.event == .gaveUp {
                    outcome = entry.event
                    break
                }
            }
            switch outcome {
            case .worked? where ways <= 1: summary.firstWay += 1
            case .worked?: summary.laterWay += 1
            case .gaveUp?: summary.noWay += 1
            default: summary.open += 1
            }
        }
        return summary
    }
}
