import Foundation

/// macOS' question "Local Network" for Nightforge's Windows side, put at the start of the first setup, where mouse or
/// trackpad are at hand, rather than whenever Steam or a game first looks around the network
/// (docs/ENTWURF-MACOS-FRAGEN.md).
///
/// macOS holds Nightforge Helper responsible for what Wine starts (Detached.swift), so the helper has to be the one
/// asking: it runs its own program once more with `argument` (wrapper/nightforge-helper.c). Nothing says what was
/// answered, and after an answer macOS doesn't ask again. A Mac version of a game, and Steam for Mac, are apps of
/// their own: their question is theirs and can't be put from here (MacOSQuestionHelp).
enum LocalNetworkQuestion {
    static let argument = "--local-network"

    /// Only Nightforge.app asks: from a test program the question would come for whatever runs it.
    static func asks(bundleID: String?, bundle: URL) -> Bool { bundleID != nil && bundle.pathExtension == "app" }

    /// The line for wine.log, by how the asking program ended; nil: it didn't end in time.
    static func line(status: Int32?) -> String {
        switch status {
        case 0?: return "Local network: macOS asked for Nightforge Helper, unless it was answered before"
        case 2?: return "Local network: no network to ask with"
        case let status?: return "Local network: the question couldn't be put (exit \(status))"
        case nil: return "Local network: the question didn't come back in time"
        }
    }

    static func ask() {
        guard asks(bundleID: Bundle.main.bundleIdentifier, bundle: Bundle.main.bundleURL) else { return }
        Task.detached(priority: .userInitiated) {
            // The program inside the helper app, started through the helper like Wine, so the question is the helper's.
            // Should the helper not start it, it runs as Nightforge's child, as Wine then does too.
            let inApp = DetachedProcess.helperApp()?.appendingPathComponent("Contents/MacOS/nightforge-helper")
            guard let program = inApp ?? DetachedProcess.helperProgram else {
                return GameLog.note("Local network: no helper program, nothing asked")
            }
            let process = DetachedProcess()
            process.executableURL = program
            process.arguments = [argument]
            do {
                try process.run()
            } catch {
                return GameLog.note("Local network: the question couldn't be put (\(error.localizedDescription))")
            }
            GameLog.note(line(status: process.waitUntilExit(timeout: 30) ? process.terminationStatus : nil))
        }
    }
}
