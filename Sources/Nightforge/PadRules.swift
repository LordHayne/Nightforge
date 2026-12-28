import Foundation

/// The pad's rules where they decide something (docs/ENTWURF-CONTROLLER.md, section 3), apart from
/// the windows and views they act on, so they can be tested. InputRouter asks them.
enum PadRules {
    /// The pause before a held direction's `count`th repeat. Console mode's covers go quicker the longer it's held, down to
    /// fourteen a second; at the desk they keep one pace.
    static func repeatPause(before count: Int, console: Bool) -> TimeInterval {
        if count <= 1 { return 0.38 }
        return console ? max(0.07, 0.15 - 0.01 * Double(count - 2)) : 0.11
    }

    /// What's open in front of the levels when B is pressed.
    struct Open: Equatable {
        var overlay = false
        /// A sheet, alert or window of Nightforge's own in front of the main window.
        var sheet = false
        /// An app-modal window (a question over a sheet).
        var modal = false
        var lightbox = false
        /// The list a library chip opened.
        var list = false
        /// The panel under the top bar: the downloads, or the open updates.
        var downloads = false
        var options = false
        /// A control highlighted in the main window.
        var highlight = false
        var gamePage = false
        var awaitingSteam = false
        /// Nightforge's curtain is up (GameBackdrop): a game starting, or one that ended on its way back.
        var curtain = false
        /// That curtain has no game under it yet and has stood a while: B asks whether to leave.
        var curtainEscape = false
        /// A game's quick menu.
        var quickMenu = false
        /// A store's sign-in on the curtain (SignInStage).
        var signIn = false
    }

    /// What B does: the innermost thing open goes, one per press.
    enum Back: Equatable { case overlay, signIn, quickMenu, lightbox, list, downloads, highlight, options, sheet, cancelLaunch, curtainEscape, level, nothing }

    static func back(_ open: Open) -> Back {
        if open.overlay { return .overlay }
        // The curtain: B does nothing, only "Not starting?" over it (the overlay) takes it. Calling
        // the start off there took the curtain away (1.11.) and stopped only Nightforge's wait –
        // the store had the game already and started it, with nobody watching – and otherwise B
        // changed the page hidden under it.
        // With no game under it for a while there's nothing to call off behind the player's back (CurtainEscape).
        if open.curtain { return open.curtainEscape ? .curtainEscape : .nothing }
        let overLevels = !open.sheet && !open.modal
        if overLevels && open.signIn { return .signIn }
        if overLevels && open.quickMenu { return .quickMenu }
        if overLevels && open.lightbox { return .lightbox }
        if overLevels && open.list { return .list }
        if overLevels && open.downloads { return .downloads }
        // From a row of buttons back to the games. A game's page has no games: B goes back at once.
        if overLevels && open.highlight && !open.gamePage { return .highlight }
        if open.options && !open.modal { return .options }
        if open.sheet { return .sheet }
        if open.awaitingSteam { return .cancelLaunch }
        return .level
    }

    /// The hint bar's word for B: what `back` does now, so the bar can't name another way than the press takes. nil where it does
    /// nothing, or where the view in front has its own line. `searching`, `hidden`: the library drops those first.
    /// `firstStart`: the set-up pages have no games to go back to; B only takes the highlight away there.
    /// `asksPower`: the power sheet asks whether it's meant, and B goes back to its lines.
    static func backHint(_ back: Back, route: Route, searching: Bool = false, hidden: Bool = false, firstStart: Bool = false,
                         asksPower: Bool = false) -> String? {
        switch back {
        case .sheet where asksPower: return L10n.t("Back")
        case .quickMenu, .list, .downloads, .sheet, .options: return L10n.t("Close")  // the options keep what was picked
        case .cancelLaunch: return L10n.t("Cancel")
        case .highlight: return firstStart ? nil : L10n.t("To the games")
        case .overlay, .signIn, .lightbox, .curtainEscape, .nothing: return nil
        case .level:
            switch route {
            case .home: return nil
            case .library: return searching ? L10n.t("Clear Search") : hidden ? L10n.t("All games") : L10n.t("Home")
            case .detail(_, let from): return from == .home ? L10n.t("Home") : from == .library ? L10n.t("Library") : L10n.t("Discover")
            case .launchers: return L10n.t("Back")
            case .discover: return L10n.t("Home")
            case .shelf, .storeGame(_, nil): return L10n.t("Discover")
            case .storeGame(_, let row?): return row.title
            }
        }
    }

    /// Where the pad's highlight goes when the updates' list closes: back to where it was when the list opened – or away
    /// again, if it stood nowhere and the games had the pad. `now`: the highlight as the list closes; nil (the pointer's or
    /// the keys' doing) leaves it that way.
    enum HighlightMove: Equatable { case stay, clear, to(String) }

