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
        /// It ended soon – within `drawingWindow` – and never came to a picture.
        case endedWithoutPicture
        /// It ended before it counted as working, with nothing against its way.
        case ended
    }

    /// `running`: as `verdict` had it, false once the game is gone for sure (`looksGone`).
    /// `standsStill`: StillPicture.stands, whatever the player's hands do.
    static func watched(_ verdict: Verdict, running: Bool, still: StillPicture.Verdict, standsStill: Bool = false, byPlayer: Bool,
                        stood: TimeInterval?, ranFor: TimeInterval, atOwnQuestion: Bool) -> Watched {
        // Not while its picture may be standing still: its stretch runs out first. With the game gone nothing runs out any
        // more: then it's an end like any other, and no proof. Frames drawn before say "working" for good, and up to
        // 20.12.2026 such a watch never ended; the next Play's `review` proved the way for the black screen.
        if afterFirstSeconds(verdict) == .confirm, mayConfirm(crashReports: 0, still: still), !standsStill { return .confirm }
        guard !running else { return .goOn }
        if byPlayer { return .quit }
        if atOwnQuestion { return .ended }
        guard let stood else { return ranFor < drawingWindow ? .endedWithoutPicture : .ended }
        return stood < briefPicture ? .brief : .ended
    }

    /// Whether the watch takes the game for gone: two looks in a row without it (a launcher handing over leaves a shorter gap),
    /// or at once when the player's next Play of it has begun – that start's game is never this watch's.
    static func looksGone(absent: Int, nextPlay: Bool) -> Bool { absent >= 2 || nextPlay }

    /// What an end through Nightforge (Quit Game, Restart) says about the way.
    enum QuitEnd: Equatable {
        /// The player's end and no more: the way keeps its standing.
        case nothing
        /// The game left a crash report meanwhile: like any crash after the picture (`endedBriefly`).
        case crashed
        /// Its picture had stopped moving: like a still picture that stood its time.
        case stoodStill
        /// No picture, and the player said so at the curtain's question (`endedWithoutPicture`).
        case notStarted
        case confirm
    }

    /// A picture that stood less than `briefPicture` proves the picture, not the way (docs/ENTWURF-SMARTER-START.md 3.3): up to
    /// 20.12.2026 a black screen quit after ten seconds was confirmed for it and started that way for good. Nor does one prove
    /// it that the player quit at the curtain's "isn't starting?" (the curtain came up again after the picture).
    static func quitEnd(showedPicture: Bool, pictureFor: TimeInterval?, crashReport: Bool, standsStill: Bool = false,
                        saidNotStarting: Bool = false) -> QuitEnd {
        guard showedPicture else { return saidNotStarting ? .notStarted : .nothing }
        if crashReport { return .crashed }
        if standsStill { return .stoodStill }
        if saidNotStarting { return .nothing }
        return earlyEnd(trusted: false, graphicsFailed: false, crashed: false, drew: true, pictureFor: pictureFor, playerQuit: true,
                        shortEndsBefore: 0) == .confirm ? .confirm : .nothing
    }

    /// What comes next within this Play, once each way has had its start in it (`started`, CurtainCount.note). The ladder is
    /// gone down from where the Play began; the last way's failure isn't the end while a way before that, or one a finding
    /// passed over, had none (`leftToTry`) – and none has a second turn. Up to 20.12.2026 such a Play ended with "every way
    /// tried", for a player who had left a running game through its menu within a minute too (tests/StartJourneyTest).
    /// `ruledOut`: the ways this failure's cause rules out (NextStart.ruledOut) – any other left goes before them, one before
    /// this way on the ladder too.
    static func within(_ started: [String], next: NextStart.Step, _ game: GameID, _ attempts: [LaunchAttempt], ruledOut: [Int] = [],
                       locked: Bool) -> NextStart.Step {
        switch next {
        case .giveUp: break
        case .way(let index, _) where attempts.indices.contains(index) && started.contains(attempts[index].id): break
        case .way(let index, _) where ruledOut.contains(index):
            let open = leftToTry(game, attempts, started: started, ruledOut: ruledOut, locked: locked)
            return open.flatMap { ruledOut.contains($0) ? nil : .way($0, why: nil) } ?? next
        default: return next
        }
        return leftToTry(game, attempts, started: started, ruledOut: ruledOut, locked: locked).map { .way($0, why: nil) } ?? .giveUp
    }

    /// The way that showed a picture in an earlier Play, or the first that had no start in this one; nil with none left, and
    /// for a game whose way never changes by itself. One of `ruledOut` only with no other left.
    static func leftToTry(_ game: GameID, _ attempts: [LaunchAttempt], started: [String], ruledOut: [Int] = [], locked: Bool) -> Int? {
        guard !locked else { return nil }
        var left = attempts.indices.filter { !started.contains(attempts[$0].id) }
        let open = left.filter { !ruledOut.contains($0) }
        if !open.isEmpty { left = open }
        return picturedWay(game, attempts).flatMap { left.contains($0) ? $0 : nil } ?? left.first
    }
}

