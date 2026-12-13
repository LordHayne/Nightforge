import AppKit

/// Console mode when a TV is connected (13.12.2026): on a TV that wasn't there before – or is there at the start – the
/// request "Console mode?" comes once for that TV, over the pad as over the mouse, unless the player set console mode to
/// start by itself on a TV (Settings › Controller). The rules are ConsoleMode.onTVConnected; the sheet is the one the
/// controller's request uses, with its own line.
extension LibraryModel {
    func watchTVs() {
        GameDisplay.onTV = { [weak self] key in self?.tvConnected(key) }
    }

    /// `key`: the TV's screen key (TVSettings). Looks again every `tvLook` seconds while the moment isn't right.
    private func tvConnected(_ key: String) {
        Task {
            for _ in 0..<ConsoleMode.tvLooks {
                guard let window = NSApp.windows.first(where: { $0.title == "Nightforge" }) else {
                    try? await Task.sleep(for: .seconds(ConsoleMode.tvLook))
                    continue
                }
                let open = window.attachedSheet != nil || NSApp.modalWindow != nil || launcherMenuOpen || quickMenu != nil || padKeyboard != nil
                switch ConsoleMode.onTVConnected(consoleMode: consoleMode, auto: ConsoleMode.tvAuto(),
                                                 askedThisTV: TVSettings.consoleAsked(key), firstStart: showsFirstStart,
                                                 gameOn: gameOnScreen, inFront: NSApp.isActive, somethingOpen: open,
                                                 requestUp: offersConsoleMode) {
                case .none: return
                case .start:
                    GameLog.note("Console mode: a TV is connected, it starts by itself")
                    return setConsoleMode(true, by: "a TV connected")
                case .ask:
                    GameLog.note("Console mode: asked, a TV is connected")
                    consoleOfferTV = key
                    offersConsoleMode = true
                    return
                case .wait: try? await Task.sleep(for: .seconds(ConsoleMode.tvLook))
                }
            }
        }
    }

    /// The request for a TV was answered: that TV isn't asked about again.
    func noteTVAnswered() {
        guard let key = consoleOfferTV else { return }
        TVSettings.setConsoleAsked(for: key)
        consoleOfferTV = nil
    }
}
