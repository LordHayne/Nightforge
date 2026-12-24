import AppKit

/// When a screen outside really shows a picture (Thomas, 24.12.2026: the opening shall come only once there is a clear
/// picture on the TV or monitor). The Mac doesn't learn it: for macOS the signal is out, while the TV and a receiver in
/// between still agree on it and show black for seconds.
///
/// What Nightforge can see is when a screen came, went, or got another signal. So it waits until none of that has happened
/// for a while, and how long that is it learns for each screen (TVSettings): how long the screen stayed away when it went
/// for a moment, and how long after one change the next one still came. The DENON-AVR with the TV behind it was gone for
/// 43 seconds that day, and HDR came on some ten seconds after its picture.
enum SteadyPlan {
    /// What was measured on one screen, the last `kept` of each, in seconds.
    struct Times: Equatable {
        /// How long it was away.
        var away: [Double] = []
        /// The longest pause between two changes in one go; 0 when nothing followed the first.
        var pauses: [Double] = []

        mutating func wasAway(_ seconds: Double) { away = Array((away + [seconds]).suffix(kept)) }
        /// The first change after a quiet time.
        mutating func began() { pauses = Array((pauses + [0]).suffix(kept)) }
        /// Another one in the same go.
        mutating func went(on pause: Double) {
            if pauses.isEmpty { began() }
            pauses[pauses.count - 1] = max(pauses[pauses.count - 1], pause)
        }
    }

    /// An old receiver that was replaced is forgotten after this many.
    static let kept = 5
    /// Changes this close belong together: the player waits once for all of them.
    static let inOneGo: TimeInterval = 20
    /// Back within this: the TV or receiver took its time. Later it was switched off.
    static let backWithin: TimeInterval = 120
    static let longest: TimeInterval = 20

    /// How long nothing may have changed before the picture counts as there. A TV takes longer than a monitor, and longest
    /// when it has just been connected (`came`): HDR followed within ten seconds then. One that stays away long takes long
    /// over its picture, too (nobody can measure that part, so a tenth of it is a guess).
    static func quiet(_ times: Times, tv: Bool, came: Bool) -> TimeInterval {
        let base: TimeInterval = tv ? (came ? 11 : 8) : (came ? 4 : 3)
        let pause = times.pauses.max() ?? 0
        return min(longest, max(base + (times.away.max() ?? 0) / 10, pause > 0 ? pause + 2 : 0))
    }

    /// How long a screen that went during a change may take to come back.
    static func returns(_ times: Times) -> TimeInterval { min(60, max(30, (times.away.max() ?? 0) + 10)) }

    /// One screen's changes, by the time the Mac was awake.
    struct Course: Equatable {
        var changed: TimeInterval?
        /// The last change was the screen's coming, not another signal on it.
        private(set) var came = false
        var gone: TimeInterval?
        /// How it was before the last change: Nightforge's own change of the picture is taken back when the signal stayed.
        private var before: TimeInterval?
        private var timesBefore: Times?

        /// The screen came, or its signal is another one.
        mutating func change(at now: TimeInterval, new: Bool = false, times: inout Times) {
            timesBefore = times
            came = new || gone != nil
            if let gone {
                if now - gone <= backWithin { times.wasAway(now - gone) }
                self.gone = nil
            } else if let changed, now - changed <= inOneGo {
                times.went(on: now - changed)
            } else {
                times.began()
            }
            before = changed
            changed = now
        }

        mutating func go(at now: TimeInterval, times: inout Times) {
            if let changed, now - changed <= inOneGo { times.went(on: now - changed) }
            gone = now
        }

        /// The change after `since` was none for the screen: it got the same signal all along.
        mutating func same(since: TimeInterval, times: inout Times) {
            guard let changed, changed >= since else { return }
            self.changed = before
            if let timesBefore { times = timesBefore }
        }

        /// The player sees the picture.
        mutating func seen() {
            changed = nil
            before = nil
        }

        /// Whether its picture may not be there yet. `asked`: since when somebody waits for it – a screen that went before that
        /// isn't coming back for them.
        func holds(at now: TimeInterval, asked: TimeInterval, times: Times, tv: Bool) -> Bool {
            if let gone { return gone >= asked && now - gone < returns(times) }
            return changed.map { now - $0 < quiet(times, tv: tv, came: came) } ?? false
        }
    }
}

