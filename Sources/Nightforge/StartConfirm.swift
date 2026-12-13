import Foundation

/// What may confirm a way, as plain decisions (docs/ENTWURF-SMARTER-START.md, 3.3). A picture and time prove a way
/// only while the game hasn't crashed since the start: Dead Island 2 on D3DMetal crashed twice, 21 s after its
/// picture, the black window stayed, the player closed it after 172 s and the way counted as proven (13.12.2026).
extension LaunchHealth {
    /// A way may be confirmed only with no crash report since its start – whether the process lives on, ended
    /// by itself or was ended by the player.
    static func mayConfirm(crashReports: Int) -> Bool { crashReports == 0 }

    /// A black window is no sign of its own: loading screens are black. It counts as a failed picture only with
    /// a second sign – a crash report, no frames in the log, or the game's processes idle (`PictureWatch`).
    static func blackPictureCounts(black: Bool, crashReport: Bool, noFrames: Bool, idle: Bool) -> Bool {
        black && (crashReport || noFrames || idle)
    }
}
