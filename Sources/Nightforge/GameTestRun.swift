import AppKit
import Foundation
import IOKit.pwr_mgt

/// Drives the game test (GameTest): waits for its switch, then plays through the installed games
/// with LibraryModel's own Play – the ladder, the curtain, Quit Game as the overlay does it – one
/// at a time, and writes the report after each game, so a run that stops halfway leaves what it saw.
/// The run's folder: Application Support/Nightforge/GameTests/<date>.
@MainActor
final class GameTestRun {
    private static var watching = false

    /// Looks for the switch every few seconds from now on (LibraryView): set with Nightforge open,
    /// the run starts within moments; set before, once it's ready.
    static func watch(_ model: LibraryModel) {
        guard !watching else { return }
        watching = true
        Task {
            while true {
                try? await Task.sleep(for: .seconds(5))
                guard UserDefaults.standard.bool(forKey: GameTest.Keys.start), ready(model) else { continue }
                UserDefaults.standard.removeObject(forKey: GameTest.Keys.start)  // once, never again by itself
                UserDefaults.standard.removeObject(forKey: GameTest.Keys.stop)
                await GameTestRun(model: model).run()
            }
        }
    }

    /// The library is known, and nothing is being played, started or moved: the run never ends a game of the player's.
    private static func ready(_ model: LibraryModel) -> Bool {
        model.lastScan != nil && !model.isScanning && !model.showsFirstStart && model.launchingID == nil
            && model.running.isEmpty && model.move == nil && !model.allGames.isEmpty
    }

    private let model: LibraryModel
    private let settings = GameTest.Settings(.standard)
    private var report: GameTest.Report
    private let folder: URL
    private var stopAsked = false
    /// The wait for a process list ran out once and ps hasn't answered since (`knownProcesses`).
    private var processListGone = false
    /// Of the game being tested, the ways Nightforge itself ended for hanging (`lookAtHung`).
    private var hungLooks: [HangLook] = []
    /// When the last of them was looked at: the run doesn't give the start up while Nightforge ends that way.
    private var hungAt: Date?
    /// The games the run started so far: none of them may still run when the next one starts.
    private var startedGames: [Game] = []

    private init(model: LibraryModel) {
        self.model = model
        let started = Date()
        folder = Engine.supportDir.appendingPathComponent("GameTests/\(GameTest.folderName(started))", isDirectory: true)
        report = GameTest.Report(started: started, nightforge: Updater.currentVersion,
                                 engine: EngineRollback.shared.history().current?.parts,
                                 mac: "\(ProblemReport.chip) · macOS \(ProblemReport.osVersion)",
                                 pictureWait: settings.pictureWait, playSeconds: settings.playSeconds)
        report.built = Updater.currentBuilt
        if model.power.onBattery { report.onBattery = true }
        if ProcessInfo.processInfo.isLowPowerModeEnabled { report.lowPower = true }
        if GameTest.logsFrames(active: true) { report.frameLog = true }
        if GameTest.wineFpsOn() { report.wineFps = true }
    }

