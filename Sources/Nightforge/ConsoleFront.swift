import Foundation

/// Console mode's front, against an app that pushes itself forward: System Settings, open on the TV since the player had
/// looked for its picture there, came to the front again each time God of War got it, thirteen times in ten seconds; the
/// game fell out of its full screen, and after it the pad reached nothing (Thomas at the TV, 24.12.2026).
///
/// Such an app is hidden, as ⌘H does it: it runs on, and a click in the Dock brings it back. Never one the player went to
/// with the mouse or ⌘-Tab, never one that has just been opened, a game, a launcher (it may hold a question the game waits
/// for), a browser or a program of macOS's own.
struct ConsoleFront {
    /// How long a coming forward counts, and how often one is let pass: once may be macOS handing the front on.
    static let remembers: TimeInterval = 15
    static let letsPass = 1
    /// An app younger than this was opened for something.
    static let settledAfter: TimeInterval = 30

    private var came: [Int32: [TimeInterval]] = [:]

    /// `pid` came to the front at `now` (uptime). True when it has done so too often without the player.
    mutating func pushes(_ pid: Int32, at now: TimeInterval, playerActed: Bool) -> Bool {
        guard !playerActed else {
            came[pid] = nil
            return false
        }
        let times = (came[pid] ?? []).filter { now - $0 < Self.remembers } + [now]
        came[pid] = times
        return times.count > Self.letsPass
    }

    /// Whether this app may be hidden at all. `age`: how long it has run, nil when macOS doesn't say.
    static func mayHide(consoleMode: Bool, ordinaryApp: Bool, game: Bool, launcher: Bool, browser: Bool, signingIn: Bool, age: TimeInterval?) -> Bool {
        consoleMode && ordinaryApp && !game && !launcher && !browser && !signingIn && (age ?? 0) > settledAfter
    }
}
