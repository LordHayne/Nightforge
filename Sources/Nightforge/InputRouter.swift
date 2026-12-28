import AppKit
import GameController

/// Keyboard, trackpad and gamepad navigation. The pad reaches Nightforge in a game too, for the
/// one thing it does there: both sticks held open the overlay (GameOverlay). Everything else waits
/// until Nightforge or the overlay is in front (`reach`).
@MainActor
final class InputRouter {
    private weak var model: LibraryModel?
    private var keyMonitor: Any?
    private var gestureMonitor: Any?
    private var clickMonitor: Any?
    private var swipe = SwipeRecognizer()
    /// Two fingers sideways over Home's stage, counted in games.
    private var stageScroll = StageScroll()
    /// A scroll's events while it isn't clear yet whether it's a swipe (SwipeRecognizer).
    private var heldScroll: [NSEvent] = []
    private var pinch = PinchSteps()
    private var observers: [NSObjectProtocol] = []
    private var repeatTimer: Timer?
    private var held = Step()
    /// The d-pad and left stick of every pad, the one moved last leading (HeldDirections).
    private var directions = HeldDirections<DirectionKey, Step>(rest: Step())
    /// Each pad's right stick, up or down, for scrolling: the one moved last leads.
    private var scrolls = HeldDirections<ObjectIdentifier, Float>(rest: 0)
    private var overlayHold = OverlayHold()
    private var holdTimer: Timer?
    /// ☰ on a card, until it's clear whether it's held (MenuHold).
    private var menuHold = MenuHold()
    /// ⧉, until it's clear whether it's held.
    private var viewHold = MenuHold()
    private var viewHoldTimer: Timer?
    /// ⧉ is down together with ☰ (the overlay's buttons): its release opens no menu.
    private var viewChorded = false
    private var menuHoldTimer: Timer?
    /// A button was down at the last look (for waking Nightforge on a fresh press).
    private var anyDown = false
    private var lastWake: TimeInterval = 0
    /// When the pad last changed with Nightforge in front: a sheet opening soon after shows its highlight.
    private var lastPadUse: TimeInterval = 0
    /// When the pad was last in use, anywhere (PadRules.padUsedLast).
    private static var padUse: TimeInterval?
    /// The right stick scrolls what shows (a game's page, the grid, Settings), smoothly, as fast as
    /// it's pushed: points per second, and the timer that moves it while it's held.
    private var stickScroll: CGFloat = 0
    private var stickScrollTimer: Timer?
    /// What the right stick scrolled in the library and hasn't made a row yet (PadRules.stickRows).
    private var stickRows: CGFloat = 0
    private var parking = PointerParking()
    private var parkingLook: TimeInterval = -.infinity
    /// When the PS or Xbox button went down, in Nightforge.
    private var homeDown: TimeInterval?
    private var homeButtonAllowed = false
    private var homeButtonTaken = false
    private let haptics = PadHaptics()
    /// The on-screen keyboard: its pad and the look at it, 60 times a second while it's open.
    private var keyboardTimer: Timer?
    private weak var keyboardPad: GCExtendedGamepad?
    private var keyboardClosed: TimeInterval = -.infinity
    private var notices = ControllerNotices(started: ProcessInfo.processInfo.systemUptime)
    /// The pad as the Mac's pointer: touchpad, or the right stick on a pad without one.
    private let pointer = PadPointer()

    func start(model: LibraryModel) {
        self.model = model
        GameOverlay.padIdle = {
            GCController.controllers().allSatisfy { controller in controller.extendedGamepad.map { !Self.inUse($0) } ?? true }
        }
        pointer.works = { [weak self] in
            guard let self, self.pointerWorks else { return false }
            self.model?.reachWindowOverGame()  // a finger on the touchpad: the window's app gets the front
            return true
        }
        pointer.stickWorks = { [weak self] in self?.stickIsPointer ?? false }
        ConsoleRest.shared.ends = { [weak self] in self?.someoneThere() }  // the mouse too, which no monitor here watches

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let code = event.keyCode
            let chars = event.charactersIgnoringModifiers ?? ""
            let plain = event.modifierFlags.intersection([.command, .control, .option]).isEmpty
            let command = event.modifierFlags.intersection([.command, .control, .option]) == .command
            let handled = MainActor.assumeIsolated {
                self?.someoneThere()
                if plain, Self.veiled {
                    Self.liftVeil()
                    return true
                }
                if command, chars.lowercased() == "f", self?.curtainCovers != true {
                    self?.model?.focusSearch()
                    return true
                }
                // Before the menu's: with a sheet open, macOS may take no menu command at all (Quit).
                if command, chars.lowercased() == "q" {
                    Quit.now(by: "⌘Q")
                    return true
                }
                // ⌘⌫ like "Move to Trash" in Finder – asks before removing anything.
                if command, code == 51, self?.curtainCovers != true, NSApp.keyWindow?.firstResponder is NSText == false {
                    self?.model?.requestUninstall()
                    return true
                }
                return self?.handleKey(code: code, chars: chars, plain: plain) ?? false
            }
            return handled ? nil : event
        }

