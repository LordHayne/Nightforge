import Foundation

/// What a start's end does to the game's ways, as the start loop and the watch after it go by it (LibraryModel.launch,
/// confirmOnceDrawing): decisions that stood inside the loop until 20.12.2026. They are here so that
/// tests/StartJourneyTest can play a game Play after Play with the very same ones – whether self-healing arrives shows
/// only over several Plays, and no single decision can tell.
extension LaunchHealth {
    /// Whether a start past its first seconds is followed to its first picture, where a hang counts against its way
    /// (PictureWatch): on the ladder, on a way not proven yet. Not for what starts through another launcher or with an
    /// anti-cheat, whose hand-overs and sign-ins take as long as they take.
    static func waitsForPicture(onLadder: Bool, proven: Bool, ownLauncher: Bool, antiCheat: Bool) -> Bool {
        onLadder && !proven && !ownLauncher && !antiCheat
    }

    /// What a start that ended while the loop still had it was.
    enum EndedStart: Equatable {
        /// Its picture stood: the way is confirmed.
        case worked
        /// A picture, then the end soon after, not through Nightforge (`endedBriefly`): nothing starts again by itself.
        case brief
        /// The same at a question of the game's own: the player's choice, nothing learned.
        case ownQuestion
        /// No picture, or a graphics error: the diagnosis and NextStart decide what comes.
        case failed
    }

    /// `outcome`: `earlyEnd`'s for it.
    static func endedStart(_ outcome: Outcome, drew: Bool, graphicsFailed: Bool, atOwnQuestion: Bool) -> EndedStart {
        if outcome == .confirm { return .worked }
        guard drew, !graphicsFailed else { return .failed }
        return atOwnQuestion ? .ownQuestion : .brief
    }

    /// A proven way's start failed: its first such end is counted, anything more takes its proof (`earlyEnd`).
    static func noteProvenFailed(_ game: GameID, _ attempts: [LaunchAttempt], outcome: Outcome) {
        if outcome == .keep { noteStart(game, attempts, short: true) } else { unconfirm(game, attempts) }
    }

    /// The last way failed (NextStart.Step.giveUp): the list starts over next time – with a way that showed a picture, if
    /// one did.
    static func startOver(_ game: GameID, _ attempts: [LaunchAttempt], locked: Bool) {
        advance(game, attempts, to: picturedWay(game, attempts) ?? 0, locked: locked)
    }

    /// Whether this look of the watch reads for crash signs: every 20 s while the game runs, and before anything is decided.
    static func looksForCrash(showed: Bool, verdict: Verdict, look: Int, still: StillPicture.Verdict) -> Bool {
        (showed || verdict == .working) && (verdict != .watching || look % 4 == 0 || still != .none)
    }

    /// What one look of the watch after the first seconds settles, with no crash sign and no still picture that counts.
    enum Watched: Equatable {
        case goOn
        /// It works: the way is proven.
        case confirm
        /// The player quit it through Nightforge.
        case quit
        /// It ended soon after its picture.
        case brief
        /// It ended before it counted as working, with nothing against its way.
        case ended
    }

    static func watched(_ verdict: Verdict, still: StillPicture.Verdict, byPlayer: Bool, stood: TimeInterval?,
                        atOwnQuestion: Bool) -> Watched {
        // Not while its picture may be standing still: its stretch runs out first.
        if afterFirstSeconds(verdict) == .confirm { return mayConfirm(crashReports: 0, still: still) ? .confirm : .goOn }
        guard verdict == .ended else { return .goOn }
        if byPlayer { return .quit }
        return stood.map { $0 < briefPicture } == true && !atOwnQuestion ? .brief : .ended
    }

    /// What an end through Nightforge (Quit Game, Restart) says about the way.
    enum QuitEnd: Equatable {
        case nothing
        /// The game left a crash report meanwhile: like any crash after the picture (`endedBriefly`).
        case crashed
        case confirm
    }

    static func quitEnd(showedPicture: Bool, crashReport: Bool) -> QuitEnd {
        !showedPicture ? .nothing : crashReport ? .crashed : .confirm
    }
}