    static func highlightAfterList(before: String?, now: String?) -> HighlightMove {
        guard now != nil else { return .stay }
        return before.map(HighlightMove.to) ?? .clear
    }

    /// ⧉ (View, on a DualSense Create), let go: the power sheet opens or closes. Not as part of
    /// ☰ + ⧉ (the overlay's buttons on a pad without stick buttons), not over a sheet or another panel,
    /// and not where the four cards or the first start are anyway.
    /// Held, it opens Settings: up to the top bar and along it to the gear was the long way (Thomas, 23.12.2026).
    enum ViewButton: Equatable { case open, close, settings, nothing }

    enum YButton: Equatable {
        case search, updates

        /// The hint bar's word for it.
        var hint: String { self == .search ? L10n.t("Search") : L10n.t("Updates") }
    }

    /// Y: the library's search, as everywhere – except while updates are open (the ring is there) or their list is showing: then the
    /// list (opens, and closes again). Without open updates Y stays the search (Thomas, 22.12.2026; the restrained reading:
    /// Y keeps its place where there's nothing to show).
    static func yButton(openUpdates: Int, listShowing: Bool) -> YButton {
        openUpdates > 0 || listShowing ? .updates : .search
    }

    /// A on the search field opens the pad's keyboard: with open updates Y no longer does, and the field's cursor alone
    /// is no use without a keyboard.
    static func confirmOpensKeyboard(highlight: String?) -> Bool { highlight == "library.search" }

    static func viewButton(menuOpen: Bool, levelsFree: Bool, firstStart: Bool, cards: Bool, chorded: Bool, held: Bool = false) -> ViewButton {
        if chorded { return .nothing }
        if menuOpen { return .close }
        guard levelsFree, !firstStart, !cards else { return .nothing }
        return held ? .settings : .open
    }

    /// Whether Nightforge takes ⧉ from macOS: a DualSense's Create takes screenshots, a gesture of the
    /// system's. Only while Nightforge itself is in front – Nightforge hears the pad in a game too
    /// (for the overlay), and there the button stays the system's and the game's.
    static func takesViewButton(active: Bool, overlay: Bool) -> Bool { active && !overlay }

    /// X, Y, ☰ and L2/R2 act on the games only with nothing in front of the levels: no sheet, and no
    /// panel (downloads, a chip's list, a big screenshot).
    static func actsOnGames(inFront: Bool, sheet: Bool, panel: Bool) -> Bool {
        inFront && !sheet && !panel
    }

    /// What's open in front of the levels besides a sheet, as far as Y cares: the updates' own list, the downloads', or
    /// anything else (a chip's list, a quick menu, a screenshot, the curtain, the tour, …).
    struct Panels: OptionSet {
        let rawValue: Int
        static let updates = Panels(rawValue: 1), downloads = Panels(rawValue: 2), other = Panels(rawValue: 4)
    }

    /// Whether Y acts: where X, ☰ and L2/R2 do, and also in front of the updates' list – Y opened it (`yButton`), so Y
    /// closes it too. Until then the list counted as any other panel, and the second press did nothing.
    static func yActs(inFront: Bool, sheet: Bool, panels: Panels) -> Bool {
        actsOnGames(inFront: inFront, sheet: sheet, panel: !panels.subtracting(.updates).isEmpty)
    }

    /// Whether ☰ opens a game's options: with the levels free, on a game of the player's – a store hit has only the quick
    /// menu.
    static func opensOptions(levelsFree: Bool, storeHit: Bool) -> Bool { levelsFree && !storeHit }

    /// Whether X (F on the keyboard) switches "Runs on my Mac": on a shelf of "Discover", where the pill for it stands. Elsewhere X
    /// opens the selected game's page.
    static func filtersShelf(route: Route, levelsFree: Bool) -> Bool {
        guard levelsFree, case .shelf = route else { return false }
        return true
    }

    /// Whether the open on-screen keyboard stays. It reads one pad, the one that opened it, and while
    /// it's open every pad's buttons are kept from the page behind it. So it closes with that pad – switched
    /// off, its battery empty, asleep after a while on the sofa – and what's typed stays: left open, no
    /// button on the pad that came back, or on another one, closed it or did anything else.
    static func keyboardStays(padConnected: Bool, inFront: Bool) -> Bool {
        padConnected && inFront
    }

    /// The downloads panel or a chip's list is open over the levels: the keyboard's arrows, Return and
    /// letters are its own, as the pad's steps are. They went to the games behind it: Return under the
    /// open downloads started (or downloaded) Home's selected game, in the library it opened a game's
    /// page, and the arrows moved a selection half hidden. A big screenshot over them has the keys first.
    static func panelHasKeys(downloads: Bool, list: Bool, lightbox: Bool) -> Bool {
        (downloads || list) && !lightbox
    }

