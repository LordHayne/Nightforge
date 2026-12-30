import Foundation

/// How long a game was really played, for the stores where Nightforge counts the time itself (Epic, GOG, Battle.net) and for
/// "this time" after a session. Up to 0.4.0 it was the clock on the wall, end minus beginning: a night with the lid shut and
/// a game standing still under the overlay came out as eight hours of play (docs/STUDIE-SCHNELLFORTSETZEN.md, 3.5).
///
/// All of it is in the time the Mac was awake (`now`): it stands still while the Mac sleeps, and setting the clock doesn't
/// move it. It goes on when Nightforge starts anew and begins again with the Mac.
enum PlayTime {
    /// A time the overlay held the game (SIGSTOP); no end while it still does.
    struct Pause: Equatable {
        var from: TimeInterval
        var to: TimeInterval?
    }

    /// Seconds the Mac has been awake since it started.
    static var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    /// Seconds played from `start` to `end`, without the pauses in between. Of one that began before or still goes on, only
    /// what lies between them counts. Never less than none: marks from before the Mac's last start say nothing.
    static func played(from start: TimeInterval, to end: TimeInterval, pauses: [Pause]) -> TimeInterval {
        guard end > start else { return 0 }
        let held = pauses.reduce(0) { $0 + max(0, min($1.to ?? end, end) - max($1.from, start)) }
        return max(0, end - start - held)
    }

    /// The same in whole minutes, as the stores' play times are kept.
    static func minutes(from start: TimeInterval, to end: TimeInterval, pauses: [Pause]) -> Int {
        Int(played(from: start, to: end, pauses: pauses) / 60)
    }

    /// `pauses` with one that begins at `now`; one that still goes on goes on.
    static func pausing(_ pauses: [Pause], at now: TimeInterval) -> [Pause] {
        pauses.last.map { $0.to == nil } == true ? pauses : pauses + [Pause(from: now)]
    }

    /// `pauses` with the one that still goes on ended at `now`; nothing changes without one.
    static func resuming(_ pauses: [Pause], at now: TimeInterval) -> [Pause] {
        guard var last = pauses.last, last.to == nil else { return pauses }
        last.to = now
        return pauses.dropLast() + [last]
    }
}