        gestureMonitor = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel, .swipe, .magnify]) { [weak self] event in
            let handled = MainActor.assumeIsolated {
                self?.someoneThere()
                return self?.handleGesture(event) ?? false
            }
            return handled ? nil : event
        }
        clickMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
            MainActor.assumeIsolated { self?.someoneThere() }
            return event
        }

        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { [weak self] note in
            let controller = note.object as? GCController
            MainActor.assumeIsolated { self?.attach(controller) }
        })
        observers.append(center.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { [weak self] note in
            let gone = note.object as? GCController
            MainActor.assumeIsolated {
                self?.letGo()
                if let gone, self?.keyboardPad?.controller === gone { self?.closeKeyboard() }  // PadRules.keyboardStays
                self?.pointer.controllerLeft(connected: Set(GCController.controllers().filter { $0 !== gone }
                    .compactMap(\.extendedGamepad).map(ObjectIdentifier.init)))
                self?.haptics.forgetGone()
                self?.refreshConnected()
            }
        })
        // In the background (a game in front) GameController delivers nothing, not even the
        // release of a held stick – without this the selection would run on by itself.
        observers.append(center.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.letGo()
                Self.takeViewButton()
                self?.takeHomeButton(lookAgain: true)
            }
        })
        observers.append(center.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                Self.takeViewButton()
                self?.takeHomeButton(lookAgain: true)
            }
        })
        // A sheet or dialog opened while the pad is in use shows its highlight at once, on its safe
        // default answer (PadFocus.Item.preferred), so the first A already answers.
        observers.append(center.addObserver(forName: NSWindow.didBecomeKeyNotification, object: nil, queue: .main) { [weak self] note in
            let window = note.object as? NSWindow
            MainActor.assumeIsolated { self?.highlightDefault(in: window) }
        })
        // The pad last touched becomes current: its own button labels go into the hints.
        observers.append(center.addObserver(forName: .GCControllerDidBecomeCurrent, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshConnected() }
        })

        GCController.controllers().forEach { attach($0) }
        refreshConnected()
    }

    /// Where the pad's presses go: Nightforge in front, the overlay over a game, or – a game in
    /// front – nowhere, as they belong to the game.
    private enum Reach { case app, overlay, none }

    /// The curtain lies over the levels (PadRules.curtainCovers): nothing under it is reached.
    /// Nor under console mode's opening, whose end any press is.
    private var curtainCovers: Bool {
        PadRules.curtainCovers(raised: GameBackdrop.isRaised, overlay: GameOverlay.isOpen) || Self.veiled
    }

    private var reach: Reach {
        if GameOverlay.isOpen { return .overlay }
        return NSApp.isActive ? .app : .none
    }

    // MARK: - Keyboard

    private func handleKey(code: UInt16, chars: String, plain: Bool) -> Bool {
        guard plain, let model, !model.showingOptions, model.macSetup == nil else { return false }
        // The power sheet: ↑/↓ and Return as with the pad; Esc is its ×, Return on nothing its question's "Cancel".
        if model.showsPowerMenu, let sheet = Self.mainWindow?.attachedSheet, NSApp.keyWindow === sheet {
            return handleSheetKey(code, in: sheet)
        }
        guard let window = NSApp.keyWindow, window.title == "Nightforge" else { return false }
        // The tour's card: Return goes on, Esc leaves, and no other plain key reaches the page behind it.
        if model.showsTour {
            if let press = TourRules.press(forKey: code) { model.tourPress(press) }
            return true
        }
        if model.padKeyboard != nil {
            guard code == 53 else { return false }
            closeKeyboard()
            return true
        }
        // The store's page has the keys: passwords go there. Only Esc is the stage's.
        if let provider = model.signingIn {
            if code == 53 {
                model.cancelSignIn()
                return true
            }
            if (code == 36 || code == 76) && (provider.signsInInItsOwnWindow || model.phoneSignInShown) {
                model.signInPrimary()
                return true
            }
            return false
        }
        // On the curtain as with the pad's B (PadRules.back): calling the start off here only stops
        // Nightforge's wait, Steam starts the game anyway, without a curtain.
        if curtainCovers {
            if code == 53, model.curtainEscapeOpen { model.askAboutStuckStart() }
            return true
        }
        if model.quickMenu != nil { return handleMenuKey(code, in: window, model) }
        if window.firstResponder is NSText { return false }
        if model.showsLauncherCards, !model.topPanelOpen, handleCardKey(code, in: window, model) { return true }
        if model.route.level == .discover, !model.topPanelOpen, handleDiscoverKey(code, chars, in: window, model) { return true }
        if PadRules.panelHasKeys(downloads: model.topPanelOpen, list: model.libraryMenu != nil, lightbox: model.lightbox != nil) {
            return handlePanelKey(code, chars, in: window, model)
        }

        switch code {
        case 123 where model.lightbox != nil: model.lightbox?.step(-1); return true
        case 124 where model.lightbox != nil: model.lightbox?.step(1); return true
        case 123: model.move(-1); return true            // ←
        case 124: model.move(1); return true             // →
        case 126: model.moveRow(-1); return model.showingLibrary // ↑
        case 125: model.moveRow(1); return model.showingLibrary  // ↓
        case 115: model.jump(toStart: true); return true // Pos1
        case 119: model.jump(toStart: false); return true // Ende
        case 36, 76:                                     // Return / Enter
            // On a big screenshot: back to the page.
            if model.lightbox != nil { model.lightbox = nil } else { model.activate() }
            return true
        case 53:                                         // Esc
            if model.lightbox != nil { model.lightbox = nil; return true }
            if model.topPanelOpen { (model.showingDownloads, model.showingUpdates) = (false, false); return true }
            if let menu = model.libraryMenu { model.closeLibraryMenu(menu); return true }
            if model.awaitingSteam { model.cancelLaunch(); return true }
            if model.back() { return true }
            // Nothing to go back from: Esc leaves full screen, as in macOS's – but not console mode (ConsoleMode).
            guard FullScreen.isOn, ConsoleMode.escLeavesFullScreen(consoleMode: model.consoleMode) else { return false }
            FullScreen.toggle()
            return true
        default: break
        }
        switch chars.lowercased() {
        case "o" where model.heroGame.map { $0.install != .inStore } ?? false:
            model.showingOptions = true
            return true
        case "l":
            model.toggleLibrary()
            return true
        case "e":
            model.toggleDiscover()
            return true
        case "i" where !model.route.isDetail && model.heroGame != nil:
            model.openDetail()
            return true
        case "h" where model.route.isDetail:
            if let game = model.selected { model.toggleHidden(game) }
            return true
        case "p" where model.route.isDetail:
            if let game = model.selected { model.togglePinned(game) }
            return true
        case "/":
            model.focusSearch()
            return true
        case "d" where !model.downloads.isEmpty:
            model.showingDownloads.toggle()
            return true
        case "m" where !model.showsFirstStart && model.route != .launchers:
            model.openPowerMenu(byPad: true)
            return true
        default:
            return false
        }
    }

    /// "Discover": the arrows go through it like the pad's (`stepOnDiscover`), Return presses what's highlighted, else opens the
    /// chosen game, F switches a shelf's filter. False for the keys that do the same as everywhere.
    func handleDiscoverKey(_ code: UInt16, _ chars: String, in window: NSWindow, _ model: LibraryModel) -> Bool {
        switch code {
        case 123: stepOnDiscover(dx: -1, dy: 0, in: window, model)
        case 124: stepOnDiscover(dx: 1, dy: 0, in: window, model)
        case 125: stepOnDiscover(dx: 0, dy: 1, in: window, model)
        case 126: stepOnDiscover(dx: 0, dy: -1, in: window, model)
        case 36, 76:
            guard let item = PadFocus.shared.focusedItem(in: window) else { return false }
            item.activate()
        default:
            guard chars.lowercased() == "f", PadRules.filtersShelf(route: model.route, levelsFree: true) else { return false }
            model.toggleDiscoverFilter()
        }
        return true
    }

    /// The four launcher cards: ←/→ between them (↑/↓ reach "Continue"), Return on the one selected,
    /// Esc back. False for the keys they leave alone.
    private func handleCardKey(_ code: UInt16, in window: NSWindow, _ model: LibraryModel) -> Bool {
        switch code {
        case 123: moveAmongCards(-1, 0, in: window, model)
        case 124: moveAmongCards(1, 0, in: window, model)
        case 125: moveAmongCards(0, 1, in: window, model)
        case 126: moveAmongCards(0, -1, in: window, model)
        case 36, 76: PadFocus.shared.focusedItem(in: window)?.activate()
        case 53: model.back()
        default: return false
        }
        return true
    }

    /// A step on the launcher page: among its cards, and up from them to the updates' ring (PadRules.cardsLeave).
    private func moveAmongCards(_ dx: Int, _ dy: Int, in window: NSWindow, _ model: LibraryModel) {
        let focus = PadFocus.shared
        let zone = focus.focusedZone(in: window)
        if zone != .top, focus.move(dx: dx, dy: dy, in: window, within: .panel) { return }
        switch PadRules.cardsLeave(zone, dy: dy, ring: model.updatesBoard.list.open > 0) {
        case .top: focus.focus(UpdatesButton.id)
        case .panel: model.focusLauncherCards()
        default: break
        }
    }

    /// The open downloads panel, the updates' or a chip's list has the keys, as it has the pad (`perform`): the arrows
    /// between its controls, Return on the one highlighted, Esc closes it, and D the downloads as it
    /// opened them. Nothing reaches the games behind it.
    private func handlePanelKey(_ code: UInt16, _ chars: String, in window: NSWindow, _ model: LibraryModel) -> Bool {
        let focus = PadFocus.shared
        switch code {
        case 53:
            if model.topPanelOpen { (model.showingDownloads, model.showingUpdates) = (false, false) } else if let menu = model.libraryMenu { model.closeLibraryMenu(menu) }
        case 123: focus.move(dx: -1, dy: 0, in: window, within: .panel)
        case 124: focus.move(dx: 1, dy: 0, in: window, within: .panel)
        case 125: focus.move(dx: 0, dy: 1, in: window, within: .panel)
        case 126: focus.move(dx: 0, dy: -1, in: window, within: .panel)
        case 36, 76:
            if let item = focus.focusedItem(in: window) { item.activate() } else { focus.move(dx: 0, dy: 1, in: window, within: .panel) }
        default:
            if chars.lowercased() == "d", model.showingDownloads { model.showingDownloads = false }
        }
        return true
    }

    /// The power sheet's lines and answers with the keyboard. What it doesn't take stays the sheet's own (Esc, Tab, Space).
    private func handleSheetKey(_ code: UInt16, in sheet: NSWindow) -> Bool {
        let focus = PadFocus.shared
        switch code {
        case 125: focus.move(dx: 0, dy: 1, in: sheet)
        case 126: focus.move(dx: 0, dy: -1, in: sheet)
        case 123: focus.move(dx: -1, dy: 0, in: sheet)
        case 124: focus.move(dx: 1, dy: 0, in: sheet)
        case 36, 76:
            guard let item = focus.focusedItem(in: sheet) else { return false }
            item.activate()
        default: return false
        }
        return true
    }

    /// An open quick menu has the keys, as it has the pad: ↑/↓ between its entries, Return, Esc.
    private func handleMenuKey(_ code: UInt16, in window: NSWindow, _ model: LibraryModel) -> Bool {
        let focus = PadFocus.shared
        switch code {
        case 53: model.closeQuickMenu()
        case 125: focus.move(dx: 0, dy: 1, in: window, within: .panel)
        case 126: focus.move(dx: 0, dy: -1, in: window, within: .panel)
        case 36, 76:
            if let item = focus.focusedItem(in: window) { item.activate() } else { focus.move(dx: 0, dy: 1, in: window, within: .panel) }
        default: break
        }
        return true
    }

    // MARK: - Trackpad

    /// Two fingers sideways go back and forward like in Safari (when System Settings › Trackpad
    /// has "Swipe between pages" on), three fingers too if it's set to them, and pinching in the
    /// library changes the cover size. True for an event it took.
    private func handleGesture(_ event: NSEvent) -> Bool {
        switch event.type {
        case .scrollWheel: return scrollWheel(event)
        case .swipe: return threeFingerSwipe(event)
        case .magnify: magnify(event); return false
        default: return false
        }
    }

    private func scrollWheel(_ event: NSEvent) -> Bool {
        // Over Home's stage two fingers sideways go through its covers, one game per step; the
        // momentum after them stays there too.
        if let model, model.route == .home, !model.showsFirstStart, event.hasPreciseScrollingDeltas,
           SwipeStage.shared.pointer(Self.topLeft(event), isOn: .stage), mayGesture(event) {
            if event.phase == .began { stageScroll.begin() }
            if event.phase == .began || event.phase == .changed, abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY) {
                let step = stageScroll.add(event.scrollingDeltaX)
                if step != 0 { model.move(step) }
            }
            return true
        }
        let phase: SwipeRecognizer.Phase
        switch event.phase {
        case .began: phase = .began
        case .changed: phase = .changed
        case .ended, .cancelled: phase = .ended
        default: return false  // momentum after the fingers left, a resting finger, a mouse wheel
        }
        if phase == .began {
            heldScroll = []
            guard event.hasPreciseScrollingDeltas, NSEvent.isSwipeTrackingFromScrollEventsEnabled, mayGesture(event) else {
                swipe = SwipeRecognizer()
                return false
            }
        }
        let verdict = swipe.feed(phase, dx: event.scrollingDeltaX, dy: event.scrollingDeltaY) { [weak self] direction in
            self?.swipeAllows(direction, event) ?? false
        }
        switch verdict {
        case .wait:
            heldScroll.append(event)
            return true
        case .scroll:
            guard !heldScroll.isEmpty else { return false }
            // Scrolling after all: what was held back goes on, in order, to what scrolls.
            let held = heldScroll + [event]
            heldScroll = []
            held.forEach { $0.window?.sendEvent($0) }
            return true
        case .swipe(let direction):
            heldScroll = []
            trackSwipe(event, direction)
            return true
        }
    }

    /// Whether a swipe that way may go anywhere now (TrackpadSwipe.allows), Home's rail included.
    private func swipeAllows(_ direction: TrackpadSwipe.Direction, _ event: NSEvent) -> Bool {
        guard let model, mayGesture(event) else { return false }
        let stage = SwipeStage.shared
        let onRail = model.route == .home && stage.pointer(Self.topLeft(event), isOn: .rail)
        return TrackpadSwipe.allows(direction, canGoBack: model.route != .home, canGoForward: model.forwardTarget != nil,
                                    rail: onRail ? stage.railEdges : nil)
    }

    /// Gestures belong to the main window's levels: never to a sheet, a dialog or the downloads
    /// panel, nor to the library's search field under the pointer.
    private func mayGesture(_ event: NSEvent) -> Bool {
        guard let model, let main = Self.mainWindow, event.window === main, dialog == nil, !panelOpen,
              !model.topPanelOpen, !model.showingOptions, model.quickMenu == nil, model.macSetup == nil else { return false }
        return !(model.route == .library && SwipeStage.shared.pointer(Self.topLeft(event), isOn: .search))
    }

    /// Where the pointer is, in SwiftUI's global coordinates (from the window content's top left).
    private static func topLeft(_ event: NSEvent) -> CGPoint {
        guard let content = event.window?.contentView else { return .zero }
        let point = content.convert(event.locationInWindow, from: nil)
        return content.isFlipped ? point : CGPoint(x: point.x, y: content.bounds.height - point.y)
    }

    /// The page follows the fingers until they let go; then the system decides (by how far and
    /// how fast) whether it goes on out and the level changes, or snaps back.
    private func trackSwipe(_ event: NSEvent, _ direction: TrackpadSwipe.Direction) {
        guard let model else { return }
        let from = model.route
        let stage = SwipeStage.shared
        let id = stage.begin(from: from, to: direction == .back ? model.backTarget : model.forwardTarget, direction: direction)
        var completes = false
        // The way is already decided and locked; only how far counts (either sign).
        event.trackSwipeEvent(options: [.lockDirection, .clampGestureAmount],
                              dampenAmountThresholdMin: -1, max: 1) { [weak self] amount, phase, isComplete, stop in
            MainActor.assumeIsolated {
                // Esc, the pad or a dialog got there first: the swipe lets go.
                guard let self, let model = self.model, model.route == from, self.dialog == nil else {
                    stop.pointee = true
                    stage.end(id)
                    return
                }
                stage.move(id, to: abs(amount))
                if phase == .ended { completes = true } else if phase == .cancelled { completes = false }
                guard isComplete else { return }
                if completes { self.finishSwipe(id, direction, from: from) } else { stage.end(id) }
            }
        }
    }

    private func finishSwipe(_ id: Int, _ direction: TrackpadSwipe.Direction, from: Route) {
        guard let model else { return }
        let stage = SwipeStage.shared
        let moved = direction == .back ? model.back() : model.forward()
        if !moved || model.route == from {
            // Back stayed on this level (it dropped the search): the page slides back in.
            stage.slideBack(id)
        }
        // The page left is out of sight; it lets go of the swipe once its fade-out is over.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            stage.end(id)
        }
    }

    /// Three fingers, when System Settings has swiping between pages on them: straight to the
    /// level, without following the fingers.
    private func threeFingerSwipe(_ event: NSEvent) -> Bool {
        guard let model, event.deltaX != 0, mayGesture(event) else { return false }
        return event.deltaX > 0 ? model.back() : model.forward()
    }

    /// Pinching in the library: the covers a size bigger or smaller per step, and it's remembered.
    private func magnify(_ event: NSEvent) {
        guard let model, model.route == .library, mayGesture(event) else { return }
        if event.phase == .began { pinch.begin() }
        let step = pinch.add(event.magnification)
        if step != 0 { CoverSize.current = CoverSize.current.stepped(step) }
    }

    // MARK: - Gamepad

    func refreshConnected() {
        let pads = GCController.controllers().compactMap(\.extendedGamepad)
        model?.controllerConnected = !pads.isEmpty
        let current = GCController.current?.extendedGamepad ?? pads.first
        let symbols = Prefs.padGlyphs == .automatic ? current.map { PadSymbols($0) } : PadSymbols(style: Prefs.padGlyphs)
        if let symbols, model?.padSymbols != symbols { model?.padSymbols = symbols }
        refreshBattery()
    }

    /// Every connected controller, its player number and its battery, for the hint bar
    /// ("1 · DualSense · 80 %"). By player number, so the capsules keep their places (8.11.).
    func refreshBattery() {
        let pads = GCController.controllers().filter { $0.extendedGamepad != nil }
        sayWhatChanged(pads)
        let players = ControllerPlayers.shared.seat(pads, gameOnScreen: model?.gameOnScreen ?? false)
        let statuses = ControllerStatus.inPlayerOrder(pads.map { pad -> ControllerStatus in
            let battery = pad.battery.flatMap { $0.batteryState == .unknown ? nil : $0 }
            return ControllerStatus(name: pad.vendorName ?? pad.productCategory, battery: battery?.batteryLevel,
                                    charging: battery?.batteryState == .charging, player: players[ObjectIdentifier(pad)])
        })
        if model?.controllerStatuses != statuses { model?.controllerStatuses = statuses }
    }

    /// A controller came, went or runs low: said once, also over a game (ControllerNotices).
    private func sayWhatChanged(_ controllers: [GCController]) {
        let pads = controllers.map { pad in
            ControllerNotices.Pad(id: ObjectIdentifier(pad), name: ControllerStatus.shortName(pad.vendorName ?? pad.productCategory),
                                  battery: pad.battery.flatMap { $0.batteryState == .unknown ? nil : $0.batteryLevel },
                                  charging: pad.battery?.batteryState == .charging)
        }
        for notice in notices.update(pads, now: ProcessInfo.processInfo.systemUptime) {
            let title: String, detail: String
            switch notice {
            case let .connected(name, battery):
                title = L10n.t("%@ connected", name)
                detail = battery.map { L10n.t("Battery %ld%%", $0) } ?? ""
            case let .lost(name):
                title = L10n.t("%@ disconnected", name)
                detail = L10n.t("Turn it on again to carry on.")
            case let .low(name, percent):
                title = L10n.t("%@: battery at %ld%%", name, percent)
                detail = L10n.t("Time to charge it soon.")
            }
            GameHint.show(title: title, detail: detail, on: GameDisplay.gameScreen)
        }
    }

    private func attach(_ controller: GCController?) {
        guard let pad = controller?.extendedGamepad else { return }
        refreshConnected()
        model?.padArrivedLate()
        // In a game too, for the hold that opens the overlay. Only once a controller is there:
        // SDL saw crashes when it was set before.
        if !GCController.shouldMonitorBackgroundEvents { GCController.shouldMonitorBackgroundEvents = true }
        Self.takeViewButton()
        takeHomeButton(lookAgain: true)
        pointer.attach(pad)
        pointerAfterConnecting()
        if HomeButtonSetup.exists, let home = pad.controller?.physicalInputProfile.buttons[GCInputButtonHome] {
            home.pressedChangedHandler = { [weak self] _, _, pressed in
                MainActor.assumeIsolated { self?.homeButton(pressed) }
            }
        }

        // D-pad and left stick both move in all four directions, repeating while held.
        // Held per pad (HeldDirections): with two pads, one at rest doesn't let go of what the other holds.
        let padID = ObjectIdentifier(pad)
        pad.dpad.valueChangedHandler = { [weak self] _, x, y in
            MainActor.assumeIsolated { self?.steer(.dpad, pad: padID, x: x, y: y) }
        }
        pad.leftThumbstick.valueChangedHandler = { [weak self] _, x, y in
            MainActor.assumeIsolated { self?.steer(.stick, pad: padID, x: x, y: y) }
        }
        pad.rightThumbstick.valueChangedHandler = { [weak self, weak pad] _, x, y in
            MainActor.assumeIsolated {
                guard let self else { return }
                // Under the dead zone a stick is at rest: its jitter doesn't take the lead from one that scrolls.
                self.scrollWithStick(self.scrolls.set(Self.stickSpeed(y) == 0 ? 0 : y, for: padID))
                if let pad { self.pointer.stick(x: x, y: y, on: pad) }
            }
        }
        // X: the selected game's page (A on Home plays it).
        pad.buttonX.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            MainActor.assumeIsolated {
                if self?.model?.signingIn != nil {
                    self?.model?.switchSignInWay()
                    return
                }
                guard let self, let model = self.model, self.levelsFree else { return }
                // On a shelf of "Discover" it's the filter's: what's chosen there opens with A.
                if PadRules.filtersShelf(route: model.route, levelsFree: true) { model.toggleDiscoverFilter() } else { model.openDetail() }
            }
        }
        // A presses the highlighted control (PadFocus). Otherwise, in a dialog or sheet, A and B
        // are its Return and Esc: confirm, or cancel and close.
        pad.buttonA.pressedChangedHandler = { [weak self, weak pad] _, _, pressed in
            guard pressed else { return }
            MainActor.assumeIsolated {
                if self?.keyboardHasPad == true { return }
                if self?.answerQuestion(.ok) == true { return }
                // The tour's card: A goes on, and starts no game behind it.
                if self?.reach == .app, self?.model?.showsTour == true {
                    self?.feel(.confirm, on: pad?.controller)
                    self?.model?.tourPress(.next)
                    return
                }
                // On the stage A is the stage's own (SignInStage), and nothing else: the row under it
                // keeps its highlight.
                if self?.model?.signingIn != nil {
                    self?.model?.signInPrimary()
                    return
                }
                // The curtain's Restart under a game whose full screen hides it: the pad's line says A (the rule of 15.11.2026).
                if self?.model?.restartsHiddenGame() == true { return }
                guard self?.reach != Reach.none, self?.curtainCovers != true else { return }
                self?.feel(.confirm, on: pad?.controller)
                // The overlay has A to itself, not the big screenshot under it.
                if self?.reach != .overlay, self?.model?.lightbox != nil, self?.dialog == nil {
                    self?.model?.lightbox = nil  // A on a big screenshot: back to the page
                } else if let key = GameOverlay.window ?? NSApp.keyWindow, let item = PadFocus.shared.focusedItem(in: key) {
                    if key === GameOverlay.window { GameLog.note("Overlay: A on \(PadFocus.shared.focused ?? "?")") }
                    if PadRules.confirmOpensKeyboard(highlight: PadFocus.shared.focused), key === Self.mainWindow, let pad {
                        self?.openKeyboard(pad)
                    } else {
                        item.activate()
                    }
                } else if let window = self?.padWindow, window !== Self.mainWindow {
                    // Nothing highlighted yet: the first press shows where you are, it doesn't save.
                    if window === GameOverlay.window { GameLog.note("Overlay: A with no button highlighted") }
                    PadFocus.shared.move(dx: 0, dy: 1, in: window)
                } else if let dialog = self?.dialog {
                    Self.press(36, "\r", in: dialog)
                } else {
                    self?.primary()
                }
            }
        }
        pad.buttonB.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            MainActor.assumeIsolated {
                if Self.veiled { return }
                if self?.answerQuestion(.cancel) == true { return }
                // A store's own window has the front while it signs in: B still takes the stage down.
                guard let self, let model = self.model, self.reach != .none || model.signingIn != nil || model.curtainEscapeOpen, !self.keyboardHasPad else { return }
                if self.reach == .app, model.showsTour {
                    model.tourPress(.skip)
                    return
                }
                let main = Self.mainWindow
                let highlight = NSApp.keyWindow.map { $0 === main && PadFocus.shared.focusedItem(in: $0) != nil } ?? false
                // One press, one level: the innermost thing open goes first.
                var open = model.openThings(highlight: highlight)
                (open.overlay, open.sheet, open.modal) = (self.reach == .overlay, self.dialog != nil, NSApp.modalWindow != nil)
                switch PadRules.back(open) {
                case .overlay: GameOverlay.back()
                case .signIn: model.cancelSignIn()
                case .quickMenu: model.closeQuickMenu()
                case .lightbox: model.lightbox = nil
                case .list: model.libraryMenu.map(model.closeLibraryMenu)
                case .downloads: model.closeTopPanel()
                case .highlight: PadFocus.shared.clear()  // from the buttons back to the games
                case .options: model.showingOptions = false
                case .sheet:
                    guard let dialog = self.dialog else { return }
                    // A window of its own (Settings) closes; a sheet or alert cancels.
                    if dialog.sheetParent == nil, NSApp.modalWindow == nil {
                        dialog.performClose(nil)
                    } else {
                        Self.press(53, "\u{1B}", in: dialog)
                    }
                case .cancelLaunch: model.cancelLaunch()  // stop waiting for a game Steam hasn't started
                case .level: model.back()  // like Esc: a level up, a search dropped first
                case .curtainEscape: model.askAboutStuckStart()
                case .nothing: break  // the curtain is up
                }
            }
        }
        // Y: the list of open updates while there are some (or it is open), else search, in the library's header (from Home too).
        pad.buttonY.pressedChangedHandler = { [weak self, weak pad] _, _, pressed in
            guard pressed else { return }
            MainActor.assumeIsolated {
                // The updates' own list doesn't keep Y away: it opened it, and closes it (PadRules.yActs).
                guard let self, let model = self.model, !model.showsFirstStart, let pad,
                      PadRules.yActs(inFront: self.reach == .app, sheet: self.dialog != nil, panels: self.panels) else { return }
                if PadRules.yButton(openUpdates: model.updatesBoard.list.open, listShowing: model.showingUpdates) == .updates {
                    model.toggleUpdates(byPad: true)
                    return
                }
                self.openKeyboard(pad)
            }
        }
        // ⧉: the power sheet, on its release (it may be the start of ☰ + ⧉).
        pad.buttonOptions?.pressedChangedHandler = { [weak self, weak pad] _, _, pressed in
            MainActor.assumeIsolated { self?.viewButton(pressed, menuDown: pad?.buttonMenu.isPressed ?? false) }
        }
        // ☰: the selected game's options, as on Xbox and PlayStation; held on a card, its quick menu.
        pad.buttonMenu.pressedChangedHandler = { [weak self] _, _, pressed in
            MainActor.assumeIsolated { self?.menuButton(pressed) }
        }
        // L1 always to Home, R1 always to the library (the chips beside the top bar's switch).
        pad.leftShoulder.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            MainActor.assumeIsolated { self?.goSection(.l1) }
        }
        pad.rightShoulder.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            MainActor.assumeIsolated { self?.goSection(.r1) }
        }
        // L2/R2: first and last game, like Home and End on the keyboard.
        pad.leftTrigger.pressedChangedHandler = { [weak self, weak pad] _, _, pressed in
            MainActor.assumeIsolated {
                if let pad, self?.pointer.trigger(.l2, pressed: pressed, on: pad) == true { return }
                if pressed { self?.jump(toStart: true) }
            }
        }
        pad.rightTrigger.pressedChangedHandler = { [weak self, weak pad] _, _, pressed in
            MainActor.assumeIsolated {
                if let pad, self?.pointer.trigger(.r2, pressed: pressed, on: pad) == true { return }
                if pressed { self?.jump(toStart: false) }
            }
        }
        // R3 held, in the library by name: the d-pad and left stick go from letter to letter (LetterJump).
        pad.rightThumbstickButton?.pressedChangedHandler = { [weak self, weak pad] _, _, pressed in
            MainActor.assumeIsolated { if let pad { self?.letterButton(pressed, on: pad) } }
        }
        // Both sticks held for two seconds open the overlay over a game, and close it again.
        pad.valueChangedHandler = { [weak self] gamepad, _ in
            MainActor.assumeIsolated { self?.watchHold(gamepad) }
        }
    }

    /// The model's look pauses for long while nobody is there; whoever comes back ends that (Steam wakes, the drives).
    var returnWatch = ReturnWatch()
    private func someoneThere() {
        if returnWatch.cameBack() { model?.lookNow() }
    }

    private func watchHold(_ pad: GCExtendedGamepad) {
        let now = ProcessInfo.processInfo.systemUptime
        if reach == .app { lastPadUse = now }
        if reach == .app, Self.pressed(pad) || (ConsoleRest.shared.on && Self.inUse(pad)) { Self.liftVeil() }
        if Self.inUse(pad) {
            Self.padUse = now
            someoneThere()
            GameOverlay.padHeard()
            parkPointerIfDue(padInUse: true)
        }
        // The pad in use with Nightforge or its overlay in front: the pointer hides until the mouse
        // moves, as on a console. In a game it's the game's.
        if PadRules.hidesPointer(inFront: reach == .app, overlay: reach == .overlay, inUse: Self.inUse(pad)), !pointer.isMouse {
            NSCursor.setHiddenUntilMouseMoves(true)
        }
        wakeIfIdle(pad, now: now)
        if pad.buttonOptions?.isPressed == true && pad.buttonMenu.isPressed { viewChorded = true }
        if Self.holdsChord(pad) { LetterJump.shared.cancel() }  // L3 + R3: the overlay's, not the letters'
        let pressed = OverlayHold.stillHeld(thisPad: Self.holdsChord(pad), holdUnderWay: overlayHold.since != nil,
                                            anyPad: GCController.controllers().compactMap(\.extendedGamepad).contains(where: Self.holdsChord))
        let held = overlayHold.since != nil
        if overlayHold.update(pressed: pressed, now: now) {
            haptics.stopHold()
            feel(.overlayOpens, on: pad.controller)
            if GameOverlay.isOpen {
                GameOverlay.resume()
            } else if GamePageNote.isShown {
                model?.showGamePage()
            } else {
                openOverlay()
            }
        } else if !held, overlayHold.since != nil {
            feel(.overlayHold, on: pad.controller)
            GamePageNote.holdBegan()
        } else if held, overlayHold.since == nil {
            haptics.stopHold()
        }
        // Nothing changes on the pad while buttons are only held: a look when two seconds are up.
        holdTimer?.invalidate()
        holdTimer = nil
        guard let due = overlayHold.due else { return }
        holdTimer = Timer.scheduledTimer(withTimeInterval: max(0, due - now) + 0.01, repeats: false) {
            [weak self, weak pad] _ in
            MainActor.assumeIsolated {
                guard let self, let pad else { return }
                self.watchHold(pad)
            }
        }
    }

    private func letterButton(_ pressed: Bool, on pad: GCExtendedGamepad) {
        let id = ObjectIdentifier(pad)
        guard pressed else { return LetterJump.shared.release(id) }
        guard let model, levelsFree, !keyboardHasPad, model.offersLetterJump, pad.leftThumbstickButton?.isPressed != true
        else { return }
        PadFocus.shared.clear()  // from the buttons back to the games
        scrolls.clear()
        scrollWithStick(0)
        LetterJump.shared.press(id)
    }

    /// A or B, when a Windows game stands at a question (PadAnswer).
    private func answerQuestion(_ choice: PadAnswer.Choice) -> Bool {
        guard let model, PadAnswer.takes(asking: model.windowsQuestion != nil, helperThere: PadAnswerRun.available, overlay: reach == .overlay)
        else { return false }
        model.answerQuestion(choice)
        return true
    }

    private func openKeyboard(_ pad: GCExtendedGamepad) {
        guard let model, model.openPadKeyboard() != nil else { return }
        letGo()
        keyboardPad = pad
        model.padKeyboard?.arrive(Self.keyboardInput(pad))  // the A that opened it is still down: it types nothing
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.lookAtKeyboardPad() }
        }
        RunLoop.main.add(timer, forMode: .common)
        keyboardTimer = timer
    }

    /// The keyboard reads the pad by itself, a look ahead of the buttons' own handlers: what closed
    /// it (☰, A or R2 on its Done key, B) mustn't reach the page behind it a moment later.
    private var keyboardHasPad: Bool {
        model?.padKeyboard != nil || ProcessInfo.processInfo.systemUptime - keyboardClosed < 0.3
    }

    private func closeKeyboard() {
        keyboardClosed = ProcessInfo.processInfo.systemUptime
        keyboardTimer?.invalidate()
        keyboardTimer = nil
        keyboardPad = nil
        model?.closePadKeyboard()
    }

    /// The keyboard takes the whole pad while it's open. Without the pad or Nightforge in front it closes.
    private func lookAtKeyboardPad() {
        guard let model, let session = model.padKeyboard, let pad = keyboardPad,
              PadRules.keyboardStays(padConnected: GCController.controllers().contains { $0.extendedGamepad === pad }, inFront: reach == .app)
        else { return closeKeyboard() }
        for event in session.feed(Self.keyboardInput(pad)) {
            switch event {
            case let .hover(side, _): feel(.keyHover, on: pad.controller, hand: side)
            case let .typed(side, _): feel(.keyTyped, on: pad.controller, hand: side)
            case .submit, .close: closeKeyboard()
            }
        }
        if model.searchText != session.board.text { model.searchText = session.board.text }
    }

    private static func keyboardInput(_ pad: GCExtendedGamepad) -> PadKeyboard.Input {
        var input = PadKeyboard.Input(now: ProcessInfo.processInfo.systemUptime)
        if let touch = Touchpad(pad)?.sample(now: input.now) {
            input.primary = touch.primary
            input.secondary = touch.secondary
            input.touchClick = touch.clicked
        }
        input.leftStick = CGPoint(x: CGFloat(pad.leftThumbstick.xAxis.value), y: CGFloat(pad.leftThumbstick.yAxis.value))
        input.rightStick = CGPoint(x: CGFloat(pad.rightThumbstick.xAxis.value), y: CGFloat(pad.rightThumbstick.yAxis.value))
        input.dpad = CGPoint(x: CGFloat(pad.dpad.xAxis.value), y: CGFloat(pad.dpad.yAxis.value))
        input.l2 = pad.leftTrigger.value
        input.r2 = pad.rightTrigger.value
        input.l1 = pad.leftShoulder.isPressed
        input.r1 = pad.rightShoulder.isPressed
        input.l3 = pad.leftThumbstickButton?.isPressed ?? false
        input.r3 = pad.rightThumbstickButton?.isPressed ?? false
        input.a = pad.buttonA.isPressed
        input.b = pad.buttonB.isPressed
        input.menu = pad.buttonMenu.isPressed
        return input
    }

    /// A moment on the pad's motors, if it's one to feel now (PadHapticRules). `controller`: nil for the one last used.
    func feel(_ moment: PadHapticRules.Moment, on controller: GCController? = nil, hand: PadKeyboard.Side? = nil) {
        guard PadHapticRules.plays(moment, setting: Prefs.padHaptics, inFront: reach == .app, overlay: reach == .overlay,
                                   padUsedLast: Self.padUsedLast) else { return }
        haptics.play(moment, on: controller, hand: hand)
    }

    /// ⧉ down or up: let go on its own, it opens or closes the power sheet (PadRules.viewButton).
    private func viewButton(_ pressed: Bool, menuDown: Bool) {
        let now = ProcessInfo.processInfo.systemUptime
        guard pressed else {
            defer { viewChorded = false }
            return settleViewHold(down: false, now: now)
        }
        viewChorded = menuDown
        viewHold.press(now: now)
        viewHoldTimer?.invalidate()
        viewHoldTimer = Timer.scheduledTimer(withTimeInterval: MenuHold.seconds + 0.01, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.settleViewHold(down: true, now: ProcessInfo.processInfo.systemUptime) }
        }
    }

    private func settleViewHold(down: Bool, now: TimeInterval) {
        let press = viewHold.update(down: down, now: now, chord: viewChorded)
        if viewHold.since == nil {
            viewHoldTimer?.invalidate()
            viewHoldTimer = nil
        }
        guard press != .none, let model, reach == .app, model.signingIn == nil else { return }
        let others = dialog != nil || model.topPanelOpen || model.libraryMenu != nil || model.quickMenu != nil || model.lightbox != nil
            || keyboardHasPad || curtainCovers || model.showsTour
        switch PadRules.viewButton(menuOpen: model.showsPowerMenu, levelsFree: !others && reach == .app,
                                   firstStart: model.showsFirstStart, cards: model.showsLauncherCards, chorded: viewChorded,
                                   held: press == .long) {
        case .open: model.openPowerMenu(byPad: true)
        case .close: model.closePowerMenu()
        case .settings: model.openSettings()
        case .nothing: break
        }
    }

    /// ⧉ is Nightforge's while it's in front (PadRules.takesViewButton): a system gesture on it (a
    /// DualSense's screenshot) waits until Nightforge isn't. Only buttons the system has a gesture on.
    static func takeViewButton() {
        let takes = PadRules.takesViewButton(active: NSApp.isActive, overlay: GameOverlay.isOpen)
        for controller in GCController.controllers() {
            guard let view = controller.extendedGamepad?.buttonOptions, view.isBoundToSystemGesture else { continue }
            let state: GCControllerElement.SystemGestureState = takes ? .disabled : .enabled
            if view.preferredSystemGestureState != state { view.preferredSystemGestureState = state }
        }
    }

    /// macOS 27: the PS or Xbox button is Nightforge's while it's in front and no game runs, once
    /// it's allowed (HomeButtonSetup). Asked for here, as macOS's header says, and given back for a game.
    /// `lookAgain`: what System Settings say may have changed. Called every few seconds too, for a game that starts.
    func takeHomeButton(lookAgain: Bool = false) {
        guard HomeButtonSetup.exists, let model else { return }
        let controllers = GCController.controllers()
        guard !controllers.isEmpty else { return }
        if lookAgain { homeButtonAllowed = HomeButtonSetup.appMayHaveButton() }
        let takes = HomeButtonSetup.takesButton(exists: true, active: NSApp.isActive, overlay: GameOverlay.isOpen, gameOn: model.gameOnScreen,
                                                allowed: homeButtonAllowed, asked: UserDefaults.standard.bool(forKey: Prefs.Keys.homeButtonAsked))
        homeButtonTaken = takes
        for controller in controllers {
            guard let home = controller.physicalInputProfile.buttons[GCInputButtonHome], home.isBoundToSystemGesture else { continue }
            let state: GCControllerElement.SystemGestureState = takes ? .disabled : .enabled
            if home.preferredSystemGestureState != state { home.preferredSystemGestureState = state }
        }
    }

    /// Settings' Set Up: the first time it asks for the button, and macOS puts its question then, with
    /// the player at the Mac. Refused or never answered, the page in System Settings is the way.
    func askForHomeButton() {
        if UserDefaults.standard.bool(forKey: Prefs.Keys.homeButtonAsked), !HomeButtonSetup.appMayHaveButton() {
            HomeButtonSetup.openSettings(.shortPress)
            return
        }
        UserDefaults.standard.set(true, forKey: Prefs.Keys.homeButtonAsked)
        takeHomeButton(lookAgain: true)
    }

    /// A short press on the PS or Xbox button in Nightforge: to Home, from wherever it is. Held,
    /// it's macOS's long press. Not behind the curtain, a sheet or the keyboard.
    private func homeButton(_ pressed: Bool) {
        let now = ProcessInfo.processInfo.systemUptime
        guard !pressed else {
            homeDown = now
            return
        }
        defer { homeDown = nil }
        guard homeButtonTaken, let down = homeDown, HomeButtonSetup.isShortPress(held: now - down), !GameBackdrop.isRaised, let model,
              reach == .app, dialog == nil, !panelOpen, !model.showsFirstStart
        else { return }
        model.goHome()
    }

    /// A controller came: the pointer goes as it does when the pad is used, unless the mouse is in hand.
    private func pointerAfterConnecting() {
        guard Self.mouseIdle >= PointerParking.mouseQuiet, !pointer.isMouse else { return }
        if PadRules.hidesPointer(inFront: reach == .app, overlay: reach == .overlay, inUse: true) { NSCursor.setHiddenUntilMouseMoves(true) }
        parkPointerIfDue(padInUse: true)
    }

    /// The curtain comes up for a game's start (LibraryModel.raiseCurtain).
    func gameStarts() { parking.gameStarts() }

    /// The curtain went down on the game and the pad was used last: the pointer leaves the picture
    /// without waiting for the next press.
    func parkPointerForGame() { parkPointerIfDue(padInUse: Self.padUsedLast, curtainGoing: true) }

    /// The curtain still up, the game in front with its picture and nobody asking (LibraryModel.pointerUnderCurtain):
    /// the pointer out of the picture as well, not left on the curtain until it sinks (23.11.2026).
    func parkPointerUnderCurtain() { parkPointerIfDue(padInUse: Self.padUsedLast, curtainGoing: true) }

    /// The pad in use with a game in front: the pointer out of the picture (PointerParking). At most
    /// twice a second, as this runs beside a game: a stick reports hundreds of times. `curtainGoing`: the
    /// curtain was just lowered and still fades, or stands over a game in front with its picture (PointerParking.overGame).
    private func parkPointerIfDue(padInUse: Bool, curtainGoing: Bool = false) {
        guard padInUse, let model else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - parkingLook >= 0.5 else { return }
        parkingLook = now
        let steered = parking.gameSteers
        defer { if parking.gameSteers, !steered { GameLog.note("Pointer: the game sets it itself, left to it") } }
        guard parking.parksNow(padInUse: true, now: now, mouseAgo: Self.mouseIdle,
                               pointerInUse: pointer.isMouse || pointer.touchedRecently(now: now), setting: Prefs.parkPointer,
                               overGame: reach == .none && PointerParking.overGame(gameInFront: Self.gameHasTheFront(model), playing: model.gamePlaying,
                                                                                   curtainUp: GameBackdrop.isRaised, curtainGoing: curtainGoing),
                               question: model.windowsQuestion != nil || model.crashReportUp || model.overGame != nil || PadPointer.macOSAsks,
                               curtain: curtainGoing, stillParked: Self.pointerIsParked()),
              let location = CGEvent(source: nil)?.location
        else { return }
        var display: CGDirectDisplayID = 0
        var count: UInt32 = 0
        guard CGGetDisplaysWithPoint(location, 1, &display, &count) == .success, count == 1 else { return }
        CGWarpMouseCursorPosition(PointerParking.place(on: CGDisplayBounds(display)))
        GameLog.note("Pointer: moved out of the game's picture, the pad is in use")
    }

    /// The pointer lies where PointerParking put it (a game may have moved it back into its picture).
    private static func pointerIsParked() -> Bool {
        guard let location = CGEvent(source: nil)?.location else { return true }
        var display: CGDirectDisplayID = 0
        var count: UInt32 = 0
        guard CGGetDisplaysWithPoint(location, 1, &display, &count) == .success, count == 1 else { return true }
        return PointerParking.isParked(at: location, on: CGDisplayBounds(display))
    }

    /// The app in front is a game, or the one Nightforge runs (a Mac game needn't say that it's one).
    private static func gameHasTheFront(_ model: LibraryModel) -> Bool {
        guard let front = NSWorkspace.shared.frontmostApplication?.processIdentifier else { return false }
        return frontAppIsGame() || model.running.values.contains(front)
    }

    /// ☰ down or up (MenuHold): with a card selected it waits to see whether it's held.
    private func menuButton(_ pressed: Bool) {
        guard !keyboardHasPad else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard pressed else { return settleMenuHold(down: false, now: now) }
        guard selectedCard != nil else { return openOptions() }
        menuHold.press(now: now)
        menuHoldTimer?.invalidate()
        menuHoldTimer = Timer.scheduledTimer(withTimeInterval: MenuHold.seconds + 0.01, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.settleMenuHold(down: true, now: ProcessInfo.processInfo.systemUptime) }
        }
    }

    private func settleMenuHold(down: Bool, now: TimeInterval) {
        switch menuHold.update(down: down, now: now, chord: overlayHold.since != nil) {
        case .none: break
        case .short: openOptions()
        case .long:
            if let index = selectedCard { model?.openQuickMenu(at: index, byPad: true) }
        }
        if menuHold.since == nil {
            menuHoldTimer?.invalidate()
            menuHoldTimer = nil
        }
    }

    /// The selected game when it's a card in front of the player: on Home or in the library, with
    /// nothing open over them.
    private var selectedCard: Int? {
        guard levelsFree, let model, !model.showsFirstStart, !model.route.isDetail, model.heroGame != nil else { return nil }
        return model.selectedIndex
    }

    private func goSection(_ shoulder: PadPart) {
        guard let model else { return }
        // Settings in front: its tabs.
        if reach == .app, model.showingSettings, NSApp.modalWindow == nil, let sheet = Self.mainWindow?.attachedSheet,
           NSApp.keyWindow === sheet {
            model.stepSettingsTab(shoulder)
            return
        }
        guard let target = Self.section(for: shoulder, route: model.route, inFront: reach == .app,
                                        dialog: dialog != nil || panelOpen, firstStart: model.showsFirstStart)
        else { return }
        model.go(to: target)
    }

    /// L2/R2: the first and last game; on a game's page its top (Play) and its end; on a shelf of "Discover" the one beside it.
    private func jump(toStart: Bool) {
        guard levelsFree, !keyboardHasPad, let model else { return }
        // Console mode's library: the shelf beside this one, the covers under the highlight.
        if model.route == .library, model.consoleSurface, model.searchText.isEmpty, !model.showingHidden {
            if model.stepShelf(toStart ? -1 : 1) { PadFocus.shared.clear() }
            return
        }
        if case .shelf(let row) = model.route {
            if let next = DiscoverTab.shelf(toStart ? -1 : 1, from: row) { model.openShelf(next) }
            return
        }
        guard model.route.isDetail, let main = Self.mainWindow else { return model.jump(toStart: toStart) }
        PadFocus.shared.pageEnd(down: !toStart, in: main)
        if toStart { PadFocus.shared.focus("play") } else { PadFocus.shared.clear() }
    }

    /// Where L1 and R1 go: one section to the left or right of the one the header shows – from a game's page too. Nowhere past
    /// the first and the last one, nor in a sheet, the downloads, the first start or a game.
    nonisolated static func section(for shoulder: PadPart, route: Route, inFront: Bool, dialog: Bool, firstStart: Bool) -> Route.Level? {
        guard inFront, !dialog, !firstStart, shoulder == .l1 || shoulder == .r1 else { return nil }
        return route.level.next(shoulder == .l1 ? -1 : 1)
    }

    /// A button is down (not a stick, which never lies quite still).
    private static func pressed(_ pad: GCExtendedGamepad) -> Bool {
        [pad.buttonA, pad.buttonB, pad.buttonX, pad.buttonY, pad.buttonMenu, pad.leftShoulder, pad.rightShoulder].contains { $0.isPressed }
            || abs(pad.dpad.xAxis.value) > 0.5 || abs(pad.dpad.yAxis.value) > 0.5
    }

    /// No game, another app in front: a fresh press brings Nightforge, as Big Picture does from the
    /// sofa. Not while a game runs, nor over another app that's a game – the pad is the game's.
    private func wakeIfIdle(_ pad: GCExtendedGamepad, now: TimeInterval) {
        let down = Self.pressed(pad)
        defer { anyDown = down }
        if down, !anyDown, DisplayWake.wakes(freshPress: true, displayAsleep: DisplayWake.displayAsleep) { DisplayWake.declareUse() }
        guard down, !anyDown, now - lastWake > 2, let model, model.signingIn == nil,
              Self.wakes(inFront: NSApp.isActive, overlayOpen: GameOverlay.isOpen, gameOn: model.gameOnScreen,
                         frontIsGame: Self.frontAppIsGame())
        else { return }
        lastWake = now
        model.comeForward()
        NSApp.windows.first { $0.title == "Nightforge" }?.makeKeyAndOrderFront(nil)
    }

    /// The pointer hidden until the mouse moves, when the pad was used last: called while Nightforge
    /// or its overlay still has the front, it stays hidden over the game that gets it.
    static func hidePointerForGame() {
        guard padUsedLast else { return }
        NSCursor.setHiddenUntilMouseMoves(true)
    }

    /// The pointer into Steam's window for its question, at the middle of its top edge and on no button
    /// (PadPointerRules.questionPointer): only moved (no event, no click), and only for whoever plays with the pad.
    /// A click there is held back until the player has moved it (PointerDriver.placedAt).
    static func bringPointer(into window: CGRect) {
        guard padUsedLast else { return }
        let point = PadPointerRules.questionPointer(in: window)
        CGWarpMouseCursorPosition(point)
        PointerDriver.placedAt = point
        NSCursor.setHiddenUntilMouseMoves(false)
    }

    /// The same with another app in front – the game, under the curtain or handed the front: macOS
    /// hides it only for the app with the keys and the window under the pointer. So Nightforge has
    /// both for a moment – a sheer panel over the pointer's screen, as the overlay is when Continue
    /// Playing closes it – and the game is without its keys for 50 ms. A one-point panel, one the mouse passes through (as the
    /// curtain), no keys or no wait: the pointer stayed (probe on 1.11.). So never over a game that shows
    /// its picture: without its keys, a Windows game in full screen minimises itself (GameStage).
    static func hidePointerOverGame() { pointerOverGame(hidden: true) }

    /// Shown again over the game, for a question of its own that only the mouse answers.
    static func showPointerOverGame() { pointerOverGame(hidden: false) }

    private static func pointerOverGame(hidden: Bool) {
        let mouse = NSEvent.mouseLocation
        guard !hidden || padUsedLast, !GameOverlay.isOpen,
              let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) })
        else { return }
        GameLog.note("Pointer: the sheer panel takes the keys from \(NSWorkspace.shared.frontmostApplication?.localizedName ?? "nobody")")
        let panel = pointerPanel ?? makePointerPanel()
        pointerPanel = panel
        panel.setFrame(screen.frame, display: false)
        panel.orderFrontRegardless()
        panel.makeKey()
        Task {
            try? await Task.sleep(for: .milliseconds(50))
            NSCursor.setHiddenUntilMouseMoves(hidden)
            panel.orderOut(nil)
        }
    }

    /// An app coming to the front brings the pointer back – the game handed the front, the next app
    /// and Nightforge on the way back (1.11.): hidden again a moment later, once it's Nightforge.
    /// Not over another app: Steam Helper, coming up as a Mac game ends, lost its keys five times
    /// in a row to the sheer panel (8.11.).
    static func hidePointerSoon() {
        Task {
            try? await Task.sleep(for: .milliseconds(300))
            if NSApp.isFrontmost { hidePointerForGame() }
        }
    }

    /// Console mode's opening or its rest picture stands before the page: a press ends it and does nothing else.
    private static var veiled: Bool { ConsoleOpening.shared.takesPresses || ConsoleRest.shared.takesPresses }

    private static func liftVeil() {
        ConsoleOpening.shared.skip()
        ConsoleRest.shared.end()
    }

    /// Seconds since anyone touched the pad, the mouse or the keyboard.
    static var secondsSinceUse: TimeInterval {
        let any = CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: CGEventType(rawValue: ~0)!)
        return min(any, padUse.map { ProcessInfo.processInfo.systemUptime - $0 } ?? .infinity)
    }

    static var padUsedLast: Bool {
        PadRules.padUsedLast(padAgo: padUse.map { ProcessInfo.processInfo.systemUptime - $0 }, mouseAgo: mouseIdle)
    }

    /// Seconds since the mouse or trackpad itself moved, clicked or scrolled: the hardware's own
    /// events, not a pointer a game moves (Wine warps it) nor the screens rearranged under it.
    static var mouseIdle: TimeInterval {
        [CGEventType.mouseMoved, .leftMouseDragged, .leftMouseDown, .rightMouseDown, .scrollWheel]
            .map { CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: $0) }
            .min() ?? .infinity
    }

    private static var pointerPanel: NSPanel?

    private static func makePointerPanel() -> NSPanel {
        let panel = PointerPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = NSColor.black.withAlphaComponent(0.01)  // clear, the mouse would pass through
        panel.hasShadow = false
        panel.animationBehavior = .none
        panel.isExcludedFromWindowsMenu = true
        return panel
    }

    private static func holdsChord(_ pad: GCExtendedGamepad) -> Bool {
        OverlayHold.chord(leftStick: pad.leftThumbstickButton?.isPressed, rightStick: pad.rightThumbstickButton?.isPressed,
                          menu: pad.buttonMenu.isPressed, view: pad.buttonOptions?.isPressed ?? false)
    }

    /// A button down or a stick or the d-pad pushed – not a resting stick's noise.
    private static func inUse(_ pad: GCExtendedGamepad) -> Bool {
        let buttons: [GCControllerButtonInput?] = [pad.buttonA, pad.buttonB, pad.buttonX, pad.buttonY, pad.buttonMenu,
                                                   pad.buttonOptions, pad.leftShoulder, pad.rightShoulder, pad.leftTrigger,
                                                   pad.rightTrigger, pad.leftThumbstickButton, pad.rightThumbstickButton]
        let axes = [pad.dpad, pad.leftThumbstick, pad.rightThumbstick].flatMap { [$0.xAxis.value, $0.yAxis.value] }
        return buttons.contains { $0?.isPressed == true } || axes.contains { abs($0) > 0.3 }
    }

    nonisolated static func wakes(inFront: Bool, overlayOpen: Bool, gameOn: Bool, frontIsGame: @autoclosure () -> Bool) -> Bool {
        !inFront && !overlayOpen && !gameOn && !frontIsGame()  // read last: it opens a file, and in a game each press asks
    }

    /// The app in front says it's a game (LSApplicationCategoryType), Wine's "Nightforge Game" too.
    static func frontAppIsGame() -> Bool {
        guard let url = NSWorkspace.shared.frontmostApplication?.bundleURL,
              let category = Bundle(url: url)?.infoDictionary?["LSApplicationCategoryType"] as? String
        else { return false }
        return category.contains("games")
    }

    private func highlightDefault(in window: NSWindow?) {
        guard let window, window !== Self.mainWindow, window !== GameOverlay.window, reach == .app,
              ProcessInfo.processInfo.systemUptime - lastPadUse < 60 else { return }
        DispatchQueue.main.async {  // its controls are on the map once it's laid out
            guard PadFocus.shared.focusedItem(in: window) == nil else { return }
            PadFocus.shared.move(dx: 0, dy: 1, in: window)
        }
    }

    private func openOverlay() {
        guard !GameOverlay.isOpen else { return }
        letGo()
        model?.openOverlay()
    }

    /// Whether the pad is the Mac's pointer now (PadPointerRules.works). Looked at when a finger lands.
    private var pointerWorks: Bool { pointerWorks(windowOverGame: model?.overGame != nil) }

    private func pointerWorks(windowOverGame: Bool) -> Bool {
        guard let model else { return false }
        return PadPointerRules.works(setting: Prefs.padPointer, keyboardOpen: model.padKeyboard != nil, inFront: NSApp.isActive, overlay: GameOverlay.isOpen,
                                     curtain: GameBackdrop.isRaised, gamePlaying: model.gamePlaying,
                                     frontIsGame: Self.frontAppIsGame(), macOSAsks: PadPointer.macOSAsks,
                                     windowOverGame: windowOverGame, gameRunsUnderOverlay: GameOverlay.gameRunsUnder)
    }

    private var stickIsPointer: Bool {
        PadPointerRules.stickIsPointer(works: pointerWorks(windowOverGame: PadPointerRules.stickReaches(windowOver: model?.overGame != nil, gameFront: model?.overGameFront ?? false)),
                                       hasTouchpad: false, inFront: NSApp.isActive, overlay: GameOverlay.isOpen,
                                       curtain: GameBackdrop.isRaised)
    }

    /// The window in front of the library when it's an alert or sheet (game options, Steam for
    /// Mac setup, a question): controller input belongs to it, not to the library behind.
    private var dialog: NSWindow? {
        if let overlay = GameOverlay.window { return overlay }
        guard let main = Self.mainWindow else { return nil }
        if let sheet = main.attachedSheet { return sheet }
        if let modal = NSApp.modalWindow { return modal }
        if let key = NSApp.keyWindow, key !== main, key.isVisible { return key }
        return nil
    }

    static var mainWindow: NSWindow? { NSApp.windows.first { $0.title == "Nightforge" } }

    /// Nightforge in front with nothing over its levels: no sheet, no dialog, no downloads panel.
    /// X, Y, ☰ and L2/R2 act on the games only then, not behind something open.
    private var levelsFree: Bool {
        PadRules.actsOnGames(inFront: reach == .app, sheet: dialog != nil, panel: panelOpen)
    }

    /// Something over the main window's levels that keeps the pad: the downloads panel, a chip's list,
    /// a game's quick menu, a big screenshot, the launcher cards, a store's sign-in, the curtain.
    private var panelOpen: Bool { !panels.isEmpty }

    private var panels: PadRules.Panels {
        guard let model else { return [] }
        var open: PadRules.Panels = []
        if model.showingUpdates { open.insert(.updates) }
        if model.showingDownloads { open.insert(.downloads) }
        if model.libraryMenu != nil || model.quickMenu != nil || model.lightbox != nil || model.showsLauncherCards
            || model.signingIn != nil || model.padKeyboard != nil || curtainCovers || model.showsTour {
            open.insert(.other)
        }
        return open
    }

    /// The key window when its controls are on PadFocus's map (options, settings, setup sheets).
    private var padWindow: NSWindow? {
        if let overlay = GameOverlay.window { return overlay }
        guard let key = NSApp.keyWindow, PadFocus.shared.hasItems(in: key) else { return nil }
        return key
    }

    /// One key press (down and up) into `window`, as if typed.
    private static func press(_ keyCode: UInt16, _ characters: String, in window: NSWindow) {
        for type in [NSEvent.EventType.keyDown, .keyUp] {
            guard let event = NSEvent.keyEvent(
                with: type, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, characters: characters,
                charactersIgnoringModifiers: characters, isARepeat: false, keyCode: keyCode
            ) else { continue }
            NSApp.postEvent(event, atStart: false)
        }
    }

    /// Forgets every held direction and stops the repeat.
    private func letGo() {
        directions.clear()
        scrolls.clear()
        setHeld(Step())
        scrollWithStick(0)
        menuHold.cancel()
        viewHold.cancel()
        viewHoldTimer?.invalidate()
        viewHoldTimer = nil
        LetterJump.shared.cancel()
        menuHoldTimer?.invalidate()
        menuHoldTimer = nil
    }

    /// The right stick, up or down: scrolls at a speed that grows with how far it's pushed (a little
    /// for reading, fast for a long page), 60 times a second while it's held.
    private func scrollWithStick(_ y: Float) {
        // In a game or over the overlay the stick isn't Nightforge's.
        stickScroll = reach == .app && model?.padKeyboard == nil && !curtainCovers ? Self.stickSpeed(y) : 0
        // Held down for the letters, which tilts it a little. And the page behind the tour's card stays where it is.
        if LetterJump.shared.isHeld || model?.showsTour == true { stickScroll = 0 }
        guard stickScroll != 0 else {
            stickRows = 0
            stickScrollTimer?.invalidate()
            stickScrollTimer = nil
            return
        }
        guard stickScrollTimer == nil else { return }
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.stickScroll != 0, self.reach == .app, let model = self.model, model.lightbox == nil,
                      model.quickMenu == nil, let window = self.padWindow ?? Self.mainWindow else { return }
                // The library's grid, and a shelf of "Discover": the selection follows, a row at a time, and the grid with it.
                var shelf = false
                if case .shelf = model.route { shelf = true }
                if model.route == .library || shelf, window === Self.mainWindow, !self.panelOpen {
                    let (rows, left) = PadRules.stickRows(self.stickRows + self.stickScroll / 60)
                    self.stickRows = left
                    if rows != 0 {
                        PadFocus.shared.clear()
                        if shelf { model.moveInDiscover(dx: 0, dy: rows) } else { model.moveRow(rows) }
                    }
                    return
                }
                PadFocus.shared.scroll(by: self.stickScroll / 60, in: window)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        stickScrollTimer = timer
    }

    /// Points per second for the stick's position (up is +y, which scrolls up): nothing in the
    /// middle, then growing with the square, up to 1 600.
    static func stickSpeed(_ y: Float) -> CGFloat {
        let dead: Float = 0.18
        guard abs(y) > dead else { return 0 }
        let push = CGFloat((abs(y) - dead) / (1 - dead))
        return (y > 0 ? -1 : 1) * push * push * 1_600
    }

    private func primary() {
        guard let model, !model.showingOptions, model.macSetup == nil, model.signingIn == nil else { return }
        // A menu the mouse opened has no highlight yet: the first press shows where you are.
        if model.quickMenu != nil || model.topPanelOpen {
            if let main = Self.mainWindow { PadFocus.shared.move(dx: 0, dy: 1, in: main, within: .panel) }
            return
        }
        model.activate()
    }

    /// ☰: opens over the levels only; inside the sheet it does nothing (B cancels, A saves).
    private func openOptions() {
        guard let model, !model.showingOptions, let game = model.heroGame,
              PadRules.opensOptions(levelsFree: levelsFree, storeHit: game.install == .inStore) else { return }
        model.showingOptions = true
    }

    private enum Source { case dpad, stick }

    /// A direction's place: which pad, d-pad or stick.
    private struct DirectionKey: Hashable {
        let pad: ObjectIdentifier
        let source: Source
    }

    /// A step on the grid: left/right within a row, up/down a whole row.
    private struct Step: Equatable {
        var dx = 0, dy = 0
        var isNone: Bool { dx == 0 && dy == 0 }
    }

    /// The stronger axis wins, so a slightly diagonal stick still moves straight.
    private func steer(_ source: Source, pad: ObjectIdentifier, x: Float, y: Float) {
        guard reach != .none, model?.padKeyboard == nil else { return }
        var step = Step()
        if abs(x) >= abs(y) {
            step.dx = x > 0.55 ? 1 : (x < -0.55 ? -1 : 0)
        } else {
            step.dy = y > 0.55 ? -1 : (y < -0.55 ? 1 : 0)  // stick up is +y, a row up is -1
        }
        // The one just moved leads; letting go of it hands over to another still held, on this pad or another.
        setHeld(directions.set(step, for: DirectionKey(pad: pad, source: source)))
    }

    /// Home: up to the top bar, down to the game's buttons; up from the grid's top row enters the
    /// buttons above it, and on a game's page every direction moves between its buttons. Returns
    /// true when the view or the focus changed: holding on then mustn't run on through it.
    @discardableResult
    private func perform(_ step: Step) -> Bool {
        guard let model else { return false }
        if curtainCovers { return true }  // a direction held as the curtain comes stops here
        if model.showsTour { return true }  // its card has the pad: nothing behind it moves
        // R3 held: up and left the letter before, down and right the one after; held on, letter by letter.
        if LetterJump.shared.isHeld, levelsFree, model.offersLetterJump {
            model.jumpLetter(step.dx + step.dy)
            return false
        }
        if model.signingIn != nil { return false }  // the store's page has nothing for the pad
        // A screenshot shown big: left and right go through the others.
        if model.lightbox != nil, padWindow == nil || padWindow === Self.mainWindow {
            if step.dx != 0 { model.lightbox?.step(step.dx) }
            return true
        }
        if model.showsLauncherCards, !model.topPanelOpen, let main = Self.mainWindow, padWindow === main {
            moveAmongCards(step.dx, step.dy, in: main, model)
            return false
        }
        // An open panel (downloads, updates, a chip's list, a quick menu, the launcher cards) keeps the pad: its
        // controls only, entering it from wherever the highlight was.
        if model.topPanelOpen || model.libraryMenu != nil || model.quickMenu != nil || model.showsLauncherCards,
           let main = Self.mainWindow, padWindow === main {
            PadFocus.shared.move(dx: step.dx, dy: step.dy, in: main, within: .panel)
            return false
        }
        if let window = padWindow {
            let focus = PadFocus.shared
            if window !== Self.mainWindow {
                let before = focus.focused
                let moved = focus.move(dx: step.dx, dy: step.dy, in: window)
                // In wine.log: whether the pad's steps reach the overlay's buttons (Hogwarts Legacy, 9.11.2026:
                // "only with the mouse").
                if window === GameOverlay.window {
                    GameLog.note("Overlay: pad \(step.dx),\(step.dy) from \(before ?? "nothing") to \(focus.focused ?? "nothing")"
                                 + (moved ? "" : ", \(focus.hasItems(in: window) ? "nothing that way" : "no buttons found in the panel")"))
                }
                return false
            }
            if model.route.level == .discover { return stepOnDiscover(dx: step.dx, dy: step.dy, in: window, model) }
            // Home in three parts (PadRules): the top bar, the games, the game's buttons – up and down
            // go from part to part as they lie on screen.
            if model.route == .home, model.consoleSurface {
                let zone = focus.focusedItem(in: window) != nil ? focus.focusedZone(in: window) : nil
                if zone != nil, focus.move(dx: step.dx, dy: step.dy, in: window, within: zone, follows: false) { return false }
                switch step.dy == 0 ? .stay : PadRules.consoleHome(zone, dy: step.dy, extraThere: focus.hasItems(in: window, zone: .extra)) {
                case .zone(.top):
                    focus.focus("top.home")
                    return true
                case .zone(let next):
                    focus.clear()
                    focus.move(dx: 0, dy: -1, in: window, within: next)
                    return true
                case .games:
                    focus.clear()
                    return true
                case .stay:
                    if zone != nil || step.dx == 0 { return false }
                    let place = model.homePlace
                    model.move(step.dx)
                    guard model.homePlace == place else { return false }
                    // No further game that way: the row gives a little, once for a press however long it's held.
                    ConsoleEdge.shared.push(step.dx)
                    feel(.rowEnd)
                    return true
                }
            }
            if model.route == .home, !model.showsFirstStart, !model.allGames.isEmpty {
                if focus.focusedItem(in: window) != nil {
                    let zone = focus.focusedZone(in: window)
                    if !focus.move(dx: step.dx, dy: step.dy, in: window, within: zone, follows: false) {
                        if let next = PadRules.homeSideways(zone, dx: step.dx, cardThere: focus.hasItems(in: window, zone: .extra)),
                           focus.move(dx: 0, dy: -1, in: window, within: next) {
                            return false
                        }
                        if PadRules.homeLeaves(zone, dy: step.dy) {
                            focus.clear()
                            return true
                        }
                    }
                    return false
                }
                if let zone = PadRules.homeEntry(dy: step.dy) {
                    // The top bar on its "Home"; the game's buttons on Play.
                    if zone == .top { focus.focus("top.home") } else { focus.move(dx: 0, dy: -1, in: window, within: zone) }
                    return true
                }
            }
            // Elsewhere the games have the pad until up from the grid's top row (or a page's first
            // step) enters the buttons; down past the lowest button hands back to the games.
            if focus.focusedItem(in: window) != nil {
                if !focus.move(dx: step.dx, dy: step.dy, in: window, follows: model.route.isDetail), step.dy != 0 {
                    // A game's page goes on down (and back up) past its first and last control, to
                    // what has none: the description, the cards under the screenshots.
                    if model.route.isDetail {
                        focus.page(down: step.dy > 0, in: window)
                        return false  // held, it goes on
                    }
                    if step.dy > 0 {
                        focus.clear()
                        return true
                    }
                }
                return false
            }
            // A game's page has no covers: the pad starts on its Play button.
            if model.route.isDetail || (step.dy < 0 && (model.route == .home || model.selectionInTopGridRow)) {
                focus.move(dx: 0, dy: -1, in: window)
                return true
            }
        }
        if model.route.isDetail || model.route.level == .discover { return false }
        // The first start has nothing to move through (its controller test reads the pad itself).
        if model.showsFirstStart { return false }
        if step.dx != 0 { model.move(step.dx) }
        if step.dy != 0 { model.moveRow(step.dy) }
        return false
    }

    /// A step on a page of "Discover" (PadRules.discover), with the pad or the arrow keys. True when it led to another part of
    /// the page, or on nowhere.
    @discardableResult
    private func stepOnDiscover(dx: Int, dy: Int, in window: NSWindow, _ model: LibraryModel) -> Bool {
        let focus = PadFocus.shared
        let zone = focus.focusedItem(in: window) != nil ? focus.focusedZone(in: window) : nil
        if zone != nil, focus.move(dx: dx, dy: dy, in: window, within: zone, follows: false) { return false }
        switch PadRules.discover(model.discoverPlace, zone: zone, dx: dx, dy: dy) {
        case .games:
            return !model.moveInDiscover(dx: dx, dy: dy)
        case .zone(.top):
            focus.focus(Route.Level.discover.highlight)
        case .zone(let next):
            focus.clear()
            focus.move(dx: 0, dy: -1, in: window, within: next)
        case .leave:
            focus.clear()
        case .stay:
            return false
        }
        return true
    }

    /// First step immediately, then a short pause, then fast repeat while held (PadRules.repeatPause).
    private func setHeld(_ step: Step) {
        guard step != held else { return }
        held = step
        repeatTimer?.invalidate()
        repeatTimer = nil
        guard !step.isNone, model != nil, dialog == nil || padWindow != nil else { return }

        guard !perform(step) else { return }
        repeatStep(1)
    }

    /// The `count`th step of a held direction, and the ones after it.
    private func repeatStep(_ count: Int) {
        let pause = PadRules.repeatPause(before: count, console: model?.consoleSurface == true)
        repeatTimer = Timer.scheduledTimer(withTimeInterval: pause, repeats: false) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self, !self.held.isNone else { return }
                let done = self.perform(self.held)
                // The step may have let go of everything, or begun another hold.
                guard self.repeatTimer === timer else { return }
                self.repeatTimer = nil
                if !done { self.repeatStep(count + 1) }
            }
        }
    }
}