    /// The curtain is up over Nightforge's levels. Nightforge often still is the active app then, until the
    /// game takes the front: a start's first seconds, or minutes of Steam updating it. What's under the
    /// curtain can't be seen, so it isn't reached either, as with B (`back`). The overlay over it has the pad.
    static func curtainCovers(raised: Bool, overlay: Bool) -> Bool { raised && !overlay }

    /// Home in three parts, top to bottom: the top bar, the games (no highlight), the game's buttons.
    /// From the games ↓ enters the buttons and ↑ the top bar; nil: the step moves the games.
    static func homeEntry(dy: Int) -> PadZone? {
        dy > 0 ? .game : dy < 0 ? .top : nil
    }

    /// A step that finds nothing more in its Home part: back to the games when it points at them.
    static func homeLeaves(_ zone: PadZone?, dy: Int) -> Bool {
        (zone == .game && dy < 0) || (zone == .top && dy > 0) || (zone == .extra && dy < 0)
    }

    /// Home in console mode: the header, under it what asks for the player (`extra`: Epic's free game, a full disk) where
    /// there is any, and at the foot the games. A step up or down from `zone` (nil: the games) that finds nothing more in it.
    enum ConsoleStep: Equatable { case stay, games, zone(PadZone) }

    static func consoleHome(_ zone: PadZone?, dy: Int, extraThere: Bool) -> ConsoleStep {
        switch zone {
        case nil: return dy < 0 ? .zone(extraThere ? .extra : .top) : .stay
        case .top?: return dy > 0 ? (extraThere ? .zone(.extra) : .games) : .stay
        default: return dy > 0 ? .games : dy < 0 ? .zone(.top) : .stay
        }
    }

    /// A page of "Discover", for its steps. `games`: there is something to choose from; without (nothing found, no store
    /// answers) only the buttons the page has are left.
    enum DiscoverPlace: Equatable {
        case today(games: Bool)
        case shelf(games: Bool, topRow: Bool)
        /// A game's page. `turns`: ← and → go on to the next of today's games.
        case page(turns: Bool)

        var hasGames: Bool {
            switch self {
            case .today(let games), .shelf(let games, _): return games
            case .page: return false
            }
        }
    }

    /// What a step does there that finds nothing more in the highlight's own part (`zone`, nil: the games have the pad). From top
    /// to bottom: the header (`top`), on a shelf the names and the filter (`extra`), the games, and at the foot (`game`) the
    /// words to the shelves, or the page's buttons.
    enum DiscoverStep: Equatable {
        /// The next panel, cover or page that way.
        case games
        case zone(PadZone)
        /// From the buttons back to the games.
        case leave
        case stay
    }

    static func discover(_ place: DiscoverPlace, zone: PadZone?, dx: Int, dy: Int) -> DiscoverStep {
        switch (place, zone) {
        case (_, .top):
            guard dy > 0 else { return .stay }
            if case .shelf = place { return .zone(.extra) }
            return place.hasGames ? .leave : .zone(.game)
        case (.page(let turns), nil): return dy < 0 ? .zone(.top) : dx != 0 && turns ? .games : .zone(.game)
        case (.page(let turns), _): return dy < 0 ? .zone(.top) : dx != 0 && turns ? .games : .stay
        case (.shelf(let games, _), .extra):
            return dy < 0 ? .zone(.top) : dy > 0 ? (games ? .leave : .zone(.game)) : .stay
        case (.shelf(let games, let topRow), nil):
            if !games { return dy < 0 ? .zone(.extra) : .zone(.game) }
            return dy < 0 && topRow ? .zone(.extra) : .games
        case (.shelf, _): return dy < 0 ? .zone(.extra) : .stay
        case (.today(let games), nil): return dy < 0 ? .zone(.top) : dy > 0 || !games ? .zone(.game) : .games
        case (.today(let games), _): return dy < 0 ? (games ? .leave : .zone(.top)) : .stay
        }
    }

    /// The launcher page: its cards are all the pad has there, and up from the topmost goes to the updates' ring in the top
    /// bar while there is one; from the ring any way down leads back. nil: the step stays among the cards.
    static func cardsLeave(_ zone: PadZone?, dy: Int, ring: Bool) -> PadZone? {
        if zone == .top { return dy > 0 ? .panel : nil }
        return ring && dy < 0 ? .top : nil
    }

    /// A sideways step the game's buttons have no more room for goes right to the card at the foot (Epic's free
    /// game); from the card, left goes back to the buttons. nil: stays where it is.
    static func homeSideways(_ zone: PadZone?, dx: Int, cardThere: Bool) -> PadZone? {
        if zone == .game, dx > 0, cardThere { return .extra }
        if zone == .extra, dx < 0 { return .game }
        return nil
    }

