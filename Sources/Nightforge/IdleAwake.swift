import Foundation
import IOKit.pwr_mgt

/// Whether Nightforge keeps the Mac from going to sleep, a choice in Settings › General that the
/// player makes: by default it never does, and it's never for good. At most for the chosen time
/// after the last input, plugged in only, and the screen may go dark meanwhile. That's what lets a
/// pad find the Mac awake after a pause, without Nightforge costing power when nobody's there.
enum IdleAwake {
    /// The choices, in minutes. 0 is the default: Nightforge leaves the Mac's sleep alone.
    static let choices = [0, 15, 30, 60, 120]

    static func holds(minutes: Int, onBattery: Bool, idle: TimeInterval) -> Bool {
        minutes > 0 && !onBattery && idle < TimeInterval(minutes) * 60
    }

    /// A stored number that isn't one of the choices counts as the default.
    static func minutes(stored: Int) -> Int { choices.contains(stored) ? stored : 0 }

    private static var assertion: IOPMAssertionID = 0
    private static var holding = false

    /// Called every few seconds; takes or lets go of the hold when the answer changes.
    static func apply(_ hold: Bool, reason: String) {
        guard hold != holding else { return }
        if hold {
            holding = IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
                                                  IOPMAssertionLevel(kIOPMAssertionLevelOn), reason as CFString, &assertion) == kIOReturnSuccess
        } else {
            IOPMAssertionRelease(assertion)
            holding = false
        }
    }
}

/// The picture stays on while a game starts or plays, as a console's does: macOS counts the keyboard, the mouse and some
/// pads as use, but not a player who watches a scene or reads what the curtain says. On battery it turned the TV's picture
/// off two minutes into a start, and the receiver behind the HDMI cable switched itself off with it (23.12.2026). Not for
/// good: a game left standing lets go `limit` after the last input, and macOS goes by its own times again.
enum PictureAwake {
    static let limit: TimeInterval = 30 * 60

    static func holds(gameOn: Bool, idle: TimeInterval) -> Bool { gameOn && idle < limit }

    private static var assertion: IOPMAssertionID = 0
    private static var holding = false

    /// Called at every look at the running games; takes or lets go of the hold when the answer changes. Whether it did.
    @discardableResult
    static func apply(_ hold: Bool, reason: String) -> Bool {
        guard hold != holding else { return false }
        if hold {
            holding = IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
                                                  IOPMAssertionLevel(kIOPMAssertionLevelOn), reason as CFString, &assertion) == kIOReturnSuccess
        } else {
            IOPMAssertionRelease(assertion)
            holding = false
        }
        return holding == hold
    }
}
