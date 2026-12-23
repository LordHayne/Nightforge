import AppKit

/// What the Mac offers a game right now, for the automatic choices of "Sharp & smooth": whether
/// the screen the game opens on has Retina pixels (MetalFX has something to upscale to) and whether
/// Low Power Mode holds CPU and GPU back. Taken on the main thread (`refresh`) before a start or
/// when the options show, and read from anywhere afterwards, like Prefs.
/// The chip itself is left to FramePacing: what a game holds on this Mac says more than a GPU tier.
enum Hardware {
    struct State: Equatable {
        var retina = true
        var lowPower = false
        /// Energy mode "High Power" (pmset, read once per start – `setHighPower`): a game holds more then.
        var highPower = false
    }

    private static let lock = NSLock()
    private static var state = State()

    static var current: State { lock.withLock { state } }

    @MainActor static func refresh() {
        set(State(retina: (GameDisplay.screen?.backingScaleFactor ?? 2) >= 2,
                  lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled, highPower: current.highPower))
    }

    /// pmset's energy mode (2 = high power), nil where it doesn't say or the call fails (then: normal mode). FramePacing
    /// reads `pmset -g` once per game start and as a game's options open, also in a release build (PlayMeasureNote's switch has nothing to do with it);
    /// nothing is kept but the context's High Power flag. Off the main thread: it runs a program.
    static func readEnergyMode() -> Int? {
        let result = Subprocess.run("/usr/bin/pmset", ["-g"], capture: true, timeout: 2)
        guard result.launched, !result.timedOut else { return nil }
        return MacState.energyMode(fromPmset: result.text)
    }

    /// The energy mode a start just read (MacState.energyMode: 2 = high power).
    static func setHighPower(_ on: Bool) {
        lock.withLock { state.highPower = on }
    }

    /// For refresh and tests.
    static func set(_ new: State) {
        lock.withLock { state = new }
    }
}