/// Takes the keys without making Nightforge the active app (InputRouter.hidePointerOverGame).
private final class PointerPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

/// The SF Symbols a controller gives its own buttons: ✕ ○ □ △ on a PlayStation pad, A B X Y on
/// Xbox, the Nintendo layout on a Switch pad. The defaults are Xbox's.
struct PadSymbols: Equatable {
    /// What Settings › Controller › Button labels asks for.
    enum Style: String, CaseIterable {
        case automatic, xbox, playstation

        var label: String {
            switch self {
            case .automatic: return L10n.t("Like my controller")
            case .xbox: return "Xbox"
            case .playstation: return "PlayStation"
            }
        }
    }

    var confirm = "a.circle.fill"
    var back = "b.circle.fill"
    /// X: the selected game's page.
    var details = "x.circle.fill"
    /// Y: search, or the open updates (PadRules.yButton).
    var search = "y.circle.fill"
    /// ☰: the selected game's options. On a PlayStation pad the drawn capsule (PadGlyph).
    var menu = "line.3.horizontal.circle.fill"
    var stick = "l.joystick.fill"
    /// ⧉ (View, Create): the power sheet; nil on a pad without it.
    var view: String? = "rectangle.on.rectangle.circle.fill"
    /// The right stick: it scrolls.
    var scroll = "r.joystick.fill"
    /// The right stick pressed (R3): held, the library's letters; nil on a pad without it.
    var rightClick: String? = "r.joystick.press.down.fill"
    /// The overlay's buttons (GameOverlay): both sticks pressed, or ☰ and ⧉ on a pad without stick buttons.
    var overlayChord = ["l.joystick.press.down.fill", "r.joystick.press.down.fill"]
    /// L1 and R1 as the controller prints them, for the chips beside Home | Library.
    var shoulders = ["LB", "RB"]
    /// Whose names the other buttons go by (PadGuideRow, LaunchTip).
    var layout = PadLayout.xbox

