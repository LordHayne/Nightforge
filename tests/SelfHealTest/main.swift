// Checks what tells Nightforge that a start failed after its picture (docs/ENTWURF-SMARTER-START.md, 3.3a): the crash signs
// of more engines in their files (CrashSigns), and a picture standing still (StillPicture) – each with a hit, false alarms
// and a case without data. Dead Island 2 on 13.12.2026 is the case: D3DMetal, a crash report 21 s after its picture, twice,
// and the black window stood until the player closed it. File trees are built here with names only, never a real path.
// tests/SelfHealTest/run.sh
import Foundation

@main
struct SelfHealTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func folder() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("self-heal-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// A file with `text`, written at `date` (its modification date).
    static func write(_ text: String, to url: URL, at date: Date = Date()) {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data(text.utf8).write(to: url)
        try? FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
    }

    static func kinds(_ signs: [CrashSign]) -> [String] { signs.map(\.kind.rawValue).sorted() }

    // MARK: - Crash signs of Windows games

    static func crashSigns() {
        let started = Date()
        let earlier = started.addingTimeInterval(-3600)
        let prefix = folder(), game = folder()
        let user = prefix.appendingPathComponent("drive_c/users/crossover")
        let local = user.appendingPathComponent("AppData/Local"), low = user.appendingPathComponent("AppData/LocalLow")
        func found() -> [CrashSign] { CrashSigns.found(installDir: game, since: started, prefix: prefix) }
        check(found().isEmpty, "nothing written: no sign")

        // Unity makes an empty Crashes folder at every start (OxyRail, 21.11.2026): no crash.
        let crashes = local.appendingPathComponent("Temp/OxygenTech Limited/Oxygen Train/Crashes")
        try? FileManager.default.createDirectory(at: crashes, withIntermediateDirectories: true)
        check(found().isEmpty, "Unity's empty Crashes folder: no crash")
        write("old", to: crashes.appendingPathComponent("Crash_2026-11-21_222700000/crash.dmp"), at: earlier)
        check(found().isEmpty, "a Unity crash from an earlier start: not this one's")
        write("dump", to: crashes.appendingPathComponent("Crash_2026-12-14_101500000/crash.dmp"))
        check(kinds(found()) == ["unity"], "a Unity crash folder written since the start: a crash (\(kinds(found())))")
        try? FileManager.default.removeItem(at: crashes.appendingPathComponent("Crash_2026-12-14_101500000"))

        // Unity's Player.log: rewritten at every start, its crash handler's "Crash!!!".
        let player = low.appendingPathComponent("10 Chambers Collective/GTFO/Player.log")
        write("Initialize engine version: 2019.4\nUploading Crash Report\n", to: player)
        check(found().isEmpty, "Player.log of this start without the crash handler's line: nothing (a word like 'Crash Report' isn't it)")
        write("Initialize engine version: 2019.4\nCrash!!!\nSymInit: Symbol-SearchPath: '.'\n", to: player, at: earlier)
        check(found().isEmpty, "\"Crash!!!\" in a Player.log of an earlier start: not this one's")
        write("Initialize engine version: 2019.4\nCrash!!!\nSymInit: Symbol-SearchPath: '.'\n", to: player)
        check(kinds(found()) == ["unityLog"], "\"Crash!!!\" in this start's Player.log: a crash")
        try? FileManager.default.removeItem(at: player)
        write("Mono path[0]\nCrash!!!\n", to: game.appendingPathComponent("Game_Data/output_log.txt"))
        check(kinds(found()) == ["unityLog"], "an old Unity's output_log.txt in <name>_Data: the same")
        try? FileManager.default.removeItem(at: game.appendingPathComponent("Game_Data"))
        check(CrashSigns.unityCrashed("x\r\n  Crash!!!  \r\nmore") && !CrashSigns.unityCrashed("no Crash!!! here"),
              "the line on its own, not inside another")

        // Minidumps in the game's folder: Counter-Strike 2 beside its program, CryEngine's error.dmp at the top.
        write("mdmp", to: game.appendingPathComponent("game/bin/win64/cs2.exe_20261212_221500.mdmp"))
        check(kinds(found()) == ["dump"], "a minidump beside the program (CS2): a crash")
        try? FileManager.default.removeItem(at: game.appendingPathComponent("game"))
        write("dmp", to: game.appendingPathComponent("error.dmp"))
        write("log", to: game.appendingPathComponent("error.log"))
        check(kinds(found()) == ["dump"], "CryEngine's error.dmp: a crash; its error.log alone says nothing")
        try? FileManager.default.removeItem(at: game.appendingPathComponent("error.dmp"))
        check(found().isEmpty, "… error.log without its dump: nothing")
        write("old", to: game.appendingPathComponent("hl2_20261101.mdmp"), at: earlier)
        check(found().isEmpty, "a minidump of an earlier start: not this one's")
        write("deep", to: game.appendingPathComponent("a/b/c/d/e/f/g/deep.dmp"))
        check(found().isEmpty, "deeper than a crash report lies: not looked for")
        try? FileManager.default.removeItem(at: game.appendingPathComponent("a"))

        // Unreal: an Ensure writes a report and a dump and goes on – neither counts; a crash counts once, as Unreal's.
        let ensure = game.appendingPathComponent("DeadIsland/Saved/Crashes/UE4CC-Windows-0001_0000")
        write("<FGenericCrashContext><RuntimeProperties><CrashType>Ensure</CrashType></RuntimeProperties></FGenericCrashContext>",
              to: ensure.appendingPathComponent("CrashContext.runtime-xml"))
        write("dmp", to: ensure.appendingPathComponent("UE4Minidump.dmp"))
        check(found().isEmpty, "an Unreal Ensure with its dump: no crash")
        try? FileManager.default.removeItem(at: ensure)
        // Dead Island 2's report lies in %LOCALAPPDATA%\DeadIsland\Saved\Crashes (13.12.2026, 00:03 and 00:08).
        let report = local.appendingPathComponent("DeadIsland/Saved/Crashes/UE4CC-Windows-0002_0000")
        write("<FGenericCrashContext><RuntimeProperties><CrashType>Crash</CrashType><ErrorMessage>Unhandled Exception: EXCEPTION_ACCESS_VIOLATION</ErrorMessage></RuntimeProperties></FGenericCrashContext>",
              to: report.appendingPathComponent("CrashContext.runtime-xml"))
        write("dmp", to: report.appendingPathComponent("UE4Minidump.dmp"))
        check(kinds(found()) == ["unreal"], "Dead Island 2's crash: Unreal's report, once (\(kinds(found())))")
        check(CrashSigns.describe(found()) == "unreal: CrashContext.runtime-xml", "said by its name, never its path: \(CrashSigns.describe(found()))")
        try? FileManager.default.removeItem(at: local.appendingPathComponent("DeadIsland"))

        // CrashRpt's unsent reports.
        write("dmp", to: local.appendingPathComponent("CrashRpt/UnsentCrashReports/Game_1.0/7a1c/crashdump.dmp"))
        check(kinds(found()) == ["crashRpt"], "CrashRpt's unsent report: a crash")
        try? FileManager.default.removeItem(at: local.appendingPathComponent("CrashRpt"))

        // Steam's own programs crash too (its web helper's Crashpad in the prefix): never the game's.
        write("dmp", to: local.appendingPathComponent("Steam/htmlcache/Crashpad/reports/one.dmp"))
        check(found().isEmpty, "a dump of Steam's web helper: not the game's")

        check(CrashSigns.isDump("UE4Minidump.DMP") && CrashSigns.isDump("x.mdmp") && !CrashSigns.isDump("dmp.txt"), "dump names")
        try? FileManager.default.removeItem(at: prefix)
        try? FileManager.default.removeItem(at: game)
    }

    // MARK: - macOS' crash reports of Mac versions

    static func macReports() {
        let started = Date()
        let reports = folder()
        func header(_ name: String, simulated: Bool = false, type: String = "309") -> String {
            #"{"app_name":"\#(name)","timestamp":"2026-12-13 00:20:00.00 +0100","bug_type":"\#(type)","name":"\#(name)""#
                + (simulated ? #","is_simulated":1"# : "") + "}\n{\"pid\":12998}"
        }
        func found(_ programs: Set<String> = ["DyingLightGame"]) -> [CrashSign] {
            CrashSigns.macReports(programs: programs, since: started, in: reports)
        }
        // 13.12.2026 00:19, while Steam for Mac ran on: simulated, no crash.
        write(header("steam_osx", simulated: true), to: reports.appendingPathComponent("ExcUserFault_steam_osx-2026-12-13-001909.ips"))
        check(found(["steam_osx"]).isEmpty, "a resource report macOS only simulated (ExcUserFault_…): no crash")
        write(header("DyingLightGame", simulated: true), to: reports.appendingPathComponent("DyingLightGame-2026-12-13-002001.ips"))
        check(found().isEmpty, "simulated under the game's own name: no crash")
        write(header("DyingLightGame", type: "211"), to: reports.appendingPathComponent("DyingLightGame-2026-12-13-002002.ips"))
        check(found().isEmpty, "another kind of report (analytics): no crash")
        write(header("DyingLightGame"), to: reports.appendingPathComponent("DyingLightGame-2026-12-13-002003.ips"), at: started.addingTimeInterval(-60))
        check(found().isEmpty, "a crash before this start: not this one's")
        write(header("DyingLightGameHelper"), to: reports.appendingPathComponent("DyingLightGameHelper-2026-12-13-002004.ips"))
        check(found().isEmpty, "another program whose name starts the same: not the game's")
        write(header("DyingLightGame"), to: reports.appendingPathComponent("DyingLightGame-2026-12-13-002005.ips"))
        check(found().count == 1 && found().first?.kind == .macReport, "the game's own crash, written since the start: a crash")
        check(CrashSigns.macCrash(header: #"{"bug_type":"309","name":"X"}"#, program: "X")
              && !CrashSigns.macCrash(header: "not json", program: "X"), "the header alone decides")
        try? FileManager.default.removeItem(at: reports)
    }

    // MARK: - The GPU work of processes

    static func gpuWork() {
        check(GPUWork.pid(creator: "pid 419, WindowServer") == 419 && GPUWork.pid(creator: "pid 12998, DyingLightGame") == 12998,
              "the creator's process number")
        check(GPUWork.pid(creator: "WindowServer") == nil && GPUWork.pid(creator: "pid , x") == nil, "no number, none")
        // As the IORegistry has it: one entry per command queue, times in nanoseconds.
        let usage: [[String: Any]] = [["API": "Metal", "lastSubmittedTime": NSNumber(value: 668_273_189_783_041 as UInt64),
                                       "accumulatedGPUTime": NSNumber(value: 8_128_498_941 as UInt64)],
                                      ["API": "Metal", "lastSubmittedTime": NSNumber(value: 41_280_151_909_625 as UInt64),
                                       "accumulatedGPUTime": NSNumber(value: 3_914_375 as UInt64)]]
        let client = GPUWork.client(pid: 7, usage: usage)
        check(client.busy == 8_132_413_316 && client.lastSubmitted == 668_273_189_783_041, "a client's queues added up, the latest hand-over")
        let clients = [client, GPUWork.Client(pid: 8, busy: 1_000_000_000, lastSubmitted: 5), GPUWork.Client(pid: 9, busy: 0, lastSubmitted: 0)]
        let sample = GPUWork.sample(clients, pids: [7, 8])
        check(sample.map { abs($0.busy - 9.132413316) < 0.000001 && $0.lastSubmitted == 668_273_189_783_041 } == true,
              "the game's processes together: \(String(describing: sample))")
        check(GPUWork.sample(clients, pids: [42]) == nil, "none of them has a device: no data")
        check(GPUWork.sample(clients, pids: [9]) == GPUWork.Sample(busy: 0, lastSubmitted: 0), "a device that never drew")
    }

    // MARK: - A picture standing still

    static let start = Date(timeIntervalSince1970: 1_800_000_000)

    /// A look `at` seconds in: in front over the screen, nobody at it, unless said otherwise.
    static func look(_ at: TimeInterval, gpu: Double?, last: UInt64 = 1, cpu: Double? = 0, mac: Double? = 0, frames: Int? = nil,
                     onScreen: Bool = true, handsOff: Bool = false, idle: TimeInterval = 60) -> StillPicture.Look {
        StillPicture.Look(now: start.addingTimeInterval(at), onScreen: onScreen, handsOff: handsOff, idleFor: idle,
                          gpu: gpu.map { GPUWork.Sample(busy: $0, lastSubmitted: last) }, cpu: cpu, macCPU: mac, frameLines: frames)
    }

    /// Looks every 5 s from 0 to `until`, as the watch takes them: what each gives.
    static func run(until: TimeInterval = 60, _ make: (TimeInterval) -> StillPicture.Look) -> [StillPicture.Verdict] {
        var watch = StillPicture()
        return stride(from: 0.0, through: until, by: 5).map { watch.look(make($0)) }
    }

    static func isStill(_ verdict: StillPicture.Verdict) -> Bool {
        if case .still = verdict { return true }
        return false
    }

    static func still() {
        // Dead Island 2 on D3DMetal (no frame lines): 9.6 s of GPU work up to the crash, then none; its processes 1 % of a
        // core, the Mac a fifth of one. The numbers are made up after that night's log, the shape is what matters.
        let deadIsland = run { at in look(at, gpu: 9.6, last: 500, cpu: 2 + at * 0.01, mac: 100 + at * 0.2) }
        check(deadIsland.firstIndex(where: isStill) == 9, "Dead Island 2's black window: a still picture after 45 s (\(deadIsland))")
        check(deadIsland[0] == .none && deadIsland[1] == .suspect && deadIsland[8] == .suspect,
              "the first look starts the stretch, the next are a suspicion until 45 s")
        if case .still(let finding) = deadIsland[9] {
            check(finding.line == "in front over the whole screen, no GPU work for 45 s after 9.6 s of it, its processor 1 % of a core, "
                  + "the Mac 0.20 cores, its layer counts no frames", "said: \(finding.line)")
        }
        // On DXMT the same, the frame lines stopped.
        let dxmt = run { at in look(at, gpu: 9.6, last: 500, cpu: 2, mac: 100, frames: 3) }
        check(dxmt.contains(where: isStill), "DXMT's lines stopped too: a still picture")
        // On D3DMetal with a limit of Nightforge's the same: it logged frames up to the crash (LibraryModel hands their count in).
        let crashed = (0..<2).map { _ in "info:  [nightforge-d3dmetal] DeadIsland-Win64-Shipping: 58.0 FPS over 10 s, frames 17.2 ms on average, slowest 80 ms" }
        let counts = FramePacing.logged(in: crashed.joined(separator: "\n"), programs: ["DeadIsland-Win64-Shipping.exe"]).count
        let limited = run { at in look(at, gpu: 9.6, last: 500, cpu: 2, mac: 100, frames: counts) }
        check(counts == 2 && limited.firstIndex(where: isStill) == 9, "D3DMetal's lines stopped: a still picture after the same 45 s")
        check(!run(until: 120) { at in look(at, gpu: 9.6, last: 500, cpu: 2, mac: 100, frames: counts + Int(at / 10)) }.contains(where: isStill),
              "they go on: never")
        check(StillPicture.span == 45 && StillPicture.quietInput == 10, "the times the doc names (3.3a)")

        // False alarms.
        // Dying Light (13.12.2026): its picture on the shield's level, the game draws all along.
        let dyingLight = run { at in look(at, gpu: 4 + at * 0.4, last: 1000 + UInt64(at) * 1_000_000_000, cpu: at * 0.9, mac: 100 + at * 1.5) }
        check(dyingLight.allSatisfy { $0 == .none }, "Dying Light drawing: never even a suspicion")
        // A loading screen that draws nothing while the game reads its files: the processor works.
        let loading = run(until: 120) { at in look(at, gpu: 6, last: 700, cpu: 10 + at * 1.2, mac: 100 + at * 2) }
        check(!loading.contains(where: isStill), "a loading screen that doesn't draw, the processor busy: never")
        // Shaders translated for the game (MTLCompilerService), the game itself waiting: the Mac works.
        let shaders = run(until: 120) { at in look(at, gpu: 6, last: 700, cpu: 1 + at * 0.01, mac: 100 + at * 4) }
        check(!shaders.contains(where: isStill), "shaders being translated, the game waiting: never")
        // A video sequence: decoded and drawn by the game, a little GPU work every frame, the processor low.
        let video = run(until: 120) { at in look(at, gpu: 6 + at * 0.02, last: 800 + UInt64(at) * 1_000_000, cpu: 1 + at * 0.03, mac: 100 + at * 0.3) }
        check(video.allSatisfy { $0 == .none }, "a video: never")
        // A menu that draws little: 2 ms of GPU time a look is still work.
        let menu = run(until: 120) { at in look(at, gpu: 6 + at * 0.0004, last: 900 + UInt64(at), cpu: 1 + at * 0.01, mac: 100 + at * 0.2) }
        check(menu.allSatisfy { $0 == .none }, "a menu with little GPU work: never")
        // The frame lines go on (the layer counts frames): whatever else the signs say.
        let counted = run { at in look(at, gpu: 9.6, last: 500, cpu: 2, mac: 100, frames: 3 + Int(at / 10)) }
        check(!counted.contains(where: isStill), "a new frame line: never")
        // The player is at it.
        let playing = run(until: 120) { at in look(at, gpu: 9.6, last: 500, cpu: 2, mac: 100, idle: Double(Int(at) % 20)) }
        check(!playing.contains(where: isStill), "input every 20 s: never")
        // … but a black screen before a player who moves the mouse stands all the same (`stands`): no verdict while it runs, what it
        // says counts where the player quits it (LaunchHealth.quitEnd) and keeps the way from being confirmed.
        func stands(until: TimeInterval, _ make: (TimeInterval) -> StillPicture.Look) -> Bool {
            var watch = StillPicture()
            for at in stride(from: 0.0, through: until, by: 5) { _ = watch.look(make(at)) }
            return watch.stands
        }
        check(stands(until: 10) { at in look(at, gpu: 9.6, last: 500, cpu: 2, mac: 100, idle: 0) }, "no GPU work for 10 s, the mouse moving: it stands")
        check(!stands(until: 5) { at in look(at, gpu: 9.6, last: 500, cpu: 2, mac: 100, idle: 0) }, "5 s of it: not yet")
        check(stands(until: 40) { at in at <= 20 ? look(at, gpu: 9.6, last: 500, cpu: 2, mac: 100, idle: 0)
                : look(at, gpu: 9.6, last: 500, cpu: 2, mac: 100, handsOff: true) }, "the overlay opened over it, to quit: what was seen last holds")
        check(!stands(until: 60) { at in look(at, gpu: 9.6 + max(0, at - 30), last: 500 + UInt64(max(0, at - 30)), cpu: 2, mac: 100, idle: 0) },
              "it draws again: no more")
        check(!stands(until: 60) { at in look(at, gpu: 6, last: 700, cpu: 10 + at * 1.2, mac: 100 + at * 2, idle: 0) }
              && !stands(until: 60) { at in look(at, gpu: 6, last: 700, cpu: 1, mac: 100 + at * 4, idle: 0) }
              && !stands(until: 60) { at in look(at, gpu: 0.01, last: 700, cpu: 1, mac: 100, idle: 0) }
              && !stands(until: 60) { at in look(at, gpu: 9.6, last: 500, cpu: 2, mac: 100, onScreen: false) },
              "a busy processor, a busy Mac, a game that never drew, one not in front: never")
        // The overlay is open (the game stopped under it), the curtain up, a question: not the game's moment.
        check(!run { at in look(at, gpu: 9.6, last: 500, cpu: 2, mac: 100, handsOff: true) }.contains(where: isStill), "handsOff: never")
        check(!run { at in look(at, gpu: 9.6, last: 500, cpu: 2, mac: 100, onScreen: false) }.contains(where: isStill),
              "not in front, or not over the screen: never")
        // A break in the stretch starts it again.
        var broken = StillPicture()
        for at in stride(from: 0.0, through: 25, by: 5) { _ = broken.look(look(at, gpu: 9.6, last: 500, cpu: 2, mac: 100)) }
        _ = broken.look(look(30, gpu: 9.6, last: 500, cpu: 2, mac: 100, idle: 1))
        check(broken.look(look(35, gpu: 9.6, last: 500, cpu: 2, mac: 100)) == .none
              && broken.look(look(75, gpu: 9.6, last: 500, cpu: 2, mac: 100)) == .suspect
              && isStill(broken.look(look(80, gpu: 9.6, last: 500, cpu: 2, mac: 100))), "a key pressed: 45 s from the next quiet look")

        // No data: nothing counts.
        check(!run { at in look(at, gpu: nil, cpu: 2, mac: 100) }.contains { $0 != .none }, "no Metal device of the game's found: nothing")
        check(!run { at in look(at, gpu: 9.6, last: 500, cpu: nil, mac: 100) }.contains(where: isStill), "no processor time: nothing")
        check(!run { at in look(at, gpu: 9.6, last: 500, cpu: 2, mac: nil) }.contains(where: isStill), "no time for the Mac: nothing")
        check(!run { at in look(at, gpu: 0.05, last: 500, cpu: 2, mac: 100) }.contains { $0 != .none },
              "a device that hardly drew before: not the game's renderer, nothing")

        // What follows, and where.
        check(LaunchHealth.stillPictureCounts(onLadder: true, locked: false, macVersion: false), "a Windows game on its ladder: it counts")
        check(!LaunchHealth.stillPictureCounts(onLadder: true, locked: true, macVersion: false), "with an anti-cheat: a line in the log only")
        check(!LaunchHealth.stillPictureCounts(onLadder: true, locked: false, macVersion: true), "a Mac version: a line in the log only")
        check(!LaunchHealth.stillPictureCounts(onLadder: false, locked: false, macVersion: false), "a way of the player's: a line in the log only")
        check(LaunchHealth.pictureFailedLine("Dead Island 2", crash: "unreal: CrashContext.runtime-xml", still: nil, counts: true)
              == "Dead Island 2 left a crash report after its picture (unreal: CrashContext.runtime-xml)", "the crash's line")
        check(LaunchHealth.pictureFailedLine("Dead Island 2", crash: "unreal: CrashContext.runtime-xml", still: nil, counts: true,
                                             dump: "0xc000001d at 0x7ff8128fde0f, in macOS' own libraries")
              == "Dead Island 2 left a crash report after its picture (unreal: CrashContext.runtime-xml), its dump: 0xc000001d at 0x7ff8128fde0f, in macOS' own libraries",
              "the dump's summary in it")
        check(LaunchHealth.pictureFailedLine("Game", crash: nil, still: StillPicture.Finding(seconds: 30, gpuBefore: 2, gameCPU: 0, macCPU: 0.1,
                                                                                            framesCounted: true), counts: false)
              .hasSuffix(": nothing changes for its way (anti-cheat, Mac version or a way of the player's)"), "… and where it changes nothing")

        // The way: as after a crash report (Dead Island 2's ladder).
        let game = GameID.steam(934_700)
        let ways = [LaunchAttempt(graphics: .d3dmetal), LaunchAttempt(graphics: .dxmt, arguments: ["-dx11"]),
                    LaunchAttempt(graphics: .dxvk, arguments: ["-dx11"])]
        LaunchHealth.recordStart(game, ways)
        check(LaunchHealth.endedBriefly(game, ways, way: "d3dmetal", stillPicture: true) == .next(1), "not proven: the next start takes dxmt -dx11")
        LaunchHealth.confirm(game, ways)
        check(LaunchHealth.endedBriefly(game, ways, way: "dxmt -dx11", stillPicture: true) == .unconfirmed, "proven: its proof goes")
        check(LaunchHealth.endedBriefly(game, ways, way: "dxmt -dx11", locked: true, stillPicture: true) == .stays,
              "locked (anti-cheat): nothing moves – and the watch doesn't count it there anyway")

        // The lines for the log only, once each.
        var notes = SelfHealNotes(recoveries: 0)
        check(notes.lines(game: "Game", wineCrashed: false, recoveries: 0).isEmpty, "nothing said: no line")
        check(notes.lines(game: "Game", wineCrashed: true, recoveries: 1).count == 2, "Wine's unhandled exception and a GPU restart: a line each")
        check(notes.lines(game: "Game", wineCrashed: true, recoveries: 2).isEmpty, "… once")
        var unknown = SelfHealNotes(recoveries: nil)
        check(unknown.lines(game: "Game", wineCrashed: false, recoveries: 3).isEmpty, "no count before: no restart said")
    }

    static func main() {
        TestDefaults.useWorkFolder()
        crashSigns()
        macReports()
        gpuWork()
        still()
        print(failures == 0 ? "SelfHealTest: all good" : "SelfHealTest: \(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}
