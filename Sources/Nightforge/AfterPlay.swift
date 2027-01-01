import Foundation

/// What a session leaves to say once Nightforge is back (way B: Thomas, 29.12.2026). An ordinary
/// one is a line at the bottom that goes by itself: how long, and whether the save is up. "Welcome back" comes only with a
/// question – one at most, the first reason that applies – or when the save couldn't go up,
/// and the first time this Mac and the store hold different ones.
enum AfterPlay {
    enum Question: Equatable {
        /// The game left a crash report as it ended: "Most compatible" next time?
        case crashed
        /// "How did it run?", once per game. Later it's in the game's menu (GameAction.rate).
        case firstRound
    }

    /// `offersCompatible`: `offersCompatible(_:)`, a crash with nothing to offer is no reason to ask.
    static func question(crashed: Bool, offersCompatible: Bool, rated: Bool, askedBefore: Bool) -> Question? {
        if crashed, offersCompatible { return .crashed }
        return rated || askedBefore ? nil : .firstRound
    }

    /// A crash ends the game: a report older than this at its end was something it played on after.
    static let crashWithin: TimeInterval = 300

    /// The question for a session that ended, after a look at what the game wrote.
    static func question(after summary: SessionSummary) async -> Question? {
        let game = summary.game, offers = offersCompatible(game)
        var crashed = false
        // Ended from Nightforge's menu: what a game writes while it's being ended is no crash of the player's.
        if offers, !LaunchHealth.quitByPlayer(game.gameID, since: summary.startedAt) {
            let installDir = game.installDir, since = max(summary.startedAt, summary.endedAt.addingTimeInterval(-crashWithin))
            let signs = await Task.detached(priority: .userInitiated) { CrashSigns.found(installDir: installDir, since: since) }.value
            crashed = !signs.isEmpty
            if crashed { GameLog.note("After play: \(game.name) crashed at its end (\(CrashSigns.describe(signs)))") }
        }
        return question(crashed: crashed, offersCompatible: offers, rated: GameRatings.load(game.gameID) != nil, askedBefore: wasAsked(game.gameID))
    }

    // MARK: - Asked already

    private static func askedKey(_ game: GameID) -> String { "afterPlay.asked.\(game.key)" }
    private static func keptKey(_ game: GameID) -> String { "afterPlay.kept.\(game.key)" }

    /// The graphics the player has chosen for a game: with others, the question after a crash may come again.
    private static func graphics(_ options: GameOptions) -> String { "\(options.preset.rawValue)/\(options.graphics.rawValue)" }

    static func wasAsked(_ game: GameID, defaults: UserDefaults = .standard) -> Bool { defaults.bool(forKey: askedKey(game)) }

    /// The question is on screen: however it closes, it doesn't come again (after a crash: not with these graphics).
    static func noteAsked(_ question: Question, _ game: GameID, options: GameOptions? = nil, defaults: UserDefaults = .standard) {
        switch question {
        case .crashed: defaults.set(graphics(options ?? GameOptionsStore.load(game)), forKey: keptKey(game))
        case .firstRound: defaults.set(true, forKey: askedKey(game))
        }
    }

    /// "Most compatible" is there to be tried: one of Nightforge's own Windows games, not on it already, and not turned down
    /// with the graphics it has.
    static func offersCompatible(_ game: Game, options: GameOptions? = nil, defaults: UserDefaults = .standard) -> Bool {
        guard game.bottle.isBuiltIn, game.platform == .windows else { return false }
        let options = options ?? GameOptionsStore.load(game.gameID)
        return options.preset != .compatible && defaults.string(forKey: keptKey(game.gameID)) != graphics(options)
    }

    // MARK: - The line