    init() {}

    /// Always one maker's labels, whatever controller is in use.
    init(style: Style) {
        guard style == .playstation else { return }
        layout = .playstation
        shoulders = ["L1", "R1"]
        confirm = "xmark.circle.fill"
        back = "circle.circle.fill"
        details = "square.circle.fill"
        search = "triangle.circle.fill"
        menu = Self.optionsCapsule
    }

    @MainActor
    init(_ pad: GCExtendedGamepad) {
        confirm = Self.filled(pad.buttonA.sfSymbolsName) ?? confirm
        back = Self.filled(pad.buttonB.sfSymbolsName) ?? back
        details = Self.filled(pad.buttonX.sfSymbolsName) ?? details
        search = Self.filled(pad.buttonY.sfSymbolsName) ?? search
        menu = Self.menuSymbol(pad.buttonMenu.sfSymbolsName)
        stick = Self.filled(pad.leftThumbstick.sfSymbolsName) ?? stick
        view = pad.buttonOptions.map { Self.filled($0.sfSymbolsName) ?? "rectangle.on.rectangle.circle.fill" }
        scroll = Self.filled(pad.rightThumbstick.sfSymbolsName) ?? scroll
        rightClick = pad.rightThumbstickButton.map { Self.filled($0.sfSymbolsName) ?? "r.joystick.press.down.fill" }
        layout = PadLayout(pad)
        if layout == .playstation { shoulders = ["L1", "R1"] }
        if let left = pad.leftThumbstickButton, let right = pad.rightThumbstickButton {
            overlayChord = [Self.filled(left.sfSymbolsName) ?? overlayChord[0], Self.filled(right.sfSymbolsName) ?? overlayChord[1]]
        } else {
            overlayChord = [Self.filled(pad.buttonMenu.sfSymbolsName) ?? "line.3.horizontal.circle.fill",
                            Self.filled(pad.buttonOptions?.sfSymbolsName) ?? "rectangle.on.rectangle.circle.fill"]
        }
    }

