import Foundation

/// A question of macOS's that comes while a game starts or runs and can't be put beforehand – a Mac game's "Local
/// Network" (Valheim, 23.11.2026) – is answered with the mouse or trackpad only. What Nightforge does for someone
/// holding the pad, once for each question's window: brings the pointer to it, and says so where no curtain does
/// (LibraryModel.helpWithMacOSQuestion). Before a Mac game's first start the curtain says so beforehand (`announces`).
struct MacOSQuestionHelp {
    private var told = Set<Int>()
    private var pointed = Set<Int>()

    struct Step: Equatable {
        /// The window to say it for, in a note over the game.
        var tell: Int?
        /// The window to bring the pointer to.
        var pointTo: Int?
    }

    /// `questions`: the windows of those that came up during this start, the frontmost first. Under the curtain its
    /// own lines say it, and the pointer may come at once. Over the game the pointer waits until macOS' program has
    /// the front: a moved pointer would turn a game's camera while the game still holds the mouse.
    mutating func step(_ questions: [Int], curtainUp: Bool, askerFront: Bool) -> Step {
        guard let front = questions.first else { return Step() }
        var step = Step()
        if !curtainUp, told.insert(front).inserted { step.tell = front }
        if curtainUp || askerFront, pointed.insert(front).inserted { step.pointTo = front }
        return step
    }

    /// What the curtain says beforehand.
    static var announcement: String { L10n.t("If macOS asks for permission at this first start, answer with the mouse or trackpad.") }

    /// Whether the curtain says beforehand that macOS may ask: a Mac version (its questions belong to the game and
    /// can't be put from here) that has shown no picture on this Mac yet, started with the pad in hand.
    static func announces(mac: Bool, shownBefore: Bool, padInHand: Bool) -> Bool { mac && !shownBefore && padInHand }
}
