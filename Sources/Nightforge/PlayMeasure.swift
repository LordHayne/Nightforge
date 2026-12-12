import Foundation

/// The measuring run behind the hidden switch `gameTest.measurePlay` (docs/recherche/leistung-audit-2026-12.md, 3.9):
/// one line a run in wine.log that says what the Metal HUD's frames came to and under which conditions, so two
/// runs that differ in one thing can be put side by side (scripts/messlauf-vergleich.py). Rules and arithmetic only,
/// no reading of the Mac (MacState, PlayMeasureNote), and nothing of it in a release build: the line is written
/// only where `GameTest.measuresPlay` says yes, which a release never does.
///
/// The HUD's line gives, per second, "<first frame>,<graphics memory>,<process memory>" and a present interval
/// and a GPU time for each frame (GameTest.HUDSample). What it does not give: whether the game is presented
/// directly or composited, whether Game Mode is on, the GPU's clock or load, the temperature. Those are left out.
enum PlayMeasure {
    /// Seconds from the first frame that are not counted: menus, loading, the shaders of the first minute.
    static let leadIn = 60.0
    /// Fewer seconds than this after the lead-in are no run.
    static let leastSeconds = 30.0
    /// A frame counts as late over twice the interval it was meant to take, plus the HUD's rounding (two decimals).
    static let lateFactor = 2.02

    /// What the frames after the lead-in come to.
    struct Run: Equatable {
        var frames: Int
        var seconds: Double
        var average: Double
        /// The rate at the 99th percentile of the frame times.
        var onePercentLow: Double
        /// The interval a frame was meant to take in milliseconds (the limit's, else the screen's), and the
        /// share of frames over twice that, in percent; nil where neither the limit nor the refresh rate is known.
        var target: Double?
        var lateShare: Double?
        var longest: Double
        /// The median GPU time of a frame in milliseconds, nil where the HUD gave none.
        var gpuTime: Double?
        /// The highest value of the whole session in megabytes (the lead-in included: the peak is the point).
        var graphicsMemory: Double?
        var processMemory: Double?
    }

    private static func tenth(_ value: Double) -> Double { (value * 10).rounded() / 10 }

    /// The interval a frame is meant to take: the limit's where there is one, else the screen's.
    static func targetInterval(_ held: GameTest.Held?) -> Double? {
        guard let held else { return nil }
        let rate = held.frameLimit > 0 ? held.frameLimit : held.refreshRate
        return rate > 0 ? 1000 / Double(rate) : nil
    }

    /// The run from a game's HUD frames; nil for fewer than `leastSeconds` after `leadIn`.
    static func run(_ hud: GameTest.HUDSample, target: Double?, leadIn: Double = leadIn, least: Double = leastSeconds) -> Run? {
        var pairs: [(interval: Double, gpu: Double)] = []
        var elapsed = 0.0
        for (index, interval) in hud.intervals.enumerated() where interval > 0 {
            elapsed += interval
            guard elapsed > leadIn * 1000 else { continue }
            pairs.append((interval, index < hud.gpuTimes.count ? hud.gpuTimes[index] : 0))
        }
        let total = pairs.map(\.interval).reduce(0, +)
        guard pairs.count >= 2, total >= least * 1000 else { return nil }
        let sorted = pairs.map(\.interval).sorted()
        let gpu = pairs.map(\.gpu).filter { $0 > 0 }.sorted()
        var run = Run(frames: pairs.count, seconds: (total / 1000).rounded(),
                      average: tenth(Double(pairs.count) * 1000 / total),
                      onePercentLow: tenth(1000 / sorted[max(0, Int((Double(sorted.count) * 0.99).rounded(.up)) - 1)]),
                      target: nil, lateShare: nil, longest: tenth(sorted[sorted.count - 1]),
                      gpuTime: gpu.isEmpty ? nil : tenth(gpu[(gpu.count - 1) / 2]),
                      graphicsMemory: hud.graphicsMemory.max().map { $0.rounded() },
                      processMemory: hud.processMemory.max().map { $0.rounded() })
        if let target, target > 0 {
            run.target = (target * 100).rounded() / 100
            run.lateShare = tenth(Double(sorted.filter { $0 > target * lateFactor }.count) * 100 / Double(sorted.count))
        }
        return run
    }