/// SteadyPlan with the screens there are. It asks macOS for nothing but what NSScreen has anyway – never the display
/// driver, which holds up a game's picture.
@MainActor
enum ScreenSteady {
    /// What makes a new signal. Not where the screen stands, nor the brightness of its light at the moment.
    struct Shown: Equatable {
        var width: CGFloat, height: CGFloat
        var perSecond: Int
        var hdr: Bool
    }

    private struct Known {
        var key: String
        var tv: Bool
        var course = SteadyPlan.Course()
    }

    private static var shown: [CGDirectDisplayID: Shown]?
    private static var known: [CGDirectDisplayID: Known] = [:]
    private static var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    /// At every word of macOS that something about the screens changed (ScreenWatch), which can be hundreds in seconds: the
    /// work only when a signal did. What is there at the first look counts as there for long.
    static func look() {
        var state: [CGDirectDisplayID: Shown] = [:]
        for screen in NSScreen.screens where !GameDisplay.isBuiltIn(screen) {
            guard let id = GameDisplay.id(screen) else { continue }
            state[id] = Shown(width: screen.frame.width * screen.backingScaleFactor, height: screen.frame.height * screen.backingScaleFactor,
                              perSecond: screen.maximumFramesPerSecond, hdr: screen.maximumPotentialExtendedDynamicRangeColorComponentValue > 1)
        }
        guard state != shown else { return }
        let first = shown == nil, before = shown ?? [:]
        shown = state
        for screen in NSScreen.screens {
            guard let id = GameDisplay.id(screen), let look = state[id], look != before[id],
                  let key = GameDisplay.screenKey(id, name: screen.localizedName) else { continue }
            // Back under another number: the same screen by its key.
            if let old = known.first(where: { $0.key != id && $0.value.key == key }), state[old.key] == nil {
                known[id] = old.value
                known[old.key] = nil
            }
            if known[id]?.key != key { known[id] = Known(key: key, tv: GameDisplay.isTV(screen)) }
            if !first { note(id) { $0.change(at: now, new: before[id] == nil, times: &$1) } }
        }
        for id in before.keys where state[id] == nil { note(id) { $0.go(at: now, times: &$1) } }
    }

    private static func note(_ id: CGDirectDisplayID, _ step: (inout SteadyPlan.Course, inout SteadyPlan.Times) -> Void) {
        guard var screen = known[id] else { return }
        let before = TVSettings.times(screen.key)
        var times = before
        step(&screen.course, &times)
        known[id] = screen
        // A game that changes its screen's mode says nothing about the screen.
        if times != before, !GameDisplay.gameRuns { TVSettings.setTimes(times, for: screen.key) }
    }

    /// Whether the picture may not be there yet for who waits since `asked`: on `display`, or on a screen that went since.
    static func holds(_ display: CGDirectDisplayID?, asked: TimeInterval) -> Bool {
        known.contains { id, screen in
            guard id == display || screen.course.gone != nil else { return false }
            return screen.course.holds(at: now, asked: asked, times: TVSettings.times(screen.key), tv: screen.tv)
        }
    }

    /// How long a screen that went may take to come back.
    static func returns(_ key: String) -> TimeInterval { SteadyPlan.returns(TVSettings.times(key)) }

    /// TVPicture's own change left the signal as it was.
    static func sameSignal(_ display: CGDirectDisplayID, since: TimeInterval) { note(display) { $0.same(since: since, times: &$1) } }

    /// The player said they see it.
    static func seen(_ display: CGDirectDisplayID) { known[display]?.course.seen() }

    /// For the log: how long the screen has been quiet, and what it needs.
    static func line(_ display: CGDirectDisplayID?) -> String {
        guard let display, let screen = known[display], let changed = screen.course.changed else { return "" }
        return String(format: ", its last change %.0f s ago, it gets %.0f s", now - changed, SteadyPlan.quiet(TVSettings.times(screen.key), tv: screen.tv, came: screen.course.came))
    }
}
