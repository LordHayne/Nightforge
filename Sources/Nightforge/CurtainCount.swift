import Foundation

/// What the curtain says of its own progress while a start takes its time: which try it is, how long it has been
/// since Play, and that a first start is a long one – the three things Smarter Start package 5 adds (docs/ENTWURF-
/// SMARTER-START.md, 3.5). Batman ran 2:20 min with no window and the curtain didn't change once. Pure functions:
/// what the curtain shows, in one quiet line, without a layer's name.
enum CurtainCount {
    /// The time shows once a start has taken this long; a quick start stays as calm as before.
    static let clockAfter: TimeInterval = 20

    /// The way of a new start in this Play: appended when it isn't the one before (the same way once more is no new
    /// try). Returns the number of the try, from 1.
    static func note(_ started: inout [String], way: String) -> Int {
        if started.last != way { started.append(way) }
        return started.count
    }

    /// How many tries the ladder holds, the ones taken already included: the ladder grows by what the diagnosis
    /// names (LadderGrowth), and a number past the ladder's end stretches it. nil: no ladder to count on – a way
    /// chosen by hand, an anti-cheat game (its way never changes by itself), one way only.
    static func total(ladder: Int, number: Int, locked: Bool) -> Int? {
        guard !locked, ladder > 1 else { return nil }
        return max(ladder, number)
    }

    /// "Try 2 of 3" from the second try on; the first needs no count.
    static func tryText(number: Int, total: Int?) -> String? {
        guard let total, number >= 2, total >= number else { return nil }
        return L10n.t("Try %lld of %lld", number, total)
    }

    /// "2:20", or "1:02:05" past an hour.
    static func clock(_ seconds: TimeInterval) -> String {
        let whole = max(0, Int(seconds))
        let (h, m, s) = (whole / 3600, whole % 3600 / 60, whole % 60)
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }

    /// The curtain's one line: the try's count, the time since Play – each where there is one – joined by a dot.
    static func line(tries: String?, elapsed: TimeInterval) -> String? {
        let parts = [tries, elapsed >= clockAfter ? clock(elapsed) : nil].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// Whether the files say the first start is a long one: a 32-bit game on WineD3D (Batman: Arkham Asylum took
    /// 156 s to its picture) or one of Unreal 3's (its shaders build at the first start). Only for a way that has
    /// shown no picture yet (`confirmed`).
    static func longFirstStart(analysis: GameAnalysis?, graphics: GraphicsLayer, confirmed: Bool) -> Bool {
        guard !confirmed, let analysis else { return false }
        let unreal3 = analysis.engine == .unreal && analysis.engineVersion?.split(separator: ".").first == "3"
        return unreal3 || (analysis.is64Bit == false && graphics == .wined3d)
    }

    /// Said before the start, under the line: what the player may expect, so the wait doesn't look like a hang.
    static var longStartSentence: String { L10n.t("The first start of this game takes a few minutes.") }
}