    /// "57 min played", and beside it how the save is getting on; nil for a store that says nothing about saves.
    static func line(minutes: Int, save: CloudSaves.State?, tookLong: Bool = false) -> (played: String, save: Toasts.Note?) {
        let note: Toasts.Note?
        switch save {
        case .synced: note = Toasts.Note(L10n.t("Save backed up"), symbol: "checkmark.icloud", good: true)
        case .syncing where tookLong: note = Toasts.Note(L10n.t("Save backs up in the background"), symbol: "icloud")
        case .syncing: note = Toasts.Note(L10n.t("Backing up your save …"))
        case .noCloud, .tooLarge: note = Toasts.Note(L10n.t("Save on this Mac"), symbol: "internaldrive")
        case .failed: note = Toasts.Note(L10n.t("Save not backed up yet"), symbol: "exclamationmark.icloud")
        case .conflict: note = Toasts.Note(L10n.t("Two different saves"), symbol: "exclamationmark.icloud")
        case .nothing, nil: note = nil
        }
        return (L10n.t("%@ played", Format.playtime(minutes)), note)
    }

    // MARK: - Different saves

    private static func differentKey(_ game: GameID) -> String { "afterPlay.differentSaves.\(game.key)" }

    /// Whether how the save got on is worth the sheet: one that stayed here is; different saves on both sides once, as they
    /// stay that way until the player does something about it – after that the line says it. So it is with too many files.
    static func opensSheet(_ save: CloudSaves.State?, _ game: GameID, defaults: UserDefaults = .standard) -> Bool {
        save == .failed || (save == .conflict || save == .tooLarge) && !defaults.bool(forKey: differentKey(game))
    }

    static func noteSave(_ save: CloudSaves.State?, _ game: GameID, defaults: UserDefaults = .standard) {
        if save == .conflict || save == .tooLarge { defaults.set(true, forKey: differentKey(game)) }
        if save == .synced { defaults.removeObject(forKey: differentKey(game)) }
    }
}

extension LibraryModel {
    /// Once the curtain is gone after a session: the sheet when there's something to ask, else the line.
    func sayAfterPlay(_ summary: SessionSummary, question: Task<AfterPlay.Question?, Never>) {
        endAfterPlay()
        guard !GameTest.active else { return }  // nobody reads it, and a question would count as asked
        afterPlay = Task {
            var summary = summary
            summary.question = await question.value
            guard !Task.isCancelled else { return }
            if summary.question != nil { return sessionSummary = summary }
            await followSave(of: summary) { save, tookLong in
                // Nobody's to press anything for an ordinary evening; a save that stayed here is worth the sheet, unless the
                // player is at something else by now.
                if AfterPlay.opensSheet(save, summary.game.gameID), openSheets.isEmpty, running.isEmpty {
                    AfterPlay.noteSave(save, summary.game.gameID)
                    Toasts.shared.dismiss()
                    return sessionSummary = summary
                }
                if save == .synced { AfterPlay.noteSave(save, summary.game.gameID) }
                let line = AfterPlay.line(minutes: summary.minutes, save: save, tookLong: tookLong)
                Toasts.shared.show(line.played, note: line.save, stays: save == .syncing && !tookLong)
            }
        }
    }

    /// The next start, or a game test's turn: what the last session left to say is over.
    func endAfterPlay() {
        afterPlay?.cancel()
        afterPlay = nil
        if sessionSummary != nil { sessionSummary = nil }
        Toasts.shared.endWaiting()
    }

    /// How a session's save is getting on, told at each change until it's settled. Steam's cloud record is read every two
    /// seconds for a minute, until it confirms; for Epic and GOG it's how the upload Nightforge started after the session is
    /// going. `nil` for a store whose saves Nightforge neither moves nor sees (Battle.net).
    func followSave(of summary: SessionSummary, tell: (_ save: CloudSaves.State?, _ tookLong: Bool) -> Void) async {
        let game = summary.game, ended = summary.endedAt
        let watch = CloudSaves.watch(for: game.provider)
        guard watch != .none else { return tell(nil, false) }
        var told: CloudSaves.State?
        for _ in 0..<(watch == .storeUpload ? 90 : 30) {
            let save: CloudSaves.State
            if watch == .storeUpload {
                save = storeSaves[game.gameID] ?? .syncing
            } else {
                save = await Task.detached(priority: .utility) {
                    CloudSaves.state(appID: game.appID, steamRoot: game.steamRoot, endedAt: ended)
                }.value
            }
            if Task.isCancelled { return }
            if save != told { tell(save, false) }
            told = save
            guard save == .syncing else { return }
            do { try await Task.sleep(for: .seconds(watch == .storeUpload ? 1 : 2)) } catch { return }
        }
        tell(.syncing, true)
    }
}
