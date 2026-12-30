import Foundation

/// What may confirm a way, as plain decisions (docs/ENTWURF-SMARTER-START.md, 3.3 and 3.3a). A picture and time prove a way
/// only while the game hasn't crashed since the start: Dead Island 2 on D3DMetal crashed twice, 21 s after its
/// picture, the black window stayed, the player closed it after 172 s and the way counted as proven (13.12.2026).
extension LaunchHealth {
    /// A way may be confirmed only with no crash report since its start – whether the process lives on, ended
    /// by itself or was ended by the player.
    static func mayConfirm(crashReports: Int) -> Bool { crashReports == 0 }

    /// … nor while its picture may be standing still (StillPicture: the signs agree, their time isn't up yet).
    static func mayConfirm(crashReports: Int, still: StillPicture.Verdict) -> Bool {
        mayConfirm(crashReports: crashReports) && still == .none
    }

    /// A black window is no sign of its own: loading screens are black. A still picture (StillPicture) is several signs
    /// at once, and it counts against the way like a crash report after the picture (`earlyEnd`) only for a Windows game on
    /// its ladder: never with an anti-cheat, whose way stays as it is (`locked`), nor for a Mac version, which has no
    /// ladder and whose videos AVFoundation may draw outside its processes. There it's a line in the log.
    static func stillPictureCounts(onLadder: Bool, locked: Bool, macVersion: Bool) -> Bool {
        onLadder && !locked && !macVersion
    }

    /// What wine.log says of a crash or a still picture found while the game runs, and what follows for its way.
    static func pictureFailedLine(_ game: String, crash: String?, still: StillPicture.Finding?, counts: Bool, dump: String? = nil) -> String {
        let what = crash.map { "left a crash report after its picture (\($0))" + (dump.map { ", its dump: \($0)" } ?? "") } ?? still.map { "shows a still picture – \($0.line)" } ?? "–"
        return "\(game) \(what)" + (counts ? "" : ": nothing changes for its way (anti-cheat, Mac version or a way of the player's)")
    }
}

/// Lines for the log only, each once per start: signs that aren't sure enough to count (docs/ENTWURF-SMARTER-START.md, 3.3a).
/// Wine's "Unhandled exception" may be any program's of the session – Steam's own, its web helper's; the GPU's restarts
/// are the whole GPU's.
struct SelfHealNotes {
    private let recoveriesBefore: Int?
    private var wineSaid = false
    private var gpuSaid = false

    init(recoveries: Int?) { recoveriesBefore = recoveries }

    mutating func lines(game: String, wineCrashed: Bool, recoveries: Int?) -> [String] {
        var lines: [String] = []
        if wineCrashed, !wineSaid {
            wineSaid = true
            lines.append("Wine reports an unhandled exception since the start of \(game) – no proof by itself: Steam's programs write to the same log")
        }
        if let before = recoveriesBefore, let recoveries, recoveries > before, !gpuSaid {
            gpuSaid = true
            lines.append("The GPU was restarted \(recoveries - before)× since the start of \(game) – not counted: it's the whole GPU's")
        }
        return lines
    }
}
