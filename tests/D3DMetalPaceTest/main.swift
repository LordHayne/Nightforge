// The frame rates Nightforge's library writes on D3DMetal (wrapper/d3dmetal-pace-rules.c), as the app reads them: the lines
// come from the C rules themselves (rules lines …), so the two can't drift apart. And what FramePacing makes of them – the
// same as of DXMT's: tests/D3DMetalPaceTest/run.sh
import Foundation

@main
struct D3DMetalPaceTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    /// What a session writes: stretches of (FPS, seconds), 0 FPS for a pause.
    static func lines(_ stretches: [(fps: Double, seconds: Double)], program: String = #"C:\Games\Test\bin\Game.exe"#) -> String {
        let process = Process(), pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: CommandLine.arguments[1])
        process.arguments = ["lines", program] + stretches.flatMap { [String($0.fps), String($0.seconds)] }
        process.standardOutput = pipe
        try? process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }

    static func main() {
        TestDefaults.useWorkFolder()
        reading()
        learning()
        guard failures == 0 else {
            print("\(failures) check(s) failed")
            exit(1)
        }
        print("✓ the app: reads D3DMetal's lines, learns the limit from them as from DXMT's")
    }

    static func reading() {
        let steady = lines([(50, 310)])
        let periods = FramePacing.logged(in: steady, programs: ["Game.exe", "Launcher.exe"])
        check(periods.map(\.seconds) == Array(repeating: 10, count: 11) + [60, 60, 60], "every 10 s for two minutes, then every minute: \(periods.map(\.seconds))")
        check(periods.allSatisfy { abs($0.fps - 50) <= 0.2 && $0.layer == FramePacing.d3dMetal }, "50 FPS each, by D3DMetal: \(periods)")
        check(FramePacing.rates(in: steady, programs: ["game.EXE"]).count == 3, "the full minutes are what FramePacing learns from")
        check(FramePacing.periods(in: steady, programs: ["Other.exe"]).isEmpty, "another game's lines don't count")
        // Beside the lines the same process and the other layers write.
        let log = "info:  [nightforge] D3DMetal frame limit 60 FPS: each frame shown no sooner than 16.67 ms after the last, as DXMT does\n" + steady
        check(FramePacing.periods(in: log, programs: ["Game.exe"]).count == 14, "the line that the limit took hold is no frame rate")
        let test = GameTest.periods(in: steady, programs: ["Game.exe"])
        check(test.count == 14 && test.allSatisfy { $0.source == "d3dmetal" && $0.slowest == 20 }, "a game test reads them too, the slowest frame with them")

        // 45 s of loading: one minute of the session is longer and slower, the others say what the game holds.
        let paused = FramePacing.logged(in: lines([(60, 200), (0, 45), (60, 250)]), programs: ["Game.exe"])
        check(paused.filter { $0.fps < 55 }.map(\.seconds) == [75] && paused.filter { $0.fps >= 55 }.allSatisfy { abs($0.fps - 60) <= 0.2 },
              "a pause stays in its own period: \(paused)")

        // For FramePacing and the still picture, not for proving a way.
        check(!LaunchHealth.drewFrames(in: steady, programs: ["Game.exe"]), "D3DMetal's frames don't confirm a way (LaunchHealth.drewFrames)")
        check(LaunchHealth.drewFrames(in: steady.replacingOccurrences(of: "[nightforge-d3dmetal]", with: "[nightforge-dxmt]"), programs: ["Game.exe"]),
              "DXMT's do, as before")
    }

    static func learning() {
        let before = Hardware.current
        defer { Hardware.set(before) }
        var plain = before
        plain.lowPower = false
        plain.highPower = false
        Hardware.set(plain)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("d3dmetal-pacing-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: folder.appendingPathComponent("Game.exe").path, contents: Data())
        defer { try? FileManager.default.removeItem(at: folder) }

        func options(_ layer: GraphicsLayer) -> GameOptions {
            var options = GameOptions().resolved(refreshRate: 120, profile: nil)
            options.graphics = layer  // as LibraryModel.launch has it for the way it starts on
            return options
        }
        func state(_ game: GameID) -> FramePacing.State? {
            UserDefaults.standard.data(forKey: "framePacing.\(game.key)").flatMap { try? JSONDecoder().decode(FramePacing.State.self, from: $0) }
        }
        func limit(_ game: GameID, _ layer: GraphicsLayer) -> Int {
            let pacing = FramePacing.automaticLimit(game: game, options: options(layer), profile: nil, refreshRate: 120)
            check(pacing.learning, "\(layer.rawValue): the automatic limit is FramePacing's to learn")
            return pacing.limit
        }
        /// One start and its session, read at the next start; the limit that one gets.
        func play(_ game: GameID, _ layer: GraphicsLayer, _ text: String) -> Int {
            FramePacing.recordStart(game: game, options: options(layer), profile: nil, refreshRate: 120, logMark: 1, limit: limit(game, layer), learning: true)
            // The Mac may be warm while the tests run: the start's look at the heat isn't what this checks.
            if var cool = state(game), cool.ranHot == true {
                cool.ranHot = nil
                UserDefaults.standard.set(try? JSONEncoder().encode(cool), forKey: "framePacing.\(game.key)")
            }
            FramePacing.learn(game: game, installDir: folder, log: { _ in text })
            return limit(game, layer)
        }

        // 50 FPS under 60: down to 40. Three sessions that hold it: 60 again, which fails: 40, and six sessions until the next try.
        let sessions: [(fps: Double, next: Int)] = [(50, 40), (40, 40), (40, 40), (40, 60), (50, 40), (40, 40), (40, 40), (40, 40), (40, 40),
                                                    (40, 40), (40, 60), (60, 60), (33, 30)]
        let apple = GameID.steam(999_999_921), dxmt = GameID.steam(999_999_922)
        check(limit(apple, .d3dmetal) == 60, "a game on D3DMetal starts at 60 on 120 Hz")
        for (index, session) in sessions.enumerated() {
            let text = lines([(session.fps, 600)])
            let next = play(apple, .d3dmetal, text)
            check(next == session.next, "session \(index + 1) at \(Int(session.fps)) FPS: the next start at \(session.next), not \(next)")
            let same = play(dxmt, .dxmt, text.replacingOccurrences(of: "[nightforge-d3dmetal]", with: "[nightforge-dxmt]"))
            check(next == same, "… as on DXMT (\(same))")
        }
        // A level loading for a minute in a session that holds its limit doesn't bring it down.
        let loading = GameID.steam(999_999_923)
        check(play(loading, .d3dmetal, lines([(60, 400), (0, 60), (60, 400)])) == 60, "a pause in a session at 60: still 60")
        // Nightforge's overlay holds the game, and its minute counts on: twice five seconds in a short session aren't a slow game.
        let twice: [(fps: Double, seconds: Double)] = [(60, 200), (0, 5), (60, 60), (0, 5), (60, 90)]
        check(play(loading, .d3dmetal, lines(twice)) == 60, "two short pauses in five minutes at 60: still 60")
        check(play(.steam(999_999_926), .d3dmetal, lines(twice.map { ($0.fps * 5 / 6, $0.seconds) })) == 40, "with the same pauses at 50: 40")
        // Palworld, 31.12.2026: held four times in a minute, which the line tells the longest of. 60 between them, and it came out at 40.
        func minute(_ fps: Double, slowest: Int, pauses: Int, of program: String = "Game.exe") -> String {
            String(repeating: "info:  [nightforge] Runs on after a pause: 60 of 131 threads woken (\(program))\n", count: pauses)
                + "info:  [nightforge-d3dmetal] Game: \(fps) FPS over 60 s, frames 20 ms on average, slowest \(slowest) ms\n"
        }
        let often = minute(40.2, slowest: 5027, pauses: 4), steadily = String(repeating: minute(60, slowest: 20, pauses: 0), count: 3)
        check(play(.steam(999_999_927), .d3dmetal, often + often + steadily) == 60, "several pauses in one minute: it says nothing, still 60")
        check(play(.steam(999_999_928), .d3dmetal, often + often + steadily.replacingOccurrences(of: "60.0 FPS", with: "50.0 FPS")) == 40, "at 50 beside them: 40")
        check(FramePacing.logged(in: minute(55, slowest: 5000, pauses: 3, of: "?") + minute(55, slowest: 5000, pauses: 1), programs: ["Game.exe"]).map(\.pauses) == [0, 1],
              "another program's pauses aren't the game's, and a line's don't count for the next")
        check(SlowPlay.crawled(in: minute(14, slowest: 9000, pauses: 5), programs: ["Game.exe"]) == nil && SlowPlay.crawled(in: minute(14, slowest: 200, pauses: 0), programs: ["Game.exe"]) != nil,
              "nor is a game held most of a minute one that crawls")
        // On battery or in Low Power Mode from the middle on: the minutes before count, those after are the Mac's (SlowPlay.heldNote).
        let held = "info:  [nightforge] " + SlowPlay.heldNote + "\n"
        check(play(.steam(999_999_929), .d3dmetal, lines([(60, 300)]) + held + lines([(30, 1200)])) == 60, "60 at the socket, 30 after the plug was pulled: still 60")
        check(play(.steam(999_999_930), .d3dmetal, lines([(50, 300)]) + held + lines([(60, 1200)])) == 40, "what was slow before it still counts: 40")
        check(play(.steam(999_999_931), .d3dmetal, lines([(60, 120)]) + held + lines([(30, 1200)])) == 60, "two minutes before it say nothing")
        let watching = (try? String(contentsOfFile: "Sources/Nightforge/LibraryModel.swift", encoding: .utf8)) ?? ""
        check(watching.firstRange(of: "if reading.source.onBattery, !power.onBattery").map { watching[$0.upperBound...].prefix(200).contains("GameLog.note(SlowPlay.heldNote)") } == true,
              "the plug pulled while a game runs is noted")
        check(play(.steam(999_999_932), .d3dmetal, lines([(60, 300)]) + "The Mac holds back from here on (hot, or Low Power Mode): slow play isn't counted any more\n" + lines([(30, 1200)])) == 60,
              "0.4.0's own words for it, in the session read after the update")
        check(FramePacing.logged(in: minute(55, slowest: 5000, pauses: 2, of: "Game (x64).exe").replacingOccurrences(of: "] Game:", with: "] Game (x64):"), programs: ["Game (x64).exe"]).map(\.pauses) == [2],
              "a program with brackets in its name")
        // A short look, and a game without lines: with an anti-cheat the library isn't in (D3DMetalPace), so nothing is ever learned.
        check(play(loading, .d3dmetal, lines([(30, 170)])) == 60, "under three full minutes: nothing learned")
        let handsOff = GameID.steam(999_999_924)
        check(D3DMetalPace.permit(limit: 60, gameFolder: #"C:\Games\Test"#, handsOff: true, d3dMetal: true) == nil
              && Engine.directLaunchEnvironment(avx: true, d3dMetal: true, upscaling: false, antiCheat: true)[D3DMetalPace.marker] == nil,
              "a game with a cheat protection: neither permit nor marker, so no hook and no line")
        // A folder with an umlaut, as a URL's path has it: in the permit as Wine has it. Bytes, since Swift calls both the same.
        let umlaut = D3DMetalPace.permit(limit: 60, gameFolder: "Z:\\Volumes\\Spiele fu\u{308}r uns\\Test", handsOff: false, d3dMetal: true)
        check(umlaut.map { Array($0.utf8) } == Array("60\nZ:\\Volumes\\Spiele f\u{FC}r uns\\Test\n".utf8), "an umlaut in the game's folder is one character, as in Windows")
        // What the library may do in the game's window: a 10-bit picture as macOS shows it Direct for every game, unless the
        // hidden switch says no; never anything with an anti-cheat.
        let own = TestDefaults.suite("play-permit")
        check(PlayPermit.allows(retina: false, defaults: own) == [.display, .direct, .memory, .resume, .sharp],
              "without a word of the player's: the display, Direct, the memory put right and the waits woken after a pause, no measuring")
        check(PlayPermit.allows(retina: false, everyFrame: true, defaults: own) == [.display, .direct, .memory, .resume, .sharp, .rate],
              "a player who wants every frame: a faster picture goes before a sharp one")
        check(!PlayPermit.wantsEveryFrame(limit: nil, refreshRate: 60) && !PlayPermit.wantsEveryFrame(limit: 60, refreshRate: 60)
              && PlayPermit.wantsEveryFrame(limit: 0, refreshRate: 60) && PlayPermit.wantsEveryFrame(limit: 120, refreshRate: 60),
              "every frame: no limit or one past the screen's rate, and only by the player's own choice")
        own.set(false, forKey: PlayPermit.blueFirstKey)
        check(PlayPermit.allows(retina: false, defaults: own) == [.display, .memory, .resume, .sharp], "the way out takes Direct away and nothing else")
        own.set(false, forKey: PlayPermit.memoryKey)
        check(PlayPermit.allows(retina: false, defaults: own) == [.display, .resume, .sharp], "the memory's way out as well")
        own.set(false, forKey: PlayPermit.resumeKey)
        check(PlayPermit.allows(retina: false, defaults: own) == [.display, .sharp], "and the one of the waits after a pause")
        check(PlayPermit.allows(retina: true, defaults: own) == .display, "in Wine's Retina mode a game's full screen is as Wine makes it")
        own.set(false, forKey: PlayPermit.sharpKey)
        check(PlayPermit.allows(retina: false, defaults: own) == .display, "and the sharp picture's way out")
        own.removeObject(forKey: PlayPermit.sharpKey)
        own.removeObject(forKey: PlayPermit.resumeKey)
        own.removeObject(forKey: PlayPermit.memoryKey)
        own.removeObject(forKey: PlayPermit.blueFirstKey)
        let permits = FileManager.default.temporaryDirectory.appendingPathComponent("play-permit-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: permits, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: permits) }
        let window = permits.appendingPathComponent(PlayPermit.name)
        PlayPermit.prepare(installDir: permits, handsOff: false, allows: PlayPermit.allows(retina: false, defaults: own), file: window)
        check((try? String(contentsOf: window, encoding: .utf8))?.hasPrefix("433\n") == true, "all five reach the library as its numbers say")
        PlayPermit.prepare(installDir: permits, handsOff: false, allows: PlayPermit.allows(retina: false, everyFrame: true, defaults: own), file: window)
        check((try? String(contentsOf: window, encoding: .utf8))?.hasPrefix("945\n") == true, "… and the sixth, past a thousand's room")
        PlayPermit.prepare(installDir: permits, handsOff: true, allows: PlayPermit.allows(retina: false, defaults: own), file: window)
        check(!FileManager.default.fileExists(atPath: window.path), "an anti-cheat: no permit, so nothing in its process")
        // The permit doesn't outlast the play: `clear` takes this file away and nothing else beside it.
        let permitDir = FileManager.default.temporaryDirectory.appendingPathComponent("pace-clear-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: permitDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: permitDir) }
        let permitCopy = permitDir.appendingPathComponent("d3dmetal-pace"), neighbour = permitDir.appendingPathComponent("other")
        try? "60\nC:\\Games\\Test\n".write(to: permitCopy, atomically: true, encoding: .utf8)
        try? "x".write(to: neighbour, atomically: true, encoding: .utf8)
        D3DMetalPace.clear(file: permitCopy)
        check(!FileManager.default.fileExists(atPath: permitCopy.path) && FileManager.default.fileExists(atPath: neighbour.path),
              "clear: the permit is gone, its neighbour stays")
        D3DMetalPace.clear(file: permitCopy)  // none there: no harm
        // The app sets the variable the library reads.
        let header = (try? String(contentsOfFile: "wrapper/d3dmetal-pace.h", encoding: .utf8)) ?? ""
        check(header.contains("#define NIGHTFORGE_PACE_MARKER \"\(D3DMetalPace.marker)\"\n"), "one name for the marker, in the app and in the library")
        check(play(handsOff, .d3dmetal, "info:  [nightforge] Start of Game: d3dmetal on winecx@4.7.3\n") == 60 && state(handsOff)?.heldSessions == 0,
              "… and nothing learned for it")
        // What D3DMetal learned is D3DMetal's: the same game on DXMT starts over (Context.graphics).
        check(limit(apple, .d3dmetal) == 30 && limit(apple, .dxmt) == 60, "another layer: its own")

        // Whatever limit it comes to on any screen, the library can be told to hold it.
        for rate in [50, 60, 75, 90, 100, 120, 144, 165, 240] {
            for lowPower in [false, true] {
                let candidates = FramePacing.candidates(refreshRate: rate, upTo: GameOptions.standardFrameLimit(rate, lowPower: lowPower))
                check(!candidates.isEmpty && candidates.allSatisfy { (20...480).contains($0)
                    && D3DMetalPace.permit(limit: $0, gameFolder: #"C:\Games\Test"#, handsOff: false, d3dMetal: true) == "\($0)\nC:\\Games\\Test\n" },
                      "\(rate) Hz: every step has a permit: \(candidates)")
            }
        }
    }
}
