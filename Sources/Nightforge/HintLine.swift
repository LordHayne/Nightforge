/// What the hint bar names, as a rule: from what's on the screen, which buttons, and in which order. HintBar only draws
/// it, in the controller's symbols or as keys. What a press does is InputRouter's, by PadRules; tests/HintLineTest holds
/// the two against each other – no hint for a button that does nothing there, and ○ named where it goes back.
enum HintLine {
    /// What stands in front, as far as the line cares.
    enum Front: CaseIterable {
        /// A level of its own: Home, the library, a game's page, "Discover".
        case page
        /// A screenshot, the pad's keyboard, a store's sign-in: each has a line of its own.
        case ownLine
        /// A sheet or Settings.
        case dialog
        /// The launchers' cards.
        case cards
        /// The downloads or the updates, a chip's list, a game's quick menu.
        case list
    }

    /// `today`, `shelf`, `storeGame`: "Discover", one of its shelves, the page of a game there.
    enum Page: CaseIterable { case home, library, detail, launchers, today, shelf, storeGame }

    /// The selected game, as far as its buttons go: one the player has or can download, or a store hit.
    enum Card: CaseIterable { case owned, store }

    struct State: Equatable {
        var front = Front.page
        var page = Page.home
        var console = false
        var controller = true
        /// A message's own button, for the keyboard and the pointer.
        var toast: String?
        /// The pad's highlight standing in Nightforge's window.
        var highlight: String?
        /// A highlight anywhere, a dialog's own controls included.
        var highlightAnywhere = false
        /// The big card of Home and the library.
        var hero: Card?
        /// The game whose page it is.
        var selected: Card?
        var firstStart = false
        var setupConfirm: String?
        var setupBack: String?
        var gameOn = false
        /// The library can jump by letter (LetterJump).
        var letterJump = false
        /// The controller has a View/Create button, and a right stick to press.
        var viewButton = true
        var stickClick = true
        /// ○ goes somewhere (PadRules.backHint has a word for it).
        var back = false
        /// "Discover" has something chosen to open: a panel, a cover, the page's button to the store.
        var opens = false
    }

    enum Item: Hashable {
        case toast(String)
        case select, open, details
        /// The big button's word on the selected game: of the card (`hero`) or of the page shown.
        case primary(hero: Bool)
        /// △ / Y: the search, or the open updates.
        case yButton
        /// ☰ on a card: options, and held the quick menu (`held`: there's room to say so).
        case menu(held: Bool)
        /// ☰ on a store hit: only the quick menu.
        case quickMenu
        case options, optionsKey, hideKey, libraryKey, discoverKey, searchKey
        case letters
        /// ⧉ / M: the power sheet (`held`: and held, Settings).
        case power(held: Bool)
        /// ⧉ while a game is on: the sheet stays shut, held it still opens Settings.
        case settingsHeld
        case scroll
        case back
        case setup(confirm: Bool, label: String)
        case launchers
    }

    /// `long`: there's room for what a button does when it's held.
    static func items(_ state: State, long: Bool) -> [Item] {
        var line: [Item] = []
        if !state.controller, let action = state.toast { line.append(.toast(action)) }
        switch state.front {
        case .ownLine:
            break
        case .dialog:
            // What the keys do there, not on the page behind it.
            if state.highlightAnywhere { line.append(.select) }
            if state.back { line.append(.back) }
        case .cards:
            line.append(.launchers)
        case .list:
            line.append(.select)
            if state.back { line.append(.back) }
        case .page:
            line += page(state, long: long)
        }
        return line
    }

    private static func page(_ state: State, long: Bool) -> [Item] {
        var line: [Item] = []
        let controller = state.controller
        if controller, let highlight = state.highlight {
            line.append(highlight == "play" && state.hero != nil ? .primary(hero: true) : .select)
            if state.page == .detail { line += detail(state) }
            if state.back { line.append(.back) }
            return line
        }
        switch state.page {
        case .home where state.firstStart:
            // The first start's page: what Return and Esc do there.
            if let label = state.setupConfirm { line.append(.setup(confirm: true, label: label)) }
            if let label = state.setupBack { line.append(.setup(confirm: false, label: label)) }
        case .home:
            if let hero = state.hero {
                // The big button's word, as on the game's page: a start to download isn't "Play".
                line.append(.primary(hero: true))
                if state.console, controller { line.append(.yButton) }
                if !state.console { line.append(.details) }
                if controller { line.append(menu(hero, long: long)) }
            } else {
                line.append(.open)
            }
            if controller, !state.console || state.hero == nil { line.append(.yButton) }
            // With a pad both tabs are R1, beside "Home | Library | Discover" above.
            if !controller { line += [.libraryKey, .discoverKey] }
            line += power(state, long: long)
        case .library:
            if state.hero != nil { line.append(.open) }
            if state.console, controller { line.append(.yButton) }
            if controller, let hero = state.hero { line.append(menu(hero, long: long)) }
            if controller, !state.console {
                line.append(.yButton)
            } else if !controller {
                line.append(.searchKey)
            }
            if !state.console || long, controller, state.letterJump, state.stickClick { line.append(.letters) }
            line += power(state, long: long)
            if state.back { line.append(.back) }
        case .detail:
            if state.selected == .owned {
                // What Return does here: the big button's word, short – nothing when it only says why not.
                line.append(.primary(hero: false))
                if !controller { line += [.optionsKey, .hideKey] }
            }
            if controller { line += detail(state) }
            if state.back { line.append(.back) }
        case .launchers:
            break  // the cards' own pair, above
        case .today, .shelf, .storeGame:
            // The shelf's filter says its button itself, on its pill.
            if state.opens { line.append(.open) }
            line.append(controller ? .yButton : .searchKey)
            line += power(state, long: long)
            if state.back { line.append(.back) }
        }
        return line
    }

    /// What ☰ does on a selected card: a store hit has no options, only the menu.
    private static func menu(_ card: Card, long: Bool) -> Item {
        card == .store ? .quickMenu : .menu(held: long)
    }

    /// The power sheet, and held Settings. The sheet doesn't open while a game is on, which ends through the menu in the
    /// game.
    private static func power(_ state: State, long: Bool) -> [Item] {
        if state.controller {
            guard state.viewButton else { return [] }
            return [state.gameOn ? .settingsHeld : .power(held: long)]
        }
        return state.gameOn ? [] : [.power(held: false)]
    }

    /// A game's page with a pad, whether one of its buttons is highlighted or not.
    private static func detail(_ state: State) -> [Item] {
        (state.selected == .owned ? [.options] : []) + [.scroll]
    }
}
