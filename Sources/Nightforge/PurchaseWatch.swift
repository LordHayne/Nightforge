import AppKit

/// A game bought in the browser belongs in the library at once, whichever store it came from (the user, 23.12.2026: God of
/// War Ragnarök, bought at Steam, didn't show).
///
/// Steam writes what the account owns into its own files a moment after the purchase: they're looked at while Nightforge
/// is in front, dates only. Epic and GOG tell nobody, so they're asked: at each return from a browser and twice more
/// shortly after, since a purchase takes a moment to arrive, and every few minutes while the player is there (bought on
/// the phone, say). Never while a game runs or starts.
enum PurchaseWatch {
    /// Seconds after coming back from a browser at which Epic and GOG are asked.
    static let asksAfter: [TimeInterval] = [0, 15, 45]
    /// Otherwise they're asked again after this long.
    static let usual: TimeInterval = 5 * 60
    /// And never sooner than this after the last time, however often the player switches.
    static let atLeast: TimeInterval = 10

    static func askDue(lastAsked: Date, returned: Date, fromBrowser: Bool, now: Date) -> Bool {
        let since = now.timeIntervalSince(lastAsked)
        if since >= usual { return true }
        guard fromBrowser, since >= atLeast else { return false }
        return asksAfter.contains { after in
            let due = returned.addingTimeInterval(after)
            return now >= due && lastAsked < due
        }
    }

    /// Seconds between two looks while Nightforge is in front: quick right after the return, then at ease.
    static func pause(sinceReturn: TimeInterval) -> TimeInterval { sinceReturn < 180 ? 2 : 10 }

    /// Whether this look does anything: a game or its start has the Mac to itself, and with nobody there nothing is bought.
    static func looks(gameUnderWay: Bool, nobodyThere: Bool) -> Bool { !gameUnderWay && !nobodyThere }

    /// An app that opens web pages: where games are bought.
    @MainActor static func isBrowser(_ app: NSRunningApplication?) -> Bool {
        guard let url = app?.bundleURL, let page = URL(string: "https://example.com") else { return false }
        return NSWorkspace.shared.urlsForApplications(toOpen: page).contains { $0.standardizedFileURL == url.standardizedFileURL }
    }
}
