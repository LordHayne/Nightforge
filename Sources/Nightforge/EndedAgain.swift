import Foundation

/// One sentence for a start that ended again right away with nothing said about it: the game is gone, the library is back,
/// and the player can't know that a second press on Play is worth it – the next start takes what this one taught
/// (LaunchHealth.endedBriefly), or the same way once more. Up to 25.12.2026 Nightforge was silent there (audit 0.4, start:
/// an end soon after the picture, a proven way's first short end where no quiet second start follows, an end without a
/// picture after the first seconds).
///
/// Never where the end was the player's own, where Nightforge starts the game again by itself, or where something more
/// exact is said already.
enum EndedAgain {
    /// How the start ended, as the start loop or the watch after it had it.
    enum End: Equatable {
        /// A picture, and the end before it had stood `LaunchHealth.briefPicture`.
        case soonAfterPicture
        /// A crash report after its picture: the game's own end, whatever the player's hands did.
        case crashReport
        /// No picture, and the end within `LaunchHealth.drawingWindow` of the start.
        case withoutPicture
    }

    /// Whether an end is one to say the sentence for.
    /// `quitThroughNightforge`: Quit Game, Restart Game or the curtain's way out. `atOwnQuestion`: closed at a question of
    /// the game's own, the player's choice. `atControls`: a key, the mouse or the pad was used since the picture came –
    /// without a picture, since the start (HandsWatch): most likely the player's own end, through the game's menu or its
    /// launcher's window, which Nightforge can't see. `startsAgain`: Nightforge starts it once more by itself, on this way
    /// or the next – the curtain speaks then. `mayStillRun`: not sure it is gone. `calledOff`: a new start took this one's
    /// place. `gameTest`: a game test's own run, where nobody reads and the next game's report would get the line.
    static func says(_ end: End, quitThroughNightforge: Bool, atOwnQuestion: Bool, atControls: Bool, startsAgain: Bool,
                     mayStillRun: Bool, calledOff: Bool, gameTest: Bool) -> Bool {
        if gameTest || calledOff || startsAgain || mayStillRun { return false }
        if quitThroughNightforge || atOwnQuestion { return false }
        // A crash report is the game's own whoever pressed what: the hands only speak where nothing else does.
        if atControls, end != .crashReport { return false }
        return true
    }

    /// What becomes of the sentence once an end has earned it. The end itself is still being dealt with then: the curtain
    /// comes down, Nightforge comes to the front, and a session of a minute or more gets "Welcome back".
    enum Delivery: Equatable {
        case wait
        case say
        /// The moment has passed, or something else has the player's eyes.
        case drop
    }

    /// Longer than this no way back takes; the sentence would come out of nowhere after it.
    static let waitLimit: TimeInterval = 30

    /// `newStart`: a start has begun since – of this game, which is what the sentence asks for, or of another.
    /// `otherGameRuns`: the player is in another game. `stillEnding`: this start or its game's end isn't over for Nightforge
    /// (the start's own task, the curtain, the way back). `sheetUp`: something is up over the library – a message of this
    /// start that says more, "Welcome back", or anything the player opened.
    static func delivery(newStart: Bool, otherGameRuns: Bool, stillEnding: Bool, sheetUp: Bool, waited: TimeInterval) -> Delivery {
        if newStart || otherGameRuns { return .drop }
        if stillEnding { return waited < waitLimit ? .wait : .drop }
        return sheetUp ? .drop : .say
    }

    static func text(_ game: String) -> String {
        L10n.t("%@ ended again right away. Press “Play” once more.", game)
    }
}
