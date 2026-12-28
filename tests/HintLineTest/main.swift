// The hint bar against the buttons, view by view (HintLine, PadRules): no hint for a button that does nothing there, ○
// named where it goes back, no button named twice: tests/HintLineTest/run.sh
import Foundation

var failures = 0
var states = 0
func check(_ condition: Bool, _ message: @autoclosure () -> String) {
    if !condition {
        failures += 1
        if failures <= 25 { print("✗ " + message()) }
    }
}

/// The button a hint names.
func button(_ item: HintLine.Item) -> String? {
    switch item {
    case .select, .open, .primary: return "confirm"
    case .setup(let confirm, _): return confirm ? "confirm" : "back"
    case .details: return "x"
    case .yButton, .searchKey: return "y"
    case .menu, .quickMenu, .options, .optionsKey: return "menu"
    case .hideKey: return "hide"
    case .libraryKey: return "library"
    case .discoverKey: return "discover"
    case .letters: return "r3"
    case .power, .settingsHeld: return "view"
    case .scroll: return "stick"
    case .back: return "back"
    case .toast: return "toast"
    case .launchers: return nil
    }
}

/// ○'s word for this screen, from the same rule the bar asks (PadRules).
func backWord(_ state: HintLine.State) -> String? {
    var open = PadRules.Open()
    open.sheet = state.front == .dialog
    open.list = state.front == .list
    open.highlight = state.controller && state.highlight != nil
    // As the model has it (`hasNoGames`): in "Discover" a page without games lets B go back at once.
    open.gamePage = state.page == .detail || state.front == .cards || state.page == .storeGame || ([.today, .shelf].contains(state.page) && !state.opens)
    let route: Route
    switch state.page {
    case .home: route = .home
    case .library: route = .library
    case .detail: route = .detail(gameID: "1", from: .library)
    case .launchers: route = .launchers
    case .today: route = .discover
    case .shelf: route = .shelf(.popular)
    case .storeGame: route = .storeGame(.steam(1), from: .popular)
    }
    return PadRules.backHint(PadRules.back(open), route: route, firstStart: state.firstStart)
}

func inDiscover(_ page: HintLine.Page) -> Bool { [.today, .shelf, .storeGame].contains(page) }

/// One screen's line, held against what the buttons do there.
func checkLine(_ state: HintLine.State, long: Bool) {
    states += 1
    let line = HintLine.items(state, long: long)
    let where_ = "\(state.front) \(state.page)\(state.console ? " console" : "")\(state.controller ? " pad" : " keys") hero \(String(describing: state.hero)) highlight \(state.highlight ?? "-") long \(long): \(line)"

    let named = line.compactMap(button)
    check(Set(named).count == named.count, "a button named twice – \(where_)")

    // What acts on the games, as InputRouter asks: only with the levels free.
    let sheet = state.front == .dialog
    let free = PadRules.actsOnGames(inFront: true, sheet: sheet, panel: !sheet && state.front != .page)
    for item in line {
        switch item {
        case .details:
            check(free && state.hero != nil, "details where X opens nothing – \(where_)")
        case .yButton:
            check(PadRules.yActs(inFront: true, sheet: sheet, panels: free ? [] : .other) && !state.firstStart && state.controller,
                  "Y named where it does nothing – \(where_)")
        case .menu:
            check(PadRules.opensOptions(levelsFree: free, storeHit: state.hero == .store) && state.hero != nil && state.controller,
                  "options where ☰ opens none – \(where_)")
        case .quickMenu:
            check(free && state.hero == .store && state.controller, "the quick menu alone is a store hit's – \(where_)")
        case .options:
            check(PadRules.opensOptions(levelsFree: free, storeHit: state.selected != .owned) && state.controller && state.page == .detail,
                  "a page's options where ☰ opens none – \(where_)")
        case .letters:
            check(free && state.controller && state.page == .library && state.letterJump && state.stickClick,
                  "A–Z where the held stick jumps nowhere – \(where_)")
        case .power(let held):
            let press = PadRules.viewButton(menuOpen: false, levelsFree: free, firstStart: state.firstStart,
                                            cards: state.front == .cards, chorded: false)
            check(press == .open && !state.gameOn, "Power where the button opens no sheet – \(where_)")
            check(!held || PadRules.viewButton(menuOpen: false, levelsFree: free, firstStart: state.firstStart, cards: false,
                                               chorded: false, held: true) == .settings, "held Settings – \(where_)")
            check(!state.controller || state.viewButton, "a button the pad doesn't have – \(where_)")
        case .settingsHeld:
            check(free && state.gameOn && state.controller && state.viewButton, "held Settings alone is for a game on – \(where_)")
        case .scroll:
            check(state.page == .detail && state.controller, "scrolling only on a game's page – \(where_)")
        case .primary(let hero):
            check(hero ? state.hero != nil : state.selected != nil, "the big button's word without a game – \(where_)")
        case .launchers:
            check(state.front == .cards, "the cards' hints only with the cards – \(where_)")
        case .open where inDiscover(state.page):
            check(free && state.opens, "\"Open\" with nothing to open – \(where_)")
        case .discoverKey:
            check(state.page == .home && !state.controller, "E is said on Home, to the keyboard – \(where_)")
        case .libraryKey, .hideKey:
            check(!inDiscover(state.page), "a key of the player's own games in Discover – \(where_)")
        default:
            break
        }
    }
    // In "Discover" the pad's X is the filter's, and its pill says so: not here a second time.
    if inDiscover(state.page), state.front == .page {
        check(!named.contains("x") && !named.contains("menu"), "a button of the player's own games in Discover – \(where_)")
        check(state.highlight != nil || named.contains("confirm") == state.opens, "what opens isn't named, or is and doesn't – \(where_)")
    }

    // ○: named where it goes back, and only there. Screens with a line of their own (and the cards) say it themselves.
    switch state.front {
    case .page, .dialog, .list:
        check(line.contains(.back) == state.back, "○ goes back and isn't named, or is named and doesn't – \(where_)")
    case .ownLine, .cards:
        check(!line.contains(.back), "a second way back – \(where_)")
    }

    // With the levels free on Home or in the library, the pad's way to power and to Settings stands there.
    if free, state.controller, state.viewButton, !state.firstStart, state.highlight == nil, state.page == .home || state.page == .library {
        check(named.contains("view"), "⧉ isn't named – \(where_)")
    }
    // And the card's button, where there is a card.
    if free, state.page == .home, !state.firstStart, state.highlight == nil {
        check(named.contains("confirm"), "nothing said for ✕ – \(where_)")
    }
}