    /// A step up or down from a control in a list that scrolls: the list moves first while it has more that way and no
    /// control in it is near that way (`target`: nil none, false far off, true near). Otherwise the pad left the list for a
    /// button below it before the list's end: down from the overlay's last card in sight went to "Continue playing"
    /// (audit 0.4, OV1), and in Settings nothing past the edge was ever reached (24.12.2026).
    static func scrollsFirst(dy: Int, moreThatWay: Bool, targetInList: Bool?) -> Bool {
        dy != 0 && moreThatWay && targetInList != true
    }

    /// The pointer hides while the pad is used with Nightforge (or its overlay) in front, until the
    /// mouse moves; with a game in front it's the game's.
    static func hidesPointer(inFront: Bool, overlay: Bool, inUse: Bool) -> Bool {
        inUse && (inFront || overlay)
    }

    /// The pad was used last, not the mouse: `padAgo` seconds since a press, `mouseAgo` since the
    /// mouse or trackpad itself last moved, clicked or scrolled. Hidden while Nightforge or its
    /// overlay still has the front, the pointer stays hidden over the game that gets it, until the
    /// mouse moves (1.11.) – only the app in front can hide it. No time limit, and not where the
    /// pointer is: a start longer than a minute, a TV becoming the main screen (which moves every
    /// point) or a game moving the pointer left it showing in Overcooked 2 (1.11.).
    static func padUsedLast(padAgo: TimeInterval?, mouseAgo: TimeInterval) -> Bool {
        guard let padAgo else { return false }
        return padAgo < mouseAgo
    }

    /// L1/R1 in Settings: the tab before or after `current`, nil at either end.
    static func settingsTab(_ shoulder: PadPart, current: Int, count: Int) -> Int? {
        let next = current + (shoulder == .l1 ? -1 : shoulder == .r1 ? 1 : 0)
        guard next != current, (0..<count).contains(next) else { return nil }
        return next
    }

    /// The right stick in the library: the selection follows a row at a time, so what A opens stays in
    /// sight. `points` scrolled so far (down is +) give whole rows and what's left for the next ones.
    static func stickRows(_ points: CGFloat, row: CGFloat = 220) -> (rows: Int, left: CGFloat) {
        let rows = Int(points / row)  // toward zero
        return (rows, points - CGFloat(rows) * row)
    }
}

/// ☰ with a game's card selected: a short press opens the game's options as ever, held it opens the
/// card's quick menu. Which of the two only shows later, so there the options open when ☰ comes up.
/// ☰ acts on the press where there's no card (a game's page). A, B, X and Y act the moment they're pressed, in dialogs too,
/// and consoles keep a card's menu on ☰. ⧉ goes by the same: short the power sheet, held Settings.
struct MenuHold {
    static let seconds: TimeInterval = 0.45

    enum Result: Equatable { case none, short, long }

    /// When the button went down, while that press is undecided.
    private(set) var since: TimeInterval?

    mutating func press(now: TimeInterval) { since = now }

    /// Forgets the press: Nightforge lost the front.
    mutating func cancel() { since = nil }

    /// A look at the press, when ☰ comes up (`down` false) or its time is up. `chord`: ☰ is part of
    /// the overlay's buttons being held (a pad without stick buttons), then it's neither.
    mutating func update(down: Bool, now: TimeInterval, chord: Bool) -> Result {
        guard let since else { return .none }
        let long = now - since >= Self.seconds
        guard long || !down else { return .none }
        self.since = nil
        return chord ? .none : long ? .long : .short
    }
}

/// What leads when several directions are held at once – the d-pad and the left stick on one pad, or on two (local co-op,
/// 0.4, docs/ENTWURF-ZWEI-PADS.md): the one moved last; letting go of it hands over to the newest still held. Before, the
/// held step lived once per source for every pad, so a second pad's stick coming back to rest let go of what the first
/// pad held, and its right stick at rest stopped the first pad's scrolling. `rest`: the value of nothing held.
struct HeldDirections<Key: Hashable, Value: Equatable> {
    let rest: Value
    /// Oldest first, only what isn't at rest.
    private var held: [(key: Key, value: Value)] = []

    init(rest: Value) { self.rest = rest }

    /// `key` says `value` now; what leads after it.
    mutating func set(_ value: Value, for key: Key) -> Value {
        held.removeAll { $0.key == key }
        if value != rest { held.append((key, value)) }
        return leading
    }

    var leading: Value { held.last?.value ?? rest }

    mutating func clear() { held.removeAll() }
}