    private func run() async {
        GameTest.active = true
        model.beforeHungEnds = { [weak self] game in await self?.lookAtHung(game) }
        // The screen stays on, as for a video: asleep or locked, no game gets the front, and no curtain sinks.
        var awake: IOPMAssertionID = 0
        let holding = IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
                                                  IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                                  "Nightforge plays through the installed games (game test)" as CFString,
                                                  &awake) == kIOReturnSuccess
        defer {
            GameTest.active = false
            model.beforeHungEnds = nil
            if holding { IOPMAssertionRelease(awake) }
        }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var plan: [GameTest.Candidate] = []
        for game in model.allGames where game.isInstalled {
            plan.append(await candidate(game))
        }
        let basket = GameTest.Basket.load(settings.basket)
        plan = GameTest.plan(plan, only: settings.only, basket: basket)
        if let basket {
            report.basket = .init(generated: basket.generated, entries: basket.games.count, installed: plan.filter(\.inBasket).count)
        } else if !settings.basket.isEmpty {
            // Its name only: the folder it lies in isn't for the repository.
            report.notes = ["Testkorb nicht lesbar (\((settings.basket as NSString).lastPathComponent), Format \(GameTest.Basket.format) erwartet) – nach Name gespielt."]
        }
        let total = plan.filter { $0.skip == nil }.count
        GameLog.note("Game test begins: \(total) of \(plan.count) installed games to start, into \(folder.lastPathComponent)")
        write()
        report.load = await waitForLowLoad()
        write()
        var number = 0
        for candidate in plan {
            stopAsked = stopAsked || UserDefaults.standard.bool(forKey: GameTest.Keys.stop)
            let game = model.allGames.first { $0.gameID.key == candidate.key && $0.platform == candidate.platform && $0.isInstalled }
            var entry: GameTest.Entry
            if let skip = candidate.skip {
                entry = .skipped(candidate, skip)
            } else if stopAsked {
                entry = .skipped(candidate, .stopped)
            } else if GameTest.blocked(candidate, after: report.games) {
                entry = .skipped(candidate, .signIn)
            } else if let game {
                await waitWhileLocked()
                stopAsked = UserDefaults.standard.bool(forKey: GameTest.Keys.stop)
                if stopAsked {
                    entry = .skipped(candidate, .stopped)
                } else {
                    number += 1
                    let before = await clearStage()
                    let front = await takeFront()
                    GameLog.note("Game test: \(game.name) (\(number) of \(total))")
                    startedGames.append(game)
                    entry = await test(game, candidate, notes: before + front)
                    await comeBack(from: game)
                    await settle()
                }
            } else {
                entry = .skipped(candidate, .gone)
            }
            report.games.append(entry.redacted())
            write()
        }
        _ = await clearStage()  // a start Steam carried out after the last game's end
        // The HUD's frame log goes with the run: a Steam that started with it starts again without.
        model.endFrameLog()
        report.finished = Date()
        report.stopped = stopAsked
        UserDefaults.standard.removeObject(forKey: GameTest.Keys.stop)
        write()
        let pictures = report.games.filter { $0.outcome == .picture }.count
        GameLog.note("Game test ends: \(pictures) of \(number) started games showed a picture – \(folder.lastPathComponent)")
    }

    /// A Mac busy with other work makes the frame rates worthless: the run waits up to five minutes
    /// for its load to drop, and says how it was.
    private func waitForLowLoad() async -> GameTest.Load? {
        let until = Date().addingTimeInterval(GameTest.loadPatience)
        var load = GameTest.Load.now
        while let current = load, !current.low, Date() < until, !UserDefaults.standard.bool(forKey: GameTest.Keys.stop) {
            try? await Task.sleep(for: .seconds(15))
            load = GameTest.Load.now
        }
        if let load {
            GameLog.note("Game test: load \(load.average) on \(load.cores) cores" + (load.low ? "" : " – busy, frame rates won't say much"))
        }
        return load
    }

    /// A locked screen (the player locked it, or it locked before the run began): the run waits.
    private func waitWhileLocked() async {
        guard GameDisplay.screenLocked else { return }
        let since = Date()
        GameLog.note("Game test: the screen is locked – waiting")
        while GameDisplay.screenLocked, !UserDefaults.standard.bool(forKey: GameTest.Keys.stop) {
            try? await Task.sleep(for: .seconds(10))
        }
        report.waitedLocked = (report.waitedLocked ?? 0) + Int(Date().timeIntervalSince(since) / 60)
    }

    // MARK: - Before the run

    /// The game as the run sees it: whether it can start unattended (GameTest.skip).
    private func candidate(_ game: Game) async -> GameTest.Candidate {
        var facts = GameTest.Facts(platform: game.platform, store: game.provider,
                                   antiCheat: game.antiCheatBlock != nil && game.antiCheatBlock?.notYet == nil,
                                   vrOnly: game.isVROnly, builtInBottle: game.bottle.isBuiltIn,
                                   macSteamReady: MacSteam.isReady, pendingUpdate: game.pendingUpdate != nil)
        if game.provider == .steam, game.macNative {
            facts.versionSwitch = SaveTransfer.isSwitch(appID: game.appID, platform: game.platform)
        }
        if game.platform == .windows, game.bottle.isBuiltIn {
            facts.signedIn = game.provider == .steam ? Engine.isSteamSignedIn : game.provider == .epic ? model.epic.isSignedIn : true
            let profile = await ProfileStore.shared.profile(for: game.gameID)
            facts.missingRuntimes = Engine.missingWinetricks((profile?.winetricks ?? [])
                + LearnedFixes.winetricks(game.gameID).filter { $0 != GameLog.wineMono }).filter(Engine.isSafeWinetricksVerb)
            if game.provider == .gog, let setup = model.gog.setupFacts(of: game),
               await Engine.offMain({ GOGRedist.hasWork(setup.install) }) {
                facts.missingRuntimes.append("GOG-Redistributables")
            }
            // What Play asks before anything starts (askAboutD3DMetalBeforeStart): it would set D3DMetal up.
            let analysis = await model.insight(of: game)?.analysis
            facts.needsD3DMetal = !Engine.d3dMetalReady && Engine.installedWineNow().map({ Engine.isGPTKCapable(wine: $0) }) == true
                && D3DMetalSupply.needed(by: analysis, picked: GameOptionsStore.load(game.gameID).graphics, profile: profile)
        }
        let skip = GameTest.skip(facts)
        return GameTest.Candidate(key: game.gameID.key, name: game.name, store: game.provider, storeID: game.gameID.id,
                                  platform: game.platform, notYet: game.antiCheatBlock?.notYet != nil, skip: skip,
                                  skipNote: skip == .runtimes ? "fehlt: " + facts.missingRuntimes.joined(separator: ", ") : nil,
                                  sizeBytes: game.sizeOnDisk > 0 ? game.sizeOnDisk : nil)
    }

    // MARK: - One game

    private func test(_ game: Game, _ candidate: GameTest.Candidate, notes before: [String]) async -> GameTest.Entry {
        let mark = GameLog.mark()
        let started = Date()
        let learnedBefore = LearnedFixes.winetricks(game.gameID)
        var seen = GameTest.Seen()
        var notes = before
        // A 32-bit game without NX_COMPAT runs with DEP off: its stalls may be Rosetta's, not the graphics layer's.
        if let note = await model.insight(of: game)?.analysis.depNote { notes.append(note) }
        var processAt: Date?
        var pictureAt: Date?
        var appeared: Date?
        var idleSince: Date?
        var pids: [pid_t] = []
        /// Every process the game had while it was watched: whose frames the HUD's log is read for.
        var everSeen: Set<pid_t> = []
        var blind = 0  // looks in a row without a process list
        /// What only the player could do, since when: Steam's question gets `steamAskPatience` to answer itself.
        var asking: (need: GameTest.Skip, since: Date)?
        var foreignSince: Date?
        var frontTakers: [String] = []
        // Unity's start window, from when it stood (GameTest.startWindowStands).
        let unity = game.platform == .windows ? await model.insight(of: game)?.analysis.engine == .unity : false
        let helper = UnityDialog.enabled  // on unless switched off
        var startWindowSince: Date?
        var logLooked = Date()
        model.sessionSummary = nil  // "Welcome back" for the game before, set once its curtain had gone
        (hungLooks, hungAt) = ([], nil)
        let load = GameTest.Load.now
        model.launch(game)
        watching: while true {
            try? await Task.sleep(for: .seconds(1))
            let now = Date()
            if let need = needsPlayer() {
                if asking?.need != need { asking = (need, now) }
                if GameTest.callsOff(need, after: now.timeIntervalSince(asking?.since ?? now)) {
                    seen.needs = need
                    break
                }
            } else if let question = asking {
                if question.need == .steamAsks {
                    notes.append("Steam fragte \(Int(now.timeIntervalSince(question.since))) s lang etwas und machte von selbst weiter")
                }
                asking = nil
            }
            // Another app in front: the curtain can't hand the front to the game from there.
            if let app = foreignApp(for: game) {
                foreignSince = foreignSince ?? now
                if now.timeIntervalSince(foreignSince ?? now) >= 2 {
                    // macOS asking for permission, which the curtain makes way for: the player's to answer.
                    if let question = await macOSQuestion(game, since: mark) {
                        seen.needs = .macOSAsks
                        notes.append(Self.macOSNote(question))
                        break
                    }
                    let name = GameTest.frontName(app.localizedName, path: app.executableURL?.path, bundleID: app.bundleIdentifier)
                    if !frontTakers.contains(name) { frontTakers.append(name) }
                    GameLog.note("Game test: \(app.localizedName ?? "?") had the front before the picture – Nightforge takes it back")
                    NSApp.comeToFront()
                    foreignSince = nil
                }
            } else {
                foreignSince = nil
            }
            // The curtain gave up on a question of macOS's (three minutes unanswered): that's the verdict, now –
            // after it the curtain says nothing more about the question, not even when it goes.
            if now.timeIntervalSince(logLooked) >= 15 {
                logLooked = now
                if let question = await macOSQuestion(game, since: mark), question.gaveUp {
                    seen.needs = .macOSAsks
                    notes.append(Self.macOSNote(question))
                    break
                }
            }
            if model.saveChoice != nil {
                model.answerSaveChoice(takeNewer: false)  // its own saves, nothing overwritten
                notes.append("Spielstand-Frage beantwortet: die eigenen behalten")
            }
            // No process list (ps doesn't answer): the game's presence isn't known, so no look is judged – not
            // "never appeared", not "ended" – but a picture the curtain saw is one. Two minutes of that end the
            // test of this game with a note.
            guard let listed = await processes(of: game) else {
                blind += 1
                switch GameTest.blindLook(picture: LaunchHealth.showedPicture(game.gameID, since: started), looks: blind) {
                case .wait:
                    continue
                case .picture:
                    seen.process = true
                    seen.picture = true
                    pictureAt = now
                case .unknown:
                    seen.unknown = true
                    notes.append("keine Prozessliste (ps antwortet nicht): nach 2 min abgebrochen")
                }
                break watching
            }
            blind = 0
            pids = listed
            everSeen.formUnion(listed)
            if pids.isEmpty {
                appeared = nil
                idleSince = model.launchingID == game.id ? nil : idleSince ?? now
            } else {
                seen.process = true
                processAt = processAt ?? now
                appeared = appeared ?? now
                idleSince = nil
            }
            if let message = model.errorMessage {
                notes.append("Meldung: " + message)
                model.errorMessage = nil
            }
            if unity, !pids.isEmpty {
                let running = Set(pids)
                let asks = await Task.detached(priority: .utility) { GameProcesses.question(running) != nil }.value
                startWindowSince = asks ? startWindowSince ?? now : nil
                if GameTest.startWindowStands(unity: unity, picture: LaunchHealth.showedPicture(game.gameID, since: started),
                                              standing: startWindowSince.map { now.timeIntervalSince($0) }, helper: helper) {
                    seen.startWindow = true
                    let windows = await Task.detached(priority: .utility) { GameProcesses.windowList(running) }.value
                    notes.append("Startfenster des Spiels stand \(Int(GameTest.startWindowGrace(helper: helper))) s" + (helper ? " (mit Play-Helfer)" : "")
                                 + ": \(windows)")
                    break
                }
            } else {
                startWindowSince = nil
            }
            let gaveUp = model.failedLaunch?.game.id == game.id
            switch GameTest.look(picture: LaunchHealth.showedPicture(game.gameID, since: started), running: !pids.isEmpty,
                                 waited: GameTest.endsHung(since: hungAt.map { now.timeIntervalSince($0) }) ? 0
                                     : appeared.map { now.timeIntervalSince($0) } ?? 0,
                                 idle: gaveUp ? GameTest.judgedGrace : idleSince.map { now.timeIntervalSince($0) } ?? 0,
                                 judged: model.judgesStart(of: game),
                                 total: now.timeIntervalSince(started), settings: settings) {
            case .wait: continue
            case .picture:
                seen.picture = true
                pictureAt = now
            case .hang:
                if let question = await macOSQuestion(game, since: mark) {
                    seen.needs = .macOSAsks
                    notes.append(Self.macOSNote(question))
                    break
                }
                seen.stillRunning = true
                // A window of its own smaller than a picture standing all the while: a start window or a question.
                let running = Set(pids)
                let (asks, windows) = await Task.detached(priority: .utility) {
                    (GameProcesses.question(running) != nil, GameProcesses.windowList(running))
                }.value
                seen.smallWindow = asks
                if asks { notes.append("Fenster des Spiels: \(windows)") }
            case .ended:
                break
            case .tooLong:
                seen.stillRunning = !pids.isEmpty
                notes.append("nach \(Int(GameTest.longestStart / 60)) min abgebrochen")
            }
            break watching
        }
        if !frontTakers.isEmpty {
            notes.append("vor dem Bild war vorne: \(frontTakers.joined(separator: ", ")) – Nightforge holte die Front zurück")
        }
        if let needs = seen.needs {
            callOff(needs)
            // macOS asks while the game runs: it's simply ended below; any other call-off may still be carried out by Steam.
            if needs != .macOSAsks, await endLateStart(game) { notes.append("Steam startete es nach dem Abbruch doch noch – wieder beendet") }
        }

        // A picture: it runs on a while, for its frame rates.
        var endedWhilePlaying = false
        var secondsToCrash: Double?
        // For an end only Wine's log explains (PictureCrash): the last look that saw the game, and whether anyone was at the Mac.
        var lastSeen = pictureAt
        var hands = HandsWatch()
        var quitByPlayer = false
        let installForCrash = game.installDir
        // Crash reports since the start: the time of the first one after the picture (the crash reporter's own process
        // would keep the game "running" for the whole play time).
        func crashAfterPicture(dumps: Bool) async -> Double? {
            let times = await Task.detached(priority: .utility) {
                CrashSigns.found(installDir: installForCrash, since: started, dumps: dumps).compactMap { CrashSigns.writtenAt($0.file) }
            }.value
            return GameTest.crashAfterPicture(reports: times, pictureAt: pictureAt)
        }
        if seen.picture {
            let until = Date().addingTimeInterval(settings.playSeconds)
            var gone = 0
            var playTakers: [String] = []
            var looks = 0
            while Date() < until {
                try? await Task.sleep(for: .seconds(2))
                looks += 1
                // The folders are scanned every 10 s, not at every look: frames may be measured meanwhile, and the
                // seconds to the crash come from the report's file date anyway.
                if looks % 5 == 0, let crash = await crashAfterPicture(dumps: false) {
                    secondsToCrash = crash
                    break
                }
                // Without a process list nothing counts: a game isn't gone because ps doesn't say.
                if let pids = await processes(of: game) {
                    gone = pids.isEmpty ? gone + 1 : 0
                    if !pids.isEmpty { lastSeen = Date() }
                    hands.look(idle: InputRouter.secondsSinceUse, gone: pids.isEmpty)
                }
                if gone >= 3 {
                    endedWhilePlaying = true
                    quitByPlayer = LaunchHealth.quitByPlayer(game.gameID, since: started)  // before `quit` below may say so itself
                    break
                }
                // Another app took the front: the game back in front, as Switch to Game does.
                if let app = foreignApp(for: game) {
                    let name = GameTest.frontName(app.localizedName, path: app.executableURL?.path, bundleID: app.bundleIdentifier)
                    if !playTakers.contains(name) { playTakers.append(name) }
                    model.switchToGame(game)
                }
            }
            if secondsToCrash == nil { secondsToCrash = await crashAfterPicture(dumps: true) }
            if let crash = secondsToCrash {
                notes.append("Absturzbericht \(Int(crash.rounded())) s nach dem Bild")
                GameLog.note("Game test: \(game.name) left a crash report \(crash) s after its picture")
            }
            if !playTakers.isEmpty {
                notes.append("während des Spiels war vorne: \(playTakers.joined(separator: ", ")) – das Spiel wieder nach vorn geholt")
            }
        }
        // The ways that hung first, each as it stood before Nightforge ended it; then the one that hangs now.
        var hangs = hungLooks
        if seen.stillRunning, !seen.smallWindow { hangs.append(await hangLook(game, pids, "sample.txt")) }
        notes += hangs.flatMap(\.notes)
        var files = hangs.compactMap(\.file)
        if await !quit(game) {
            seen.unknown = true
            notes.append("keine Prozessliste (ps antwortet nicht): das Spiel wurde nicht beendet, sein Ende ist unbekannt")
        }

        let installDir = game.installDir
        let (log, programs, unrealCrash, wineTells) = await Engine.offMain {
            let log = GameLog.text(since: mark), programs = Set(Engine.executables(in: installDir))
            // Of the way that came to the picture: one before it may have crashed.
            let itsWay = GameTest.starts(of: game.name, in: log).last?.log ?? log
            return (log, programs, !GameLog.unrealCrashes(in: installDir, since: started).isEmpty,
                    PictureCrash.isTold(in: itsWay, programs: programs))
        }
        if endedWhilePlaying, let pictureAt {
            let stood = GameTest.tenths(from: pictureAt, to: lastSeen ?? pictureAt)
            let shownAt = LaunchHealth.pictureDate(game.gameID, since: started) ?? pictureAt
            let ownLauncher = await model.insight(of: game)?.analysis.launcher != nil
            seen.crashedOnPicture = PictureCrash.counts(told: wineTells, pictureFor: stood,
                                                        quitThroughNightforge: quitByPlayer,
                                                        atOwnQuestion: LaunchHealth.endedAtOwnQuestion(game.gameID, since: started),
                                                        atControls: hands.atControls(since: shownAt), calledOff: false, throughStarter: ownLauncher)
            if seen.crashedOnPicture {
                secondsToCrash = secondsToCrash ?? stood
                GameLog.note("Game test: \(game.name) crashed \(stood) s after its picture, by Wine's word in the log")
            }
        }
        seen.crashSigns = GameLog.crashed(in: log) || unrealCrash
        seen.hung = GameTest.hung(game.name, in: log)
        let outcome = GameTest.outcome(seen)
        // Apple's HUD frame by frame where its logging is on, else the layer's periods, else what Wine's own
        // Direct3D says of its rate where Wine's fps channel is on.
        let frames = GameTest.hudSample(in: log, processes: everSeen).flatMap { GameTest.measuredFrames($0) }
            ?? GameTest.measuredFrames(GameTest.periods(in: log, programs: programs))
            ?? GameTest.wineFrames(GameTest.wineRates(in: log, programs: programs))
        var entry = GameTest.Entry(candidate, outcome: outcome, skip: seen.needs)
        entry.ways = game.platform == .mac ? [GameTest.Way(way: "mac", outcome: outcome)]
            : GameTest.ways(of: game.name, in: log, last: outcome)
        entry.way = entry.ways.last?.way
        entry.frames = frames
        if outcome == .picture {
            entry.measure = GameTest.measure(of: game.name, way: entry.way, in: log, frames: frames,
                                             held: GameTest.held(of: game.name, in: log), frameLog: report.frameLog == true,
                                             wineFps: report.wineFps == true)
        }
        entry.issues = GameTest.issues(endedWhilePlaying: endedWhilePlaying, frames: frames, steady: GameTest.steady(entry),
                                      crashReport: secondsToCrash != nil)
        entry.secondsToCrash = secondsToCrash
        entry.result = GameTest.result(outcome, issues: entry.issues)
        entry.startedAt = started
        entry.load = load
        entry.secondsToProcess = processAt.map { ($0.timeIntervalSince(started) * 10).rounded() / 10 }
        entry.secondsToPicture = pictureAt.map { ($0.timeIntervalSince(started) * 10).rounded() / 10 }
        entry.check = GameTest.check(entry, playSeconds: settings.playSeconds, onBattery: report.onBattery == true, lowPower: report.lowPower == true)
        entry.stack = outcome == .picture ? nil : hangs.last { $0.stack != nil }?.stack
        entry.noSample = hangs.compactMap(\.skipped).last
        let learned = LearnedFixes.winetricks(game.gameID).filter { !learnedBefore.contains($0) }
        if !learned.isEmpty { notes.append("laut Log fehlen Laufzeiten, im Test nicht installiert: " + learned.joined(separator: ", ")) }
        if log.contains("Curtain under a window of \(game.name)'s") { notes.append("das Spiel zeigte vor dem Bild ein Fenster mit einer Frage") }
        if outcome != .picture, let look = GameTest.lastLook(of: game.name, in: log) {
            notes.append("letzter Blick des Vorhangs: " + GameTest.reportLook(look, game: game.name))
        }
        if GameTest.helperPressedPlay(in: log) { notes.append("der Play-Helfer drückte „Play!“ in Unitys Startfenster") }
        if outcome != .picture || endedWhilePlaying || secondsToCrash != nil {
            let errors = GameLog.errors(in: log, limit: 20)
            entry.errors = errors.isEmpty ? nil : errors
            let name = GameTest.fileName(game.gameID.key, "log")
            let text = String(log.suffix(2_000_000))
            let file = folder.appendingPathComponent(name)
            _ = await Engine.offMain { try? GameLog.redacted(text).write(to: file, atomically: true, encoding: .utf8) }
            files.insert(name, at: 0)
        }
        entry.notes = notes.isEmpty ? nil : notes
        entry.files = files.isEmpty ? nil : files
        GameLog.note("Game test: \(game.name) – \(outcome.rawValue) on \(entry.way ?? "-")"
                     + (entry.secondsToPicture.map { ", picture after \(Int($0)) s" } ?? ""))
        return entry
    }

    /// What the report keeps of a game that hangs: its sample's file and heaviest frames, or why there is none.
    private struct HangLook {
        var file: String?
        var stack: [String]?
        var skipped: String?
        var notes: [String] = []
    }

    /// The game's own process, not a launcher waiting for it (2.11.: Wukong's b1_benchmark.exe, 4 threads).
    private func hangLook(_ game: Game, _ pids: [pid_t], _ ending: String) async -> HangLook {
        guard let pid = await Task.detached(priority: .utility, operation: { GameProcesses.biggest(pids) }).value else { return HangLook() }
        let name = GameTest.fileName(game.gameID.key, ending)
        let file = folder.appendingPathComponent(name)
        // Not of a game with a cheat protection: nothing attaches to its process.
        let taken = await GameTest.hangSample(handsOff: await handsOff(game)) { await Self.sample(pid, to: file) }
        if let why = taken.skipped {
            GameLog.note("Game test: no sample of \(game.name) (\(why))")
            return HangLook(skipped: why)
        }
        guard let sample = taken.sample else { return HangLook(notes: ["sample konnte den Prozess nicht lesen"]) }
        return HangLook(file: name, stack: GameTest.topOfStack(in: sample))
    }

    /// Nightforge is about to end a way that hangs and to take the next, as it does for the player: what only a look at the
    /// standing game says is taken now, its windows with it – one too small for a picture may be a question nobody saw.
    private func lookAtHung(_ game: Game) async {
        let pids = await processes(of: game) ?? []
        guard !pids.isEmpty else { return }
        hungAt = Date()
        let windows = await Task.detached(priority: .utility) { GameProcesses.windowList(Set(pids)) }.value
        var look = await hangLook(game, pids, "hang\(hungLooks.count + 1).sample.txt")
        look.notes.insert("Weg \(hungLooks.count + 1) hing ohne Bild, Nightforge beendete ihn (Fenster: \(windows))", at: 0)
        hungLooks.append(look)
    }

    /// Nightforge in front before each start: only from there does the curtain hand the front to the
    /// game (bringToFront, handFocus). What had it instead goes into the report.
    private func takeFront() async -> [String] {
        guard !NSApp.isFrontmost else { return [] }
        let app = NSWorkspace.shared.frontmostApplication
        let before = GameTest.frontName(app?.localizedName, path: app?.executableURL?.path, bundleID: app?.bundleIdentifier)
        NSApp.comeToFront()
        for _ in 0..<20 where !NSApp.isFrontmost { try? await Task.sleep(for: .milliseconds(250)) }
        let took = NSApp.isFrontmost
        GameLog.note("Game test: \(app?.localizedName ?? "nobody") had the front before the start" + (took ? " – Nightforge took it" : " and kept it"))
        return [took ? "vor dem Start war \(before) vorne, Nightforge holte die Front" : "vor dem Start war \(before) vorne und blieb es"]
    }

    /// The app in front when it's none of the start's (GameTest.foreignFront).
    private func foreignApp(for game: Game) -> NSRunningApplication? {
        guard let app = NSWorkspace.shared.frontmostApplication,
              GameTest.foreignFront(path: app.executableURL?.path, bundleID: app.bundleIdentifier,
                                    gameFolder: game.platform == .mac ? game.installDir.path : nil)
        else { return nil }
        return app
    }

    /// Nothing of an earlier game may run when the next one starts: what the run started and still
    /// runs – a start Steam carried out after all – is ended as Quit Game does. A game the run didn't
    /// start is waited for, up to ten minutes.
    private func clearStage() async -> [String] {
        var notes: [String] = []
        for earlier in startedGames {
            // Without a list it may still run: wait for one rather than start the next game beside it –
            // as long as `knownProcesses` waits; after that the run goes on, and says so.
            guard let pids = await knownProcesses(of: earlier) else {
                notes.append("keine Prozessliste (ps antwortet nicht): ob \(earlier.name) noch lief, ist unbekannt")
                break
            }
            guard !pids.isEmpty else { continue }
            await quit(earlier)
            notes.append("vorher lief noch \(earlier.name) – beendet")
            GameLog.note("Game test: \(earlier.name) still ran – ended before the next game")
        }
        let until = Date().addingTimeInterval(600)
        var waited = false
        while !model.running.isEmpty, Date() < until {
            waited = true
            try? await Task.sleep(for: .seconds(5))
        }
        if waited { notes.append(model.running.isEmpty ? "wartete, bis ein anderes Spiel beendet war" : "ein anderes Spiel lief weiter") }
        return notes
    }

    /// A start called off can still come: Steam carries on once its question answers itself (Left 4
    /// Dead 2, 2.11., ran on while the next game started). For 45 s after, any process of the game
    /// is ended as Quit Game does. True when one came.
    private func endLateStart(_ game: Game) async -> Bool {
        var came = false
        let until = Date().addingTimeInterval(45)
        while Date() < until {
            try? await Task.sleep(for: .seconds(1))
            // Without a list nothing is seen here; the next game's clearStage waits for one.
            if await processes(of: game)?.isEmpty == false {
                came = true
                await quit(game)
            }
        }
        return came
    }

    /// A question of macOS's for the game that nobody answered (GameTest.macOSQuestion).
    private func macOSQuestion(_ game: Game, since mark: UInt64) async -> GameTest.MacOSQuestion? {
        let name = game.name
        return await Engine.offMain { GameTest.macOSQuestion(name, in: GameLog.text(since: mark)) }
    }

    nonisolated private static func macOSNote(_ question: GameTest.MacOSQuestion) -> String {
        "macOS fragte um Erlaubnis (\(question.asker))" + (question.gaveUp ? ", 3 min ohne Antwort" : "")
            + " – niemand hat geantwortet, das Spiel wurde beendet; die Frage kann noch offen sein"
    }

    /// What only the player could do came up: the start can't go on unattended.
    private func needsPlayer() -> GameTest.Skip? {
        if model.launchNeedsConfirmation { return .steamAsks }
        switch model.launchPhase {
        case .signInInSteamWindow?, .signInAgain?: return .signIn
        case .updating?: return .update
        case .settingUpWindowsParts?: return .runtimes
        default: break
        }
        if model.d3dMetalDialog != nil { return .d3dMetal }
        if model.macSetup != nil { return .macSteamSetup }
        return nil
    }

    private func callOff(_ needs: GameTest.Skip) {
        model.callOffLaunch()
        if needs == .d3dMetal { model.d3dMetalDialog = nil }
        if needs == .macSteamSetup { model.closeMacSetup() }
        GameLog.note("Game test: the start needs the player (\(needs.rawValue)) – called off")
    }

    /// The game's processes: a Windows game's by its folder in Wine's command lines, a Mac game's by its folder.
    /// Nil when there is no process list just now (`GameProcesses.lookup`): "none" and "not known" differ.
    private func processes(of game: Game) async -> [pid_t]? {
        let marker = game.platform == .mac ? nil : game.windowsFolderMarker
        let folder = game.platform == .mac ? game.installDir.path : nil
        return await Task.detached(priority: .utility) {
            GameProcesses.lookup().freshValue.map { GameProcesses.targets(windows: marker, mac: folder, in: $0) }
        }.value
    }

    /// The game's processes from a list asked for just now, waiting for one while ps doesn't answer:
    /// a game is never taken for gone – and the next one started beside it, which skews both – only
    /// because nothing could be listed. Nil when there is none after `GameTest.processListPatience`
    /// (at once while ps has stayed down since) or the run was stopped meanwhile: the run goes on
    /// without, so that a ps down for good doesn't hold it for the night. The wait goes into the report.
    private func knownProcesses(of game: Game) async -> [pid_t]? {
        var since: Date?
        defer {
            if let since { report.waitedProcessList = (report.waitedProcessList ?? 0) + Int((Date().timeIntervalSince(since) / 60).rounded(.up)) }
        }
        while true {
            if let pids = await processes(of: game) {
                processListGone = false
                return pids
            }
            if UserDefaults.standard.bool(forKey: GameTest.Keys.stop) { return nil }
            guard GameTest.waitsForProcessList(waited: since.map { Date().timeIntervalSince($0) } ?? 0, gaveUpBefore: processListGone) else {
                if !processListGone {
                    processListGone = true
                    GameLog.note("Game test: still no process list after \(Int(GameTest.processListPatience / 60)) min – the run goes on without")
                }
                return nil
            }
            if since == nil {
                since = Date()
                GameLog.note("Game test: no process list (ps doesn't answer) – the run waits before going on")
            }
            try? await Task.sleep(for: .seconds(10))
        }
    }

    /// Quit Game, as the overlay does it: the player's end – nothing learned from it – and its
    /// processes ended, also when it hangs. False when no process list came (`knownProcesses`): the
    /// game may still run, and isn't ended.
    @discardableResult
    private func quit(_ game: Game) async -> Bool {
        if GameOverlay.isOpen { GameOverlay.close() }
        // No list just now isn't "not running": wait for one, or a game would be left behind.
        guard let pids = await knownProcesses(of: game) else { return false }
        guard !pids.isEmpty else { return true }
        LaunchHealth.playerQuit(game.gameID)
        let marker = game.platform == .mac ? nil : game.windowsFolderMarker
        let folder = game.platform == .mac ? game.installDir.path : nil
        await Task.detached(priority: .userInitiated) {
            GameProcesses.endGame(windows: marker, mac: folder)
        }.value
        return true
    }

    /// Back in Nightforge as after any game, and what it shows for the player put away.
    private func comeBack(from game: Game) async {
        for _ in 0..<90 {
            if model.launchingID == nil, !model.judgesStart(of: game), model.running[game.id] == nil, !GameBackdrop.isRaised { break }
            try? await Task.sleep(for: .seconds(1))
        }
        if model.launchingID != nil { model.callOffLaunch() }
        if GameOverlay.isOpen { GameOverlay.close() }
        try? await Task.sleep(for: .seconds(2))  // "Welcome back" comes once the curtain is gone
        model.sessionSummary = nil
        if model.failedLaunch?.game.id == game.id { model.failedLaunch = nil }
        model.errorMessage = nil
    }

    /// Until Steam and the Wine session are calm again – the save written, Steam idle – at least
    /// ten seconds, at most two minutes.
    private func settle() async {
        try? await Task.sleep(for: .seconds(10))
        var looks: [Double] = []
        let until = Date().addingTimeInterval(120)
        while Date() < until {
            // No process list: no look counts as calm.
            if let cpu = await Engine.offMain({ Self.ps().map(GameTest.sessionCPU) }) { looks.append(cpu) }
            if GameTest.calm(looks), !model.storeSaves.values.contains(.syncing) { return }
            try? await Task.sleep(for: .seconds(2))
        }
        GameLog.note("Game test: Steam and Wine still busy after two minutes – on to the next game")
    }

    /// Why no tool may attach to `game`'s process (GameTest.handsOff), by its profile – a copy from another
    /// store by the same game's on Steam – and by what Nightforge knows of an anti-cheat.
    private func handsOff(_ game: Game) async -> String? {
        var profile = await ProfileStore.shared.profile(for: game.gameID)
        if profile == nil, let twin = game.steamTwin { profile = await ProfileStore.shared.profile(for: twin) }
        let block = game.antiCheatBlock, installDir = game.installDir
        let known = await Engine.offMain { [profile] in ShaderCaches.hasAntiCheat(profile: profile, block: block, installDir: installDir) }
        return GameTest.handsOff(profile: profile, knownAntiCheat: known)
    }

    nonisolated private static func ps() -> String? {
        ProcessList.ps("pcpu=,command=")
    }

    /// Five seconds of `sample` on the game's process, written to `file` without paths or the
    /// account name. Nil when sample couldn't read it.
    nonisolated private static func sample(_ pid: pid_t, to file: URL) async -> String? {
        await Task.detached(priority: .utility) { sampled(pid, to: file) }.value
    }

    nonisolated private static func sampled(_ pid: pid_t, to file: URL) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/sample")
        process.environment = CleanEnvironment.inherited
        process.arguments = [String(pid), "5", "-mayDie", "-file", file.path]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return nil }
        let deadline = Date().addingTimeInterval(60)
        while process.isRunning, Date() < deadline { Thread.sleep(forTimeInterval: 0.2) }
        if process.isRunning { process.terminate() }
        guard let text = try? String(contentsOf: file, encoding: .utf8), !text.isEmpty else { return nil }
        let clean = GameLog.redacted(text)
        try? clean.write(to: file, atomically: true, encoding: .utf8)
        return clean
    }

    private func write() {
        let report = report.redacted()
        try? GameTest.json(report).write(to: folder.appendingPathComponent("report.json"), options: .atomic)
        try? GameTest.summary(report).write(to: folder.appendingPathComponent("report.md"), atomically: true, encoding: .utf8)
    }
}
