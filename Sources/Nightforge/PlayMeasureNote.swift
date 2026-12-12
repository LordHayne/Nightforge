import Foundation

/// Reading the Mac and writing the measuring run's line (PlayMeasure) – behind the hidden switch
/// `gameTest.measurePlay` only: LibraryModel calls it where `GameTest.measuresPlay()` says yes, which a release build
/// never does (docs/recherche/leistung-audit-2026-12.md, 3.9). Nothing here runs without the switch: no timer, no `pmset`.
///
/// A start by Play begins a run (`began`): the Mac's state is read, `pmset -g` once for the energy mode. When the game's
/// processes are gone (`ended`) the HUD's frames since the start are read from wine.log, the state is read again
/// (without `pmset`) and one line goes into the log. A game with an anti-cheat or a cheat protection of its own gets
/// no HUD (`GameTest.logsFrames(handsOff:)`) and nothing in its process: its line holds what `ps` said of its programs
/// every 30 s and the Mac's state.
/// A release build has only the two empty calls below: no reading of the Mac, no `pmset`, no `ps`, no timer
/// (tests/test_release_switches.py looks for that).
#if NIGHTFORGE_RELEASE
enum PlayMeasureNote {
    static func began(game: String, programs: Set<String>, handsOff: Bool, way: String?) async {}
    static func ended(game: String) async {}
}
#else
enum PlayMeasureNote {
    private struct Open: Sendable {
        var mark: UInt64
        var start: MacState
        var held: GameTest.Held?
        var way: String?
        var handsOff: Bool
        var outside = PlayMeasure.Outside()
        var sampler: Task<Void, Never>?
    }

    private static let runs = LockedValue([String: Open]())
    /// How often `ps` is asked for a game with a cheat protection, and for how long at most.
    static let psEvery: UInt64 = 30
    static let psLimit = 1440

    /// A run begins: the state, the place in the log, what the start was held to (its line stands just before).
    static func began(game: String, programs: Set<String>, handsOff: Bool, way: String?) async {
        let mark = GameLog.mark()
        let (start, held) = await Engine.offMain { () -> (MacState, GameTest.Held?) in
            (MacState.read(withEnergyMode: true), GameTest.held(of: game, in: GameLog.text(since: mark > 65_536 ? mark - 65_536 : 0)))
        }
        var run = Open(mark: mark, start: start, held: held, way: way, handsOff: handsOff)
        if handsOff { run.sampler = sampler(game: game, programs: programs) }
        runs.withLock { current in
            current[game]?.sampler?.cancel()
            current[game] = run
        }
    }

    /// `ps` for a game that gets nothing of ours: its programs' CPU and memory, from outside.
    private static func sampler(game: String, programs: Set<String>) -> Task<Void, Never> {
        Task.detached(priority: .utility) {
            var seen = false, missed = 0
            for round in 0..<psLimit {
                if Task.isCancelled { return }
                if let text = ProcessList.listing("pcpu=,rss=,command=").freshValue, let found = PlayMeasure.outside(ps: text, programs: programs) {
                    seen = true
                    missed = 0
                    runs.withLock { $0[game]?.outside.add(cpu: found.cpu, memory: found.megabytes) }
                } else if seen {
                    missed += 1
                    if missed >= 3 { return }  // the game is gone
                } else if round >= 40 {
                    return  // twenty minutes and it never came up
                }
                try? await Task.sleep(nanoseconds: psEvery * 1_000_000_000)
            }
        }
    }

    /// The run ends with the game: its line goes into the log. Nothing where no run began here (Nightforge was
    /// started again while the game ran).
    static func ended(game: String) async {
        guard let run = runs.withLock({ $0.removeValue(forKey: game) }) else { return }
        run.sampler?.cancel()
        let version = Updater.currentVersion
        let engine = EngineRollback.shared.history().current?.parts
        let text = await Engine.offMain {
            let end = MacState.read(withEnergyMode: false)
            var measured: PlayMeasure.Run?
            if !run.handsOff, let hud = GameTest.hudSample(in: GameLog.text(since: run.mark)) {
                measured = PlayMeasure.run(hud, target: PlayMeasure.targetInterval(run.held))
            }
            return PlayMeasure.line(game: game, at: Date(), conditions: .init(way: run.way, nightforge: version, engine: engine, held: run.held),
                                    run: measured, outside: run.outside, handsOff: run.handsOff, start: run.start, end: end)
        }
        GameLog.note(text)
    }
}

extension MacState {
    /// The Mac now. `withEnergyMode`: `pmset -g` for the energy mode (the one program it runs, once, at a run's start –
    /// macOS has no public call for it).
    static func read(withEnergyMode: Bool) -> MacState {
        let power = PowerSource.reading().source
        var state = MacState(thermal: thermalName(ProcessInfo.processInfo.thermalState),
                             lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
                             onBattery: power.onBattery, adapterWatts: power.adapterWatts, energyMode: nil, pressure: pressureLevel())
        if withEnergyMode {
            let result = Subprocess.run("/usr/bin/pmset", ["-g"], capture: true, timeout: 4)
            if result.launched, !result.timedOut { state.energyMode = energyMode(fromPmset: result.text) }
        }
        return state
    }

    static func thermalName(_ state: ProcessInfo.ThermalState) -> String {
        switch state {
        case .nominal: return "nominal"
        case .fair: return "fair"
        case .serious: return "serious"
        case .critical: return "critical"
        @unknown default: return "unknown"
        }
    }

    /// kern.memorystatus_vm_pressure_level, nil where the Mac doesn't answer.
    static func pressureLevel() -> Int? {
        var level: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0 else { return nil }
        return Int(level)
    }
}
#endif