    // MARK: - What a game with a cheat protection gets

    /// What `ps` says of a game's programs, from outside only: nothing is put into the process (not even the
    /// HUD's variables, `GameTest.logsFrames(handsOff:)`). CPU in percent of one core, resident memory in megabytes.
    struct Outside: Equatable {
        var samples = 0
        var cpuSum = 0.0
        var cpuPeak = 0.0
        var memoryPeak = 0.0

        mutating func add(cpu: Double, memory: Double) {
            samples += 1
            cpuSum += cpu
            cpuPeak = max(cpuPeak, cpu)
            memoryPeak = max(memoryPeak, memory)
        }

        var cpuAverage: Double { samples > 0 ? cpuSum / Double(samples) : 0 }
    }

    /// The CPU and the resident memory of the game's programs in one `ps -axo pcpu=,rss=,command=`: the lines whose
    /// command names one of `programs` (executable names, "Game.exe"). Nil where none of them runs.
    static func outside(ps: String, programs: Set<String>) -> (cpu: Double, megabytes: Double)? {
        let names = Set(programs.map { $0.lowercased() }.filter { $0.count >= 4 })
        var cpu = 0.0, kilobytes = 0.0, found = false
        for line in ps.split(separator: "\n") {
            let fields = line.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
            guard fields.count == 3, let usage = Double(fields[0].replacingOccurrences(of: ",", with: ".")), let resident = Double(fields[1])
            else { continue }
            let command = fields[2].lowercased()
            guard names.contains(where: { command.contains($0) }) else { continue }
            cpu += usage
            kilobytes += resident
            found = true
        }
        return found ? (cpu, kilobytes / 1024) : nil
    }

    // MARK: - The line

    /// What a run is written down with besides its frames.
    struct Conditions: Equatable {
        var way: String?
        var nightforge: String
        var engine: [String]?
        var held: GameTest.Held?
    }

    private static func number(_ value: Double, digits: Int = 1) -> String {
        String(format: "%.\(digits)f", value)
    }

    /// "Play measure of <game>: 2026-12-08T20:10:29Z, way dxmt, nightforge 0.3.5, engine winecx@4.7.3+graphics@11.18, limit 60 FPS,
    /// refresh 120 Hz, MetalFX off, frames 2074 over 45 s after 60 s lead-in, avg 58.9, low1 44.2, target 16.67 ms, late 0.5 %,
    /// longest 117.0 ms, gpu 6.4 ms, gfx 1474 MB, proc 5219 MB, thermal nominal/fair, lowpower off/off, power mains/mains,
    /// adapter 96 W/96 W, mode automatic, pressure normal/normal".
    /// Where a pair stands (a/b) the first is the Mac's state at the start, the second at the end; "?" where it wasn't read.
    /// A game with a cheat protection has "outside only" and `ps`'s numbers in place of the frames. Where the frames
    /// were too few, "no frames" says it. Whatever isn't known is left out, never written as zero.
    static func line(game: String, at: Date, conditions: Conditions, run: Run?, outside: Outside?, handsOff: Bool,
                     start: MacState?, end: MacState?) -> String {
        var parts = [ISO8601DateFormatter().string(from: at)]
        if let way = conditions.way { parts.append("way " + way.replacingOccurrences(of: ",", with: ";")) }
        parts.append("nightforge \(conditions.nightforge)")
        if let engine = conditions.engine, !engine.isEmpty { parts.append("engine " + engine.joined(separator: "+")) }
        if let held = conditions.held {
            parts.append(held.frameLimit > 0 ? "limit \(held.frameLimit) FPS" : "limit none")
            parts.append("refresh \(held.refreshRate) Hz")
            parts.append("MetalFX \(held.metalFX ? "on" : "off")")
            if let throttled = held.throttled { parts.append("throttled \(throttled)") }
        }
        if handsOff {
            parts.append("outside only")
            if let outside, outside.samples > 0 {
                parts.append("ps samples \(outside.samples)")
                parts.append("cpu avg \(number(outside.cpuAverage, digits: 0)) %")
                parts.append("cpu peak \(number(outside.cpuPeak, digits: 0)) %")
                parts.append("rss peak \(number(outside.memoryPeak, digits: 0)) MB")
            }
        } else if let run {
            parts.append("frames \(run.frames) over \(Int(run.seconds)) s after \(Int(leadIn)) s lead-in")
            parts.append("avg \(number(run.average))")
            parts.append("low1 \(number(run.onePercentLow))")
            if let target = run.target, let late = run.lateShare {
                parts.append("target \(number(target, digits: 2)) ms")
                parts.append("late \(number(late)) %")
            }
            parts.append("longest \(number(run.longest)) ms")
            if let gpu = run.gpuTime { parts.append("gpu \(number(gpu)) ms") }
            if let memory = run.graphicsMemory { parts.append("gfx \(Int(memory)) MB") }
            if let memory = run.processMemory { parts.append("proc \(Int(memory)) MB") }
        } else {
            parts.append("no frames")
        }
        parts += MacState.fields(start: start, end: end)
        return "Play measure of \(game): " + parts.joined(separator: ", ")
    }
}