    /// The Options button as PlayStation pads have it, a slim capsule with three lines: no SF Symbol
    /// shows it, PadGlyph draws it.
    static let optionsCapsule = "nightforge.options.capsule"

    /// ☰ as the controller shows it. A DualSense reports a bare capsule, a blank at hint size: the
    /// drawn one instead. Missing: Xbox's.
    static func menuSymbol(_ name: String?) -> String {
        if let name, isBare(name) { return optionsCapsule }
        return filled(name) ?? PadSymbols().menu
    }

    /// The filled variant where one exists (they read better at hint size), else the symbol itself;
    /// nil for a name that isn't a symbol or is a bare shape.
    static func filled(_ name: String?) -> String? {
        guard let name, !isBare(name), NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil else { return nil }
        let fill = name.hasSuffix(".fill") ? name : name + ".fill"
        return NSImage(systemSymbolName: fill, accessibilityDescription: nil) != nil ? fill : name
    }

    /// One shape and nothing on it ("capsule.portrait", "circle.fill"): filled, it's a blank. Two
    /// shapes are a mark ("circle.circle" is ○).
    static func isBare(_ name: String) -> Bool {
        let shapes: Set = ["capsule", "circle", "square", "rectangle", "oval", "diamond", "hexagon", "octagon", "seal", "shield"]
        let plain: Set = ["portrait", "roundedtop", "roundedbottom", "inset", "fill"]
        let parts = name.split(separator: ".").map(String.init)
        return parts.filter(shapes.contains).count == 1 && parts.allSatisfy { shapes.contains($0) || plain.contains($0) }
    }
}