/// The player's hands while a start's picture stands, as the looks at the game see them (LibraryModel.survivesFirstSeconds,
/// confirmOnceDrawing). A game left through its own menu or with ⌘Q ends like one that goes by itself: no word reaches
/// Nightforge. What it can know is whether a key, the mouse or the pad was used between the picture and the end – nobody
/// leaves a game without (`LaunchHealth.earlyEnd`, `playerAtIt`).
///
/// Each look takes when the controls were last used (InputRouter.secondsSinceUse). Only the looks that still see the game,
/// and the first one that misses it, count: the game may have ended any time since the look before, and that use may be the
/// very command that ended it. What comes later is the player back in Nightforge.
struct HandsWatch: Equatable {
    /// The last use that may have been in the game.
    private(set) var lastUse: Date?
    /// Looks in a row that missed the game.
    private var missed = 0

    /// `idle`: seconds since the controls were last used, at `now`. `gone`: this look doesn't see the game.
    mutating func look(at now: Date = Date(), idle: TimeInterval, gone: Bool) {
        missed = gone ? missed + 1 : 0
        guard missed <= 1, idle.isFinite, idle >= 0 else { return }
        let use = now.addingTimeInterval(-idle)
        if lastUse.map({ use > $0 }) ?? true { lastUse = use }
    }

    /// Whether the controls were used since the picture came (`shown`, LaunchHealth.pictureDate); false without one.
    func atControls(since shown: Date?) -> Bool {
        guard let shown, let lastUse else { return false }
        return lastUse >= shown
    }
}

/// The Mac's sleep during the watch over a start's first minutes (LibraryModel.confirmOnceDrawing). The watch goes by the
/// clock on the wall: with the lid shut ten seconds after the picture and opened five minutes later, the way counted as
/// proven, and a game that was gone by then as one that ended soon after its picture (audit 0.4, start, finding 3).
///
/// Each look compares that clock with the time the Mac was awake (`ProcessInfo.systemUptime`, which stands still in sleep).
struct SleepWatch: Equatable {
    /// Less between two looks is a busy Mac, not a nap.
    static let shortest: TimeInterval = 20

    private var last: (date: Date, awake: TimeInterval)?
    /// Slept since the watch began, and of that while the picture stood and the game was there again afterwards.
    private(set) var slept: TimeInterval = 0
    private(set) var underPicture: TimeInterval = 0
    /// Slept since the last look that saw the game: whether it ended before, in or after that, nobody can tell.
    private var pending: TimeInterval = 0
    private var pendingWithPicture = false

    /// `picture`: whether the game has shown one by now.
    mutating func look(at now: Date = Date(), awake: TimeInterval = ProcessInfo.processInfo.systemUptime, running: Bool, picture: Bool) {
        defer { last = (now, awake) }
        if let last {
            let gap = now.timeIntervalSince(last.date) - (awake - last.awake)
            if gap >= Self.shortest {
                slept += gap
                pending += gap
                pendingWithPicture = picture
            }
        }
        guard running else { return }
        if pendingWithPicture { underPicture += pending }
        (pending, pendingWithPicture) = (0, false)
    }

    /// The game wasn't seen again after the Mac slept: its end says nothing of the way it started on.
    var hidesEnd: Bool { pending > 0 }

    static func == (a: SleepWatch, b: SleepWatch) -> Bool {
        a.slept == b.slept && a.underPicture == b.underPicture && a.pending == b.pending
    }
}
