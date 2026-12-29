import AppKit

/// What can be done with a game from its card: one list for the right-click menu and the quick menu
/// (GameMenuLayer), so mouse and controller can't drift apart. A new entry is a case here, its line
/// in `GameMenu.actions`, its title and symbol, and what it does in `LibraryModel.perform`.
enum GameAction: String, CaseIterable {
    case geforceNow, switchToGame, play, download, resumeDownload, addForFree, storePage, tryAnyway
    case addLater, removeLater, pin, unpin, removeFromHome, rate, move, reveal, hide, unhide
    case addShortcut, showShortcut, uninstall, cancelDownload

    func title(_ game: Game) -> String {
        let demo = game.demoOf != nil
        switch self {
        case .geforceNow: return L10n.t("Play on GeForce Now")
        case .switchToGame: return L10n.t("Switch to Game")
        case .play: return demo ? L10n.t("Play Demo") : L10n.t("Play")
        case .download where game.installsInBattleNet: return L10n.t("Install in Battle.net")
        case .download: return demo ? L10n.t("Download Demo") : L10n.t("Download")
        case .resumeDownload: return L10n.t("Continue Download")
        case .addForFree: return L10n.t("Add for Free")
        case .storePage: return game.provider.viewInStore
        case .tryAnyway: return game.install == .installed ? L10n.t("Play Anyway") : L10n.t("Download Anyway")
        case .addLater: return L10n.t("Add to Play Later")
        case .removeLater: return L10n.t("Remove from Play Later")
        case .pin: return L10n.t("Pin to Home")
        case .unpin: return L10n.t("Unpin from Home")
        case .removeFromHome: return L10n.t("Remove from Home")
        case .rate: return L10n.t("Rate …")
        case .move: return L10n.t("Move to …")
        case .reveal: return L10n.t("Show Game Folder in Finder")
        case .hide: return L10n.t("Hide from Library")
        case .unhide: return L10n.t("Show in Library Again")
        case .addShortcut: return L10n.t("Add to Applications")
        case .showShortcut: return L10n.t("Show in Applications")
        case .uninstall: return L10n.t("Uninstall …")
        case .cancelDownload: return L10n.t("Cancel Download")
        }
    }

    var symbol: String {
        switch self {
        case .geforceNow: return "cloud.fill"
        case .switchToGame, .play: return "play.fill"
        case .download, .addForFree: return "arrow.down"
        case .resumeDownload: return "arrow.clockwise"
        case .storePage: return "cart"
        case .tryAnyway: return "exclamationmark.triangle"
        case .addLater: return "bookmark"
        case .removeLater: return "bookmark.slash"
        case .pin: return "pin"
        case .unpin: return "pin.slash"
        case .removeFromHome: return "minus.circle"
        case .rate: return "hand.thumbsup"
        case .move: return "externaldrive"
        case .reveal: return "folder"
        case .hide: return "eye.slash"
        case .unhide: return "eye"
        case .addShortcut: return "app.badge"
        case .showShortcut: return "app.badge.checkmark"
        case .uninstall: return "trash"
        case .cancelDownload: return "xmark"
        }
    }

    /// Takes something away: last in the list, set apart by a line.
    var destructive: Bool { self == .uninstall || self == .cancelDownload }
}

enum GameMenu {
    /// What the list needs to know besides the game: LibraryModel's answers.
    struct State: Equatable {
        var running = false
        /// It's starting, being uninstalled or asked for its size: the big button does nothing new, so no entry stands for it.
        var busy = false
        var later = false
        var canMarkLater = false
        var pinned = false
        var canPin = false
        /// Opened on Home, on a game of its rail: it can be taken off there (until it's played again),
        /// and pinning it is what the library offers.
        var onHome = false
        var hidden = false
        /// Played, and not running now: how it ran can be said.
        var canRate = false
        var canMove = false
        var canUninstall = false
        /// A shortcut in Applications is there (`hasShortcut`), or one can be made (an installed game).
        var hasShortcut = false
        /// In console mode: no entry that ends in the Finder, which a controller can't use and which lay over the full screen.
        var onSofa = false
    }

    /// The entries for `game`, each only where it applies: what the big button does first, the
    /// uninstall last.
    static func actions(for game: Game, _ state: State) -> [GameAction] {
        var list: [GameAction] = []
        // In the big button's order (LibraryModel.primaryAction).
        switch game.install {
        case _ where state.busy:
            break
        case .installed where state.running:
            list.append(.switchToGame)
        case _ where game.playsInCloud:
            list.append(.geforceNow)
        case .installed where game.antiCheatBlock == nil && !game.isVROnly:
            list.append(.play)
        // Steam stopped it for lack of room and never carries on by itself.
        case .downloading where game.downloadNeedsSpace != nil:
            list.append(.resumeDownload)
        case .notInstalled where !game.isVROnly && game.antiCheatBlock == nil && game.missingDrive == nil:
            list.append(.download)
        case .inStore:
            if game.storeFree { list.append(.addForFree) }
            list.append(.storePage)
        default:
            break
        }
        if game.antiCheatBlock?.notYet != nil, !state.running, !state.busy, game.missingDrive == nil,
           game.install == .installed || game.install == .notInstalled {
            list.append(.tryAnyway)
        }
        if state.later { list.append(.removeLater) } else if state.canMarkLater { list.append(.addLater) }
        // On Home the game is already there: only taking it off makes sense (a pinned one comes off too).
        if state.onHome {
            list.append(.removeFromHome)
        } else if state.pinned {
            list.append(.unpin)
        } else if state.canPin {
            list.append(.pin)
        }
        if state.canRate { list.append(.rate) }
        if state.canMove { list.append(.move) }
        if game.hasFolder, !state.onSofa { list.append(.reveal) }
        if game.install != .inStore { list.append(state.hidden ? .unhide : .hide) }
        if game.isInstalled, !(state.onSofa && state.hasShortcut) { list.append(state.hasShortcut ? .showShortcut : .addShortcut) }
        if state.canUninstall { list.append(game.isInstalled ? .uninstall : .cancelDownload) }
        return list
    }
}

