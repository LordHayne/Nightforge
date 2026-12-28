import UserNotifications

/// When macOS's question about notifications is put. Not when the first download ends, often with a
/// game in front and only a pad in hand, but once the first start is over, Nightforge is in front
/// and the mouse or trackpad was used last: then someone can answer it.
enum NotificationMoment {
    static func asksNow(alreadyAsked: Bool, setting: Bool, inFront: Bool, gameOn: Bool, firstStart: Bool, padUsedLast: Bool) -> Bool {
        !alreadyAsked && setting && inFront && !gameOn && !firstStart && !padUsedLast
    }

    /// Whether a notification goes out: only where macOS has said yes. Posting to one still undecided would put its
    /// question, behind a game and with the pad in hand.
    static func mayPost(_ status: UNAuthorizationStatus) -> Bool { status == .authorized || status == .provisional }
}
