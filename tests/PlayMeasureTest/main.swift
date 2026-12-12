// Checks the measuring run behind gameTest.measurePlay (PlayMeasure, MacState): what a run's line says of the HUD's
// frames, the lead-in it leaves out, the Mac's state at its start and end, and that a game with a cheat protection
// gets nothing put into its process. Fixed lines only: nothing here reads this Mac's folders or log.
import Foundation

@main
struct PlayMeasureTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    /// HUD lines as Apple's HUD writes them: a second of frames, "first frame, graphics MB, process MB, interval, GPU, …".
    static func hudLines(seconds: Int, process: Int = 4242, interval: Double = 16.67, gpu: Double = 6.5,
                         graphics: (Int) -> Double = { _ in 1200 }, memory: (Int) -> Double = { _ in 4600 },
                         frame: (Int, Int) -> (Double, Double)? = { _, _ in nil }) -> [String] {
        let perSecond = Int((1000 / interval).rounded())
        return (0..<seconds).map { second in
            let frames = (0..<perSecond).map { index -> String in
                let one = frame(second, index) ?? (interval, gpu)
                return String(format: "%.2f,%.2f", one.0, one.1)
            }
            return "2026-12-08 20:10:\(String(format: "%02d", second % 60)).500 wine[\(process):1] metal-HUD: \(second * perSecond),"
                + String(format: "%.2f,%.2f,", graphics(second), memory(second)) + frames.joined(separator: ",")
        }
    }

    static func main() async {
        runs()
        lateFrames()
        tooShort()
        lines()
        outsideOnly()
        macState()
        switches()
        sources()
        if failures > 0 {
            print("\(failures) failure(s)")
            exit(1)
        }
        print("✓ PlayMeasure: run, lead-in, late frames, line, outside only, Mac state, switch, sources")
    }

    static func runs() {
        // 150 s at 60 FPS; the first minute is a menu at 30 FPS and doesn't count. Memory rises to its peak.
        let menu = hudLines(seconds: 60, interval: 33.33, gpu: 2)
        let play = hudLines(seconds: 90, graphics: { 1300 + Double($0 % 10) * 10 }, memory: { 4800 + Double($0) })
        let hud = GameTest.hudSample(in: (menu + play).joined(separator: "\n"))
        check(hud?.graphicsMemory.count == 150 && hud?.processMemory.count == 150, "the HUD's memory fields are kept: \(String(describing: hud?.graphicsMemory.count))")
        guard let hud, let run = PlayMeasure.run(hud, target: 1000.0 / 60) else { return check(false, "a run of 90 s after the lead-in") }
        check(run.seconds == 90 && run.frames > 5390, "the lead-in's slow frames are not counted: \(run)")
        check(run.average >= 59.9 && run.average <= 60.1, "average 60 FPS: \(run.average)")
        check(run.onePercentLow >= 59.9 && run.onePercentLow <= 60.1, "1 % low 60: \(run.onePercentLow)")
        check(run.lateShare == 0 && run.longest == 16.7, "no late frames, the longest 16.7 ms: \(run)")
        check(run.gpuTime == 6.5, "median GPU time: \(String(describing: run.gpuTime))")
        check(run.graphicsMemory == 1390 && run.processMemory == 4889, "the peak of both memories: \(String(describing: run.graphicsMemory)), \(String(describing: run.processMemory))")
        check(run.target == 16.67, "target interval: \(String(describing: run.target))")
        let withoutTarget = PlayMeasure.run(hud, target: nil)
        check(withoutTarget?.lateShare == nil && withoutTarget?.target == nil, "no limit and no refresh rate known: no share of late frames")
        check(PlayMeasure.targetInterval(.init(frameLimit: 60, refreshRate: 120, metalFX: false)).map { abs($0 - 16.6667) < 0.001 } == true, "the limit's interval")
        check(PlayMeasure.targetInterval(.init(frameLimit: 0, refreshRate: 120, metalFX: false)).map { abs($0 - 8.3333) < 0.001 } == true, "no limit: the screen's")
        check(PlayMeasure.targetInterval(nil) == nil, "nothing held, no target")
    }

    static func lateFrames() {
        // 40 s at 60 FPS with 12 frames of 50 ms and one of 400 ms after a 60 s lead-in.
        let lines = hudLines(seconds: 100, frame: { second, index in
            if second == 80, index == 3 { return (400, 9) }
            if second >= 70, second < 72, index % 10 == 0 { return (50, 12) }
            return nil
        })
        let hud = GameTest.hudSample(in: lines.joined(separator: "\n"))!
        let run = PlayMeasure.run(hud, target: 1000.0 / 60)!
        // second 70 and 71: indexes 0,10,…,50 = 6 each = 12 frames at 50 ms, one at 400 ms.
        check(run.longest == 400, "the longest frame: \(run.longest)")
        let expected = (Double(13) * 100 / Double(run.frames) * 10).rounded() / 10
        check(run.lateShare == expected && expected > 0.3 && expected < 0.7, "13 late frames in \(run.frames): \(String(describing: run.lateShare)) vs \(expected)")
        check(run.onePercentLow > 50, "13 slow frames in 2400 are not the slowest percent: \(run.onePercentLow)")
        // 120 Hz limit-free: the HUD's 16.67 over a target of 8.33 is not late (the HUD rounds to two decimals).
        let at120 = PlayMeasure.run(GameTest.hudSample(in: hudLines(seconds: 100, interval: 8.33).joined(separator: "\n"))!, target: 1000.0 / 120)!
        check(at120.lateShare == 0, "the HUD's rounding is no late frame: \(String(describing: at120.lateShare))")
        let stutter = PlayMeasure.run(GameTest.hudSample(in: hudLines(seconds: 100, frame: { _, index in index % 2 == 0 ? (8.33, 4) : (25, 4) }).joined(separator: "\n"))!,
                                      target: 1000.0 / 120)!
        check(stutter.lateShare ?? 0 > 40, "frames of 25 ms against 8.33 are late: \(String(describing: stutter.lateShare))")
    }

    static func tooShort() {
        let hud = GameTest.hudSample(in: hudLines(seconds: 80).joined(separator: "\n"))!
        check(PlayMeasure.run(hud, target: 16.67) == nil, "20 s after the lead-in are no run")
        let hudLong = GameTest.hudSample(in: hudLines(seconds: 95).joined(separator: "\n"))!
        check(PlayMeasure.run(hudLong, target: 16.67) != nil, "35 s are")
        check(PlayMeasure.run(GameTest.HUDSample(intervals: [], gpuTimes: []), target: nil) == nil, "no frames, no run")
    }

    static func lines() {
        let at = Date(timeIntervalSince1970: 1_796_760_629)  // 2026-12-08T20:10:29Z
        let hud = GameTest.hudSample(in: hudLines(seconds: 100, graphics: { _ in 1474.2 }, memory: { _ in 5219.4 }).joined(separator: "\n"))!
        let held = GameTest.Held(frameLimit: 60, refreshRate: 120, metalFX: false)
        let run = PlayMeasure.run(hud, target: PlayMeasure.targetInterval(held))
        let start = MacState(thermal: "nominal", lowPower: false, onBattery: false, adapterWatts: 96, energyMode: 0, pressure: 1)
        let end = MacState(thermal: "fair", lowPower: false, onBattery: false, adapterWatts: 96, energyMode: nil, pressure: 1)
        let line = PlayMeasure.line(game: "Example: Game", at: at, conditions: .init(way: "dxmt", nightforge: "0.3.5", engine: ["winecx@4.7.3", "graphics@11.18-dxmt0.80-17"], held: held),
                                    run: run, outside: nil, handsOff: false, start: start, end: end)
        let expected = "Play measure of Example: Game: 2026-12-08T20:10:29Z, way dxmt, nightforge 0.3.5, engine winecx@4.7.3+graphics@11.18-dxmt0.80-17, "
            + "limit 60 FPS, refresh 120 Hz, MetalFX off, frames 2401 over 40 s after 60 s lead-in, avg 60.0, low1 60.0, target 16.67 ms, late 0.0 %, "
            + "longest 16.7 ms, gpu 6.5 ms, gfx 1474 MB, proc 5219 MB, thermal nominal/fair, lowpower off/off, power mains/mains, adapter 96 W/96 W, "
            + "mode automatic, pressure normal/normal"
        check(line == expected, "the line:\n\(line)\n\(expected)")
        check(!line.contains("/Users") && !line.contains("steam.") && !line.contains("@home"), "no path and no ID in the line")
        let none = PlayMeasure.line(game: "G", at: at, conditions: .init(way: nil, nightforge: "0.3.5", engine: nil, held: nil), run: nil, outside: nil,
                                    handsOff: false, start: nil, end: nil)
        check(none == "Play measure of G: 2026-12-08T20:10:29Z, nightforge 0.3.5, no frames", "what isn't known is left out: \(none)")
        let commas = PlayMeasure.line(game: "G", at: at, conditions: .init(way: "d3dmetal -a,b", nightforge: "1", engine: nil, held: nil), run: nil, outside: nil,
                                      handsOff: false, start: nil, end: nil)
        check(commas.contains("way d3dmetal -a;b"), "a comma in the way would break the line's fields")
        let onlyEnd = MacState.fields(start: nil, end: end)
        check(onlyEnd.contains("thermal ?/fair") && !onlyEnd.contains { $0.hasPrefix("mode") }, "a start not seen: ?: \(onlyEnd)")
    }

    static func outsideOnly() {
        let ps = """
          12.5 204800 /Applications/Foo/wine64-preloader C:\\Games\\Guarded\\Guarded.exe -arg
           3.0   10240 /Applications/Foo/wineserver
         101,5  1048576 Z:\\games\\guarded\\GUARDED.EXE
           0.0    2048 /usr/bin/ps
        """
        let found = PlayMeasure.outside(ps: ps, programs: ["Guarded.exe"])
        check(found?.cpu == 114 && found?.megabytes == 1224, "ps: the game's programs add up, the server doesn't: \(String(describing: found))")
        check(PlayMeasure.outside(ps: ps, programs: ["Other.exe"]) == nil, "no such program: nothing")
        check(PlayMeasure.outside(ps: ps, programs: ["a.e"]) == nil, "a name of under four letters would match anything: ignored")
        var outside = PlayMeasure.Outside()
        outside.add(cpu: 100, memory: 1000)
        outside.add(cpu: 200, memory: 1500)
        outside.add(cpu: 150, memory: 1400)
        check(outside.cpuAverage == 150 && outside.cpuPeak == 200 && outside.memoryPeak == 1500, "mean and peaks: \(outside)")
        let at = Date(timeIntervalSince1970: 1_796_760_629)
        let start = MacState(thermal: "nominal", lowPower: false, onBattery: false, adapterWatts: 70, energyMode: 2, pressure: 1)
        let line = PlayMeasure.line(game: "Guarded", at: at, conditions: .init(way: "dxmt", nightforge: "0.3.5", engine: nil, held: nil),
                                    run: nil, outside: outside, handsOff: true, start: start, end: start)
        check(line.contains("outside only, ps samples 3, cpu avg 150 %, cpu peak 200 %, rss peak 1500 MB") && !line.contains("avg 60") && !line.contains("frames")
              && line.contains("mode high-power"), "a game with a cheat protection: numbers from ps, no frames: \(line)")
        // Even with HUD lines in the log, such a line holds no frames (nothing is read for it).
        check(!line.contains("gpu "), "no GPU time from outside")
    }

    static func macState() {
        let pmset = """
        System-wide power settings:
        Currently in use:
         standby              1
         powermode            2
         hibernatemode        3
        """
        check(MacState.energyMode(fromPmset: pmset) == 2, "pmset -g: powermode 2")
        let custom = """
        System-wide power settings:
         powermode            1
        Currently in use:
         powermode            0
        """
        check(MacState.energyMode(fromPmset: custom) == 0, "the block in use counts")
        check(MacState.energyMode(fromPmset: "Currently in use:\n standby 1\n") == nil, "no powermode there: nil (a Mac without the setting)")
        check(MacState.energyMode(fromPmset: " powermode 1\n") == 1, "no blocks: the first")
        check(MacState.energyMode(fromPmset: "") == nil, "empty")
        check(MacState.energyModeName(0) == "automatic" && MacState.energyModeName(1) == "low-power" && MacState.energyModeName(2) == "high-power", "mode names")
        check(MacState.pressureName(1) == "normal" && MacState.pressureName(2) == "warning" && MacState.pressureName(4) == "critical", "pressure names")
        check(MacState.thermalName(.nominal) == "nominal" && MacState.thermalName(.serious) == "serious", "thermal names")
    }

    static func switches() {
        let defaults = TestDefaults.suite("measure")
        defaults.set(true, forKey: GameTest.measurePlayKey)
        check(GameTest.logsFrames(active: false, defaults: defaults), "the switch: a start by Play logs the HUD")
        check(!GameTest.logsFrames(active: false, defaults: defaults, handsOff: true), "a game with a cheat protection: no HUD variables even with the switch")
        check(!GameTest.logsFrames(active: true, defaults: defaults, handsOff: true), "nor in a game test")
        let off = TestDefaults.suite("measure-off")
        check(!GameTest.logsFrames(active: false, defaults: off) && !GameTest.logsFrames(active: false, defaults: off, handsOff: true), "without the switch nothing logs")
    }

    /// The calls sit where the switch is asked, and a release has empty ones.
    static func sources() {
        let model = (try? String(contentsOfFile: "Sources/Nightforge/LibraryModel.swift", encoding: .utf8)) ?? ""
        check(model.contains("Engine.setFrameLog(GameTest.logsFrames(handsOff: handsOff))"), "LibraryModel hands the cheat protection to the HUD's switch")
        check(model.contains("if GameTest.measuresPlay() { Task { await PlayMeasureNote.ended(game: game.name) } }"), "the run ends only under the switch")
        check(model.range(of: #"if GameTest.measuresPlay\(\), !GameTest.active \{[^}]*PlayMeasureNote.began"#, options: .regularExpression) != nil,
              "the run begins only under the switch")
        let note = (try? String(contentsOfFile: "Sources/Nightforge/PlayMeasureNote.swift", encoding: .utf8)) ?? ""
        check(note.contains("#if NIGHTFORGE_RELEASE\nenum PlayMeasureNote {\n    static func began(game: String, programs: Set<String>, handsOff: Bool, way: String?) async {}"),
              "a release build has the empty calls")
    }
}