@main
struct HintLineTest {
    static func main() {
        // Home and the library in console mode with the pad, as Thomas sees them at the TV.
        var home = HintLine.State()
        home.console = true
        home.hero = .owned
        check(HintLine.items(home, long: true) == [.primary(hero: true), .yButton, .menu(held: true), .power(held: true)],
              "Home: play, search, options, power – \(HintLine.items(home, long: true))")
        home.controller = false
        check(HintLine.items(home, long: true) == [.primary(hero: true), .libraryKey, .discoverKey, .power(held: false)],
              "with the keyboard the ways to both tabs – \(HintLine.items(home, long: true))")
        home.controller = true
        var library = home
        (library.page, library.letterJump, library.back) = (.library, true, true)
        check(HintLine.items(library, long: true) == [.open, .yButton, .menu(held: true), .letters, .power(held: true), .back],
              "the library – \(HintLine.items(library, long: true))")
        check(!HintLine.items(library, long: false).contains(.letters), "short of room, A–Z goes")
        var page = home
        (page.page, page.selected, page.back) = (.detail, .owned, true)
        check(HintLine.items(page, long: true) == [.primary(hero: false), .options, .scroll, .back],
              "a game's page – \(HintLine.items(page, long: true))")

        // "Discover": opening, the search, power, back – no word of options or A–Z, which aren't there.
        for shown in [HintLine.Page.today, .shelf, .storeGame] {
            var discover = HintLine.State()
            (discover.console, discover.page, discover.opens, discover.back) = (true, shown, true, true)
            check(HintLine.items(discover, long: true) == [.open, .yButton, .power(held: true), .back], "\(shown) – \(HintLine.items(discover, long: true))")
            discover.opens = false
            check(!HintLine.items(discover, long: true).contains(.open), "\(shown), still empty: nothing to open")
            (discover.controller, discover.opens) = (false, true)
            check(HintLine.items(discover, long: true).contains(.searchKey), "\(shown) with the keyboard – \(HintLine.items(discover, long: true))")
        }

        // The set-up pages have no games: ○ takes the highlight away there, and the bar doesn't promise more.
        var setup = HintLine.State()
        (setup.firstStart, setup.highlight) = (true, "setup.confirm")
        check(backWord(setup) == nil, "no \"To the games\" while setting up")

        // Every screen.
        for front in HintLine.Front.allCases {
            for pageShown in HintLine.Page.allCases {
                for console in [false, true] {
                    for controller in [false, true] {
                        for hero in [HintLine.Card?.none, .owned, .store] {
                            for highlight in [String?.none, "play", "top.settings"] where controller || highlight == nil {
                                for (gameOn, opens) in [(false, true), (true, true), (false, false), (true, false)] where opens || inDiscover(pageShown) {
                                    for long in [false, true] {
                                        for firstStart in [false, true] where !firstStart || (pageShown == .home && !console) {
                                            // The four cards are their own front; a page without them isn't the launchers'.
                                            if front == .page && pageShown == .launchers { continue }
                                            if front == .cards && inDiscover(pageShown) { continue }
                                            var state = HintLine.State()
                                            (state.front, state.page, state.console, state.controller) = (front, pageShown, console, controller)
                                            (state.hero, state.selected, state.highlight) = (hero, hero, highlight)
                                            (state.gameOn, state.firstStart, state.opens) = (gameOn, firstStart, opens)
                                            if inDiscover(pageShown) { (state.hero, state.selected) = (nil, nil) }  // no game of the player's there
                                            state.highlightAnywhere = highlight != nil
                                            state.letterJump = true
                                            if firstStart { (state.setupConfirm, state.setupBack) = ("Let's Go", nil) }
                                            state.back = backWord(state) != nil
                                            checkLine(state, long: long)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // InputRouter asks the same rules, or this series proves nothing about the buttons.
        let router = (try? String(contentsOfFile: "Sources/Nightforge/InputRouter.swift", encoding: .utf8)) ?? ""
        for rule in ["PadRules.yActs(", "PadRules.opensOptions(", "PadRules.viewButton(", "PadRules.back("] {
            check(router.contains(rule), "InputRouter asks \(rule))")
        }
        check(router.contains("PadRules.discover(model.discoverPlace"), "the steps through Discover")
        check(router.components(separatedBy: "PadRules.filtersShelf(route: model.route").count == 3, "the shelf's filter, on X and on F")

        print(failures == 0 ? "HintLine: all \(states) screens passed" : "HintLine: \(failures) failed, \(states) screens")
        exit(failures == 0 ? 0 : 1)
    }
}