/// The controller in use, as the hint bar shows it.
struct ControllerStatus: Equatable {
    let name: String
    /// 0…1; nil when the controller doesn't say.
    let battery: Float?
    var charging = false
    /// Which player it is (PlayerSlots); nil past the fourth.
    var player: Int?

    /// "1 · DualSense · 80 %" – the name shortened to its last word for the long ones Apple reports
    /// ("DualSense Wireless Controller" → "DualSense").
    var label: String {
        var parts = [Self.shortName(name)]
        if let player { parts.insert(String(player), at: 0) }
        if let battery { parts.append(Format.percent(Int((battery * 100).rounded()))) }
        return parts.joined(separator: " · ")
    }

    /// Player 1 first; pads without a number last, in the order they came.
    static func inPlayerOrder(_ statuses: [ControllerStatus]) -> [ControllerStatus] {
        statuses.enumerated().sorted { ($0.element.player ?? .max, $0.offset) < ($1.element.player ?? .max, $1.offset) }.map(\.element)
    }

    static func shortName(_ name: String) -> String {
        name.replacingOccurrences(of: " Wireless Controller", with: "").replacingOccurrences(of: " Controller", with: "")
    }

    var symbol: String {
        if charging { return "battery.100.bolt" }
        switch battery ?? 1 {
        case ..<0.13: return "battery.0percent"
        case ..<0.38: return "battery.25percent"
        case ..<0.63: return "battery.50percent"
        case ..<0.88: return "battery.75percent"
        default: return "battery.100percent"
        }
    }

    /// Low enough to say so in the accent colour.
    var isLow: Bool { (battery ?? 1) < 0.2 && !charging }
}