/// Where the quick menu opens: beside its card, on the side with room (right first), level with the
/// card's top and pushed in to stay in the window. With no card in sight, in the middle.
enum GameMenuPlacement {
    static let gap: CGFloat = 14
    static let margin: CGFloat = 16

    /// The menu's top left corner, in the coordinates of `window`.
    static func origin(card: CGRect?, menu: CGSize, window: CGSize) -> CGPoint {
        guard let card else {
            return CGPoint(x: (window.width - menu.width) / 2, y: (window.height - menu.height) / 2)
        }
        let right = card.maxX + gap, left = card.minX - gap - menu.width
        let x: CGFloat
        if right + menu.width <= window.width - margin {
            x = right
        } else if left >= margin {
            x = left
        } else {
            x = max(margin, window.width - margin - menu.width)  // over the card: a narrow window
        }
        let y = max(margin, min(card.minY, window.height - margin - menu.height))
        return CGPoint(x: x, y: y)
    }
}

extension LibraryModel {
    /// What the list shows for `game` right now.
    func menuState(for game: Game) -> GameMenu.State {
        GameMenu.State(running: isRunning(game), busy: launchingID == game.id || uninstallingID == game.id || sizingID == game.id,
                       later: isLater(game), canMarkLater: canMarkLater(game),
                       pinned: isPinned(game), canPin: canPin(game), onHome: route == .home && isOnHome(game), hidden: isHidden(game),
                       canRate: canRate(game), canMove: canMove(game), canUninstall: canUninstall(game),
                       hasShortcut: game.isInstalled && GameShortcut.exists(for: game), onSofa: consoleMode)
    }

    /// "How did it run?" makes sense: it's here and has been played, by Steam's word or the player's.
    private func canRate(_ game: Game) -> Bool {
        game.isInstalled && !isRunning(game) && launchingID != game.id && (game.lastPlayed != nil || GameRatings.load(game.gameID) != nil)
    }

    func menuActions(for game: Game) -> [GameAction] { GameMenu.actions(for: game, menuState(for: game)) }

    /// The game whose quick menu is open.
    var quickMenuGame: Game? { quickMenu.flatMap { id in games.first { $0.holds(id) } } }

    /// The quick menu of the game at `index`. By pad the highlight starts on its first entry and
    /// stays inside; by mouse there's none, and the menu closes to what was highlighted before.
    func openQuickMenu(at index: Int, byPad: Bool = false) {
        guard quickMenu == nil, games.indices.contains(index) else { return }
        select(index)
        let game = games[index], focus = PadFocus.shared
        quickMenuReturn = focus.focused
        quickMenu = game.id
        if byPad, let first = menuActions(for: game).first {
            focus.focus(GameMenu.padID(first))
        } else {
            focus.clear()
        }
    }

    /// Esc, B, a click beside it – or a choice in it.
    func closeQuickMenu() {
        guard quickMenu != nil else { return }
        quickMenu = nil
        if let back = quickMenuReturn { PadFocus.shared.focus(back) } else { PadFocus.shared.clear() }
        quickMenuReturn = nil
    }

    /// An entry of the list, from either menu.
    func perform(_ action: GameAction, on game: Game) {
        closeQuickMenu()
        // What works on the selection: the game clicked, without having to select it first.
        func pick() {
            if let index = games.firstIndex(where: { $0.holds(game.id) }) { select(index) }
        }
        switch action {
        case .geforceNow, .switchToGame, .play, .download, .resumeDownload, .addForFree:
            pick()
            primaryAction(wantsPlay: action == .play)
        case .tryAnyway:
            pick()
            tryAnyway()
        case .reveal:
            pick()
            revealSelected()
        case .storePage: openStorePage(game)
        case .addLater, .removeLater: toggleLater(game)
        case .pin, .unpin: togglePinned(game)
        case .removeFromHome: removeFromHome(game)
        case .rate: ratingGame = game
        case .move: requestMove(game)
        case .hide, .unhide: toggleHidden(game)
        case .addShortcut: addShortcut(for: game)
        case .showShortcut: NSWorkspace.shared.activateFileViewerSelecting([GameShortcut.appURL(for: game)])
        case .uninstall, .cancelDownload: requestUninstall(game)
        }
    }
}

extension GameMenu {
    /// The pad's name for an entry of the open menu.
    static func padID(_ action: GameAction) -> String { "gamemenu.\(action.rawValue)" }
}
