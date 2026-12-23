import CoreGraphics
import Foundation

/// A crash reporter's window over a game that has crashed: "Problem melden" of Sony's crs-handler.exe after God of War
/// Ragnarök's first start (23.12.2026). It runs from the game's folder and its window is as large as a small picture
/// (878×421), so the curtain sank for it, the pointer was taken out of it as out of a game's, and the start counted as one
/// that worked. It is the game's window to be answered, and no picture.
extension GameProcesses {
    /// How the crash reporters' programs begin that games and engines bring along: Unreal, Unity, Crashpad and Breakpad,
    /// CrashRpt, BugSplat, Sony's. By the whole beginning, not by "crash" in it: a game may be called that.
    nonisolated static let crashReporters = [
        "crashreportclient", "unitycrashhandler", "crashpad_handler", "crashpad-handler", "breakpad", "crashsender", "bssndrpt",
        "crs-handler", "crs-uploader", "crashreporter", "crash_reporter", "crashhandler", "crash_handler", "crashuploader",
    ]

    /// Whether `command` (a process's command line as Wine shows it) is a crash reporter's.
    nonisolated static func isCrashReporter(_ command: String) -> Bool {
        let lower = command.lowercased()
        guard let end = lower.range(of: ".exe") else { return false }
        let name = lower[..<end.lowerBound].split(whereSeparator: { $0 == "\\" || $0 == "/" }).last ?? ""
        return crashReporters.contains(where: name.hasPrefix)
    }

    /// The crash reporters among a game's processes. Most run beside it from its start, without a window until it crashes.
    nonisolated static func reporters(among pids: Set<pid_t>, in table: [Entry]) -> Set<pid_t> {
        Set(table.filter { pids.contains($0.pid) && isCrashReporter($0.command) }.map(\.pid))
    }

    /// The window a crash reporter shows, of any size a question or a picture has; the frontmost.
    nonisolated static func reportWindow(_ windows: [[String: Any]], reporters: Set<pid_t>) -> Int? {
        steamWindows(windows, pids: reporters).first
    }

    nonisolated static func reportWindow(_ reporters: Set<pid_t>) -> Int? {
        guard !reporters.isEmpty, let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]]
        else { return nil }
        return reportWindow(windows, reporters: reporters)
    }
}
