import Foundation

/// Ending the evening with the pad: the Mac to sleep, Nightforge restarted or closed. Without it that takes the menu bar, ⌘Q
/// or the Dock. The rules; `PowerSheet` shows them, in the middle of the window (board docs/entwuerfe/powermenue, variant A,
/// the user's choice of 23.12.2026).
enum PowerMenu {
    enum Entry: Equatable, Hashable, Identifiable, CaseIterable {
        case sleepMac, restartNightforge, quitNightforge
        var id: Self { self }

        /// Whether the sheet asks first. Sleep acts at once (the user, 23.12.2026): a key wakes the Mac again and nothing is lost.
        var asks: Bool { self != .sleepMac }
    }

    /// One line of the sheet. One that can't be chosen now stays and says why, so the sheet looks the same every time.
    struct Row: Equatable, Identifiable {
        let entry: Entry
        var available = true
        var id: Entry { entry }
    }

    /// Not with a game on: the overlay ends those. A running download keeps the Mac awake on
    /// purpose (Downloads), so no sleep in the middle of it.
    static func rows(gameOn: Bool, downloading: Bool) -> [Row] {
        gameOn ? [] : Entry.allCases.map { Row(entry: $0, available: $0 != .sleepMac || !downloading) }
    }

    /// Where the pad and the arrow keys start: the first line that can be chosen.
    static func start(_ rows: [Row]) -> Entry? { rows.first(where: \.available)?.entry }

    /// `pmset sleepnow` needs no administrator (man pmset: only changing settings does).
    static let sleepCommand = URL(fileURLWithPath: "/usr/bin/pmset")
    static let sleepArguments = ["sleepnow"]

    static func sleepMac() throws {
        guard Bundle.main.bundleIdentifier != nil else { return }  // a test program never puts the Mac to sleep
        let process = Process()
        process.executableURL = sleepCommand
        process.environment = CleanEnvironment.inherited
        process.arguments = sleepArguments
        try process.run()
    }
}
