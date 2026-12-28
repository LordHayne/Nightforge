// Checks the pad's rules from docs/ENTWURF-CONTROLLER.md (PadRules) and the hints' button symbols
// (PadSymbols): tests/PadRulesTest/run.sh
import AppKit

@main
struct PadRulesTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    /// The curtain up, Nightforge still the active app: nothing under it is reached, by pad or keyboard.
    static func curtain() {
        check(PadRules.curtainCovers(raised: true, overlay: false), "the curtain covers the levels")
        check(!PadRules.curtainCovers(raised: false, overlay: false), "no curtain: nothing to cover them")
        check(!PadRules.curtainCovers(raised: true, overlay: true), "the overlay over it has the pad")
        let source = (try? String(contentsOfFile: "Sources/Nightforge/InputRouter.swift", encoding: .utf8)) ?? ""
        func has(_ text: String, _ what: String) { check(source.contains(text), what) }
        has("guard self?.reach != Reach.none, self?.curtainCovers != true else { return }", "A presses nothing under the curtain")
        has("|| model.signingIn != nil || model.padKeyboard != nil || curtainCovers || model.showsTour {\n            open.insert(.other)",
            "X, Y, ☰, L1, R1, L2 and R2 count it as something open")
        has("private var panelOpen: Bool { !panels.isEmpty }", "and any of those keeps the levels' buttons off")
        has("if curtainCovers { return true }  // a direction held", "the d-pad and the stick stop at it")
        has("|| keyboardHasPad || curtainCovers", "⧉ too")
        has("model?.padKeyboard == nil && !curtainCovers ? Self.stickSpeed(y)", "and the right stick's scrolling")
        has("if code == 53, model.curtainEscapeOpen { model.askAboutStuckStart() }", "keys: Esc is the way out")
        has("if command, code == 51, self?.curtainCovers != true", "⌘⌫ removes nothing unseen")
    }

    /// Player numbers (PlayerSlots): nothing here touches a real controller.
    static func players() {
        var slots = PlayerSlots<String>()
        func pads(_ names: String...) -> [(pad: String, kind: String)] {
            names.map { (pad: $0, kind: $0.hasPrefix("d") ? "DualSense" : "Xbox") }
        }
        check(slots.update(connected: pads("d1")) == ["d1": 1], "first on: player 1")
        check(slots.update(connected: pads("d1", "d2")) == ["d1": 1, "d2": 2], "the next is player 2")
        check(slots.update(connected: pads("d2", "d1")) == ["d1": 1, "d2": 2], "macOS's order doesn't move anyone")
        check(slots.update(connected: pads("d2")) == ["d2": 2], "player 1 off: player 2 stays 2")
        check(slots.update(connected: pads("d2", "d3")) == ["d2": 2, "d3": 1], "back on (a new object): its old seat")
        check(slots.update(connected: pads("d2", "d3", "x1")) == ["d2": 2, "d3": 1, "x1": 3], "another kind: the next free seat")

        var both = PlayerSlots<String>()
        _ = both.update(connected: pads("d1", "x1"))
        _ = both.update(connected: [])
        check(both.update(connected: pads("x2")) == ["x2": 2], "both off, the Xbox pad first: still its own seat")
        check(both.update(connected: pads("x2", "d2")) == ["x2": 2, "d2": 1], "and the DualSense its own")

        var reserved = PlayerSlots<String>()
        _ = reserved.update(connected: pads("d1"))
        _ = reserved.update(connected: [])
        check(reserved.update(connected: pads("x1")) == ["x1": 2], "a seat waits for its kind: another pad goes on to the next")

        var full = PlayerSlots<String>()
        _ = full.update(connected: pads("d1", "d2", "d3", "d4"))
        check(full.update(connected: pads("d1", "d2", "d3", "d4", "d5")).count == 4, "a fifth has no number")
        check(full.update(connected: pads("d1", "d2", "d3", "d4", "d5"))["d5"] == nil, "and keeps none")
        check(full.update(connected: pads("d2", "d3", "d4", "d5"))["d5"] == 1, "until a seat is there for it")

        var oldest = PlayerSlots<String>()
        _ = oldest.update(connected: pads("d1", "d2", "d3", "d4"))
        _ = oldest.update(connected: pads("d1", "d3", "d4"))  // seat 2 first
        _ = oldest.update(connected: pads("d3", "d4"))  // then seat 1
        check(oldest.update(connected: pads("d3", "d4", "x1"))["x1"] == 2, "no seat of its own kind and none free: the one left longest ago")

        for player in 1...4 { check(PlayerLight.color(player: player) != nil, "player \(player) has a colour") }
        check(Set((1...4).map { "\(PlayerLight.color(player: $0)!)" }).count == 4, "four different colours")
        check(PlayerLight.color(player: 0) == nil && PlayerLight.color(player: 5) == nil, "no number, no colour")

        check(ControllerStatus(name: "DualSense Wireless Controller", battery: 0.8, player: 1).label == "1 · DualSense · " + Format.percent(80), "number, name, battery")
        check(ControllerStatus(name: "Xbox Wireless Controller", battery: nil, player: 2).label == "2 · Xbox", "no battery reported")
        check(ControllerStatus(name: "DualSense Wireless Controller", battery: 0.8).label == "DualSense · " + Format.percent(80), "no number: as before")
        let unordered = [ControllerStatus(name: "a", battery: nil), ControllerStatus(name: "b", battery: nil, player: 2),
                         ControllerStatus(name: "c", battery: nil), ControllerStatus(name: "d", battery: nil, player: 1)]
        check(ControllerStatus.inPlayerOrder(unordered).map(\.name) == ["d", "b", "a", "c"], "player 1 first, those without a number last in their order")
    }

    /// Two pads at once (docs/ENTWURF-ZWEI-PADS.md): what one holds isn't let go of by the other. HeldDirections, with the
    /// d-pad and left stick of each pad as keys, and each pad's right stick for scrolling.
    static func twoPads() {
        struct Step: Equatable { var dx = 0, dy = 0 }
        var held = HeldDirections<String, Step>(rest: Step())
        let right = Step(dx: 1), down = Step(dy: 1)
        check(held.set(right, for: "pad 1 stick") == right, "one pad holds right: right")
        check(held.set(Step(), for: "pad 2 stick") == right, "the other pad's stick at rest doesn't let go of it")
        check(held.set(down, for: "pad 2 d-pad") == down, "the other pad moves: it leads")
        check(held.set(Step(), for: "pad 2 d-pad") == right, "and letting go hands back to what the first pad still holds")
        check(held.set(Step(), for: "pad 1 stick") == Step(), "nothing held: at rest")
        // One pad, as before: the d-pad and the stick hand over to each other.
        check(held.set(right, for: "pad 1 d-pad") == right && held.set(down, for: "pad 1 stick") == down
              && held.set(Step(), for: "pad 1 stick") == right, "one pad's d-pad and stick as before")
        check(held.set(down, for: "pad 1 d-pad") == down, "a new direction on the same place leads at once")
        held.clear()
        check(held.leading == Step(), "let go of everything (a pad gone, Nightforge behind)")
        // Scrolling: the right sticks, at rest under the dead zone.
        var scrolls = HeldDirections<Int, Float>(rest: 0)
        check(scrolls.set(0.9, for: 1) == 0.9 && scrolls.set(0, for: 2) == 0.9, "a second pad's stick at rest doesn't stop the scrolling")
        check(scrolls.set(-0.5, for: 2) == -0.5 && scrolls.set(0, for: 2) == 0.9, "the other one scrolls, lets go: the first goes on")
        let router = (try? String(contentsOfFile: "Sources/Nightforge/InputRouter.swift", encoding: .utf8)) ?? ""
        check(router.contains("directions.set(step, for: DirectionKey(pad: pad, source: source))")
              && router.contains("self.scrolls.set(Self.stickSpeed(y) == 0 ? 0 : y, for: padID)"),
              "InputRouter holds directions and scrolling per pad")
        check(!router.contains("dpadStep") && !router.contains("stickStep"), "no step held once for every pad")
    }

    /// The hint bar's word for B, from the rule the press goes by (Thomas, 23.12.2026: does every hint say what happens?).
    static func hints() {
        typealias Open = PadRules.Open
        func word(_ open: Open, _ route: Route, searching: Bool = false, hidden: Bool = false) -> String? {
            PadRules.backHint(PadRules.back(open), route: route, searching: searching, hidden: hidden)
        }
        let page = Route.detail(gameID: "1", from: .library), fromHome = Route.detail(gameID: "1", from: .home)
        let shelf = Route.shelf(.new), game = Route.storeGame(.steam(1), from: .new), todays = Route.storeGame(.steam(1), from: nil)
        for route in [Route.home, .library, page, .launchers, .discover, shelf, game, todays] {
            check(word(Open(sheet: true, highlight: true), route) == L10n.t("Close"), "\(route): Settings or a dialog in front closes, whatever is behind it")
            check(word(Open(sheet: true, options: true, highlight: true), route) == L10n.t("Close"), "\(route): B closes a game's options, what was picked stays")
            check(word(Open(quickMenu: true), route) == L10n.t("Close"), "\(route): a quick menu closes")
            check(word(Open(awaitingSteam: true), route) == L10n.t("Cancel"), "\(route): B calls a start off that waits for Steam")
            check(word(Open(curtain: true), route) == nil, "\(route): the curtain: B does nothing and nothing is said")
        }
        check(word(Open(), .home) == nil, "Home: B does nothing, so the bar names none")
        check(word(Open(highlight: true), .home) == L10n.t("To the games"), "Home's buttons: back to the games")
        check(word(Open(), .library) == L10n.t("Home"), "the library: Home")
        check(word(Open(), .library, searching: true, hidden: true) == L10n.t("Clear Search"), "a search is dropped first")
        check(word(Open(), .library, hidden: true) == L10n.t("All games"), "then the hidden games")
        check(word(Open(highlight: true, gamePage: true), page) == L10n.t("Library"), "a game's page goes back where it came from, highlight or not")
        check(word(Open(gamePage: true), fromHome) == L10n.t("Home"), "and to Home when it came from there")
        // Discover: every word is the page B goes to (Route.parent).
        check(word(Open(), .discover) == L10n.t("Home") && Route.discover.parent == .home, "Discover: Home")
        check(word(Open(), shelf) == L10n.t("Discover") && shelf.parent == .discover, "a shelf: Discover")
        check(word(Open(gamePage: true), game) == DiscoverRow.new.title && game.parent == shelf, "a game from a shelf: that shelf")
        check(word(Open(gamePage: true), todays) == L10n.t("Discover") && todays.parent == .discover, "one of Today's: Discover")
        check(word(Open(highlight: true), shelf) == L10n.t("To the games"), "from the shelf's names back to the covers")
        let bar = (try? String(contentsOfFile: "Sources/Nightforge/LibraryView.swift", encoding: .utf8)) ?? ""
        let router = (try? String(contentsOfFile: "Sources/Nightforge/InputRouter.swift", encoding: .utf8)) ?? ""
        check(PadRules.backHint(.sheet, route: .home, asksPower: true) == L10n.t("Back") && PadRules.backHint(.sheet, route: .home) == L10n.t("Close"),
              "\"Quit Nightforge?\": B goes back to the lines, and says so")
        check(bar.contains("PadRules.backHint(PadRules.back(model.openThings(") && router.contains("var open = model.openThings("),
              "the bar and the press ask the same state")
    }

    static func main() {
        twoPads()
        players()
        typealias Open = PadRules.Open

        hints()

        // B: one press, one level, the innermost first.
        check(PadRules.back(Open()) == .level, "nothing open: a level up")
        check(PadRules.back(Open(awaitingSteam: true)) == .cancelLaunch, "a start waiting for Steam is called off first")
        check(PadRules.back(Open(lightbox: true, list: true, downloads: true)) == .lightbox, "the big screenshot is innermost")
        check(PadRules.back(Open(list: true, downloads: true, highlight: true)) == .list, "a chip's list before the downloads")
        check(PadRules.back(Open(downloads: true, highlight: true)) == .downloads,
              "the downloads panel closes in one press, also with its highlight")
        check(PadRules.back(Open(highlight: true)) == .highlight, "Home and the library: from the buttons back to the games")
        check(PadRules.back(Open(highlight: true, gamePage: true)) == .level, "a game's page goes back at once, highlight or not")
        check(PadRules.back(Open(sheet: true, lightbox: true)) == .sheet, "a sheet over the big screenshot closes first")
        check(PadRules.back(Open(sheet: true, options: true)) == .options, "the game's options close as a sheet of their own")
        check(PadRules.back(Open(sheet: true, modal: true, options: true)) == .sheet,
              "a question over the options answers B, not the options behind it")
        check(PadRules.back(Open(overlay: true, sheet: true, downloads: true)) == .overlay, "over a game the overlay has B")
        check(PadRules.back(Open(list: true, highlight: true, quickMenu: true)) == .quickMenu, "a game's quick menu is innermost")
        check(PadRules.back(Open(sheet: true, quickMenu: true)) == .sheet, "a sheet over it closes first")
        check(PadRules.back(Open(overlay: true, quickMenu: true)) == .overlay, "the overlay over it too")
        check(PadRules.back(Open(curtain: true, quickMenu: true)) == .nothing, "on the curtain B stays out")
        // The curtain while a game loads (1.11.: B took it away, and Steam started the game anyway).
        check(PadRules.back(Open(awaitingSteam: true, curtain: true)) == .nothing, "on the curtain B doesn't call the start off")
        check(PadRules.back(Open(highlight: true, gamePage: true, curtain: true)) == .nothing, "nor changes the page hidden under it")
        check(PadRules.back(Open(overlay: true, curtain: true)) == .overlay, "\"Not starting?\" over the curtain takes B")
        check(PadRules.back(Open(awaitingSteam: true)) == .cancelLaunch, "without the curtain a waiting start is still called off")
        check(PadRules.back(Open(awaitingSteam: true, curtain: true, curtainEscape: true)) == .curtainEscape, "no game under it for a while: B asks")
        check(PadRules.back(Open(overlay: true, curtain: true, curtainEscape: true)) == .overlay, "the question open: B steps back in it")

        // The power sheet and the launcher cards.
        check(PadRules.back(Open(sheet: true, highlight: true)) == .sheet, "the power sheet closes in one press, its highlight on a line")
        check(PadRules.back(Open(sheet: true, signIn: true)) == .sheet, "an error over the stage closes first")
        check(PadRules.back(Open(curtain: true, signIn: true)) == .nothing, "a game's curtain wins")
        check(PadRules.back(Open(highlight: true, gamePage: true)) == .level, "the four cards go back at once, as a game's page")

        // ⧉: the power sheet.
        check(PadRules.yButton(openUpdates: 2, listShowing: false) == .updates, "Y with open updates: their list")
        check(PadRules.yButton(openUpdates: 0, listShowing: true) == .updates, "Y with the list showing: it closes (the last update just finished)")
        check(PadRules.yButton(openUpdates: 0, listShowing: false) == .search, "Y without updates: the search, as before")
        check(PadRules.YButton.search.hint == L10n.t("Search") && PadRules.YButton.updates.hint == L10n.t("Updates"), "the hint bar says which of the two Y does")
        check(PadRules.confirmOpensKeyboard(highlight: "library.search"), "A on the search field: the pad's keyboard, also while Y shows the updates")
        check(!PadRules.confirmOpensKeyboard(highlight: "top.updates") && !PadRules.confirmOpensKeyboard(highlight: nil), "elsewhere A presses what's there")
        check(PadRules.viewButton(menuOpen: false, levelsFree: true, firstStart: false, cards: false, chorded: false) == .open,
              "⧉ opens the power sheet on Home and in the library")
        check(PadRules.viewButton(menuOpen: false, levelsFree: true, firstStart: false, cards: false, chorded: false, held: true) == .settings,
              "⧉ held: Settings")
        check(PadRules.viewButton(menuOpen: true, levelsFree: false, firstStart: false, cards: false, chorded: false, held: true) == .close,
              "held with the sheet open: it closes")
        for (free, first, cards, chord) in [(false, false, false, false), (true, true, false, false), (true, false, true, false), (true, false, false, true)] {
            check(PadRules.viewButton(menuOpen: false, levelsFree: free, firstStart: first, cards: cards, chorded: chord, held: true) == .nothing,
                  "held where the sheet doesn't open either: nothing")
        }
        check(PadRules.viewButton(menuOpen: true, levelsFree: false, firstStart: false, cards: false, chorded: false) == .close,
              "and closes it again")
        check(PadRules.viewButton(menuOpen: false, levelsFree: true, firstStart: false, cards: false, chorded: true) == .nothing,
              "not as part of ☰ + ⧉, the overlay's buttons")
        check(PadRules.viewButton(menuOpen: true, levelsFree: false, firstStart: false, cards: false, chorded: true) == .nothing,
              "the chord leaves an open menu open too")
        check(PadRules.viewButton(menuOpen: false, levelsFree: false, firstStart: false, cards: false, chorded: false) == .nothing,
              "not over a sheet or another panel")
        check(PadRules.viewButton(menuOpen: false, levelsFree: true, firstStart: true, cards: false, chorded: false) == .nothing,
              "not in the first start")
        check(PadRules.viewButton(menuOpen: false, levelsFree: true, firstStart: false, cards: true, chorded: false) == .nothing,
              "not on the four cards, which have the pad to themselves")
        check(PadRules.takesViewButton(active: true, overlay: false), "Nightforge in front: ⧉ is Nightforge's")
        check(!PadRules.takesViewButton(active: false, overlay: false), "a game in front: its screenshot gesture stays the system's")
        check(!PadRules.takesViewButton(active: true, overlay: true), "the overlay over a game leaves it to the system too")

        // X, Y, ☰ and L2/R2 only with nothing in front of the levels.
        check(PadRules.actsOnGames(inFront: true, sheet: false, panel: false), "the levels free: they act")
        check(!PadRules.actsOnGames(inFront: true, sheet: false, panel: true), "not behind the downloads panel, a list or a big screenshot")
        check(!PadRules.actsOnGames(inFront: true, sheet: true, panel: false), "not behind a sheet")
        check(!PadRules.actsOnGames(inFront: false, sheet: false, panel: false), "not with a game in front")
        // Y opens the updates' list and closes it again; anything else in front still keeps it quiet.
        check(PadRules.yActs(inFront: true, sheet: false, panels: []), "the levels free: Y acts")
        check(PadRules.yActs(inFront: true, sheet: false, panels: .updates), "in front of the updates' list: Y closes it")
        check(!PadRules.yActs(inFront: true, sheet: false, panels: .downloads), "not behind the downloads' list")
        check(!PadRules.yActs(inFront: true, sheet: false, panels: [.updates, .other]), "not with more in front than the list")
        check(!PadRules.yActs(inFront: true, sheet: true, panels: .updates), "not behind a dialog")
        check(!PadRules.yActs(inFront: false, sheet: false, panels: []), "not with a game in front")
        check(PadRules.opensOptions(levelsFree: true, storeHit: false), "☰: the options of an own game")
        check(!PadRules.opensOptions(levelsFree: true, storeHit: true), "not of a store hit")
        check(!PadRules.opensOptions(levelsFree: false, storeHit: false), "not behind something open")
        // The updates' list closes: the highlight goes back to where it was, not up to the ring.
        check(PadRules.highlightAfterList(before: "home.play", now: "updates.row.1") == .to("home.play"), "back to the button it was on")
        check(PadRules.highlightAfterList(before: UpdatesButton.id, now: "updates.row.1") == .to(UpdatesButton.id), "opened on the ring: back on it")
        check(PadRules.highlightAfterList(before: nil, now: "updates.row.1") == .clear, "nowhere before: the games have the pad again")
        check(PadRules.highlightAfterList(before: "home.play", now: nil) == .stay, "none now (pointer, keys): none")
        curtain()

        // Home: ↓ to the game's buttons, ↑ to the top bar, sideways the games; back the way it came.
        check(PadRules.homeEntry(dy: 1) == .game, "down on Home: the game's buttons, not the library")
        check(PadRules.homeEntry(dy: -1) == .top, "up on Home: the top bar")
        check(PadRules.homeEntry(dy: 0) == nil, "sideways: the games move")
        check(PadRules.homeLeaves(.game, dy: -1) && !PadRules.homeLeaves(.game, dy: 1), "up from the buttons back to the games, down stays")
        check(PadRules.homeLeaves(.top, dy: 1) && !PadRules.homeLeaves(.top, dy: -1), "down from the top bar back to the games, up stays")
        // Console mode's Home: header, what asks for the player (where there is any), the games at the foot.
        for (zone, dy, there, to) in [(nil, -1, true, .zone(.extra)), (nil, -1, false, .zone(.top)), (nil, 1, true, .stay),
                                      (.top, 1, true, .zone(.extra)), (.top, 1, false, .games), (.top, -1, true, .stay),
                                      (.extra, 1, true, .games), (.extra, -1, true, .zone(.top))] as [(PadZone?, Int, Bool, PadRules.ConsoleStep)] {
            let step = PadRules.consoleHome(zone, dy: dy, extraThere: there)
            check(step == to, "console Home, \(zone.map { "\($0)" } ?? "games") \(dy > 0 ? "down" : "up"), card \(there): \(step)")
        }
        check(!PadRules.homeLeaves(.game, dy: 0) && !PadRules.homeLeaves(nil, dy: -1), "sideways stays; nothing else leaves")
        // Epic's free game card at the foot of Home: right from the buttons, left back, up to the games.
        check(PadRules.homeSideways(.game, dx: 1, cardThere: true) == .extra, "right from the buttons reaches the card")
        check(PadRules.homeSideways(.game, dx: 1, cardThere: false) == nil, "no card, no step")
        check(PadRules.homeSideways(.game, dx: -1, cardThere: true) == nil, "left from the buttons goes nowhere")
        check(PadRules.homeSideways(.extra, dx: -1, cardThere: true) == .game, "left from the card back to the buttons")
        check(PadRules.homeSideways(.extra, dx: 1, cardThere: true) == nil, "right from the card stays")
        check(PadRules.homeSideways(nil, dx: 1, cardThere: true) == nil && PadRules.homeSideways(.top, dx: 1, cardThere: true) == nil, "the top bar and the games don't reach it")
        check(PadRules.homeLeaves(.extra, dy: -1) && !PadRules.homeLeaves(.extra, dy: 1), "up from the card back to the games, down stays")
        // With a second card under the first (next week's offer): the pad starts on the first, down goes to the second, up back
        // and then out to the games; left from either goes back to the buttons.
        check(EpicFreeLayout.padIDs(second: true) == ["home.epicFree", "home.epicFree.next"], "both cards on the pad, the free one first")
        check(PadRules.homeSideways(.extra, dx: -1, cardThere: true) == .game && !PadRules.homeLeaves(.extra, dy: 1) && PadRules.homeLeaves(.extra, dy: -1),
              "from the second card: left back, down stays, up goes on (the nearest control above is the first card, then out)")
        // The overlay's cards in a list that scrolls (audit 0.4, OV1): a card below the edge is reached.
        check(PadRules.scrollsFirst(dy: 1, moreThatWay: true, targetInList: false),
              "down from the last card seen, more below, next control outside (Continue playing): the list moves first")
        check(PadRules.scrollsFirst(dy: 1, moreThatWay: true, targetInList: nil), "… and with nothing at all that way")
        check(!PadRules.scrollsFirst(dy: 1, moreThatWay: true, targetInList: true), "the next card already in sight: the highlight goes to it")
        check(!PadRules.scrollsFirst(dy: 1, moreThatWay: false, targetInList: false), "at the list's end: on to the ways")
        check(PadRules.scrollsFirst(dy: -1, moreThatWay: true, targetInList: false), "up the same way, back to the cards above the edge")
        check(!PadRules.scrollsFirst(dy: 0, moreThatWay: true, targetInList: nil), "sideways never scrolls")

        // The pointer: hidden while the pad is used in front of Nightforge or its overlay, never over a game.
        check(PadRules.hidesPointer(inFront: true, overlay: false, inUse: true), "the pad in Nightforge: the pointer hides")
        check(PadRules.hidesPointer(inFront: false, overlay: true, inUse: true), "over a game in the overlay too")
        check(!PadRules.hidesPointer(inFront: false, overlay: false, inUse: true), "a game in front: the pointer is the game's")
        check(PadRules.padUsedLast(padAgo: 30, mouseAgo: 600), "the pad a moment ago, the mouse still: hidden for the game")
        check(!PadRules.padUsedLast(padAgo: 30, mouseAgo: 2), "the mouse moved since: it shows")
        check(PadRules.padUsedLast(padAgo: 150, mouseAgo: 900), "a start longer than a minute: still the pad's (Overcooked 2, 1.11.)")
        check(!PadRules.padUsedLast(padAgo: nil, mouseAgo: 900), "no pad yet: nothing hidden")
        check(!PadRules.hidesPointer(inFront: true, overlay: false, inUse: false), "a resting pad doesn't hide it")

        // Settings: L1/R1 step through the tabs and stop at either end.
        check(PadRules.settingsTab(.r1, current: 1, count: 5) == 2 && PadRules.settingsTab(.l1, current: 1, count: 5) == 0, "L1/R1: the tab before and after")
        check(PadRules.settingsTab(.l1, current: 0, count: 5) == nil && PadRules.settingsTab(.r1, current: 4, count: 5) == nil, "no wrap at the ends")
        check(PadRules.settingsTab(.a, current: 2, count: 5) == nil, "other buttons don't change tabs")

        // The right stick in the library: whole rows, the rest kept for the next ones.
        let half = PadRules.stickRows(110)
        check(half.rows == 0 && half.left == 110, "less than a row: nothing yet")
        let two = PadRules.stickRows(500)
        check(two.rows == 2 && two.left == 60, "two rows down, 60 points kept: \(two)")
        let up = PadRules.stickRows(-230)
        check(up.rows == -1 && up.left == -10, "up works the same: \(up)")

        // L1/R1 in the main window.
        check(InputRouter.section(for: .r1, route: .home, inFront: true, dialog: false, firstStart: false) == .library,
              "R1 on Home: the library")
        check(InputRouter.section(for: .l1, route: .library, inFront: true, dialog: true, firstStart: false) == nil,
              "not behind a panel or sheet")

        // The hints' symbols: each shows its button's mark – a real symbol that isn't a bare shape, or
        // the drawn Options capsule – in every style.
        func shows(_ name: String) -> Bool {
            name == PadSymbols.optionsCapsule
                || (NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil && !PadSymbols.isBare(name))
        }
        for style in PadSymbols.Style.allCases {
            let pad = PadSymbols(style: style)
            for name in [pad.confirm, pad.back, pad.details, pad.search, pad.menu, pad.stick, pad.scroll] + pad.overlayChord {
                check(shows(name), "\(style): \(name) shows a mark")
            }
        }
        check(PadSymbols(style: .playstation).menu == PadSymbols.optionsCapsule, "PlayStation: ☰ is the Options capsule")
        check(PadSymbols(style: .xbox).menu == "line.3.horizontal.circle.fill", "Xbox: ☰ is the menu button's lines")

        // What a DualSense reports (1.11.): ☰ and ⧉ as a bare capsule, the rest with their marks.
        check(PadSymbols.menuSymbol("capsule.portrait") == PadSymbols.optionsCapsule, "a DualSense's ☰: the drawn capsule, not a blank")
        check(PadSymbols.filled("capsule.portrait") == nil, "a bare capsule is no symbol for a hint")
        for name in ["xmark.circle", "circle.circle", "square.circle", "triangle.circle", "l.joystick", "r.joystick"] {
            check(PadSymbols.filled(name).map(shows) == true, "a DualSense's \(name) is used, filled")
        }
        check(PadSymbols.menuSymbol(nil) == "line.3.horizontal.circle.fill", "no symbol for ☰: Xbox's")
        check(PadSymbols.menuSymbol("line.3.horizontal.circle") == "line.3.horizontal.circle.fill", "an Xbox pad's own ☰")
        check(PadSymbols.isBare("circle.fill") && !PadSymbols.isBare("circle.circle") && !PadSymbols.isBare("l1.rectangle.roundedbottom"),
              "one shape is bare, a shape with a mark isn't")

        // A held direction: one step, a pause, then quick – in console mode quicker and quicker, at the desk one pace.
        let desk = (1...30).map { PadRules.repeatPause(before: $0, console: false) }
        check(desk[0] == 0.38 && desk.dropFirst().allSatisfy { $0 == 0.11 }, "at the desk as before")
        let couch = (1...30).map { PadRules.repeatPause(before: $0, console: true) }
        check(couch[0] == 0.38, "console mode: the first repeat waits as long, so a press stays one step")
        check(zip(couch, couch.dropFirst()).allSatisfy { $0 >= $1 } && couch[1] > couch[9], "held on it gets quicker")
        check(couch.min()! >= 0.069, "never quicker than the eye follows")

        print(failures == 0 ? "✓ PadRules" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}
