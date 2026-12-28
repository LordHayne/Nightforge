import Foundation

/// The small tour after the first start (the user, 24.12.2026): five cards over Home. It comes once by itself, and again from
/// Settings › About. It never starts a game and asks nothing of the network.
enum TourStation: Int, CaseIterable {
    case home, play, gameMenu, settings, automatic

    var title: String {
        switch self {
        case .home: return L10n.t("Home")
        case .play: return L10n.t("Play")
        case .gameMenu: return L10n.t("In-game menu")
        case .settings: return L10n.t("Settings")
        case .automatic: return L10n.t("Automatic")
        }
    }

    /// The card's line, with the buttons as the controller in use prints them – or the keyboard's where there is none.
    func text(_ symbols: PadSymbols, controller: Bool) -> String {
        let layout = symbols.layout
        switch self {
        case .home:
            return controller
                ? L10n.t("Left and right through your games. %@ takes you to the library and on to Discover, %@ back.", PadPart.r1.name(layout), PadPart.l1.name(layout))
                : L10n.t("Left and right go through your games. L opens the library.")
        case .play:
            return L10n.t("%@ starts the game. Nightforge does the rest.", controller ? PadPart.a.name(layout) : "↵")
        case .gameMenu:
            guard controller else { return L10n.t("With a controller, hold both sticks for two seconds: continue, quit, go back.") }
            // A pad without stick buttons opens it with Menu and View (OverlayHold.chord).
            let sticks = symbols.overlayChord.first?.contains("joystick") != false
            let (one, other): (PadPart, PadPart) = sticks ? (.l3, .r3) : (.start, .select)
            return L10n.t("Hold %@ and %@ for two seconds: continue, quit, go back.", one.name(layout), other.name(layout))
        case .settings:
            guard controller else { return L10n.t("%@ opens them from anywhere.", "⌘,") }
            // Without a View button the pad reaches them over the gear at the top.
            return symbols.view == nil ? L10n.t("The gear at the top opens them.")
                : L10n.t("Hold %@ for a moment, from anywhere.", PadPart.select.name(layout))
        case .automatic:
            return L10n.t("Nightforge sets graphics, frame rate and display by itself.")
        }
    }
}

/// What's kept of the tour on this Mac.
enum TourState: String {
    /// Nothing: a Mac that had Nightforge set up before the tour came doesn't get it by itself.
    case never = ""
    /// Its first setup began, so the tour is still owed – also after Nightforge quit before the tour's end.
    case due
    case done

    static var stored: TourState { TourState(rawValue: UserDefaults.standard.string(forKey: Prefs.Keys.tour) ?? "") ?? .never }

    static func store(_ state: TourState) { UserDefaults.standard.set(state.rawValue, forKey: Prefs.Keys.tour) }
}

enum TourRules {
    enum Press { case next, skip }

    /// "Let's Go": a first setup owes the tour. A replay, and a Mac that has Steam already (an update, a new sign-in), don't.
    static func atSetupBegin(_ state: TourState, replay: Bool, steamInstalled: Bool) -> TourState {
        state == .never && !replay && !steamInstalled ? .due : state
    }

    /// Whether it begins by itself: owed, and the first start is over.
    static func begins(_ state: TourState, firstStart: Bool) -> Bool { state == .due && !firstStart }

    /// Whether the card is on screen now, and has the pad and the keys: on Home, with nothing in front of it. Otherwise it
    /// waits where it is – it doesn't end.
    static func shows(onHome: Bool, somethingOpen: Bool, gameOn: Bool, firstStart: Bool) -> Bool {
        onHome && !somethingOpen && !gameOn && !firstStart
    }

    /// The station after a press: nil where the tour is over.
    static func after(_ press: Press, at station: TourStation) -> TourStation? {
        press == .next ? TourStation(rawValue: station.rawValue + 1) : nil
    }

    /// The keyboard's keys, by their code: Return, Enter and Space go on, Esc leaves. nil: not the tour's.
    static func press(forKey code: UInt16) -> Press? {
        switch code {
        case 36, 76, 49: return .next
        case 53: return .skip
        default: return nil
        }
    }
}
