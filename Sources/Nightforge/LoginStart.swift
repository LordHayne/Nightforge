import AppKit

/// Nightforge opened by macOS at login (0.4 "like a console": the Mac on, the controller on, Nightforge there): how
/// that start is told apart from one by hand, and what it does on top. The switch that makes Nightforge a login item
/// is LoginItem's.
///
/// loginwindow opens every login item, SMAppService.mainApp's among them, with an open-application event that carries
/// `keyAELaunchedAsLogInItem` in `keyAEPropData`; the Finder, the Dock and `open` send it without
/// (docs/ENTWURF-KONSOLENSTART.md, with what's measured and what the live test still has to show).
///
/// With console mode on, every start fills the screen (GameDisplay). The front is another matter: macOS may open a
/// login item behind what's there, and since macOS 14 an app behind can't simply take it. So a login start in console
/// mode looks a few times whether Nightforge is in front, and asks for it while the player hasn't moved.
enum LoginStart {
    /// Whether `event` is loginwindow's. The launch's event is the current one only while
    /// applicationDidFinishLaunching runs: asked there, first thing.
    static func asLoginItem(_ event: NSAppleEventDescriptor?) -> Bool {
        guard let event, event.eventID == AEEventID(kAEOpenApplication) else { return false }
        return event.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue == OSType(keyAELaunchedAsLogInItem)
    }

    /// What a start does beyond what every start does.
    enum Plan: Equatable { case asUsual, consoleInFront }

    /// Console mode as the player last had it, and only at a start by macOS: a start by hand is in front by itself. A
    /// controller has no say – at login it's mostly not on yet, and it's the one thing the player does next.
    static func plan(asLoginItem: Bool, consoleModeOn: Bool) -> Plan {
        asLoginItem && consoleModeOn ? .consoleInFront : .asUsual
    }

    /// The line for wine.log, for a start by macOS only.
    static func line(asLoginItem: Bool, plan: Plan) -> String? {
        guard asLoginItem else { return nil }
        return plan == .consoleInFront ? "Opened at login, console mode on: full screen, and to the front"
                                       : "Opened at login, console mode off: a start as any other"
    }

    /// When it looks, in seconds since the start: other login items open after Nightforge and take the front.
    static let looks: [TimeInterval] = [1, 3, 8, 15]

    /// What the watch needs from the Mac; a stand-in in the tests.
    struct Mac {
        var sleep: @MainActor (TimeInterval) async -> Void
        var frontmost: @MainActor () -> Bool
        /// A game starts or runs: the front is its.
        var gameOn: @MainActor () -> Bool
        /// A click or ⌘ since the start: what's in front is the player's choice.
        var playerMoved: @MainActor () -> Bool
        var comeToFront: @MainActor () -> Void
        var note: @MainActor (String) -> Void
    }

    /// The looks of a login start in console mode. It ends for good as soon as a game is on or the player has moved.
    @MainActor static func seeToTheFront(_ mac: Mac) async {
        var waited: TimeInterval = 0
        for at in looks {
            await mac.sleep(at - waited)
            waited = at
            if mac.gameOn() { return mac.note("Login start: a game is on, the front is its") }
            if mac.playerMoved() { return mac.note("Login start: the player has moved, the front stays as it is") }
            if !mac.frontmost() {
                mac.note("Login start: not in front after \(Int(at)) s, asking for it")
                mac.comeToFront()
            }
        }
        // A moment for the last request to land.
        await mac.sleep(1)
        mac.note(mac.frontmost() ? "Login start: Nightforge is in front" : "Login start: Nightforge isn't in front")
    }
}