/// The Mac around a run, read at its start and its end (MacStateReader): what makes two runs differ without the
/// game or the engine doing so.
struct MacState: Equatable {
    /// "nominal", "fair", "serious", "critical" (ProcessInfo.thermalState).
    var thermal: String
    var lowPower: Bool
    var onBattery: Bool
    /// What the power adapter offers; nil on battery or where macOS doesn't say.
    var adapterWatts: Int?
    /// pmset's `powermode`: 0 automatic, 1 low power, 2 high power. Read once at the start (it takes a program);
    /// nil at the end and where the Mac has no such setting.
    var energyMode: Int?
    /// kern.memorystatus_vm_pressure_level: 1 normal, 2 warning, 4 critical.
    var pressure: Int?

    static func energyModeName(_ mode: Int) -> String {
        switch mode {
        case 0: return "automatic"
        case 1: return "low-power"
        case 2: return "high-power"
        default: return "mode\(mode)"
        }
    }

    static func pressureName(_ level: Int) -> String {
        switch level {
        case 1: return "normal"
        case 2: return "warning"
        case 4: return "critical"
        default: return "level\(level)"
        }
    }

    /// The `powermode` in `pmset -g`'s answer – the block "Currently in use:" where there is one, else the first.
    /// "  powermode            2" is 2.
    static func energyMode(fromPmset text: String) -> Int? {
        var first: Int?
        var inUse = false, sawInUse = false
        for line in text.split(separator: "\n") {
            let words = line.split(separator: " ", omittingEmptySubsequences: true)
            if line.hasPrefix("Currently in use") { inUse = true; sawInUse = true; continue }
            guard words.count == 2, words[0] == "powermode", let mode = Int(words[1]) else { continue }
            if inUse { return mode }
            if first == nil { first = mode }
        }
        return sawInUse ? nil : first
    }

    /// The fields a line carries, in the line's words: pairs of start and end.
    static func fields(start: MacState?, end: MacState?) -> [String] {
        func pair(_ a: String?, _ b: String?) -> String? {
            a == nil && b == nil ? nil : "\(a ?? "?")/\(b ?? "?")"
        }
        func onOff(_ value: Bool?) -> String? { value.map { $0 ? "on" : "off" } }
        func power(_ state: MacState?) -> String? { state.map { $0.onBattery ? "battery" : "mains" } }
        func watts(_ state: MacState?) -> String? { state?.adapterWatts.map { "\($0) W" } }
        var fields: [String] = []
        if let thermal = pair(start?.thermal, end?.thermal) { fields.append("thermal " + thermal) }
        if let low = pair(onOff(start?.lowPower), onOff(end?.lowPower)) { fields.append("lowpower " + low) }
        if let source = pair(power(start), power(end)) { fields.append("power " + source) }
        if let adapter = pair(watts(start), watts(end)) { fields.append("adapter " + adapter) }
        if let mode = start?.energyMode { fields.append("mode " + energyModeName(mode)) }
        if let level = pair(start?.pressure.map(pressureName), end?.pressure.map(pressureName)) { fields.append("pressure " + level) }
        return fields
    }
}
