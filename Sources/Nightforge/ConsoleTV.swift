import AppKit

/// Console mode when a TV is connected (13.12.2026): on a TV that wasn't there before – or is there at the start – the
/// request "Console mode?" comes once for that TV, over the pad as over the mouse, unless the player set console mode to
/// start by itself on a TV (Settings › Controller). The rules are ConsoleMode.onTVConnected; the sheet is the one the
/// controller's request uses, with its own line.
extension LibraryModel {
    func watchTVs() {
        GameDisplay.onTV = { [weak self] key in self?.tvConnected(key) }
        // Console mode came along from the Mac's screen: its opening is for the TV.
        GameDisplay.onArrived = { [weak self] in self?.openConsole(atStart: true) }
        // Its opening waited for the screens to be on.
        GameDisplay.onSeen = { [weak self] in self?.openConsole(atStart: true) }
        TVPicture.onAsk = { [weak self] in self?.askAboutPicture($0) }
        TVPicture.onGone = { [weak self] in self?.pictureGone() }
    }

    /// The TV shows another picture for the first time: "Can you see the picture?" as soon as nothing else stands in front.
    /// Without an answer in time the old one is back. Who starts a game meanwhile sees it.
    private func askAboutPicture(_ mode: TVPicture.Mode) {
        pictureCountdown?.cancel()
        // The question first, the opening once the picture is settled (Thomas, 24.12.2026).
        if ConsoleOpening.shared.waits {
            ConsoleOpening.shared.skip()
            opensAfterPicture = true
        }
        pictureName = L10n.t("4K at %@ Hz", "\(Int(mode.hz.rounded()))")
        pictureCountdown = Task { [weak self] in
            var free = false
            for _ in 0..<TVPicture.looks where !free {
                guard let self, !Task.isCancelled else { return }
                if self.gameOnScreen || self.launchingID != nil { return self.pictureAnswered(true) }
                free = NSApp.isActive && self.openSheets.isEmpty && self.quickMenu == nil && self.padKeyboard == nil && !self.showsTour
                    && ConsoleOpening.shared.phase == .none
                if !free { try? await Task.sleep(for: .milliseconds(500)) }
            }
            guard let self, !Task.isCancelled else { return }
            guard free else { return self.pictureAnswered(false, remember: false) }
            GameLog.note("TV picture: asked whether it is there")
            self.pictureSecondsLeft = TVPicture.answerWithin
            self.asksForPicture = true
            let asked = ProcessInfo.processInfo.systemUptime
            while self.pictureSecondsLeft > 0 {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                // A game began under the question: its picture isn't taken back beneath it.
                if self.gameOnScreen || self.launchingID != nil { return self.pictureAnswered(true) }
                // Its time runs once the TV can show the question.
                if ScreenSteady.holds(NSApp.windows.first { $0.title == "Nightforge" }?.screen.flatMap(GameDisplay.id), asked: asked) { continue }
                self.pictureSecondsLeft -= 1
            }
            self.pictureAnswered(false, remember: false)
        }
    }

    /// The TV went meanwhile: no answer either way. Back with that picture, it is asked again.
    private func pictureGone() {
        pictureCountdown?.cancel()
        pictureCountdown = nil
        asksForPicture = false
        openAfterPicture()  // waits for the TV (TVPicture.busy)
    }

    /// Closed by Nightforge (a quit), not answered: nothing is kept, so it's asked again. Who quits may be quitting because
    /// the TV shows nothing – "Yes" by itself would have kept that picture for every start to come.
    func dropPictureQuestion() {
        guard pictureCountdown != nil else { return }
        pictureCountdown?.cancel()
        pictureCountdown = nil
        asksForPicture = false
        opensAfterPicture = false  // or it played after some later question, hours on
        // The quit takes the old one back anyway (GameDisplay.quitting); here for one that doesn't go through.
        if !GameDisplay.gameRuns { TVPicture.back("the question was closed") }
    }

    /// Yes, or no by the button; `remember` false for B or when nobody answered in time.
    func pictureAnswered(_ seen: Bool, remember: Bool = true) {
        guard pictureCountdown != nil else { return }
        pictureCountdown?.cancel()
        pictureCountdown = nil
        asksForPicture = false
        GameLog.note("TV picture: \(seen ? "the player sees it" : remember ? "the player wants the old one" : "no answer")")
        TVPicture.answered(seen: seen, remember: remember)
        openAfterPicture()
    }

    /// The opening the question held up. Not over the next question: that one holds it again.
    private func openAfterPicture() {
        guard opensAfterPicture, launchingID == nil, !gameOnScreen else { return opensAfterPicture = false }
        opensAfterPicture = false
        openConsole(atStart: true)
    }

    /// `key`: the TV's screen key (TVSettings). Looks again every `tvLook` seconds while the moment isn't right.
    private func tvConnected(_ key: String) {
        Task {
            for _ in 0..<ConsoleMode.tvLooks {
                guard let window = NSApp.windows.first(where: { $0.title == "Nightforge" }) else {
                    try? await Task.sleep(for: .seconds(ConsoleMode.tvLook))
                    continue
                }
                let open = window.attachedSheet != nil || NSApp.modalWindow != nil || quickMenu != nil || padKeyboard != nil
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
